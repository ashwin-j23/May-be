//! Ported from session_hub.test.ts.

use std::sync::{
    Arc, Mutex,
    atomic::{AtomicI64, Ordering},
};

use super::hub::*;
use super::protocol::*;

struct FakeClock(Arc<AtomicI64>);

impl FakeClock {
    fn now(&self) -> i64 {
        self.0.load(Ordering::SeqCst)
    }
    /// Moves time forward, firing due timers in order at their own instant.
    fn advance(&self, hub: &mut Hub, ms: i64) {
        let end = self.now() + ms;
        while let Some(at) = hub.next_deadline().filter(|at| *at <= end) {
            self.0.store(at.max(self.now()), Ordering::SeqCst);
            hub.run_due();
        }
        self.0.store(end, Ordering::SeqCst);
    }
}

#[derive(Default)]
struct FakePeer {
    inbox: Mutex<Vec<ServerMessage>>,
    closed: Mutex<bool>,
}

impl Peer for FakePeer {
    fn send(&self, msg: &ServerMessage) {
        self.inbox.lock().unwrap().push(msg.clone());
    }
    fn close(&self) {
        *self.closed.lock().unwrap() = true;
    }
}

impl FakePeer {
    fn last(&self, pred: impl Fn(&ServerMessage) -> bool) -> Option<ServerMessage> {
        self.inbox
            .lock()
            .unwrap()
            .iter()
            .rev()
            .find(|m| pred(m))
            .cloned()
    }
    fn welcome(&self) -> (String, String, SessionSnapshot) {
        match self
            .last(|m| matches!(m, ServerMessage::Welcome { .. }))
            .unwrap()
        {
            ServerMessage::Welcome {
                member_id,
                resume_token,
                session,
                ..
            } => (member_id, resume_token, session),
            _ => unreachable!(),
        }
    }
}

fn track(id: &str, duration_ms: i64) -> String {
    format!(
        r#"{{"id":"{id}","title":"Song {id}","artist":"Artist","durationMs":{duration_ms},"streamUrl":"https://cdn.example.com/{id}.mp3"}}"#
    )
}

fn msg(json: &str) -> ClientMessage {
    ClientMessage::parse(json).unwrap()
}

fn set_queue(tracks: &[(&str, i64)]) -> ClientMessage {
    let list: Vec<String> = tracks.iter().map(|(id, d)| track(id, *d)).collect();
    msg(&format!(
        r#"{{"type":"queue","op":"set","tracks":[{}]}}"#,
        list.join(",")
    ))
}

struct Setup {
    clock: FakeClock,
    hub: Hub,
    code: String,
    host_peer: Arc<FakePeer>,
    host_id: String,
    guest_peer: Arc<FakePeer>,
    guest_id: String,
}

fn setup() -> Setup {
    let t = Arc::new(AtomicI64::new(1_000_000));
    let t2 = t.clone();
    let clock = FakeClock(t);
    let mut hub = Hub::new(Arc::new(move || t2.load(Ordering::SeqCst)));
    let (code, host_token) = hub.create();
    let host_peer = Arc::new(FakePeer::default());
    let host_id = hub
        .join(
            host_peer.clone(),
            &msg(&format!(
                r#"{{"type":"hello","code":"{code}","name":"Host","hostToken":"{host_token}"}}"#
            )),
        )
        .unwrap();
    let guest_peer = Arc::new(FakePeer::default());
    let guest_id = hub
        .join(
            guest_peer.clone(),
            &msg(&format!(
                r#"{{"type":"hello","code":"{code}","name":"Guest"}}"#
            )),
        )
        .unwrap();
    Setup {
        clock,
        hub,
        code,
        host_peer,
        host_id,
        guest_peer,
        guest_id,
    }
}

fn playback(s: &Setup) -> PlaybackSnapshot {
    s.hub.snapshot(&s.code).unwrap().playback
}

