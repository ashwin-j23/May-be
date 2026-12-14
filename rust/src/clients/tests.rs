use serde_json::json;

use super::apple::AppleMusic;
use super::http::CoreError;
use super::spotify::Spotify;
use super::testserver::serve;
use super::ytm::YouTubeMusic;
use crate::core::models::Platform;

fn track(id: &str) -> serde_json::Value {
    json!({ "id": id, "name": format!("Song {id}"), "duration_ms": 1000,
            "artists": [{ "id": "a1", "name": "Artist" }],
            "album": { "id": "al1", "name": "Album", "images": [{ "url": "https://x/c.jpg" }], "release_date": "2020-01-02" } })
}

#[tokio::test]
async fn spotify_summary_and_paging() {
    let srv = serve(vec![
        (
            "/me/playlists",
            200,
            json!({ "total": 4, "items": [] }).to_string(),
        ),
        ("/me/tracks", 200, json!({ "total": 10 }).to_string()),
        ("/me/albums", 200, json!({ "total": 2 }).to_string()),
        (
            "/me/following",
            200,
            json!({ "artists": { "total": 7, "items": [] } }).to_string(),
        ),
        (
            "/playlists/p1/tracks",
            200,
            json!({ "items": [{ "track": track("t1") }, { "track": null }], "next": null })
                .to_string(),
        ),
    ])
    .await;
    let sp = Spotify::with_bases(&srv.base, &srv.base, "tok", "Android");
    let s = sp.library_summary().await.unwrap();
    assert_eq!(
        (
            s.total_playlists,
            s.total_tracks,
            s.total_albums,
            s.total_artists
        ),
        (4, 10, 2, 7)
    );
    let t = sp.playlist_tracks("p1").await.unwrap();
    assert_eq!(t.len(), 1);
    assert_eq!(t[0].source_id, "t1");
    let seen = srv.seen.lock().unwrap();
    assert_eq!(seen[0].header("authorization"), Some("Bearer tok"));
    assert!(seen[0].target.contains("limit=1"));
    assert!(seen[3].target.contains("type=artist"));
}

#[tokio::test]
async fn spotify_stream_prefers_spclient_then_falls_back() {
    let srv = serve(vec![(
        "/playback/v1/track/abc",
        200,
        json!({ "cdn_urls": ["https://cdn/1.mp3"] }).to_string(),
    )])
    .await;
    let sp = Spotify::with_bases(&srv.base, &srv.base, "tok", "iOS");
    let c = sp.stream_url("abc").await.unwrap();
    assert_eq!(c.url, "https://cdn/1.mp3");
    assert_eq!(
        srv.seen.lock().unwrap()[0].header("app-platform"),
        Some("iOS")
    );

    let srv = serve(vec![(
        "/tracks/zzz",
        200,
        json!({ "external_urls": { "spotify": "https://open/zzz" } }).to_string(),
    )])
    .await;
    let sp = Spotify::with_bases(&srv.base, &srv.base, "tok", "iOS");
    assert_eq!(sp.stream_url("zzz").await.unwrap().url, "https://open/zzz");
}

#[tokio::test]
async fn spotify_errors_map() {
    let srv = serve(vec![
        ("/search", 401, "{}".into()),
        ("/me/tracks", 500, "{}".into()),
    ])
    .await;
    let sp = Spotify::with_bases(&srv.base, &srv.base, "tok", "iOS");
    assert_eq!(
        sp.search("q", 5, 0).await.unwrap_err(),
        CoreError::NotAuthenticated
    );
    assert!(matches!(
        sp.saved_tracks(5, 0).await.unwrap_err(),
        CoreError::Http { status: 500, .. }
    ));
    assert!(sp.suggestions("q", 5).await.is_empty());
    assert!(sp.audio_features("x").await.is_none());
    assert_eq!(
        Spotify::new("", "iOS").playlists(1, 0).await.unwrap_err(),
        CoreError::NotAuthenticated
    );
}

#[tokio::test]
async fn ytm_posts_context_and_parses() {
    let player = json!({ "streamingData": { "adaptiveFormats": [
        { "mimeType": "audio/mp4; codecs=\"mp4a\"", "audioQuality": "AUDIO_QUALITY_MEDIUM", "bitrate": 130000, "url": "https://a/1" },
        { "mimeType": "video/mp4", "bitrate": 900000, "url": "https://v/1" }
    ] } });
    let srv = serve(vec![
        ("/player", 200, player.to_string()),
        ("/search", 200, json!({}).to_string()),
    ])
    .await;
    let y = YouTubeMusic::with_base(&srv.base, "tok", "UA/1");
    let c = y.stream_url("vid").await.unwrap();
    assert_eq!(
        (c.url.as_str(), c.bitrate, c.format.as_str()),
        ("https://a/1", 130, "mp4")
    );
    assert!(y.search("x", 5).await.unwrap().is_empty());
    let seen = srv.seen.lock().unwrap();
    let body: serde_json::Value = serde_json::from_str(&seen[0].body).unwrap();
    assert_eq!(body["videoId"], "vid");
    assert_eq!(body["context"]["client"]["clientName"], "WEB_REMIX");
    assert_eq!(seen[0].header("user-agent"), Some("UA/1"));
    assert_eq!(seen[0].method, "POST");
}

#[tokio::test]
async fn apple_sends_both_tokens() {
    let song = json!({ "id": "s1", "attributes": { "name": "Song", "artistName": "Art", "albumName": "Alb",
                        "artwork": { "url": "https://a/{w}x{h}.jpg" }, "durationInMillis": 5000, "genreNames": ["Pop"] } });
    let srv = serve(vec![
        (
            "/catalog/us/search",
            200,
            json!({ "results": { "songs": { "data": [song] } } }).to_string(),
        ),
        (
            "/me/library/playlists",
            200,
            json!({ "data": [{ "id": "p1", "attributes": { "name": "Mine", "trackCount": 3 } }] })
                .to_string(),
        ),
    ])
    .await;
    let a = AppleMusic::with_base(&srv.base, "dev", Some("user".into()));
    let t = a.search("q", 10, 0).await.unwrap();
    assert_eq!(t[0].album.cover_url, "https://a/300x300.jpg");
    assert_eq!(t[0].platform, Platform::AppleMusic);
    assert_eq!(a.suggestions("q", 5).await, vec!["Song".to_string()]);
    assert_eq!(a.library_summary().await.unwrap().total_playlists, 1);
    assert!(a
        .stream_url("s1")
        .unwrap()
        .url
        .starts_with("applemusic://s1"));
    let seen = srv.seen.lock().unwrap();
    assert_eq!(seen[0].header("authorization"), Some("Bearer dev"));
    assert_eq!(seen[0].header("music-user-token"), Some("user"));
    assert!(seen[0].target.contains("term=q"));
}

#[tokio::test]
async fn rate_limit_reply_is_reported() {
    let srv = serve(vec![("/me/albums", 429, "{}".into())]).await;
    let sp = Spotify::with_bases(&srv.base, &srv.base, "tok", "iOS");
    assert!(matches!(
        sp.saved_albums(1, 0).await.unwrap_err(),
        CoreError::RateLimited { .. }
    ));
}
