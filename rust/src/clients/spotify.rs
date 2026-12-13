//! Spotify Web API, same calls as the Dart `SpotifyAdapter`.

use reqwest::Method;
use serde_json::Value;

use super::http::{now_ms, CoreError, CoreResult, Http};
use crate::core::metadata::{
    spotify_album, spotify_artist, spotify_audio_features, spotify_playlist, spotify_track,
};
use crate::core::models::*;

pub const API_BASE: &str = "https://api.spotify.com/v1";
pub const SPCLIENT_BASE: &str = "https://spclient.wg.spotify.com";

pub struct Spotify {
    http: Http,
    spclient: String,
    token: String,
    /// Sent as App-Platform to spclient (Android, iOS, ...).
    app_platform: String,
}

fn total(v: &Value, path: &[&str]) -> i64 {
    path.iter()
        .try_fold(v, |acc, k| acc.get(k))
        .and_then(Value::as_i64)
        .unwrap_or(0)
}

fn items(v: &Value) -> &[Value] {
    v.get("items")
        .and_then(Value::as_array)
        .map(Vec::as_slice)
        .unwrap_or(&[])
}

impl Spotify {
    pub fn new(token: impl Into<String>, app_platform: impl Into<String>) -> Self {
        Self::with_bases(API_BASE, SPCLIENT_BASE, token, app_platform)
    }

    pub fn with_bases(
        api: &str,
        spclient: &str,
        token: impl Into<String>,
        app_platform: impl Into<String>,
    ) -> Self {
        Self {
            http: Http::new(api, "spotify"),
            spclient: spclient.trim_end_matches('/').to_string(),
            token: token.into(),
            app_platform: app_platform.into(),
        }
    }

    async fn get(&self, endpoint: &str, path: &str, query: &[(&str, String)]) -> CoreResult<Value> {
        if self.token.is_empty() {
            return Err(CoreError::NotAuthenticated);
        }
        let req = self
            .http
            .request(Method::GET, path)
            .bearer_auth(&self.token)
            .query(query);
        self.http.send(endpoint, req).await
    }

    pub async fn library_summary(&self) -> CoreResult<LibrarySummary> {
        let one = || vec![("limit", "1".to_string())];
        let p = self.get("me/playlists", "/me/playlists", &one()).await?;
        let t = self.get("me/tracks", "/me/tracks", &one()).await?;
        let a = self.get("me/albums", "/me/albums", &one()).await?;
        let mut q = one();
        q.push(("type", "artist".into()));
        let f = self.get("me/following", "/me/following", &q).await?;
        Ok(LibrarySummary {
            platform: Platform::Spotify,
            total_playlists: total(&p, &["total"]),
            total_tracks: total(&t, &["total"]),
            total_albums: total(&a, &["total"]),
            total_artists: total(&f, &["artists", "total"]),
        })
    }

    pub async fn playlists(&self, limit: u32, offset: u32) -> CoreResult<Vec<Playlist>> {
        let r = self
            .get(
                "me/playlists",
                "/me/playlists",
                &[("limit", limit.to_string()), ("offset", offset.to_string())],
            )
            .await?;
        Ok(items(&r).iter().filter_map(spotify_playlist).collect())
    }

    pub async fn playlist_tracks(&self, playlist_id: &str) -> CoreResult<Vec<Track>> {
        let mut out = Vec::new();
        let mut offset = 0;
        loop {
            let r = self
                .get(
                    "playlists/tracks",
                    &format!("/playlists/{playlist_id}/tracks"),
                    &[("limit", "100".into()), ("offset", offset.to_string())],
                )
                .await?;
            out.extend(
                items(&r)
                    .iter()
                    .filter_map(|it| it.get("track"))
                    .filter_map(spotify_track),
            );
            if r.get("next").is_none_or(Value::is_null) || items(&r).is_empty() {
                break;
            }
            offset += 100;
        }
        Ok(out)
    }

    pub async fn saved_tracks(&self, limit: u32, offset: u32) -> CoreResult<Vec<Track>> {
        let r = self
            .get(
                "me/tracks",
                "/me/tracks",
                &[("limit", limit.to_string()), ("offset", offset.to_string())],
            )
            .await?;
        Ok(items(&r)
            .iter()
            .filter_map(|it| it.get("track"))
            .filter_map(spotify_track)
            .collect())
    }

    pub async fn saved_albums(&self, limit: u32, offset: u32) -> CoreResult<Vec<Album>> {
        let r = self
            .get(
                "me/albums",
                "/me/albums",
                &[("limit", limit.to_string()), ("offset", offset.to_string())],
            )
            .await?;
        Ok(items(&r)
            .iter()
            .filter_map(|it| it.get("album"))
            .filter_map(spotify_album)
            .collect())
    }

