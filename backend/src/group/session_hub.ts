import { randomBytes, randomInt, timingSafeEqual } from 'node:crypto';
import {
  CODE_ALPHABET,
  CODE_LENGTH,
  ClientMessage,
  GroupTrack,
  HOST_ONLY,
  MAX_MEMBERS,
  MAX_QUEUE,
  MemberSnapshot,
  PlaybackSnapshot,
  ServerMessage,
  SessionSnapshot,
  SpeakerRole,
  ZoneSnapshot,
} from './protocol.js';

/** Time from "go" to the moment every phone starts, so all can schedule it. */
export const START_LEAD_MS = 600;
/** Lead time for pause, so phones stop at the same instant. */
export const PAUSE_LEAD_MS = 150;
/** Longest wait for slow phones to load a track before starting anyway. */
export const READY_TIMEOUT_MS = 8000;
/** A disconnected member keeps its slot this long. */
export const MEMBER_GRACE_MS = 60_000;
/** A disconnected host keeps host rights this long before handover. */
export const HOST_GRACE_MS = 30_000;
/** An empty session is deleted after this long. */
export const EMPTY_SESSION_TTL_MS = 10 * 60_000;
const MAX_ZONES = 8;

export interface Clock {
  now(): number;
  setTimer(fn: () => void, ms: number): unknown;
  clearTimer(handle: unknown): void;
}

export const systemClock: Clock = {
  now: () => Date.now(),
  setTimer: (fn, ms) => {
    const t = setTimeout(fn, ms);
    t.unref?.();
    return t;
  },
  clearTimer: (h) => clearTimeout(h as NodeJS.Timeout),
};

/** Something the hub can send JSON to: one WebSocket connection. */
export interface Peer {
  send(msg: ServerMessage): void;
  close(): void;
}

interface Member extends MemberSnapshot {
  resumeToken: string;
  peer: Peer | null;
  disconnectedAt: number | null;
}

interface Session {
  readonly code: string;
  hostToken: string;
  /** Member id of whoever created the session with the host token. */
  creatorId: string | null;
  /** Resume tokens of removed phones, so their reconnect loop is refused. */
  readonly kicked: Set<string>;
  hostId: string | null;
  createdAt: number;
  queue: GroupTrack[];
  playback: PlaybackSnapshot;
  /** Where to start once everyone is ready, or null when not preparing. */
  pendingStart: { positionMs: number; play: boolean } | null;
  members: Map<string, Member>;
  zones: Map<string, ZoneSnapshot>;
  readyTimer: unknown;
  endTimer: unknown;
  sweepTimer: unknown;
  emptySince: number | null;
}

export class HubError extends Error {
  constructor(public code: string, message: string) {
    super(message);
  }
}

function token(bytes = 18): string {
  return randomBytes(bytes).toString('base64url');
}

function safeEqual(a: string, b: string): boolean {
  const ab = Buffer.from(a);
  const bb = Buffer.from(b);
  return ab.length === bb.length && timingSafeEqual(ab, bb);
}

export function generateCode(): string {
  let s = '';
  for (let i = 0; i < CODE_LENGTH; i++) s += CODE_ALPHABET[randomInt(CODE_ALPHABET.length)];
  return s;
}

/**
 * Keeps every Group Speaker session in memory. It is the time authority and
 * holds the playback anchor; phones schedule their own audio from it.
 */
export class SessionHub {
  private readonly sessions = new Map<string, Session>();

  constructor(private readonly clock: Clock = systemClock) {}

  get size(): number {
    return this.sessions.size;
  }

  create(): { code: string; hostToken: string } {
    let code = generateCode();
    while (this.sessions.has(code)) code = generateCode();
    const now = this.clock.now();
    const session: Session = {
      code,
      hostToken: token(),
      creatorId: null,
      kicked: new Set(),
      hostId: null,
      createdAt: now,
      queue: [],
      playback: {
        status: 'idle',
        trackIndex: 0,
        positionMs: 0,
        anchorServerMs: now,
        playing: false,
        epoch: 0,
      },
      pendingStart: null,
      members: new Map(),
      zones: new Map([['Main', { name: 'Main', volume: 1, delayMs: 0 }]]),
      readyTimer: null,
      endTimer: null,
      sweepTimer: null,
      emptySince: now,
    };
    this.sessions.set(code, session);
    this.scheduleSweep(session);
    return { code, hostToken: session.hostToken };
  }

