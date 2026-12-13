import { test } from 'node:test';
import assert from 'node:assert/strict';
import Fastify from 'fastify';
import websocket from '@fastify/websocket';
import rateLimit from '@fastify/rate-limit';
import { registerGroupRoutes } from './group.js';

async function start() {
  const app = Fastify();
  await app.register(rateLimit, { max: 100, timeWindow: '1 minute' });
  await app.register(websocket);
  registerGroupRoutes(app);
  await app.listen({ port: 0, host: '127.0.0.1' });
  const addr = app.server.address();
  const port = typeof addr === 'object' && addr ? addr.port : 0;
  return { app, base: `http://127.0.0.1:${port}`, ws: `ws://127.0.0.1:${port}/group/ws` };
}

function connect(url: string) {
  const sock = new WebSocket(url);
  const inbox: any[] = [];
  const waiters: { pred: (m: any) => boolean; resolve: (m: any) => void }[] = [];
  sock.addEventListener('message', (e) => {
    const m = JSON.parse(String(e.data));
    inbox.push(m);
    for (const w of [...waiters]) {
      if (w.pred(m)) {
        waiters.splice(waiters.indexOf(w), 1);
        w.resolve(m);
      }
    }
  });
  const opened = new Promise((r) => sock.addEventListener('open', r));
  return {
    sock,
    opened,
    send: (m: unknown) => sock.send(JSON.stringify(m)),
    next: (pred: (m: any) => boolean) =>
      new Promise<any>((resolve, reject) => {
        const hit = inbox.find(pred);
        if (hit) return resolve(hit);
        waiters.push({ pred, resolve });
        setTimeout(() => reject(new Error('timeout')), 3000);
      }),
  };
}

test('create, join over WebSocket, sync clock and start together', async () => {
  const { app, base, ws } = await start();
  try {
    const res = await fetch(`${base}/group/sessions`, { method: 'POST' });
    assert.equal(res.status, 201);
    const { code, hostToken, joinUrl } = (await res.json()) as any;
    assert.match(joinUrl, new RegExp(`/g/${code}$`));

    const info = await fetch(`${base}/group/sessions/${code.toLowerCase()}`);
    assert.equal(info.status, 200);
    assert.equal((await fetch(`${base}/group/sessions/ZZZZZZ`)).status, 404);

    const host = connect(ws);
    await host.opened;
    host.send({ type: 'hello', code, name: 'Host', hostToken });
    const welcome = await host.next((m) => m.type === 'welcome');
    assert.equal(welcome.session.hostId, welcome.memberId);

    const guest = connect(ws);
    await guest.opened;
    guest.send({ type: 'hello', code: code.toLowerCase(), name: 'Guest' });
    await guest.next((m) => m.type === 'welcome');

    const t0 = Date.now();
    guest.send({ type: 'ping', t0 });
    const pong = await guest.next((m) => m.type === 'pong');
    assert.equal(pong.t0, t0);

    guest.send({ type: 'cmd', action: 'play' });
    const err = await guest.next((m) => m.type === 'error');
    assert.equal(err.code, 'forbidden');

    host.send({
      type: 'queue',
      op: 'set',
      tracks: [{ id: 't1', title: 'One', artist: 'A', durationMs: 60000, streamUrl: 'https://x.test/1.mp3' }],
    });
    const prep = await guest.next((m) => m.type === 'prepare');
    assert.equal(prep.track.id, 't1');
    host.send({ type: 'ready', trackId: 't1' });
    guest.send({ type: 'ready', trackId: 't1' });
    const playing = await guest.next((m) => m.type === 'state' && m.session.playback.status === 'playing');
    assert.ok(playing.session.playback.anchorServerMs > playing.serverTime);

    host.sock.close();
    guest.sock.close();
  } finally {
    await app.close();
  }
});
