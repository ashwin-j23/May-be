import { FastifyInstance } from 'fastify';
import type { SocketStream } from '@fastify/websocket';
import { z } from 'zod';
import {
  CODE_ALPHABET,
  CODE_LENGTH,
  MAX_MESSAGE_BYTES,
  ServerMessage,
  clientMessageSchema,
} from '../group/protocol.js';
import { HubError, Peer, SessionHub } from '../group/session_hub.js';

const codeParam = z.object({
  code: z
    .string()
    .length(CODE_LENGTH)
    .transform((c) => c.toUpperCase())
    .refine((c) => [...c].every((ch) => CODE_ALPHABET.includes(ch)), 'invalid code'),
});

/** Most messages a socket may send in one second (pings, reports, commands). */
const MAX_MESSAGES_PER_SECOND = 30;

/**
 * Group Speaker: REST to create and look up sessions, and one WebSocket per
 * phone for clock sync and playback control. Needs @fastify/websocket.
 */
export function registerGroupRoutes(fastify: FastifyInstance, hub = new SessionHub()) {
  fastify.addHook('onClose', (_instance, done) => {
    hub.closeAll();
    done();
  });

  fastify.post(
    '/group/sessions',
    { config: { rateLimit: { max: 10, timeWindow: '1 minute' } } },
    (_request, reply) => {
      const { code, hostToken } = hub.create();
      const base = process.env.PUBLIC_APP_URL || 'https://maybe.app';
      return reply.status(201).send({
        code,
        hostToken,
        joinUrl: `${base}/g/${code}`,
        appUrl: `maybe://maybe.app/g/${code}`,
      });
    },
  );

  fastify.get(
    '/group/sessions/:code',
    { config: { rateLimit: { max: 30, timeWindow: '1 minute' } } },
    (request, reply) => {
      const parsed = codeParam.safeParse(request.params);
      if (!parsed.success) return reply.status(400).send({ error: 'invalid_code' });
      const info = hub.info(parsed.data.code);
      if (!info) return reply.status(404).send({ error: 'not_found' });
      return reply.send(info);
    },
  );

  fastify.get(
    '/group/ws',
    { websocket: true, config: { rateLimit: { max: 20, timeWindow: '1 minute' } } },
    (connection: SocketStream) => {
      const ws = connection.socket;
      let code: string | null = null;
      let memberId: string | null = null;
      let windowStart = Date.now();
      let count = 0;

      const peer: Peer = {
        send(msg: ServerMessage) {
          if (ws.readyState === ws.OPEN) ws.send(JSON.stringify(msg));
        },
        close() {
          try {
            ws.close(1000);
          } catch {
            /* already closed */
          }
        },
      };

      const fail = (code: string, message: string) =>
        peer.send({ type: 'error', code, message });

      // Drop sockets that never say hello.
      const helloTimer = setTimeout(() => {
        if (!memberId) ws.close(4001, 'hello timeout');
      }, 10_000);

      ws.on('message', (raw: Buffer, isBinary: boolean) => {
        const now = Date.now();
        if (now - windowStart > 1000) {
          windowStart = now;
          count = 0;
        }
        if (++count > MAX_MESSAGES_PER_SECOND) return fail('rate_limited', 'Slow down');
        if (isBinary || raw.length > MAX_MESSAGE_BYTES) return fail('bad_request', 'Message too large');

        let json: unknown;
        try {
          json = JSON.parse(raw.toString('utf8'));
        } catch {
          return fail('bad_request', 'Invalid JSON');
        }
        const parsed = clientMessageSchema.safeParse(json);
        if (!parsed.success) return fail('bad_request', parsed.error.issues[0]?.message ?? 'Invalid message');
        const msg = parsed.data;

        try {
          if (msg.type === 'hello') {
            if (memberId) return fail('bad_request', 'Already joined');
            memberId = hub.join(peer, msg);
            code = msg.code;
            clearTimeout(helloTimer);
            return;
          }
          if (!code || !memberId) return fail('bad_request', 'Say hello first');
          hub.handle(code, memberId, msg);
          if (msg.type === 'leave') {
            memberId = null;
            ws.close(1000);
          }
        } catch (e) {
          if (e instanceof HubError) return fail(e.code, e.message);
          fastify.log.error(e, 'group ws error');
          return fail('internal', 'Something went wrong');
        }
      });

      ws.on('close', () => {
        clearTimeout(helloTimer);
        if (code && memberId) hub.disconnect(code, memberId, peer);
      });
      ws.on('error', () => ws.close());
    },
  );

  return hub;
}