  exists(code: string): boolean {
    return this.sessions.has(code.toUpperCase());
  }

  info(code: string): { code: string; members: number; full: boolean; nowPlaying: string | null } | null {
    const s = this.sessions.get(code.toUpperCase());
    if (!s) return null;
    const t = s.queue[s.playback.trackIndex];
    return {
      code: s.code,
      members: s.members.size,
      full: s.members.size >= MAX_MEMBERS,
      nowPlaying: t ? `${t.title} · ${t.artist}` : null,
    };
  }

  snapshot(code: string): SessionSnapshot | null {
    const s = this.sessions.get(code);
    return s ? this.toSnapshot(s) : null;
  }

  /**
   * Handles a join or resume. Returns the member id the connection is bound to.
   */
  join(peer: Peer, msg: Extract<ClientMessage, { type: 'hello' }>): string {
    const s = this.sessions.get(msg.code);
    if (!s) throw new HubError('session_not_found', 'No session with that code');
    const now = this.clock.now();

    if (msg.resume) {
      const resumed = this.resume(s, peer, msg.resume);
      if (resumed) return resumed;
    }

    if (s.members.size >= MAX_MEMBERS) throw new HubError('full', 'This session is full');

    const isCreator = !!msg.hostToken && safeEqual(msg.hostToken, s.hostToken);
    const m: Member = {
      id: token(9),
      name: msg.name,
      device: msg.device,
      role: 'stereo',
      volume: 1,
      zone: 'Main',
      latencyMs: 0,
      isHost: false,
      connected: true,
      loadedTrackId: null,
      syncErrorMs: null,
      rttMs: null,
      joinedAt: now,
      resumeToken: token(),
      peer,
      disconnectedAt: null,
    };
    s.members.set(m.id, m);
    s.emptySince = null;
    if (isCreator) s.creatorId = m.id;
    if (isCreator || s.hostId === null) this.setHost(s, m.id);
    this.welcome(s, m);
    // A late joiner needs the current track loaded.
    const current = s.queue[s.playback.trackIndex];
    if (current && s.playback.status !== 'idle') {
      peer.send({ type: 'prepare', epoch: s.playback.epoch, track: current });
    }
    this.broadcast(s);
    return m.id;
  }

  /** Rebinds a returning phone to its old slot. Returns null if the token doesn't match. */
  private resume(s: Session, peer: Peer, r: { memberId: string; resumeToken: string }): string | null {
    if (s.kicked.has(r.resumeToken)) {
      throw new HubError('kicked', 'The host removed this phone from the session');
    }
    const m = s.members.get(r.memberId);
    if (!m || !safeEqual(m.resumeToken, r.resumeToken)) return null;
    m.peer?.close();
    m.peer = peer;
    m.connected = true;
    m.disconnectedAt = null;
    s.emptySince = null;
    if (s.hostId === null) this.promoteHost(s);
    this.welcome(s, m);
    this.broadcast(s);
    return m.id;
  }

  /** Called when a socket closes without a "leave". */
  disconnect(code: string, memberId: string, peer: Peer): void {
    const s = this.sessions.get(code);
    const m = s?.members.get(memberId);
    if (!s || m?.peer !== peer || !m) return;
    m.peer = null;
    m.connected = false;
    m.disconnectedAt = this.clock.now();
    this.checkEmpty(s);
    this.maybeFinishPrepare(s);
    this.broadcast(s);
  }

  handle(code: string, memberId: string, msg: ClientMessage): void {
    const s = this.sessions.get(code);
    const m = s?.members.get(memberId);
    if (!s || !m) throw new HubError('session_not_found', 'Session ended');
    if (HOST_ONLY.has(msg.type) && s.hostId !== memberId) {
      throw new HubError('forbidden', 'Only the host can do that');
    }
    this.dispatch(s, m, msg);
  }

