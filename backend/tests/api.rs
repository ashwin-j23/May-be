//! End-to-end tests against a real Postgres. Set TEST_DATABASE_URL to run
//! them (each run uses a fresh schema); without it they are skipped.

use std::net::SocketAddr;

use futures_util::{SinkExt, StreamExt};
use maybe_backend::{
    AppState, Config, MIGRATOR, app, jwt::generate_app_token, routes::webhooks::github_signature,
};
use serde_json::{Value, json};
use sqlx::PgPool;
use sqlx::postgres::PgPoolOptions;
use tokio_tungstenite::tungstenite::Message;

struct Server {
    base: String,
    ws: String,
    http: reqwest::Client,
    db: PgPool,
    jwt_secret: String,
}

async fn start(github_secret: Option<&str>) -> Option<Server> {
    let Ok(url) = std::env::var("TEST_DATABASE_URL") else {
        eprintln!("TEST_DATABASE_URL not set; skipping");
        return None;
    };
    // Fresh schema per test so tests can run in parallel.
    let schema = format!("t_{}", cuid2::create_id());
    let admin = PgPoolOptions::new()
        .max_connections(1)
        .connect(&url)
        .await
        .unwrap();
    sqlx::raw_sql(sqlx::AssertSqlSafe(format!("CREATE SCHEMA {schema}")))
        .execute(&admin)
        .await
        .unwrap();
    let sep = if url.contains('?') { '&' } else { '?' };
    let scoped = format!("{url}{sep}options=-c%20search_path%3D{schema}");
    let db = PgPoolOptions::new()
        .max_connections(5)
        .connect(&scoped)
        .await
        .unwrap();
    MIGRATOR.run(&db).await.unwrap();

    let mut config = Config::for_tests(&scoped);
    config.github_webhook_secret = github_secret.map(str::to_string);
    let jwt_secret = config.jwt_secret.clone();
    let router = app(AppState::new(db.clone(), config));
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr: SocketAddr = listener.local_addr().unwrap();
    tokio::spawn(async move { axum::serve(listener, router).await.unwrap() });
    Some(Server {
        base: format!("http://{addr}"),
        ws: format!("ws://{addr}/group/ws"),
        http: reqwest::Client::new(),
        db,
        jwt_secret,
    })
}

impl Server {
    async fn post(&self, path: &str, body: Value, token: Option<&str>) -> (u16, Value) {
        let mut req = self.http.post(format!("{}{path}", self.base)).json(&body);
        if let Some(t) = token {
            req = req.bearer_auth(t);
        }
        let res = req.send().await.unwrap();
        (
            res.status().as_u16(),
            res.json().await.unwrap_or(Value::Null),
        )
    }
    async fn get(&self, path: &str, token: Option<&str>) -> (u16, Value) {
        let mut req = self.http.get(format!("{}{path}", self.base));
        if let Some(t) = token {
            req = req.bearer_auth(t);
        }
        let res = req.send().await.unwrap();
        (
            res.status().as_u16(),
            res.json().await.unwrap_or(Value::Null),
        )
    }
    /// Creates a user straight in the database and returns a token for it.
    /// Passkey sign-up can't be used for this: it rejects every credential
    /// until real WebAuthn verification exists.
    async fn register(&self, username: &str) -> String {
        let id = cuid2::create_id();
        sqlx::query(
            r#"INSERT INTO app_users (id, username, "passkeyCredential", "createdAt", "updatedAt")
               VALUES ($1, $2, '{"id":"cred"}', now(), now())"#,
        )
        .bind(&id)
        .bind(username)
        .execute(&self.db)
        .await
        .unwrap();
        generate_app_token(&self.jwt_secret, &id, username)
    }
}

#[tokio::test]
async fn health_and_not_found() {
    let Some(s) = start(None).await else { return };
    let (status, body) = s.get("/health", None).await;
    assert_eq!(status, 200);
    assert_eq!(body["status"], "ok");
    let (status, body) = s.get("/nope", None).await;
    assert_eq!(status, 404);
    assert_eq!(body["error"], "Not Found");
}

