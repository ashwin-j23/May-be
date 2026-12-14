//! In-memory Group Speaker sessions: the time authority for synced playback.
//! Ported from session_hub.ts. The hub is a plain state machine; timers are
//! kept as data (`next_deadline` / `run_due`) so a driver task can run them in
//! production and tests can step a fake clock.

use std::{
    collections::{HashMap, HashSet},
    sync::Arc,
};

use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use subtle::ConstantTimeEq;

use super::protocol::*;

/// Time from "go" to the moment every phone starts, so all can schedule it.
pub const START_LEAD_MS: i64 = 600;
/// Lead time for pause, so phones stop at the same instant.
pub const PAUSE_LEAD_MS: i64 = 150;
/// Longest wait for slow phones to load a track before starting anyway.
pub const READY_TIMEOUT_MS: i64 = 8000;
/// A disconnected member keeps its slot this long.
pub const MEMBER_GRACE_MS: i64 = 60_000;
/// A disconnected host keeps host rights this long before handover.
pub const HOST_GRACE_MS: i64 = 30_000;
/// An empty session is deleted after this long.
pub const EMPTY_SESSION_TTL_MS: i64 = 10 * 60_000;
const SWEEP_EVERY_MS: i64 = 5000;
const MAX_ZONES: usize = 8;

/// Something the hub can send messages to: one WebSocket connection.
pub trait Peer: Send + Sync {
    fn send(&self, msg: &ServerMessage);
    fn close(&self);
}

pub type PeerRef = Arc<dyn Peer>;
pub type Clock = Arc<dyn Fn() -> i64 + Send + Sync>;