  private dispatch(s: Session, m: Member, msg: ClientMessage): void {
    switch (msg.type) {
      case 'hello':
        throw new HubError('bad_request', 'Already joined');
      case 'ping':
        m.peer?.send({ type: 'pong', t0: msg.t0, ts: this.clock.now() });
        return;
      case 'ready':
        m.loadedTrackId = msg.trackId;
        if (!this.maybeFinishPrepare(s)) this.broadcast(s);
        return;
      case 'report':
        // Sent out with the next broadcast; no need to flood.
        m.syncErrorMs = Math.round(msg.errorMs);
        m.rttMs = Math.round(msg.rttMs);
        return;
      case 'self':
        m.latencyMs = msg.latencyMs;
        this.broadcast(s);
        return;
      case 'leave':
        this.removeMember(s, m.id);
        return;
      case 'cmd':
        this.command(s, msg);
        return;
      case 'queue':
        this.queueOp(s, msg);
        return;
      case 'member':
        this.updateMember(s, msg);
        return;
      case 'autoArrange':
        this.autoArrange(s);
        this.broadcast(s);
        return;
      case 'zone':
        this.ensureZone(s, msg.name);
        s.zones.set(msg.name, { name: msg.name, volume: msg.volume, delayMs: msg.delayMs });
        this.broadcast(s);
        return;
      case 'kick':
        this.kick(s, m, msg.memberId);
        return;
      case 'transferHost':
        this.transferHost(s, msg.memberId);
        return;
    }
  }

  /** Expected track position for a session right now (for tests and REST). */
  expectedPosition(code: string, at = this.clock.now()): number {
    const p = this.sessions.get(code)?.playback;
    if (!p) return 0;
    return p.playing ? p.positionMs + (at - p.anchorServerMs) : p.positionMs;
  }

  closeAll(): void {
    for (const s of Array.from(this.sessions.values())) this.end(s);
  }

  // ---------------------------------------------------------------------------
  // Members

  private updateMember(s: Session, msg: Extract<ClientMessage, { type: 'member' }>): void {
    const target = s.members.get(msg.memberId);
    if (!target) throw new HubError('member_not_found', 'That phone has left');
    if (msg.role) target.role = msg.role;
    if (msg.volume !== undefined) target.volume = msg.volume;
    if (msg.zone !== undefined) {
      this.ensureZone(s, msg.zone);
      target.zone = msg.zone;
    }
    this.broadcast(s);
  }

  private ensureZone(s: Session, name: string): void {
    if (s.zones.has(name)) return;
    if (s.zones.size >= MAX_ZONES) throw new HubError('bad_request', 'Too many zones');
    s.zones.set(name, { name, volume: 1, delayMs: 0 });
  }

  private kick(s: Session, by: Member, targetId: string): void {
    const target = s.members.get(targetId);
    if (!target || target.id === by.id) return;
    // Keep it out: its reconnect loop must not come back in as a new member.
    s.kicked.add(target.resumeToken);
    if (target.id === s.creatorId) s.hostToken = token();
    target.peer?.send({ type: 'kicked' });
    target.peer?.close();
    this.removeMember(s, target.id);
  }

  private transferHost(s: Session, targetId: string): void {
    const target = s.members.get(targetId);
    if (!target?.connected) throw new HubError('member_not_found', 'That phone is not connected');
    this.setHost(s, target.id);
    this.broadcast(s);
  }

  // ---------------------------------------------------------------------------
  // Playback commands

  private command(s: Session, msg: Extract<ClientMessage, { type: 'cmd' }>): void {
    switch (msg.action) {
      case 'play':
        this.play(s);
        return;
      case 'pause':
        this.pause(s);
        return;
      case 'seek':
        this.seek(s, msg.positionMs ?? 0);
        return;
      case 'next':
        this.goTo(s, s.playback.trackIndex + 1);
        return;
      case 'prev':
        this.previous(s);
        return;
      case 'jump':
        if (msg.index === undefined) throw new HubError('bad_request', 'index is required');
        this.goTo(s, msg.index, true);
        return;
    }
  }