fn start_playing(s: &mut Setup, tracks: &[(&str, i64)]) {
    s.hub
        .handle(&s.code, &s.host_id, set_queue(tracks))
        .unwrap();
    let first = tracks[0].0;
    let ready = msg(&format!(r#"{{"type":"ready","trackId":"{first}"}}"#));
    s.hub.handle(&s.code, &s.host_id, ready.clone()).unwrap();
    s.hub.handle(&s.code, &s.guest_id, ready).unwrap();
}

#[test]
fn codes_use_the_unambiguous_alphabet() {
    for _ in 0..200 {
        let c = generate_code();
        assert_eq!(c.len(), 6);
        assert!(c.chars().all(|ch| CODE_ALPHABET.contains(ch)), "{c}");
    }
}

#[test]
fn creator_becomes_host_and_guest_does_not() {
    let s = setup();
    let snap = s.hub.snapshot(&s.code).unwrap();
    assert_eq!(snap.host_id.as_deref(), Some(s.host_id.as_str()));
    assert_eq!(snap.members.len(), 2);
    assert_eq!(
        s.guest_peer.welcome().2.host_id.as_deref(),
        Some(s.host_id.as_str())
    );
    let _ = &s.host_peer;
}

#[test]
fn guests_cannot_send_host_commands() {
    let mut s = setup();
    let e = s
        .hub
        .handle(
            &s.code,
            &s.guest_id,
            msg(r#"{"type":"cmd","action":"play"}"#),
        )
        .unwrap_err();
    assert_eq!(e.code, "forbidden");
}

#[test]
fn play_waits_for_every_phone_then_starts_in_the_future() {
    let mut s = setup();
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            set_queue(&[("a", 180_000), ("b", 180_000)]),
        )
        .unwrap();
    assert_eq!(playback(&s).status, PlaybackStatus::Preparing);
    match s
        .guest_peer
        .last(|m| matches!(m, ServerMessage::Prepare { .. }))
        .unwrap()
    {
        ServerMessage::Prepare { track, .. } => assert_eq!(track.id, "a"),
        _ => unreachable!(),
    }

    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"ready","trackId":"a"}"#),
        )
        .unwrap();
    assert_eq!(playback(&s).status, PlaybackStatus::Preparing);

    s.clock.advance(&mut s.hub, 1200);
    s.hub
        .handle(
            &s.code,
            &s.guest_id,
            msg(r#"{"type":"ready","trackId":"a"}"#),
        )
        .unwrap();
    let p = playback(&s);
    assert_eq!(p.status, PlaybackStatus::Playing);
    assert_eq!(p.anchor_server_ms, s.clock.now() + START_LEAD_MS);
    assert_eq!(p.position_ms, 0);

    s.clock.advance(&mut s.hub, START_LEAD_MS + 1000);
    assert_eq!(s.hub.expected_position(&s.code, None), 1000);
}

#[test]
fn slow_phones_do_not_block_the_start_forever() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.host_id, set_queue(&[("a", 180_000)]))
        .unwrap();
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"ready","trackId":"a"}"#),
        )
        .unwrap();
    s.clock.advance(&mut s.hub, READY_TIMEOUT_MS);
    assert_eq!(playback(&s).status, PlaybackStatus::Playing);
}

#[test]
fn pause_freezes_the_position_at_a_shared_instant() {
    let mut s = setup();
    start_playing(&mut s, &[("a", 180_000)]);
    s.clock.advance(&mut s.hub, START_LEAD_MS + 5000);
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"pause"}"#),
        )
        .unwrap();
    let p = playback(&s);
    assert!(!p.playing);
    assert_eq!(p.position_ms, 5150);
    s.clock.advance(&mut s.hub, 10_000);
    assert_eq!(s.hub.expected_position(&s.code, None), 5150);

    // Resume does not need a reload: everyone already has the track.
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"play"}"#),
        )
        .unwrap();
    assert_eq!(playback(&s).status, PlaybackStatus::Playing);
}