pub fn system_clock() -> Clock {
    Arc::new(|| chrono::Utc::now().timestamp_millis())
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HubError {
    pub code: &'static str,
    pub message: String,
}

impl HubError {
    fn new(code: &'static str, message: &str) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }
}

type HubResult<T> = Result<T, HubError>;

struct Member {
    snap: MemberSnapshot,
    resume_token: String,
    peer: Option<PeerRef>,
    disconnected_at: Option<i64>,
}

#[derive(Clone, Copy)]
struct PendingStart {
    position_ms: i64,
    play: bool,
}

struct Session {
    code: String,
    host_token: String,
    /// Member id of whoever joined with the host token.
    creator_id: Option<String>,
    /// Resume tokens of removed phones, so their reconnect loop is refused.
    kicked: HashSet<String>,
    host_id: Option<String>,
    queue: Vec<GroupTrack>,
    playback: PlaybackSnapshot,
    /// Where to start once everyone is ready, or None when not preparing.
    pending_start: Option<PendingStart>,
    /// In join order.
    members: Vec<Member>,
    zones: Vec<ZoneSnapshot>,
    ready_timer: Option<u64>,
    end_timer: Option<u64>,
    sweep_timer: Option<u64>,
    empty_since: Option<i64>,
}

impl Session {
    fn member(&self, id: &str) -> Option<&Member> {
        self.members.iter().find(|m| m.snap.id == id)
    }
    fn member_mut(&mut self, id: &str) -> Option<&mut Member> {
        self.members.iter_mut().find(|m| m.snap.id == id)
    }
    fn current(&self) -> Option<&GroupTrack> {
        self.queue.get(self.playback.track_index)
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
enum TimerKind {
    Ready,
    End,
    Sweep,
}

struct Timer {
    id: u64,
    at: i64,
    code: String,
    kind: TimerKind,
}

fn token(bytes: usize) -> String {
    let mut buf = vec![0u8; bytes];
    rand::fill(&mut buf[..]);
    URL_SAFE_NO_PAD.encode(buf)
}

fn safe_eq(a: &str, b: &str) -> bool {
    a.len() == b.len() && bool::from(a.as_bytes().ct_eq(b.as_bytes()))
}

pub fn generate_code() -> String {
    let alphabet = CODE_ALPHABET.as_bytes();
    (0..CODE_LENGTH)
        .map(|_| alphabet[rand::random_range(0..alphabet.len())] as char)
        .collect()
}

#[derive(Debug, Clone, PartialEq, serde::Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SessionInfo {
    pub code: String,
    pub members: usize,
    pub full: bool,
    pub now_playing: Option<String>,
}

pub struct Hub {
    sessions: HashMap<String, Session>,
    timers: Vec<Timer>,
    next_timer: u64,
    clock: Clock,
}

impl Hub {
    pub fn new(clock: Clock) -> Self {
        Self {
            sessions: HashMap::new(),
            timers: Vec::new(),
            next_timer: 1,
            clock,
        }
    }

    fn now(&self) -> i64 {
        (self.clock)()
    }

    pub fn len(&self) -> usize {
        self.sessions.len()
    }

    pub fn is_empty(&self) -> bool {
        self.sessions.is_empty()
    }

    // --- timers --------------------------------------------------------------

    fn set_timer(&mut self, code: &str, kind: TimerKind, ms: i64) -> u64 {
        let id = self.next_timer;
        self.next_timer += 1;
        let at = self.now() + ms.max(0);
        self.timers.push(Timer {
            id,
            at,
            code: code.to_string(),
            kind,
        });
        id
    }

    fn clear_timer(&mut self, id: Option<u64>) {
        if let Some(id) = id {
            self.timers.retain(|t| t.id != id);
        }
    }

    /// When the next timer is due, if any.
    pub fn next_deadline(&self) -> Option<i64> {
        self.timers.iter().map(|t| t.at).min()
    }

    /// Fires every timer that is due now, earliest first.
    pub fn run_due(&mut self) {
        loop {
            let now = self.now();
            let Some(pos) = self
                .timers
                .iter()
                .enumerate()
                .filter(|(_, t)| t.at <= now)
                .min_by_key(|(_, t)| (t.at, t.id))
                .map(|(i, _)| i)
            else {
                return;
            };
            let t = self.timers.swap_remove(pos);
            self.fire(t);
        }
    }

    fn fire(&mut self, t: Timer) {
        let Some(s) = self.sessions.get(&t.code) else {
            return;
        };
        match t.kind {
            TimerKind::Ready => {
                if s.ready_timer == Some(t.id) {
                    self.finish_prepare(&t.code);
                }
            }
            TimerKind::End => {
                if s.end_timer == Some(t.id) {
                    let s = self.sessions.get_mut(&t.code).unwrap();
                    s.end_timer = None;
                    let next = s.playback.track_index + 1;
                    self.go_to(&t.code, next, false);
                }
            }
            TimerKind::Sweep => {
                if s.sweep_timer == Some(t.id) {
                    self.sweep(&t.code);
                }
            }
        }
    }

    // --- public API ----------------------------------------------------------

    pub fn create(&mut self) -> (String, String) {
        let mut code = generate_code();
        while self.sessions.contains_key(&code) {
            code = generate_code();
        }
        let now = self.now();
        let host_token = token(18);
        self.sessions.insert(
            code.clone(),
            Session {
                code: code.clone(),
                host_token: host_token.clone(),
                creator_id: None,
                kicked: HashSet::new(),
                host_id: None,
                queue: Vec::new(),
                playback: PlaybackSnapshot {
                    status: PlaybackStatus::Idle,
                    track_index: 0,
                    position_ms: 0,
                    anchor_server_ms: now,
                    playing: false,
                    epoch: 0,
                },
                pending_start: None,
                members: Vec::new(),
                zones: vec![ZoneSnapshot {
                    name: "Main".into(),
                    volume: 1.0,
                    delay_ms: 0,
                }],
                ready_timer: None,
                end_timer: None,
                sweep_timer: None,
                empty_since: Some(now),
            },
        );
        self.schedule_sweep(&code);
        (code, host_token)
    }

    pub fn exists(&self, code: &str) -> bool {
        self.sessions.contains_key(&code.to_uppercase())
    }

    pub fn info(&self, code: &str) -> Option<SessionInfo> {
        let s = self.sessions.get(&code.to_uppercase())?;
        Some(SessionInfo {
            code: s.code.clone(),
            members: s.members.len(),
            full: s.members.len() >= MAX_MEMBERS,
            now_playing: s.current().map(|t| format!("{} · {}", t.title, t.artist)),
        })
    }

    pub fn snapshot(&self, code: &str) -> Option<SessionSnapshot> {
        self.sessions.get(code).map(to_snapshot)
    }

    /// Handles a join or resume. Returns the member id the connection is bound to.
    pub fn join(&mut self, peer: PeerRef, hello: &ClientMessage) -> HubResult<String> {
        let ClientMessage::Hello {
            code,
            name,
            device,
            host_token,
            resume,
        } = hello
        else {
            return Err(HubError::new("bad_request", "Say hello first"));
        };
        let now = self.now();
        let s = self
            .sessions
            .get_mut(code)
            .ok_or_else(|| HubError::new("session_not_found", "No session with that code"))?;

        // Resume an existing slot.
        if let Some(r) = resume
            && s.kicked.contains(&r.resume_token)
        {
            return Err(HubError::new(
                "kicked",
                "The host removed this phone from the session",
            ));
        }
        if let Some(r) = resume
            && let Some(m) = s.member_mut(&r.member_id)
            && safe_eq(&m.resume_token, &r.resume_token)
        {
            if let Some(old) = m.peer.take() {
                old.close();
            }
            m.peer = Some(peer);
            m.snap.connected = true;
            m.disconnected_at = None;
            let id = m.snap.id.clone();
            s.empty_since = None;
            if s.host_id.is_none() {
                promote_host(s);
            }
            self.welcome(code, &id);
            self.broadcast(code);
            return Ok(id);
        }

        if s.members.len() >= MAX_MEMBERS {
            return Err(HubError::new("full", "This session is full"));
        }

        let is_creator = host_token
            .as_deref()
            .is_some_and(|t| safe_eq(t, &s.host_token));
        let id = token(9);
        s.members.push(Member {
            snap: MemberSnapshot {
                id: id.clone(),
                name: name.clone(),
                device: device.clone(),
                role: SpeakerRole::Stereo,
                volume: 1.0,
                zone: "Main".into(),
                latency_ms: 0,
                is_host: false,
                connected: true,
                loaded_track_id: None,
                sync_error_ms: None,
                rtt_ms: None,
                joined_at: now,
            },
            resume_token: token(18),
            peer: Some(peer.clone()),
            disconnected_at: None,
        });
        s.empty_since = None;
        if is_creator {
            s.creator_id = Some(id.clone());
        }
        if is_creator || s.host_id.is_none() {
            set_host(s, &id);
        }
        self.welcome(code, &id);
        // A late joiner needs the current track loaded.
        let s = &self.sessions[code];
        if s.playback.status != PlaybackStatus::Idle
            && let Some(track) = s.current()
        {
            peer.send(&ServerMessage::Prepare {
                epoch: s.playback.epoch,
                track: track.clone(),
            });
        }
        self.broadcast(code);
        Ok(id)
    }

    /// Called when a socket closes without a "leave".
    pub fn disconnect(&mut self, code: &str, member_id: &str, peer: &PeerRef) {
        let now = self.now();
        let Some(s) = self.sessions.get_mut(code) else {
            return;
        };
        let Some(m) = s.member_mut(member_id) else {
            return;
        };
        if !m
            .peer
            .as_ref()
            .is_some_and(|p| std::ptr::addr_eq(Arc::as_ptr(p), Arc::as_ptr(peer)))
        {
            return;
        }
        m.peer = None;
        m.snap.connected = false;
        m.disconnected_at = Some(now);
        check_empty(s, now);
        self.maybe_finish_prepare(code);
        self.broadcast(code);
    }

    pub fn handle(&mut self, code: &str, member_id: &str, msg: ClientMessage) -> HubResult<()> {
        let now = self.now();
        let s = self
            .sessions
            .get_mut(code)
            .ok_or_else(|| HubError::new("session_not_found", "Session ended"))?;
        if s.member(member_id).is_none() {
            return Err(HubError::new("session_not_found", "Session ended"));
        }
        if msg.is_host_only() && s.host_id.as_deref() != Some(member_id) {
            return Err(HubError::new("forbidden", "Only the host can do that"));
        }

        match msg {
            ClientMessage::Hello { .. } => Err(HubError::new("bad_request", "Already joined")),
            ClientMessage::Ping { t0 } => {
                if let Some(p) = &s.member(member_id).unwrap().peer {
                    p.send(&ServerMessage::Pong { t0, ts: now });
                }
                Ok(())
            }
            ClientMessage::Ready { track_id } => {
                s.member_mut(member_id).unwrap().snap.loaded_track_id = Some(track_id);
                if !self.maybe_finish_prepare(code) {
                    self.broadcast(code);
                }
                Ok(())
            }
            ClientMessage::Report { error_ms, rtt_ms } => {
                let m = s.member_mut(member_id).unwrap();
                m.snap.sync_error_ms = Some(error_ms.round() as i64);
                m.snap.rtt_ms = Some(rtt_ms.round() as i64);
                Ok(()) // Sent in the next broadcast; no need to flood.
            }
            ClientMessage::SelfLatency { latency_ms } => {
                s.member_mut(member_id).unwrap().snap.latency_ms = latency_ms;
                self.broadcast(code);
                Ok(())
            }
            ClientMessage::Leave => {
                self.remove_member(code, member_id);
                Ok(())
            }
            ClientMessage::Cmd {
                action,
                position_ms,
                index,
            } => self.command(code, action, position_ms, index),
            ClientMessage::Queue {
                op,
                tracks,
                index,
                to,
            } => self.queue_op(code, op, tracks, index, to),
            ClientMessage::Member {
                member_id: target,
                role,
                volume,
                zone,
            } => {
                if s.member(&target).is_none() {
                    return Err(HubError::new("member_not_found", "That phone has left"));
                }
                if let Some(z) = &zone
                    && !s.zones.iter().any(|x| &x.name == z)
                {
                    if s.zones.len() >= MAX_ZONES {
                        return Err(HubError::new("bad_request", "Too many zones"));
                    }
                    s.zones.push(ZoneSnapshot {
                        name: z.clone(),
                        volume: 1.0,
                        delay_ms: 0,
                    });
                }
                let t = s.member_mut(&target).unwrap();
                if let Some(r) = role {
                    t.snap.role = r;
                }
                if let Some(v) = volume {
                    t.snap.volume = v;
                }
                if let Some(z) = zone {
                    t.snap.zone = z;
                }
                self.broadcast(code);
                Ok(())
            }
            ClientMessage::AutoArrange => {
                auto_arrange(s);
                self.broadcast(code);
                Ok(())
            }
            ClientMessage::Zone {
                name,
                volume,
                delay_ms,
            } => {
                let full = s.zones.len() >= MAX_ZONES;
                match s.zones.iter_mut().find(|z| z.name == name) {
                    Some(z) => {
                        z.volume = volume;
                        z.delay_ms = delay_ms;
                    }
                    None if full => return Err(HubError::new("bad_request", "Too many zones")),
                    None => s.zones.push(ZoneSnapshot {
                        name,
                        volume,
                        delay_ms,
                    }),
                }
                self.broadcast(code);
                Ok(())
            }
            ClientMessage::Kick { member_id: target } => {
                if target == member_id {
                    return Ok(());
                }
                let Some(t) = s.member_mut(&target) else {
                    return Ok(());
                };
                // Keep it out: its reconnect loop must not come back in as a
                // new member.
                let resume_token = t.resume_token.clone();
                let peer = t.peer.take();
                s.kicked.insert(resume_token);
                if s.creator_id.as_deref() == Some(target.as_str()) {
                    s.host_token = token(18);
                }
                if let Some(p) = peer {
                    p.send(&ServerMessage::Kicked);
                    p.close();
                }
                self.remove_member(code, &target);
                Ok(())
            }
            ClientMessage::TransferHost { member_id: target } => {
                if !s.member(&target).is_some_and(|m| m.snap.connected) {
                    return Err(HubError::new(
                        "member_not_found",
                        "That phone is not connected",
                    ));
                }
                set_host(s, &target);
                self.broadcast(code);
                Ok(())
            }
        }
    }

    /// Expected track position for a session at `at` (defaults to now).
    pub fn expected_position(&self, code: &str, at: Option<i64>) -> i64 {
        let at = at.unwrap_or_else(|| self.now());
        match self.sessions.get(code) {
            Some(s) => expected(&s.playback, at),
            None => 0,
        }
    }

    pub fn close_all(&mut self) {
        let codes: Vec<String> = self.sessions.keys().cloned().collect();
        for c in codes {
            self.end(&c);
        }
    }

    // --- playback ------------------------------------------------------------

    fn command(
        &mut self,
        code: &str,
        action: CmdAction,
        position_ms: Option<i64>,
        index: Option<usize>,
    ) -> HubResult<()> {
        let now = self.now();
        let s = self.sessions.get_mut(code).unwrap();
        let current_duration = s.current().map(|t| t.duration_ms);
        let p = &mut s.playback;
        match action {
            CmdAction::Play => {
                let Some(dur) = current_duration else {
                    return Err(HubError::new("bad_request", "The queue is empty"));
                };
                if p.playing {
                    return Ok(());
                }
                if let Some(ps) = s.pending_start.as_mut() {
                    ps.play = true;
                    return Ok(());
                }
                // At the very end (queue finished): start the track over.
                let from = if p.position_ms >= dur - 250 {
                    0
                } else {
                    p.position_ms
                };
                let i = p.track_index;
                self.prepare(code, i, from, true);
            }
            CmdAction::Pause => {
                if !p.playing {
                    // Cancel a pending start.
                    if let Some(ps) = s.pending_start.as_mut() {
                        ps.play = false;
                    }
                    return Ok(());
                }
                let at = now + PAUSE_LEAD_MS;
                p.position_ms = (p.position_ms + (at - p.anchor_server_ms)).max(0);
                p.anchor_server_ms = at;
                p.playing = false;
                p.status = PlaybackStatus::Paused;
                p.epoch += 1;
                let t = s.end_timer.take();
                self.clear_timer(t);
                self.broadcast(code);
            }
            CmdAction::Seek => {
                let Some(dur) = s.current().map(|t| t.duration_ms) else {
                    return Ok(());
                };
                let pos = position_ms.unwrap_or(0).min(dur);
                let p = &mut s.playback;
                p.position_ms = pos;
                p.epoch += 1;
                if let Some(ps) = s.pending_start.as_mut() {
                    // Still loading: start from the new place once everyone
                    // is ready.
                    ps.position_ms = pos;
                } else if p.playing {
                    p.anchor_server_ms = now + START_LEAD_MS;
                    self.schedule_end(code);
                } else {
                    p.anchor_server_ms = now;
                }
                self.broadcast(code);
            }
            CmdAction::Next => {
                let i = p.track_index + 1;
                self.go_to(code, i, false);
            }
            CmdAction::Prev => {
                // Restart the track if more than 3 s in, like most players.
                let i = p.track_index;
                if expected(p, now) > 3000 || i == 0 {
                    let play = p.playing || s.pending_start.is_some_and(|ps| ps.play);
                    self.prepare(code, i, 0, play);
                } else {
                    self.go_to(code, i - 1, false);
                }
            }
            CmdAction::Jump => {
                let i = index.ok_or_else(|| HubError::new("bad_request", "index is required"))?;
                self.go_to(code, i, true);
            }
        }
        Ok(())
    }

    fn go_to(&mut self, code: &str, index: usize, force_play: bool) {
        let s = &self.sessions[code];
        if index >= s.queue.len() {
            self.stop_at_end(code);
            return;
        }
        let play = force_play || s.playback.playing || s.pending_start.is_some_and(|p| p.play);
        self.prepare(code, index, 0, play);
    }

    /// Asks every phone to load the track, then starts when all are ready or
    /// after READY_TIMEOUT_MS.
    fn prepare(&mut self, code: &str, index: usize, position_ms: i64, play: bool) {
        let now = self.now();
        let s = self.sessions.get_mut(code).unwrap();
        let Some(track) = s.queue.get(index).cloned() else {
            return;
        };
        let (end, ready) = (s.end_timer.take(), s.ready_timer.take());
        let p = &mut s.playback;
        p.track_index = index;
        p.position_ms = position_ms;
        p.anchor_server_ms = now;
        p.playing = false;
        p.status = PlaybackStatus::Preparing;
        p.epoch += 1;
        s.pending_start = Some(PendingStart { position_ms, play });
        let msg = ServerMessage::Prepare {
            epoch: p.epoch,
            track: track.clone(),
        };
        for m in &s.members {
            if m.snap.connected
                && m.snap.loaded_track_id.as_deref() != Some(&track.id)
                && let Some(peer) = &m.peer
            {
                peer.send(&msg);
            }
        }
        self.clear_timer(end);
        self.clear_timer(ready);
        let id = self.set_timer(code, TimerKind::Ready, READY_TIMEOUT_MS);
        self.sessions.get_mut(code).unwrap().ready_timer = Some(id);
        if !self.maybe_finish_prepare(code) {
            self.broadcast(code);
        }
    }

    fn maybe_finish_prepare(&mut self, code: &str) -> bool {
        let Some(s) = self.sessions.get(code) else {
            return false;
        };
        if s.pending_start.is_none() {
            return false;
        }
        let track_id = s.current().map(|t| t.id.as_str());
        let waiting = s
            .members
            .iter()
            .any(|m| m.snap.connected && m.snap.loaded_track_id.as_deref() != track_id);
        if waiting {
            return false;
        }
        self.finish_prepare(code);
        true
    }

    fn finish_prepare(&mut self, code: &str) {
        let now = self.now();
        let Some(s) = self.sessions.get_mut(code) else {
            return;
        };
        let Some(PendingStart { position_ms, play }) = s.pending_start.take() else {
            return;
        };
        let ready = s.ready_timer.take();
        let p = &mut s.playback;
        p.position_ms = position_ms;
        p.anchor_server_ms = now + if play { START_LEAD_MS } else { 0 };
        p.playing = play;
        p.status = if play {
            PlaybackStatus::Playing
        } else {
            PlaybackStatus::Paused
        };
        p.epoch += 1;
        self.clear_timer(ready);
        if play {
            self.schedule_end(code);
        }
        self.broadcast(code);
    }

    fn schedule_end(&mut self, code: &str) {
        let now = self.now();
        let s = self.sessions.get_mut(code).unwrap();
        let old = s.end_timer.take();
        let p = &s.playback;
        let ends_at = match s.queue.get(p.track_index) {
            Some(t) if p.playing => p.anchor_server_ms + (t.duration_ms - p.position_ms),
            _ => {
                self.clear_timer(old);
                return;
            }
        };
        self.clear_timer(old);
        let id = self.set_timer(code, TimerKind::End, ends_at - now);
        self.sessions.get_mut(code).unwrap().end_timer = Some(id);
    }

    fn stop_at_end(&mut self, code: &str) {
        let now = self.now();
        let s = self.sessions.get_mut(code).unwrap();
        let dur = s.current().map(|t| t.duration_ms).unwrap_or(0);
        let p = &mut s.playback;
        p.playing = false;
        p.status = PlaybackStatus::Paused;
        p.position_ms = dur;
        p.anchor_server_ms = now;
        p.epoch += 1;
        s.pending_start = None;
        let t = s.end_timer.take();
        self.clear_timer(t);
        self.broadcast(code);
    }

    fn queue_op(
        &mut self,
        code: &str,
        op: QueueOp,
        tracks: Option<Vec<GroupTrack>>,
        index: Option<usize>,
        to: Option<usize>,
    ) -> HubResult<()> {
        let s = self.sessions.get_mut(code).unwrap();
        let current_id = s.current().map(|t| t.id.clone());
        match op {
            QueueOp::Set => {
                let mut q = tracks.unwrap_or_default();
                q.truncate(MAX_QUEUE);
                s.queue = q;
                if s.queue.is_empty() {
                    let t = s.end_timer.take();
                    s.pending_start = None;
                    let p = &mut s.playback;
                    p.status = PlaybackStatus::Idle;
                    p.track_index = 0;
                    p.position_ms = 0;
                    p.playing = false;
                    p.epoch += 1;
                    self.clear_timer(t);
                    self.broadcast(code);
                } else {
                    let start = index.unwrap_or(0).min(s.queue.len() - 1);
                    self.prepare(code, start, 0, true);
                }
            }
            QueueOp::Add => {
                let add = tracks.unwrap_or_default();
                if s.queue.len() + add.len() > MAX_QUEUE {
                    return Err(HubError::new("bad_request", "The queue is full"));
                }
                let was_empty = s.queue.is_empty();
                let at = index.unwrap_or(s.queue.len()).min(s.queue.len());
                let n = add.len();
                s.queue.splice(at..at, add);
                if !was_empty && at <= s.playback.track_index {
                    s.playback.track_index += n;
                }
                if s.playback.status == PlaybackStatus::Idle && !s.queue.is_empty() {
                    self.prepare(code, 0, 0, false);
                } else {
                    self.broadcast(code);
                }
            }
            QueueOp::Remove => {
                let Some(i) = index.filter(|i| *i < s.queue.len()) else {
                    return Ok(());
                };
                s.queue.remove(i);
                let ti = s.playback.track_index;
                if s.queue.is_empty() {
                    return self.queue_op(code, QueueOp::Set, Some(vec![]), None, None);
                } else if i == ti {
                    let play = s.playback.playing || s.pending_start.is_some_and(|p| p.play);
                    let next = i.min(s.queue.len() - 1);
                    self.prepare(code, next, 0, play);
                    return Ok(());
                }
                if i < ti {
                    s.playback.track_index -= 1;
                }
                self.broadcast(code);
            }
            QueueOp::Move => {
                let (Some(from), Some(to)) = (index, to) else {
                    return Ok(());
                };
                if from >= s.queue.len() || to >= s.queue.len() {
                    return Ok(());
                }
                let t = s.queue.remove(from);
                s.queue.insert(to, t);
                s.playback.track_index = current_id
                    .and_then(|id| s.queue.iter().position(|x| x.id == id))
                    .unwrap_or(0);
                self.broadcast(code);
            }
        }
        Ok(())
    }

    // --- membership ----------------------------------------------------------

    fn remove_member(&mut self, code: &str, id: &str) {
        let now = self.now();
        let Some(s) = self.sessions.get_mut(code) else {
            return;
        };
        let Some(pos) = s.members.iter().position(|m| m.snap.id == id) else {
            return;
        };
        s.members.remove(pos);
        if s.host_id.as_deref() == Some(id) {
            promote_host(s);
        }
        check_empty(s, now);
        self.maybe_finish_prepare(code);
        self.broadcast(code);
    }

    fn schedule_sweep(&mut self, code: &str) {
        let id = self.set_timer(code, TimerKind::Sweep, SWEEP_EVERY_MS);
        if let Some(s) = self.sessions.get_mut(code) {
            s.sweep_timer = Some(id);
        }
    }

    /// Runs every 5 s: drops stale members, hands over host, ends idle sessions.
    fn sweep(&mut self, code: &str) {
        let now = self.now();
        let s = self.sessions.get_mut(code).unwrap();
        let mut changed = false;
        let mut i = 0;
        while i < s.members.len() {
            let m = &s.members[i];
            let (Some(at), false) = (m.disconnected_at, m.snap.connected) else {
                i += 1;
                continue;
            };
            let gone = now - at;
            let is_host = s.host_id.as_deref() == Some(m.snap.id.as_str());
            if gone > MEMBER_GRACE_MS {
                s.members.remove(i);
                if is_host {
                    s.host_id = None;
                }
                changed = true;
                continue;
            } else if is_host && gone > HOST_GRACE_MS {
                s.host_id = None;
                changed = true;
            }
            i += 1;
        }
        let host_present = s.host_id.as_ref().is_some_and(|h| s.member(h).is_some());
        if !host_present {
            let before = s.host_id.clone();
            promote_host(s);
            changed = changed || before != s.host_id;
        }
        let expired = s
            .empty_since
            .is_some_and(|t| now - t > EMPTY_SESSION_TTL_MS);
        if changed {
            self.broadcast(code);
        }
        if expired {
            self.end(code);
        } else {
            self.schedule_sweep(code);
        }
    }

    fn end(&mut self, code: &str) {
        let Some(s) = self.sessions.remove(code) else {
            return;
        };
        for t in [s.ready_timer, s.end_timer, s.sweep_timer] {
            self.clear_timer(t);
        }
        for m in &s.members {
            if let Some(p) = &m.peer {
                p.send(&ServerMessage::Ended);
                p.close();
            }
        }
    }

    fn welcome(&self, code: &str, member_id: &str) {
        let s = &self.sessions[code];
        let m = s.member(member_id).unwrap();
        if let Some(p) = &m.peer {
            p.send(&ServerMessage::Welcome {
                member_id: member_id.to_string(),
                resume_token: m.resume_token.clone(),
                server_time: self.now(),
                session: to_snapshot(s),
            });
        }
    }

    fn broadcast(&self, code: &str) {
        let Some(s) = self.sessions.get(code) else {
            return;
        };
        let msg = ServerMessage::State {
            server_time: self.now(),
            session: to_snapshot(s),
        };
        for m in &s.members {
            if let Some(p) = &m.peer {
                p.send(&msg);
            }
        }
    }
}

fn expected(p: &PlaybackSnapshot, at: i64) -> i64 {
    if p.playing {
        p.position_ms + (at - p.anchor_server_ms)
    } else {
        p.position_ms
    }
}

fn set_host(s: &mut Session, id: &str) {
    for m in &mut s.members {
        m.snap.is_host = m.snap.id == id;
    }
    s.host_id = Some(id.to_string());
}

/// Gives host rights to the longest-connected member, or nobody.
fn promote_host(s: &mut Session) {
    let next = s
        .members
        .iter()
        .filter(|m| m.snap.connected)
        .min_by_key(|m| m.snap.joined_at)
        .map(|m| m.snap.id.clone());
    match next {
        Some(id) => set_host(s, &id),
        None => {
            s.host_id = None;
            for m in &mut s.members {
                m.snap.is_host = false;
            }
        }
    }
}

fn check_empty(s: &mut Session, now: i64) {
    if !s.members.iter().any(|m| m.snap.connected) && s.empty_since.is_none() {
        s.empty_since = Some(now);
    }
}

/// Alternates left and right across phones in join order.
fn auto_arrange(s: &mut Session) {
    let mut active: Vec<&mut Member> = s
        .members
        .iter_mut()
        .filter(|m| m.snap.role != SpeakerRole::Muted)
        .collect();
    active.sort_by_key(|m| m.snap.joined_at);
    if active.len() < 2 {
        for m in active {
            m.snap.role = SpeakerRole::Stereo;
        }
        return;
    }
    let pattern: &[SpeakerRole] = if active.len() == 3 {
        &[SpeakerRole::Left, SpeakerRole::Center, SpeakerRole::Right]
    } else {
        &[SpeakerRole::Left, SpeakerRole::Right]
    };
    let n = active.len();
    for (i, m) in active.iter_mut().enumerate() {
        m.snap.role = pattern[i % pattern.len()];
    }
    // With 5 or more phones, the last one carries the bass.
    if n >= 5 {
        active[n - 1].snap.role = SpeakerRole::Bass;
    }
}

fn to_snapshot(s: &Session) -> SessionSnapshot {
    let mut members: Vec<MemberSnapshot> = s.members.iter().map(|m| m.snap.clone()).collect();
    members.sort_by_key(|m| m.joined_at); // stable: join order breaks ties
    SessionSnapshot {
        code: s.code.clone(),
        host_id: s.host_id.clone(),
        queue: s.queue.clone(),
        playback: s.playback.clone(),
        members,
        zones: s.zones.clone(),
    }
}