  private play(s: Session): void {
    const p = s.playback;
    const current = s.queue[p.trackIndex];
    if (!current) throw new HubError('bad_request', 'The queue is empty');
    if (p.playing) return;
    if (s.pendingStart) {
      s.pendingStart.play = true;
      return;
    }
    // At the very end (queue finished): start the track over.
    const from = p.positionMs >= current.durationMs - 250 ? 0 : p.positionMs;
    this.prepare(s, p.trackIndex, from, true);
  }

  private pause(s: Session): void {
    const p = s.playback;
    if (!p.playing) {
      if (s.pendingStart) s.pendingStart.play = false; // Cancel a pending start.
      return;
    }
    const at = this.clock.now() + PAUSE_LEAD_MS;
    p.positionMs = Math.max(0, p.positionMs + (at - p.anchorServerMs));
    p.anchorServerMs = at;
    p.playing = false;
    p.status = 'paused';
    p.epoch++;
    this.clearEndTimer(s);
    this.broadcast(s);
  }

  private seek(s: Session, positionMs: number): void {
    const p = s.playback;
    const current = s.queue[p.trackIndex];
    if (!current) return;
    const pos = Math.min(positionMs, current.durationMs);
    p.positionMs = pos;
    p.epoch++;
    if (s.pendingStart) {
      // Still loading: start from the new place once everyone is ready.
      s.pendingStart.positionMs = pos;
    } else if (p.playing) {
      p.anchorServerMs = this.clock.now() + START_LEAD_MS;
      this.scheduleEnd(s);
    } else {
      p.anchorServerMs = this.clock.now();
    }
    this.broadcast(s);
  }

  private previous(s: Session): void {
    const p = s.playback;
    const play = p.playing || !!s.pendingStart?.play;
    // Restart the track if more than 3 s in, like most players.
    if (this.expectedPosition(s.code) > 3000 || p.trackIndex === 0) {
      this.prepare(s, p.trackIndex, 0, play);
    } else {
      this.goTo(s, p.trackIndex - 1);
    }
  }

  private goTo(s: Session, index: number, forcePlay = false): void {
    if (index >= s.queue.length) {
      this.stopAtEnd(s);
      return;
    }
    if (index < 0) return;
    const play = forcePlay || s.playback.playing || !!s.pendingStart?.play;
    this.prepare(s, index, 0, play);
  }

  /**
   * Asks every phone to load the track, then starts when all are ready or
   * after READY_TIMEOUT_MS.
   */
  private prepare(s: Session, index: number, positionMs: number, play: boolean): void {
    const p = s.playback;
    const track = s.queue[index];
    if (!track) return;
    this.clearEndTimer(s);
    p.trackIndex = index;
    p.positionMs = positionMs;
    p.anchorServerMs = this.clock.now();
    p.playing = false;
    p.status = 'preparing';
    p.epoch++;
    s.pendingStart = { positionMs, play };
    for (const m of s.members.values()) {
      if (m.connected && m.loadedTrackId !== track.id) {
        m.peer?.send({ type: 'prepare', epoch: p.epoch, track });
      }
    }
    if (s.readyTimer) this.clock.clearTimer(s.readyTimer);
    s.readyTimer = this.clock.setTimer(() => this.finishPrepare(s), READY_TIMEOUT_MS);
    if (!this.maybeFinishPrepare(s)) this.broadcast(s);
  }

  private maybeFinishPrepare(s: Session): boolean {
    if (!s.pendingStart) return false;
    const track = s.queue[s.playback.trackIndex];
    for (const m of s.members.values()) {
      if (m.connected && m.loadedTrackId !== track?.id) return false;
    }
    this.finishPrepare(s);
    return true;
  }

  private finishPrepare(s: Session): void {
    if (!s.pendingStart || !this.sessions.has(s.code)) return;
    if (s.readyTimer) this.clock.clearTimer(s.readyTimer);
    s.readyTimer = null;
    const { positionMs, play } = s.pendingStart;
    s.pendingStart = null;
    const p = s.playback;
    p.positionMs = positionMs;
    p.anchorServerMs = this.clock.now() + (play ? START_LEAD_MS : 0);
    p.playing = play;
    p.status = play ? 'playing' : 'paused';
    p.epoch++;
    if (play) this.scheduleEnd(s);
    this.broadcast(s);
  }