#[test]
fn auto_advances_to_the_next_track_when_one_ends() {
    let mut s = setup();
    start_playing(&mut s, &[("a", 10_000), ("b", 180_000)]);
    s.clock.advance(&mut s.hub, START_LEAD_MS + 10_000);
    let p = playback(&s);
    assert_eq!(p.track_index, 1);
    assert_eq!(p.status, PlaybackStatus::Preparing);
}

#[test]
fn stops_after_the_last_track() {
    let mut s = setup();
    start_playing(&mut s, &[("a", 10_000)]);
    s.clock.advance(&mut s.hub, START_LEAD_MS + 10_000);
    let p = playback(&s);
    assert_eq!(p.status, PlaybackStatus::Paused);
    assert_eq!(p.position_ms, 10_000);
}

#[test]
fn seek_while_playing_reanchors_in_the_future() {
    let mut s = setup();
    start_playing(&mut s, &[("a", 180_000)]);
    s.clock.advance(&mut s.hub, START_LEAD_MS + 2000);
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"seek","positionMs":60000}"#),
        )
        .unwrap();
    let p = playback(&s);
    assert_eq!(p.position_ms, 60_000);
    assert_eq!(p.anchor_server_ms, s.clock.now() + START_LEAD_MS);
}

#[test]
fn auto_arrange_alternates_left_and_right() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.host_id, msg(r#"{"type":"autoArrange"}"#))
        .unwrap();
    let roles: Vec<SpeakerRole> = s
        .hub
        .snapshot(&s.code)
        .unwrap()
        .members
        .iter()
        .map(|m| m.role)
        .collect();
    assert_eq!(roles, vec![SpeakerRole::Left, SpeakerRole::Right]);
}

#[test]
fn a_dropped_phone_can_resume_its_slot() {
    let mut s = setup();
    let (_, resume_token, _) = s.guest_peer.welcome();
    let guest: PeerRef = s.guest_peer.clone();
    s.hub.disconnect(&s.code, &s.guest_id, &guest);
    let snap = s.hub.snapshot(&s.code).unwrap();
    assert!(
        !snap
            .members
            .iter()
            .find(|m| m.id == s.guest_id)
            .unwrap()
            .connected
    );

    let again = Arc::new(FakePeer::default());
    let hello = format!(
        r#"{{"type":"hello","code":"{}","name":"Guest","resume":{{"memberId":"{}","resumeToken":"{}"}}}}"#,
        s.code, s.guest_id, resume_token
    );
    let id = s.hub.join(again, &msg(&hello)).unwrap();
    assert_eq!(id, s.guest_id);
    assert_eq!(s.hub.snapshot(&s.code).unwrap().members.len(), 2);

    let wrong = format!(
        r#"{{"type":"hello","code":"{}","name":"X","resume":{{"memberId":"{}","resumeToken":"nope"}}}}"#,
        s.code, s.guest_id
    );
    let other = s
        .hub
        .join(Arc::new(FakePeer::default()), &msg(&wrong))
        .unwrap();
    assert_ne!(other, s.guest_id);
}

#[test]
fn host_rights_pass_on_when_the_host_stays_away() {
    let mut s = setup();
    let host: PeerRef = s.host_peer.clone();
    s.hub.disconnect(&s.code, &s.host_id, &host);
    s.clock.advance(&mut s.hub, HOST_GRACE_MS + 6000);
    assert_eq!(
        s.hub.snapshot(&s.code).unwrap().host_id.as_deref(),
        Some(s.guest_id.as_str())
    );
}

#[test]
fn host_leaving_hands_over_at_once() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.host_id, msg(r#"{"type":"leave"}"#))
        .unwrap();
    assert_eq!(
        s.hub.snapshot(&s.code).unwrap().host_id.as_deref(),
        Some(s.guest_id.as_str())
    );
}

#[test]
fn ping_answers_with_server_time() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.guest_id, msg(r#"{"type":"ping","t0":42}"#))
        .unwrap();
    let pong = s
        .guest_peer
        .last(|m| matches!(m, ServerMessage::Pong { .. }))
        .unwrap();
    assert_eq!(
        pong,
        ServerMessage::Pong {
            t0: 42.into(),
            ts: s.clock.now()
        }
    );
}

