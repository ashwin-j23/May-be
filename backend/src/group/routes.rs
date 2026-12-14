//! Group Speaker HTTP + WebSocket endpoints, ported from routes/group.ts.

use std::{
    sync::{Arc, Mutex, MutexGuard},
    time::{Duration, Instant},
};

use axum::{
    Json, Router,
    extract::{
        Path, State,
        ws::{CloseFrame, Message, WebSocket, WebSocketUpgrade},
    },
    http::StatusCode,
    response::{IntoResponse, Response},
    routing::{get, post},
};
use futures_util::{SinkExt, StreamExt};
use serde_json::json;
use tokio::sync::{Notify, mpsc};

use super::{
    hub::{Clock, Hub, Peer, PeerRef, system_clock},
    protocol::{CODE_ALPHABET, CODE_LENGTH, ClientMessage, MAX_MESSAGE_BYTES, ServerMessage},
};
use crate::AppState;

/// Most messages a socket may send in one second (pings, reports, commands).
const MAX_MESSAGES_PER_SECOND: u32 = 30;
const HELLO_TIMEOUT: Duration = Duration::from_secs(10);

/// The hub behind a mutex, plus the task that fires its timers.
#[derive(Clone)]
pub struct SharedHub {
    hub: Arc<Mutex<Hub>>,
    wake: Arc<Notify>,
    clock: Clock,
}

impl SharedHub {
    /// Must be called inside a Tokio runtime: it spawns the timer driver.
    pub fn start() -> Self {
        let clock = system_clock();
        let me = Self {
            hub: Arc::new(Mutex::new(Hub::new(clock.clone()))),
            wake: Arc::new(Notify::new()),
            clock,
        };
        let driver = me.clone();
        tokio::spawn(async move { driver.drive().await });
        me
    }

    /// Locks the hub. Dropping the guard wakes the timer driver, since any
    /// call may have added or moved a timer.
    pub fn lock(&self) -> HubGuard<'_> {
        HubGuard {
            guard: self.hub.lock().unwrap_or_else(|e| e.into_inner()),
            wake: &self.wake,
        }
    }

    async fn drive(self) {
        loop {
            let next = {
                let mut hub = self.hub.lock().unwrap_or_else(|e| e.into_inner());
                hub.run_due();
                hub.next_deadline()
            };
            let wait = next
                .map(|at| Duration::from_millis((at - (self.clock)()).max(0) as u64))
                .unwrap_or(Duration::from_secs(3600));
            tokio::select! {
                _ = tokio::time::sleep(wait) => {}
                _ = self.wake.notified() => {}
            }
        }
    }
}

pub struct HubGuard<'a> {
    guard: MutexGuard<'a, Hub>,
    wake: &'a Notify,
}

impl std::ops::Deref for HubGuard<'_> {
    type Target = Hub;
    fn deref(&self) -> &Hub {
        &self.guard
    }
}

impl std::ops::DerefMut for HubGuard<'_> {
    fn deref_mut(&mut self) -> &mut Hub {
        &mut self.guard
    }
}

impl Drop for HubGuard<'_> {
    fn drop(&mut self) {
        self.wake.notify_one();
    }
}

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/group/sessions", post(create))
        .route("/group/sessions/{code}", get(info))
        .route("/group/ws", get(ws))
}

async fn create(State(state): State<AppState>) -> impl IntoResponse {
    let (code, host_token) = state.group.lock().create();
    let base = std::env::var("PUBLIC_APP_URL").unwrap_or_else(|_| "https://maybe.app".into());
    (
        StatusCode::CREATED,
        Json(json!({
            "code": code,
            "hostToken": host_token,
            "joinUrl": format!("{base}/g/{code}"),
            "appUrl": format!("maybe://maybe.app/g/{code}"),
        })),
    )
}

fn valid_code(code: &str) -> Option<String> {
    let c = code.to_uppercase();
    (c.chars().count() == CODE_LENGTH && c.chars().all(|ch| CODE_ALPHABET.contains(ch)))
        .then_some(c)
}

async fn info(State(state): State<AppState>, Path(code): Path<String>) -> Response {
    let Some(code) = valid_code(&code) else {
        return (
            StatusCode::BAD_REQUEST,
            Json(json!({ "error": "invalid_code" })),
        )
            .into_response();
    };
    match state.group.lock().info(&code) {
        Some(i) => Json(i).into_response(),
        None => (StatusCode::NOT_FOUND, Json(json!({ "error": "not_found" }))).into_response(),
    }
}