#[tokio::test]
async fn passkey_sign_up_sign_in_and_verify() {
    let Some(s) = start(None).await else { return };
    let (status, body) = s
        .post("/auth/register/start", json!({ "username": "aj" }), None)
        .await;
    assert_eq!(status, 400, "usernames need 3+ characters");
    assert_eq!(body["error"], "Validation Error");

    let token = s.register("ajmusic").await;
    let (status, body) = s
        .post(
            "/auth/register/start",
            json!({ "username": "ajmusic" }),
            None,
        )
        .await;
    assert_eq!(
        (status, body["error"].as_str()),
        (400, Some("Username already taken"))
    );

    // Passkeys fail closed until real WebAuthn verification exists: neither
    // sign-up nor sign-in may hand out a token for an unchecked credential.
    let (status, start) = s
        .post(
            "/auth/register/start",
            json!({ "username": "newuser" }),
            None,
        )
        .await;
    assert_eq!(status, 200);
    let (status, body) = s
        .post(
            "/auth/register/complete",
            json!({ "username": "newuser", "challenge": start["challenge"], "credential": { "id": "cred" } }),
            None,
        )
        .await;
    assert_eq!((status, body["token"].clone()), (400, Value::Null));

    let (status, start) = s
        .post("/auth/login/start", json!({ "username": "ajmusic" }), None)
        .await;
    assert_eq!(status, 200);
    let (status, login) = s
        .post(
            "/auth/login/complete",
            json!({ "username": "ajmusic", "challenge": start["challenge"], "credential": { "id": "cred" } }),
            None,
        )
        .await;
    assert_eq!((status, login["token"].clone()), (401, Value::Null));

    let (status, me) = s.post("/auth/verify", json!({}), Some(&token)).await;
    assert_eq!(status, 200);
    assert_eq!(me["user"]["username"], "ajmusic");
    assert_eq!(me["user"]["supporter"], Value::Null);

    let (status, _) = s.post("/auth/verify", json!({}), Some("forged")).await;
    assert_eq!(status, 401);
}

#[tokio::test]
async fn supporter_routes_check_the_token() {
    let Some(s) = start(None).await else { return };
    assert_eq!(s.get("/supporter/status", None).await.0, 401);
    // The TypeScript version accepted any Bearer string here.
    assert_eq!(s.get("/supporter/status", Some("not-a-token")).await.0, 401);

    let token = s.register("listener").await;
    let (status, body) = s.get("/supporter/status", Some(&token)).await;
    assert_eq!(status, 200);
    assert_eq!(body["tier"], "free");
    assert_eq!(body["benefits"][0], "basic_streaming");

    let (_, tiers) = s.get("/supporter/tiers", None).await;
    assert_eq!(tiers["tiers"].as_array().unwrap().len(), 3);

    let (status, _) = s
        .post(
            "/supporter/checkout",
            json!({ "tier": "gold", "provider": "stripe" }),
            Some(&token),
        )
        .await;
    assert_eq!(status, 400);
    let (status, body) = s
        .post(
            "/supporter/checkout",
            json!({ "tier": "patron", "provider": "stripe" }),
            Some(&token),
        )
        .await;
    assert_eq!(status, 200);
    assert!(
        body["checkoutUrl"]
            .as_str()
            .unwrap()
            .contains("tier=patron")
    );
}

#[tokio::test]
async fn analytics_track_and_summary() {
    let Some(s) = start(None).await else { return };
    let (status, _) = s
        .post(
            "/analytics/track",
            json!({ "eventName": "play", "properties": { "a": 1 } }),
            None,
        )
        .await;
    assert_eq!(status, 200);
    let events: Vec<Value> = (0..3)
        .map(|_| json!({ "eventName": "skip", "userId": "u1" }))
        .collect();
    let (status, body) = s
        .post("/analytics/track/batch", json!({ "events": events }), None)
        .await;
    assert_eq!((status, body["count"].as_i64()), (200, Some(3)));
    let (status, _) = s
        .post("/analytics/track", json!({ "eventName": "" }), None)
        .await;
    assert_eq!(status, 400);

    let token = s.register("admin1").await;
    let (status, sum) = s.get("/analytics/summary", Some(&token)).await;
    assert_eq!(status, 200);
    assert_eq!(sum["totalEvents"], 4);
    assert_eq!(sum["dailyActiveUsers"], 1);
    assert_eq!(sum["topEvents"][0], json!({ "event": "skip", "count": 3 }));
}

#[tokio::test]
async fn github_webhook_fails_closed_without_secret() {
    let Some(s) = start(None).await else { return };
    assert_eq!(s.post("/webhooks/github", json!({}), None).await.0, 503);
}

#[tokio::test]
async fn github_sponsorship_makes_a_patron() {
    let Some(s) = start(Some("hook-secret")).await else {
        return;
    };
    let token = s.register("octocat").await;
    let body = json!({
        "action": "created",
        "sponsorship": { "sponsor": { "login": "octocat" }, "tier": { "name": "Patron", "monthly_price_in_cents": 1000 } }
    })
    .to_string();
    let send = |sig: String| {
        s.http
            .post(format!("{}/webhooks/github", s.base))
            .header("content-type", "application/json")
            .header("x-hub-signature-256", sig)
            .body(body.clone())
            .send()
    };
    assert_eq!(send("sha256=bad".into()).await.unwrap().status(), 401);
    assert_eq!(
        send(github_signature("hook-secret", body.as_bytes()))
            .await
            .unwrap()
            .status(),
        200
    );

    let (_, me) = s.post("/auth/verify", json!({}), Some(&token)).await;
    assert_eq!(me["user"]["supporter"]["tier"], "patron");
    assert_eq!(me["user"]["supporter"]["active"], true);
}