  private scheduleEnd(s: Session): void {
    this.clearEndTimer(s);
    const p = s.playback;
    const track = s.queue[p.trackIndex];
    if (!track || !p.playing) return;
    const endsAt = p.anchorServerMs + (track.durationMs - p.positionMs);
    const epoch = p.epoch;
    s.endTimer = this.clock.setTimer(() => {
      if (s.playback.epoch !== epoch) return;
      this.goTo(s, s.playback.trackIndex + 1);
    }, Math.max(0, endsAt - this.clock.now()));
  }

  private clearEndTimer(s: Session): void {
    if (s.endTimer) this.clock.clearTimer(s.endTimer);
    s.endTimer = null;
  }

  private stopAtEnd(s: Session): void {
    const p = s.playback;
    const track = s.queue[p.trackIndex];
    p.playing = false;
    p.status = 'paused';
    p.positionMs = track?.durationMs ?? 0;
    p.anchorServerMs = this.clock.now();
    p.epoch++;
    s.pendingStart = null;
    this.clearEndTimer(s);
    this.broadcast(s);
  }

  // ---------------------------------------------------------------------------
  // Queue

  private queueOp(s: Session, msg: Extract<ClientMessage, { type: 'queue' }>): void {
    switch (msg.op) {
      case 'set':
        this.setQueue(s, msg.tracks ?? [], msg.index ?? 0);
        return;
      case 'add':
        this.addToQueue(s, msg.tracks ?? [], msg.index);
        return;
      case 'remove':
        if (msg.index !== undefined) this.removeFromQueue(s, msg.index);
        return;
      case 'move':
        if (msg.index !== undefined && msg.to !== undefined) this.moveInQueue(s, msg.index, msg.to);
        return;
    }
  }

  private setQueue(s: Session, tracks: GroupTrack[], index: number): void {
    s.queue = tracks.slice(0, MAX_QUEUE);
    if (s.queue.length === 0) {
      this.clearQueue(s);
      return;
    }
    this.prepare(s, Math.min(index, s.queue.length - 1), 0, true);
  }

  private clearQueue(s: Session): void {
    const p = s.playback;
    this.clearEndTimer(s);
    s.pendingStart = null;
    Object.assign(p, { status: 'idle', trackIndex: 0, positionMs: 0, playing: false });
    p.epoch++;
    this.broadcast(s);
  }

  private addToQueue(s: Session, add: GroupTrack[], index: number | undefined): void {
    const p = s.playback;
    if (s.queue.length + add.length > MAX_QUEUE) throw new HubError('bad_request', 'The queue is full');
    const wasEmpty = s.queue.length === 0;
    const at = Math.min(index ?? s.queue.length, s.queue.length);
    s.queue.splice(at, 0, ...add);
    if (!wasEmpty && at <= p.trackIndex) p.trackIndex += add.length;
    if (p.status === 'idle' && s.queue.length > 0) this.prepare(s, 0, 0, false);
    else this.broadcast(s);
  }

  private removeFromQueue(s: Session, i: number): void {
    const p = s.playback;
    if (i >= s.queue.length) return;
    s.queue.splice(i, 1);
    if (s.queue.length === 0) {
      this.clearQueue(s);
    } else if (i === p.trackIndex) {
      this.prepare(s, Math.min(i, s.queue.length - 1), 0, p.playing || !!s.pendingStart?.play);
    } else {
      if (i < p.trackIndex) p.trackIndex--;
      this.broadcast(s);
    }
  }

  private moveInQueue(s: Session, from: number, to: number): void {
    if (from >= s.queue.length || to >= s.queue.length) return;
    const currentId = s.queue[s.playback.trackIndex]?.id;
    const [t] = s.queue.splice(from, 1);
    s.queue.splice(to, 0, t);
    s.playback.trackIndex = Math.max(0, s.queue.findIndex((x) => x.id === currentId));
    this.broadcast(s);
  }

