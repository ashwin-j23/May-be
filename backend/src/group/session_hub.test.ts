import { test } from 'node:test';
import assert from 'node:assert/strict';
import { ServerMessage, clientMessageSchema, ClientMessage } from './protocol.js';
import {
  Clock,
  HubError,
  Peer,
  READY_TIMEOUT_MS,
  SessionHub,
  START_LEAD_MS,
  HOST_GRACE_MS,
  generateCode,
} from './session_hub.js';

class FakeClock implements Clock {
  t = 1_000_000;
  private timers: { at: number; fn: () => void; id: number }[] = [];
  private next = 1;
  now() {
    return this.t;
  }
  setTimer(fn: () => void, ms: number) {
    const id = this.next++;
    this.timers.push({ at: this.t + ms, fn, id });
    return id;
  }
  clearTimer(h: unknown) {
    this.timers = this.timers.filter((x) => x.id !== h);
  }
  advance(ms: number) {
    const end = this.t + ms;
    for (;;) {
      this.timers.sort((a, b) => a.at - b.at);
      const due = this.timers[0];
      if (!due || due.at > end) break;
      this.timers.shift();
      this.t = due.at;
      due.fn();
    }
    this.t = end;
  }
}

class FakePeer implements Peer {
  inbox: ServerMessage[] = [];
  closed = false;
  send(m: ServerMessage) {
    this.inbox.push(m);
  }
  close() {
    this.closed = true;
  }
  last<T extends ServerMessage['type']>(type: T): Extract<ServerMessage, { type: T }> | undefined {
    return [...this.inbox].reverse().find((m) => m.type === type) as never;
  }
}

const track = (id: string, durationMs = 180_000) => ({
  id,
  title: `Song ${id}`,
  artist: 'Artist',
  durationMs,
  streamUrl: `https://cdn.example.com/${id}.mp3`,
});

function parse(m: unknown): ClientMessage {
  return clientMessageSchema.parse(m);
}

function setup() {
  const clock = new FakeClock();
  const hub = new SessionHub(clock);
  const { code, hostToken } = hub.create();
  const hostPeer = new FakePeer();
  const hostId = hub.join(hostPeer, parse({ type: 'hello', code, name: 'Host', hostToken }) as never);
  const guestPeer = new FakePeer();
  const guestId = hub.join(guestPeer, parse({ type: 'hello', code, name: 'Guest' }) as never);
  return { clock, hub, code, hostToken, hostPeer, hostId, guestPeer, guestId };
}

test('codes use the unambiguous alphabet', () => {
  for (let i = 0; i < 200; i++) assert.match(generateCode(), /^[A-HJKMNP-Z2-9]{6}$/);
});

test('creator becomes host and guest does not', () => {
  const { hub, code, hostId, guestPeer } = setup();
  const s = hub.snapshot(code)!;
  assert.equal(s.hostId, hostId);
  assert.equal(s.members.length, 2);
  assert.equal(guestPeer.last('welcome')!.session.hostId, hostId);
});

test('guests cannot send host commands', () => {
  const { hub, code, guestId } = setup();
  assert.throws(
    () => hub.handle(code, guestId, parse({ type: 'cmd', action: 'play' })),
    (e: unknown) => e instanceof HubError && e.code === 'forbidden',
  );
});

test('rejects non-https stream URLs', () => {
  assert.throws(() =>
    parse({ type: 'queue', op: 'set', tracks: [{ ...track('a'), streamUrl: 'http://10.0.0.1/x' }] }),
  );
});

test('play waits for every phone to load, then starts in the future', () => {
  const { clock, hub, code, hostId, guestId, guestPeer } = setup();
  hub.handle(code, hostId, parse({ type: 'queue', op: 'set', tracks: [track('a'), track('b')] }));
  assert.equal(hub.snapshot(code)!.playback.status, 'preparing');
  assert.equal(guestPeer.last('prepare')!.track.id, 'a');

  hub.handle(code, hostId, parse({ type: 'ready', trackId: 'a' }));
  assert.equal(hub.snapshot(code)!.playback.status, 'preparing');

  clock.advance(1200);
  hub.handle(code, guestId, parse({ type: 'ready', trackId: 'a' }));
  const p = hub.snapshot(code)!.playback;
  assert.equal(p.status, 'playing');
  assert.equal(p.anchorServerMs, clock.now() + START_LEAD_MS);
  assert.equal(p.positionMs, 0);

  clock.advance(START_LEAD_MS + 1000);
  assert.equal(hub.expectedPosition(code), 1000);
});

