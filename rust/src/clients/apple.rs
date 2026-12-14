//! Apple Music API, same calls as the Dart `AppleMusicAdapter`. Playback
//! itself goes through MusicKit, so the stream "URL" is an applemusic://
//! reference.

use reqwest::Method;
use serde_json::Value;

use super::http::{now_ms, CoreError, CoreResult, Http};
use crate::core::metadata::{apple_album, apple_data, apple_playlist, apple_song};
use crate::core::models::*;

pub const API_BASE: &str = "https://api.music.apple.com/v1";

pub struct AppleMusic {
    http: Http,
    developer_token: String,
    user_token: Option<String>,
}

impl AppleMusic {
    pub fn new(developer_token: impl Into<String>, user_token: Option<String>) -> Self {
        Self::with_base(API_BASE, developer_token, user_token)
    }

    pub fn with_base(
        base: &str,
        developer_token: impl Into<String>,
        user_token: Option<String>,
    ) -> Self {
        Self {
            http: Http::new(base, "apple_music"),
            developer_token: developer_token.into(),
            user_token: user_token.filter(|t| !t.is_empty()),
        }
    }

    async fn get(&self, endpoint: &str, path: &str, query: &[(&str, String)]) -> CoreResult<Value> {
        if self.developer_token.is_empty() {
            return Err(CoreError::Other {
                message: "Developer token not set".into(),
            });
        }
        let mut req = self
            .http
            .request(Method::GET, path)
            .bearer_auth(&self.developer_token)
            .query(query);
        if let Some(u) = &self.user_token {
            req = req.header("Music-User-Token", u);
        }
        self.http.send(endpoint, req).await
    }

    fn page(limit: u32, offset: u32) -> Vec<(&'static str, String)> {
        vec![("limit", limit.to_string()), ("offset", offset.to_string())]
    }

    pub async fn playlists(&self, limit: u32, offset: u32) -> CoreResult<Vec<Playlist>> {
        let r = self
            .get(
                "library/playlists",
                "/me/library/playlists",
                &Self::page(limit, offset),
            )
            .await?;
        Ok(apple_data(&r).iter().filter_map(apple_playlist).collect())
    }

    /// Counts one page of playlists; zeros on failure, as before.
    pub async fn library_summary(&self) -> CoreResult<LibrarySummary> {
        if self.developer_token.is_empty() {
            return Err(CoreError::Other {
                message: "Developer token not set".into(),
            });
        }
        let n = self
            .playlists(1, 0)
            .await
            .map(|p| p.len() as i64)
            .unwrap_or(0);
        Ok(LibrarySummary {
            platform: Platform::AppleMusic,
            total_playlists: n,
            total_tracks: 0,
            total_albums: 0,
            total_artists: 0,
        })
    }

    pub async fn playlist_tracks(&self, playlist_id: &str) -> CoreResult<Vec<Track>> {
        let r = self
            .get(
                "library/playlists/tracks",
                &format!("/me/library/playlists/{playlist_id}/tracks"),
                &[("limit", "100".into())],
            )
            .await?;
        Ok(apple_data(&r).iter().filter_map(apple_song).collect())
    }

    pub async fn saved_tracks(&self, limit: u32, offset: u32) -> CoreResult<Vec<Track>> {
        let r = self
            .get(
                "library/songs",
                "/me/library/songs",
                &Self::page(limit, offset),
            )
            .await?;
        Ok(apple_data(&r).iter().filter_map(apple_song).collect())
    }

    pub async fn saved_albums(&self, limit: u32, offset: u32) -> CoreResult<Vec<Album>> {
        let r = self
            .get(
                "library/albums",
                "/me/library/albums",
                &Self::page(limit, offset),
            )
            .await?;
        Ok(apple_data(&r).iter().filter_map(apple_album).collect())
    }

    pub fn stream_url(&self, source_id: &str) -> CoreResult<StreamConfig> {
        if self.developer_token.is_empty() {
            return Err(CoreError::Other {
                message: "Developer token not set".into(),
            });
        }
        Ok(StreamConfig {
            url: format!("applemusic://{source_id}"),
            bitrate: 256,
            format: "aac".into(),
            expires_at_ms: now_ms() + 6 * 3_600_000,
            streams: vec![],
        })
    }

    fn songs(r: &Value) -> &[Value] {
        r.pointer("/results/songs/data")
            .and_then(Value::as_array)
            .map(Vec::as_slice)
            .unwrap_or(&[])
    }

    pub async fn search(&self, query: &str, limit: u32, offset: u32) -> CoreResult<Vec<Track>> {
        let mut q = Self::page(limit, offset);
        q.push(("term", query.into()));
        q.push(("types", "songs".into()));
        let r = self.get("catalog/search", "/catalog/us/search", &q).await?;
        Ok(Self::songs(&r).iter().filter_map(apple_song).collect())
    }

    pub async fn suggestions(&self, query: &str, limit: u32) -> Vec<String> {
        let q = [
            ("term", query.to_string()),
            ("types", "songs".into()),
            ("limit", limit.to_string()),
        ];
        match self.get("catalog/search", "/catalog/us/search", &q).await {
            Ok(r) => Self::songs(&r)
                .iter()
                .filter_map(|s| s.pointer("/attributes/name").and_then(Value::as_str))
                .filter(|n| !n.is_empty())
                .map(str::to_string)
                .collect(),
            Err(_) => vec![],
        }
    }
}