    pub async fn followed_artists(&self, limit: u32, offset: u32) -> CoreResult<Vec<Artist>> {
        let mut q = vec![("type", "artist".to_string()), ("limit", limit.to_string())];
        if offset > 0 {
            q.push(("after", format!("offset_{offset}")));
        }
        let r = self.get("me/following", "/me/following", &q).await?;
        let artists = r
            .pointer("/artists/items")
            .and_then(Value::as_array)
            .map(Vec::as_slice)
            .unwrap_or(&[]);
        Ok(artists.iter().map(|a| spotify_artist(a, true)).collect())
    }

    /// spclient CDN URL first; the Web API's external URL as a fallback.
    pub async fn stream_url(&self, source_id: &str) -> CoreResult<StreamConfig> {
        if self.token.is_empty() {
            return Err(CoreError::NotAuthenticated);
        }
        let expires = now_ms() + 3_600_000;
        let req = self
            .http
            .request(
                Method::GET,
                &format!("{}/playback/v1/track/{source_id}?format=mp3", self.spclient),
            )
            .bearer_auth(&self.token)
            .header("App-Platform", &self.app_platform);
        if let Ok(r) = self.http.send("spclient", req).await {
            if let Some(url) = r.pointer("/cdn_urls/0").and_then(Value::as_str) {
                return Ok(StreamConfig {
                    url: url.into(),
                    bitrate: 320,
                    format: "mp3".into(),
                    expires_at_ms: expires,
                    streams: vec![],
                });
            }
        }
        let r = self
            .get("tracks", &format!("/tracks/{source_id}"), &[])
            .await?;
        let url = r
            .pointer("/external_urls/spotify")
            .and_then(Value::as_str)
            .map(str::to_string)
            .unwrap_or_else(|| format!("https://open.spotify.com/track/{source_id}"));
        Ok(StreamConfig {
            url,
            bitrate: 320,
            format: "mp3".into(),
            expires_at_ms: expires,
            streams: vec![],
        })
    }

    /// None on any failure, as the Dart adapter did.
    pub async fn audio_features(&self, track_id: &str) -> Option<AudioFeatures> {
        let r = self
            .get(
                "audio-features",
                &format!("/audio-features/{track_id}"),
                &[],
            )
            .await
            .ok()?;
        spotify_audio_features(&r)
    }

    pub async fn search(&self, query: &str, limit: u32, offset: u32) -> CoreResult<Vec<Track>> {
        let r = self
            .get(
                "search",
                "/search",
                &[
                    ("q", query.into()),
                    ("type", "track".into()),
                    ("limit", limit.to_string()),
                    ("offset", offset.to_string()),
                ],
            )
            .await?;
        let it = r
            .pointer("/tracks/items")
            .and_then(Value::as_array)
            .map(Vec::as_slice)
            .unwrap_or(&[]);
        Ok(it.iter().filter_map(spotify_track).collect())
    }

    /// Empty on any failure.
    pub async fn suggestions(&self, query: &str, limit: u32) -> Vec<String> {
        let Ok(r) = self
            .get(
                "search",
                "/search",
                &[
                    ("q", query.into()),
                    ("type", "track".into()),
                    ("limit", limit.to_string()),
                ],
            )
            .await
        else {
            return vec![];
        };
        r.pointer("/tracks/items")
            .and_then(Value::as_array)
            .map(|a| {
                a.iter()
                    .filter_map(|t| t.get("name").and_then(Value::as_str).map(str::to_string))
                    .collect()
            })
            .unwrap_or_default()
    }

    pub async fn recently_played(&self) -> CoreResult<Vec<Track>> {
        let r = self
            .get(
                "recently-played",
                "/me/player/recently-played",
                &[("limit", "20".into())],
            )
            .await?;
        Ok(items(&r)
            .iter()
            .filter_map(|it| it.get("track"))
            .filter_map(spotify_track)
            .collect())
    }

    pub async fn recommendations(&self) -> CoreResult<Vec<Track>> {
        let r = self
            .get(
                "recommendations",
                "/recommendations",
                &[("limit", "20".into()), ("seed_genres", "pop".into())],
            )
            .await?;
        let t = r
            .get("tracks")
            .and_then(Value::as_array)
            .map(Vec::as_slice)
            .unwrap_or(&[]);
        Ok(t.iter().filter_map(spotify_track).collect())
    }
}