test('slow phones do not block the start forever', () => {
  const { clock, hub, code, hostId } = setup();
  hub.handle(code, hostId, parse({ type: 'queue', op: 'set', tracks: [track('a')] }));
  hub.handle(code, hostId, parse({ type: 'ready', trackId: 'a' }));
  clock.advance(READY_TIMEOUT_MS);
  assert.equal(hub.snapshot(code)!.playback.status, 'playing');
});

test('pause freezes the position at a shared instant', () => {
  const { clock, hub, code, hostId, guestId } = setup();
  hub.handle(code, hostId, parse({ type: 'queue', op: 'set', tracks: [track('a')] }));
  hub.handle(code, hostId, parse({ type: 'ready', trackId: 'a' }));
  hub.handle(code, guestId, parse({ type: 'ready', trackId: 'a' }));
  clock.advance(START_LEAD_MS + 5000);
  hub.handle(code, hostId, parse({ type: 'cmd', action: 'pause' }));
  const p = hub.snapshot(code)!.playback;
  assert.equal(p.playing, false);
  assert.equal(p.positionMs, 5150);
  clock.advance(10_000);
  assert.equal(hub.expectedPosition(code), 5150);

  // Resume does not need a reload: everyone already has the track.
  hub.handle(code, hostId, parse({ type: 'cmd', action: 'play' }));
  assert.equal(hub.snapshot(code)!.playback.status, 'playing');
});

test('auto-advances to the next track when one ends', () => {
  const { clock, hub, code, hostId, guestId } = setup();
  hub.handle(code, hostId, parse({ type: 'queue', op: 'set', tracks: [track('a', 10_000), track('b')] }));
  hub.handle(code, hostId, parse({ type: 'ready', trackId: 'a' }));
  hub.handle(code, guestId, parse({ type: 'ready', trackId: 'a' }));
  clock.advance(START_LEAD_MS + 10_000);
  const p = hub.snapshot(code)!.playback;
  assert.equal(p.trackIndex, 1);
  assert.equal(p.status, 'preparing');
});

test('auto arrange alternates left and right', () => {
  const { hub, code, hostId } = setup();
  hub.handle(code, hostId, parse({ type: 'autoArrange' }));
  assert.deepEqual(
    hub.snapshot(code)!.members.map((m) => m.role),
    ['left', 'right'],
  );
});

test('a dropped phone can resume its slot', () => {
  const { hub, code, guestId, guestPeer } = setup();
  const { resumeToken } = guestPeer.last('welcome')!;
  hub.disconnect(code, guestId, guestPeer);
  assert.equal(hub.snapshot(code)!.members.find((m) => m.id === guestId)!.connected, false);

  const again = new FakePeer();
  const id = hub.join(again, parse({ type: 'hello', code, name: 'Guest', resume: { memberId: guestId, resumeToken } }) as never);
  assert.equal(id, guestId);
  assert.equal(hub.snapshot(code)!.members.length, 2);

  const wrong = new FakePeer();
  const other = hub.join(wrong, parse({ type: 'hello', code, name: 'X', resume: { memberId: guestId, resumeToken: 'nope' } }) as never);
  assert.notEqual(other, guestId);
});

test('host rights pass on when the host stays away', () => {
  const { clock, hub, code, hostId, hostPeer, guestId } = setup();
  hub.disconnect(code, hostId, hostPeer);
  clock.advance(HOST_GRACE_MS + 6000);
  assert.equal(hub.snapshot(code)!.hostId, guestId);
});