enum Outgoing {
    Msg(String),
    Close(u16, &'static str),
}

/// The hub's handle on one socket: messages go through a channel to the
/// socket's writer task, so the hub never blocks on the network.
struct WsPeer(mpsc::UnboundedSender<Outgoing>);

impl Peer for WsPeer {
    fn send(&self, msg: &ServerMessage) {
        if let Ok(s) = serde_json::to_string(msg) {
            let _ = self.0.send(Outgoing::Msg(s));
        }
    }
    fn close(&self) {
        let _ = self.0.send(Outgoing::Close(1000, ""));
    }
}

async fn ws(State(state): State<AppState>, upgrade: WebSocketUpgrade) -> Response {
    upgrade
        .max_message_size(MAX_MESSAGE_BYTES)
        .on_upgrade(move |socket| run_socket(state.group.clone(), socket))
}

async fn run_socket(hub: SharedHub, socket: WebSocket) {
    let (mut sink, mut stream) = socket.split();
    let (tx, mut rx) = mpsc::unbounded_channel::<Outgoing>();
    let peer: PeerRef = Arc::new(WsPeer(tx.clone()));

    let writer = tokio::spawn(async move {
        while let Some(out) = rx.recv().await {
            match out {
                Outgoing::Msg(s) => {
                    if sink.send(Message::Text(s.into())).await.is_err() {
                        break;
                    }
                }
                Outgoing::Close(code, reason) => {
                    let _ = sink
                        .send(Message::Close(Some(CloseFrame {
                            code,
                            reason: reason.into(),
                        })))
                        .await;
                    break;
                }
            }
        }
    });

    let fail = |code: &str, message: &str| {
        peer.send(&ServerMessage::Error {
            code: code.into(),
            message: message.into(),
        });
    };

    let mut joined: Option<(String, String)> = None;
    let mut window = Instant::now();
    let mut count = 0u32;
    let hello_deadline = tokio::time::sleep(HELLO_TIMEOUT);
    tokio::pin!(hello_deadline);

    loop {
        let frame = tokio::select! {
            f = stream.next() => f,
            _ = &mut hello_deadline, if joined.is_none() => {
                let _ = tx.send(Outgoing::Close(4001, "hello timeout"));
                break;
            }
        };
        let Some(Ok(frame)) = frame else { break };
        let text = match frame {
            Message::Text(t) => t,
            Message::Close(_) => break,
            Message::Ping(_) | Message::Pong(_) => continue,
            Message::Binary(_) => {
                fail("bad_request", "Message too large");
                continue;
            }
        };

        if window.elapsed() > Duration::from_secs(1) {
            window = Instant::now();
            count = 0;
        }
        count += 1;
        if count > MAX_MESSAGES_PER_SECOND {
            fail("rate_limited", "Slow down");
            continue;
        }
        if text.len() > MAX_MESSAGE_BYTES {
            fail("bad_request", "Message too large");
            continue;
        }
        let msg = match ClientMessage::parse(text.as_str()) {
            Ok(m) => m,
            Err(e) => {
                fail("bad_request", &e);
                continue;
            }
        };

        if let ClientMessage::Hello { code, .. } = &msg {
            if joined.is_some() {
                fail("bad_request", "Already joined");
                continue;
            }
            let result = hub.lock().join(peer.clone(), &msg);
            match result {
                Ok(id) => joined = Some((code.clone(), id)),
                Err(e) => fail(e.code, &e.message),
            }
            continue;
        }
        let Some((code, member_id)) = joined.clone() else {
            fail("bad_request", "Say hello first");
            continue;
        };
        let leaving = matches!(msg, ClientMessage::Leave);
        let result = hub.lock().handle(&code, &member_id, msg);
        if let Err(e) = result {
            fail(e.code, &e.message);
        } else if leaving {
            joined = None;
            let _ = tx.send(Outgoing::Close(1000, ""));
            break;
        }
    }

    if let Some((code, member_id)) = joined {
        hub.lock().disconnect(&code, &member_id, &peer);
    }
    drop(peer);
    drop(tx);
    let _ = writer.await;
}
