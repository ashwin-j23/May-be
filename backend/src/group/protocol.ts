import { z } from 'zod';

/** Characters used in join codes. No 0/O, 1/I/L to avoid misreading. */
export const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
export const CODE_LENGTH = 6;
export const MAX_MEMBERS = 16;
export const MAX_QUEUE = 200;
/** Big enough for a full queue (200 tracks with long signed URLs). */
export const MAX_MESSAGE_BYTES = 640 * 1024;

export const ROLES = ['stereo', 'left', 'right', 'center', 'bass', 'muted'] as const;
export type SpeakerRole = (typeof ROLES)[number];

const httpsUrl = z
  .string()
  .max(2048)
  .url()
  .refine((u) => u.startsWith('https://'), 'stream URL must use https');

export const trackSchema = z.object({
  id: z.string().min(1).max(200),
  title: z.string().max(300),
  artist: z.string().max(300).default(''),
  artUrl: z.string().max(2048).optional(),
  durationMs: z.number().int().positive().max(6 * 60 * 60 * 1000),
  streamUrl: httpsUrl,
  platform: z.string().max(40).optional(),
});
export type GroupTrack = z.infer<typeof trackSchema>;

const codeSchema = z
  .string()
  .length(CODE_LENGTH)
  .transform((c) => c.toUpperCase());

export const clientMessageSchema = z.discriminatedUnion('type', [
  z.object({
    type: z.literal('hello'),
    code: codeSchema,
    name: z.string().min(1).max(40),
    device: z.string().max(60).default('phone'),
    hostToken: z.string().max(100).optional(),
    resume: z
      .object({ memberId: z.string().max(60), resumeToken: z.string().max(100) })
      .optional(),
  }),
  z.object({ type: z.literal('ping'), t0: z.number() }),
  z.object({ type: z.literal('ready'), trackId: z.string().max(200) }),
  z.object({
    type: z.literal('report'),
    errorMs: z.number().finite(),
    rttMs: z.number().finite().nonnegative(),
  }),
  z.object({ type: z.literal('self'), latencyMs: z.number().int().min(-500).max(1000) }),
  z.object({ type: z.literal('leave') }),
  // Host-only messages below.
  z.object({
    type: z.literal('cmd'),
    action: z.enum(['play', 'pause', 'seek', 'next', 'prev', 'jump']),
    positionMs: z.number().int().nonnegative().optional(),
    index: z.number().int().nonnegative().optional(),
  }),
  z.object({
    type: z.literal('queue'),
    op: z.enum(['set', 'add', 'remove', 'move']),
    tracks: z.array(trackSchema).max(MAX_QUEUE).optional(),
    index: z.number().int().nonnegative().optional(),
    to: z.number().int().nonnegative().optional(),
  }),
  z.object({
    type: z.literal('member'),
    memberId: z.string().max(60),
    role: z.enum(ROLES).optional(),
    volume: z.number().min(0).max(1).optional(),
    zone: z.string().max(30).optional(),
  }),
  z.object({ type: z.literal('autoArrange') }),
  z.object({
    type: z.literal('zone'),
    name: z.string().min(1).max(30),
    volume: z.number().min(0).max(1),
    delayMs: z.number().int().min(0).max(500),
  }),
  z.object({ type: z.literal('kick'), memberId: z.string().max(60) }),
  z.object({ type: z.literal('transferHost'), memberId: z.string().max(60) }),
]);
export type ClientMessage = z.infer<typeof clientMessageSchema>;

export const HOST_ONLY: ReadonlySet<ClientMessage['type']> = new Set([
  'cmd',
  'queue',
  'member',
  'autoArrange',
  'zone',
  'kick',
  'transferHost',
]);

export type PlaybackStatus = 'idle' | 'preparing' | 'playing' | 'paused';

export interface PlaybackSnapshot {
  status: PlaybackStatus;
  trackIndex: number;
  /** Track position at [anchorServerMs]. */
  positionMs: number;
  /** Server time when the track is at [positionMs]. */
  anchorServerMs: number;
  playing: boolean;
  /** Bumped on every change, so clients can drop stale updates. */
  epoch: number;
}

export interface MemberSnapshot {
  id: string;
  name: string;
  device: string;
  role: SpeakerRole;
  volume: number;
  zone: string;
  latencyMs: number;
  isHost: boolean;
  connected: boolean;
  loadedTrackId: string | null;
  syncErrorMs: number | null;
  rttMs: number | null;
  joinedAt: number;
}

export interface ZoneSnapshot {
  name: string;
  volume: number;
  delayMs: number;
}

export interface SessionSnapshot {
  code: string;
  hostId: string | null;
  queue: GroupTrack[];
  playback: PlaybackSnapshot;
  members: MemberSnapshot[];
  zones: ZoneSnapshot[];
}

export type ServerMessage =
  | {
      type: 'welcome';
      memberId: string;
      resumeToken: string;
      serverTime: number;
      session: SessionSnapshot;
    }
  | { type: 'pong'; t0: number; ts: number }
  | { type: 'state'; serverTime: number; session: SessionSnapshot }
  | { type: 'prepare'; epoch: number; track: GroupTrack }
  | { type: 'error'; code: string; message: string }
  | { type: 'kicked' }
  | { type: 'ended' };