test('host leaving hands over at once', () => {
  const { hub, code, hostId, guestId } = setup();
  hub.handle(code, hostId, parse({ type: 'leave' }));
  assert.equal(hub.snapshot(code)!.hostId, guestId);
});

test('ping answers with server time', () => {
  const { clock, hub, code, guestId, guestPeer } = setup();
  hub.handle(code, guestId, parse({ type: 'ping', t0: 42 }));
  assert.deepEqual(guestPeer.last('pong'), { type: 'pong', t0: 42, ts: clock.now() });
});

test('empty sessions expire', () => {
  const { clock, hub, code, hostId, guestId } = setup();
  hub.handle(code, hostId, parse({ type: 'leave' }));
  hub.handle(code, guestId, parse({ type: 'leave' }));
  clock.advance(11 * 60_000);
  assert.equal(hub.exists(code), false);
});

function startPlaying(ctx: ReturnType<typeof setup>, tracks = [track('a', 10_000)]) {
  const { hub, code, hostId, guestId } = ctx;
  hub.handle(code, hostId, parse({ type: 'queue', op: 'set', tracks }));
  hub.handle(code, hostId, parse({ type: 'ready', trackId: tracks[0].id }));
  hub.handle(code, guestId, parse({ type: 'ready', trackId: tracks[0].id }));
}

test('play after the queue ends starts the track over', () => {
  const ctx = setup();
  startPlaying(ctx);
  ctx.clock.advance(START_LEAD_MS + 10_000);
  assert.equal(ctx.hub.snapshot(ctx.code)!.playback.status, 'paused');
  ctx.hub.handle(ctx.code, ctx.hostId, parse({ type: 'cmd', action: 'play' }));
  const p = ctx.hub.snapshot(ctx.code)!.playback;
  assert.equal(p.status, 'playing');
  assert.equal(p.positionMs, 0);
});

test('a seek while phones are loading is kept', () => {
  const { hub, code, hostId, guestId } = setup();
  hub.handle(code, hostId, parse({ type: 'queue', op: 'set', tracks: [track('a')] }));
  hub.handle(code, hostId, parse({ type: 'cmd', action: 'seek', positionMs: 120_000 }));
  hub.handle(code, hostId, parse({ type: 'ready', trackId: 'a' }));
  hub.handle(code, guestId, parse({ type: 'ready', trackId: 'a' }));
  assert.equal(hub.snapshot(code)!.playback.positionMs, 120_000);
});

test('a removed phone cannot come back through its reconnect loop', () => {
  const { hub, code, hostId, guestId, guestPeer } = setup();
  const { resumeToken } = guestPeer.last('welcome')!;
  hub.disconnect(code, guestId, guestPeer);
  hub.handle(code, hostId, parse({ type: 'kick', memberId: guestId }));
  assert.throws(
    () => hub.join(new FakePeer(), parse({ type: 'hello', code, name: 'Guest', resume: { memberId: guestId, resumeToken } }) as never),
    (e: unknown) => e instanceof HubError && e.code === 'kicked',
  );
  assert.equal(hub.snapshot(code)!.members.length, 1);
});

test('acting on a phone that left is not reported as a dead session', () => {
  const { hub, code, hostId, guestId } = setup();
  hub.handle(code, guestId, parse({ type: 'leave' }));
  assert.throws(
    () => hub.handle(code, hostId, parse({ type: 'member', memberId: guestId, role: 'left' })),
    (e: unknown) => e instanceof HubError && e.code === 'member_not_found',
  );
});

test('a full 200-track queue fits in one message', async () => {
  const { MAX_MESSAGE_BYTES } = await import('./protocol.js');
  const long = (i: number) => ({ ...track(`t${i}`), streamUrl: `https://cdn.example.com/${'x'.repeat(1500)}${i}.mp3`, artUrl: `https://img.example.com/${'y'.repeat(1000)}` });
  const msg = JSON.stringify({ type: 'queue', op: 'set', tracks: Array.from({ length: 200 }, (_, i) => long(i)) });
  assert.ok(Buffer.byteLength(msg) < MAX_MESSAGE_BYTES);
});