#[tokio::test]
async fn apple_music_connection_shows_in_status() {
    let Some(s) = start(None).await else { return };
    use base64::Engine;
    let b64 = base64::engine::general_purpose::URL_SAFE_NO_PAD;
    let payload =
        json!({ "email": "fan@example.com", "exp": chrono::Utc::now().timestamp() + 3600 });
    let dev = format!(
        "{}.{}.sig",
        b64.encode("{}"),
        b64.encode(payload.to_string())
    );
    let (status, body) = s
        .post(
            "/oauth/apple/token",
            json!({ "user_token": "ut", "developer_token": dev }),
            None,
        )
        .await;
    assert_eq!(status, 200, "{body}");
    let token = body["access_token"].as_str().unwrap();

    let (status, st) = s.get("/platforms/status", Some(token)).await;
    assert_eq!(status, 200);
    let apple = st["platforms"]
        .as_array()
        .unwrap()
        .iter()
        .find(|p| p["platform"] == "APPLE_MUSIC")
        .unwrap();
    assert_eq!(apple["connected"], true);

    let (status, _) = s
        .post(
            "/oauth/apple/token",
            json!({ "user_token": "ut", "developer_token": "x.y" }),
            None,
        )
        .await;
    assert_eq!(status, 400);
}

type Ws =
    tokio_tungstenite::WebSocketStream<tokio_tungstenite::MaybeTlsStream<tokio::net::TcpStream>>;

async fn ws_connect(url: &str) -> Ws {
    tokio_tungstenite::connect_async(url).await.unwrap().0
}

async fn ws_send(ws: &mut Ws, v: Value) {
    ws.send(Message::Text(v.to_string().into())).await.unwrap();
}

async fn ws_next(ws: &mut Ws, pred: impl Fn(&Value) -> bool) -> Value {
    let fut = async {
        while let Some(Ok(m)) = ws.next().await {
            if let Message::Text(t) = m {
                let v: Value = serde_json::from_str(&t).unwrap();
                if pred(&v) {
                    return v;
                }
            }
        }
        panic!("socket closed");
    };
    tokio::time::timeout(std::time::Duration::from_secs(3), fut)
        .await
        .expect("timeout")
}

#[tokio::test]
async fn group_speaker_end_to_end() {
    let Some(s) = start(None).await else { return };
    let res = s
        .http
        .post(format!("{}/group/sessions", s.base))
        .send()
        .await
        .unwrap();
    assert_eq!(res.status(), 201);
    let created: Value = res.json().await.unwrap();
    let code = created["code"].as_str().unwrap().to_string();
    let host_token = created["hostToken"].as_str().unwrap();
    assert!(
        created["joinUrl"]
            .as_str()
            .unwrap()
            .ends_with(&format!("/g/{code}"))
    );

    assert_eq!(
        s.get(&format!("/group/sessions/{}", code.to_lowercase()), None)
            .await
            .0,
        200
    );
    assert_eq!(s.get("/group/sessions/ZZZZZZ", None).await.0, 404);
    assert_eq!(s.get("/group/sessions/0000", None).await.0, 400);

    let mut host = ws_connect(&s.ws).await;
    ws_send(
        &mut host,
        json!({ "type": "hello", "code": code, "name": "Host", "hostToken": host_token }),
    )
    .await;
    let welcome = ws_next(&mut host, |m| m["type"] == "welcome").await;
    assert_eq!(welcome["session"]["hostId"], welcome["memberId"]);

    let mut guest = ws_connect(&s.ws).await;
    ws_send(
        &mut guest,
        json!({ "type": "hello", "code": code.to_lowercase(), "name": "Guest" }),
    )
    .await;
    ws_next(&mut guest, |m| m["type"] == "welcome").await;

    ws_send(&mut guest, json!({ "type": "ping", "t0": 12345 })).await;
    let pong = ws_next(&mut guest, |m| m["type"] == "pong").await;
    assert_eq!(pong["t0"], 12345);

    ws_send(&mut guest, json!({ "type": "cmd", "action": "play" })).await;
    let err = ws_next(&mut guest, |m| m["type"] == "error").await;
    assert_eq!(err["code"], "forbidden");

    ws_send(
        &mut host,
        json!({ "type": "queue", "op": "set",
                "tracks": [{ "id": "t1", "title": "One", "artist": "A", "durationMs": 60000, "streamUrl": "https://x.test/1.mp3" }] }),
    )
    .await;
    let prep = ws_next(&mut guest, |m| m["type"] == "prepare").await;
    assert_eq!(prep["track"]["id"], "t1");
    ws_send(&mut host, json!({ "type": "ready", "trackId": "t1" })).await;
    ws_send(&mut guest, json!({ "type": "ready", "trackId": "t1" })).await;
    let playing = ws_next(&mut guest, |m| {
        m["type"] == "state" && m["session"]["playback"]["status"] == "playing"
    })
    .await;
    assert!(
        playing["session"]["playback"]["anchorServerMs"].as_i64() > playing["serverTime"].as_i64()
    );

    // Host drops: the guest sees it marked disconnected.
    host.close(None).await.unwrap();
    ws_next(&mut guest, |m| {
        m["type"] == "state"
            && m["session"]["members"]
                .as_array()
                .unwrap()
                .iter()
                .any(|x| x["connected"] == false)
    })
    .await;
}
