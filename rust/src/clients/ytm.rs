//! YouTube Music (youtubei v1), same calls as the Dart `YouTubeMusicAdapter`.

use reqwest::Method;
use serde_json::{json, Value};

use super::http::{now_ms, CoreError, CoreResult, Http};
use crate::core::metadata::{
    ytm_playlist_tracks, ytm_playlists, ytm_search, ytm_stream, ytm_suggestions,
};
use crate::core::models::*;

pub const API_BASE: &str = "https://music.youtube.com/youtubei/v1";
const CLIENT_VERSION: &str = "1.20240101.01.00";

pub struct YouTubeMusic {
    http: Http,
    token: String,
    user_agent: String,
}

fn context() -> Value {
    json!({ "client": { "clientName": "WEB_REMIX", "clientVersion": CLIENT_VERSION, "hl": "en", "gl": "US" } })
}

impl YouTubeMusic {
    pub fn new(token: impl Into<String>, user_agent: impl Into<String>) -> Self {
        Self::with_base(API_BASE, token, user_agent)
    }

    pub fn with_base(base: &str, token: impl Into<String>, user_agent: impl Into<String>) -> Self {
        Self {
            http: Http::new(base, "youtube_music"),
            token: token.into(),
            user_agent: user_agent.into(),
        }
    }

    async fn post(&self, endpoint: &str, mut body: Value) -> CoreResult<Value> {
        if self.token.is_empty() {
            return Err(CoreError::NotAuthenticated);
        }
        body["context"] = context();
        let mut req = self
            .http
            .request(Method::POST, &format!("/{endpoint}"))
            .bearer_auth(&self.token)
            .json(&body);
        if !self.user_agent.is_empty() {
            req = req.header(reqwest::header::USER_AGENT, &self.user_agent);
        }
        self.http.send(endpoint, req).await
    }

    pub async fn playlists(&self) -> CoreResult<Vec<Playlist>> {
        let r = self
            .post("browse", json!({ "browseId": "FEmusic_playlists_library" }))
            .await?;
        Ok(ytm_playlists(&r))
    }

    /// The Dart adapter counted the playlists from one listing and left the
    /// other totals at zero; this keeps that.
    pub async fn library_summary(&self) -> CoreResult<LibrarySummary> {
        let p = self.playlists().await?;
        Ok(LibrarySummary {
            platform: Platform::YoutubeMusic,
            total_playlists: p.len() as i64,
            total_tracks: 0,
            total_albums: 0,
            total_artists: 0,
        })
    }

    pub async fn playlist_tracks(&self, playlist_id: &str) -> CoreResult<Vec<Track>> {
        let r = self
            .post("browse", json!({ "browseId": format!("VL{playlist_id}") }))
            .await?;
        Ok(ytm_playlist_tracks(&r))
    }

    pub async fn stream_url(&self, video_id: &str) -> CoreResult<StreamConfig> {
        let r = self.post("player", json!({ "videoId": video_id })).await?;
        ytm_stream(&r, now_ms()).ok_or_else(|| CoreError::Other {
            message: "No suitable audio format found".into(),
        })
    }

    pub async fn search(&self, query: &str, limit: u32) -> CoreResult<Vec<Track>> {
        let r = self.post("search", json!({ "query": query })).await?;
        Ok(ytm_search(&r, limit as usize))
    }

    pub async fn suggestions(&self, query: &str, limit: u32) -> Vec<String> {
        match self.post("search", json!({ "query": query })).await {
            Ok(r) => ytm_suggestions(&r, limit as usize),
            Err(_) => vec![],
        }
    }
}