#[test]
fn kicked_member_is_told_and_removed() {
    let mut s = setup();
    let kick = format!(r#"{{"type":"kick","memberId":"{}"}}"#, s.guest_id);
    s.hub.handle(&s.code, &s.host_id, msg(&kick)).unwrap();
    assert!(
        s.guest_peer
            .last(|m| matches!(m, ServerMessage::Kicked))
            .is_some()
    );
    assert!(*s.guest_peer.closed.lock().unwrap());
    assert_eq!(s.hub.snapshot(&s.code).unwrap().members.len(), 1);
}

#[test]
fn queue_move_keeps_the_current_track() {
    let mut s = setup();
    start_playing(&mut s, &[("a", 180_000), ("b", 180_000), ("c", 180_000)]);
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"queue","op":"move","index":0,"to":2}"#),
        )
        .unwrap();
    let snap = s.hub.snapshot(&s.code).unwrap();
    assert_eq!(snap.queue[snap.playback.track_index].id, "a");
    assert_eq!(snap.playback.track_index, 2);
}

#[test]
fn empty_sessions_expire() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.host_id, msg(r#"{"type":"leave"}"#))
        .unwrap();
    s.hub
        .handle(&s.code, &s.guest_id, msg(r#"{"type":"leave"}"#))
        .unwrap();
    s.clock.advance(&mut s.hub, 11 * 60_000);
    assert!(!s.hub.exists(&s.code));
}

// --- ported from the follow-up fixes in PR 28/29 ---------------------------

#[test]
fn play_after_the_queue_ends_starts_the_track_over() {
    let mut s = setup();
    start_playing(&mut s, &[("a", 10_000)]);
    s.clock.advance(&mut s.hub, START_LEAD_MS + 10_000);
    assert_eq!(
        s.hub.snapshot(&s.code).unwrap().playback.status,
        PlaybackStatus::Paused
    );
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"play"}"#),
        )
        .unwrap();
    // Both phones already hold the track, so it starts straight away.
    let p = s.hub.snapshot(&s.code).unwrap().playback;
    assert_eq!(p.status, PlaybackStatus::Playing);
    assert_eq!(p.position_ms, 0);
}

#[test]
fn a_seek_while_phones_are_loading_is_kept() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.host_id, set_queue(&[("a", 180_000)]))
        .unwrap();
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"seek","positionMs":120000}"#),
        )
        .unwrap();
    let ready = msg(r#"{"type":"ready","trackId":"a"}"#);
    s.hub.handle(&s.code, &s.host_id, ready.clone()).unwrap();
    s.hub.handle(&s.code, &s.guest_id, ready).unwrap();
    assert_eq!(
        s.hub.snapshot(&s.code).unwrap().playback.position_ms,
        120_000
    );
}