  /** Alternates left and right across phones in join order. */
  private autoArrange(s: Session): void {
    const active = [...s.members.values()]
      .filter((m) => m.role !== 'muted')
      .sort((a, b) => a.joinedAt - b.joinedAt);
    if (active.length < 2) {
      for (const m of active) m.role = 'stereo';
      return;
    }
    const pattern: SpeakerRole[] =
      active.length === 3 ? ['left', 'center', 'right'] : ['left', 'right'];
    active.forEach((m, i) => {
      m.role = pattern[i % pattern.length];
    });
    // With 5 or more phones, the last one carries the bass.
    const last = active.at(-1);
    if (active.length >= 5 && last) last.role = 'bass';
  }

  private setHost(s: Session, id: string): void {
    for (const m of s.members.values()) m.isHost = m.id === id;
    s.hostId = id;
  }

  private promoteHost(s: Session): void {
    const next = [...s.members.values()]
      .filter((m) => m.connected)
      .sort((a, b) => a.joinedAt - b.joinedAt)[0];
    if (next) this.setHost(s, next.id);
    else {
      s.hostId = null;
      for (const m of s.members.values()) m.isHost = false;
    }
  }

  private removeMember(s: Session, id: string): void {
    const m = s.members.get(id);
    if (!m) return;
    s.members.delete(id);
    if (s.hostId === id) this.promoteHost(s);
    this.checkEmpty(s);
    this.maybeFinishPrepare(s);
    this.broadcast(s);
  }

  private checkEmpty(s: Session): void {
    const anyone = [...s.members.values()].some((m) => m.connected);
    if (!anyone && s.emptySince === null) s.emptySince = this.clock.now();
  }

  /** Runs every 5 s: drops stale members, hands over host, ends idle sessions. */
  private scheduleSweep(s: Session): void {
    s.sweepTimer = this.clock.setTimer(() => {
      if (!this.sessions.has(s.code)) return;
      const now = this.clock.now();
      let changed = false;
      for (const m of Array.from(s.members.values())) {
        if (m.connected || m.disconnectedAt === null) continue;
        const gone = now - m.disconnectedAt;
        if (gone > MEMBER_GRACE_MS) {
          s.members.delete(m.id);
          if (s.hostId === m.id) s.hostId = null;
          changed = true;
        } else if (s.hostId === m.id && gone > HOST_GRACE_MS) {
          s.hostId = null;
          changed = true;
        }
      }
      if (s.hostId === null || !s.members.has(s.hostId)) {
        const before = s.hostId;
        this.promoteHost(s);
        changed = changed || before !== s.hostId;
      }
      if (changed) this.broadcast(s);
      if (s.emptySince !== null && now - s.emptySince > EMPTY_SESSION_TTL_MS) {
        this.end(s);
        return;
      }
      this.scheduleSweep(s);
    }, 5000);
  }

  private end(s: Session): void {
    for (const t of [s.readyTimer, s.endTimer, s.sweepTimer]) if (t) this.clock.clearTimer(t);
    for (const m of s.members.values()) {
      m.peer?.send({ type: 'ended' });
      m.peer?.close();
    }
    this.sessions.delete(s.code);
  }

  private welcome(s: Session, m: Member): void {
    m.peer?.send({
      type: 'welcome',
      memberId: m.id,
      resumeToken: m.resumeToken,
      serverTime: this.clock.now(),
      session: this.toSnapshot(s),
    });
  }

  private broadcast(s: Session): void {
    const msg: ServerMessage = {
      type: 'state',
      serverTime: this.clock.now(),
      session: this.toSnapshot(s),
    };
    for (const m of s.members.values()) m.peer?.send(msg);
  }

  private toSnapshot(s: Session): SessionSnapshot {
    return {
      code: s.code,
      hostId: s.hostId,
      queue: s.queue,
      playback: { ...s.playback },
      zones: [...s.zones.values()],
      members: [...s.members.values()]
        .sort((a, b) => a.joinedAt - b.joinedAt)
        .map(({ resumeToken: _r, peer: _p, disconnectedAt: _d, ...rest }) => rest),
    };
  }
}