#[test]
fn play_while_loading_starts_once_ready() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.host_id, set_queue(&[("a", 180_000)]))
        .unwrap();
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"pause"}"#),
        )
        .unwrap();
    s.hub
        .handle(
            &s.code,
            &s.host_id,
            msg(r#"{"type":"cmd","action":"play"}"#),
        )
        .unwrap();
    let ready = msg(r#"{"type":"ready","trackId":"a"}"#);
    s.hub.handle(&s.code, &s.host_id, ready.clone()).unwrap();
    s.hub.handle(&s.code, &s.guest_id, ready).unwrap();
    assert!(s.hub.snapshot(&s.code).unwrap().playback.playing);
}

#[test]
fn a_removed_phone_cannot_come_back_through_its_reconnect_loop() {
    let mut s = setup();
    let (_, resume_token, _) = s.guest_peer.welcome();
    let guest: PeerRef = s.guest_peer.clone();
    s.hub.disconnect(&s.code, &s.guest_id, &guest);
    let kick = format!(r#"{{"type":"kick","memberId":"{}"}}"#, s.guest_id);
    s.hub.handle(&s.code, &s.host_id, msg(&kick)).unwrap();
    let hello = format!(
        r#"{{"type":"hello","code":"{}","name":"Guest","resume":{{"memberId":"{}","resumeToken":"{resume_token}"}}}}"#,
        s.code, s.guest_id
    );
    let err = s
        .hub
        .join(Arc::new(FakePeer::default()), &msg(&hello))
        .unwrap_err();
    assert_eq!(err.code, "kicked");
    assert_eq!(s.hub.snapshot(&s.code).unwrap().members.len(), 1);
}

#[test]
fn kicking_the_creator_retires_the_host_token() {
    let t = Arc::new(AtomicI64::new(1_000_000));
    let t2 = t.clone();
    let mut hub = Hub::new(Arc::new(move || t2.load(Ordering::SeqCst)));
    let (code, host_token) = hub.create();
    let hello =
        format!(r#"{{"type":"hello","code":"{code}","name":"A","hostToken":"{host_token}"}}"#);
    let a = hub
        .join(Arc::new(FakePeer::default()), &msg(&hello))
        .unwrap();
    let b = hub
        .join(
            Arc::new(FakePeer::default()),
            &msg(&format!(r#"{{"type":"hello","code":"{code}","name":"B"}}"#)),
        )
        .unwrap();
    let transfer = format!(r#"{{"type":"transferHost","memberId":"{b}"}}"#);
    hub.handle(&code, &a, msg(&transfer)).unwrap();
    hub.handle(
        &code,
        &b,
        msg(&format!(r#"{{"type":"kick","memberId":"{a}"}}"#)),
    )
    .unwrap();
    // The old host token no longer makes anyone host.
    let c = hub
        .join(Arc::new(FakePeer::default()), &msg(&hello))
        .unwrap();
    let snap = hub.snapshot(&code).unwrap();
    assert!(!snap.members.iter().find(|m| m.id == c).unwrap().is_host);
}

#[test]
fn acting_on_a_phone_that_left_is_not_reported_as_a_dead_session() {
    let mut s = setup();
    s.hub
        .handle(&s.code, &s.guest_id, msg(r#"{"type":"leave"}"#))
        .unwrap();
    let m = format!(
        r#"{{"type":"member","memberId":"{}","role":"left"}}"#,
        s.guest_id
    );
    let err = s.hub.handle(&s.code, &s.host_id, msg(&m)).unwrap_err();
    assert_eq!(err.code, "member_not_found");
    let err = s
        .hub
        .handle(&s.code, &s.guest_id, msg(r#"{"type":"ping","t0":1}"#))
        .unwrap_err();
    assert_eq!(err.code, "session_not_found");
}

#[test]
fn a_full_200_track_queue_fits_in_one_message() {
    let tracks: Vec<String> = (0..200)
        .map(|i| {
            format!(
                r#"{{"id":"t{i}","title":"Song","artist":"Artist","durationMs":180000,"streamUrl":"https://cdn.example.com/{}{i}.mp3","artUrl":"https://img.example.com/{}"}}"#,
                "x".repeat(1500),
                "y".repeat(1000)
            )
        })
        .collect();
    let m = format!(
        r#"{{"type":"queue","op":"set","tracks":[{}]}}"#,
        tracks.join(",")
    );
    assert!(m.len() < MAX_MESSAGE_BYTES);
    assert!(ClientMessage::parse(&m).is_ok());
}

#[test]
fn adding_to_an_empty_queue_starts_at_the_first_track() {
    let mut s = setup();
    let add = format!(
        r#"{{"type":"queue","op":"add","tracks":[{},{}]}}"#,
        track("a", 1000),
        track("b", 1000)
    );
    s.hub.handle(&s.code, &s.host_id, msg(&add)).unwrap();
    let snap = s.hub.snapshot(&s.code).unwrap();
    assert_eq!(snap.playback.track_index, 0);
    assert_eq!(snap.queue[0].id, "a");
}
