//! Plain data shared with Dart. Timestamps are Unix milliseconds; colours
//! are 0xAARRGGBB, the same layout as Flutter's `Color.value`.

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum Platform {
    Spotify,
    YoutubeMusic,
    AppleMusic,
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum AudioFormat {
    Mp3,
    Aac,
    Mp4,
    Flac,
    Alac,
    Unknown,
}

impl AudioFormat {
    /// The lower-case name Dart uses (`AudioFormat.mp3.name`).
    pub fn name(self) -> &'static str {
        match self {
            Self::Mp3 => "mp3",
            Self::Aac => "aac",
            Self::Mp4 => "mp4",
            Self::Flac => "flac",
            Self::Alac => "alac",
            Self::Unknown => "unknown",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum AudioQuality {
    Lossless,
    VeryHigh,
    High,
    Medium,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum SubscriptionTier {
    Free,
    Premium,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum MoodTag {
    Happy,
    Sad,
    Energetic,
    Calm,
    Dark,
    Romantic,
    Chill,
}

#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct AudioFeatures {
    pub danceability: f64,
    pub energy: f64,
    pub valence: f64,
    pub acousticness: f64,
    pub tempo: f64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Artist {
    pub id: String,
    pub source_id: String,
    pub platform: Platform,
    pub name: String,
    pub image_url: Option<String>,
    pub genres: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Album {
    pub id: String,
    pub source_id: String,
    pub platform: Platform,
    pub title: String,
    pub cover_url: String,
    /// None when the service gave no (parsable) date.
    pub release_date_ms: Option<i64>,
    pub tracks: Vec<Track>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Track {
    /// A fresh local id (uuid v4), like the Dart normaliser made.
    pub id: String,
    pub source_id: String,
    pub platform: Platform,
    pub title: String,
    pub artists: Vec<Artist>,
    pub album: Album,
    pub duration_ms: i64,
    pub genres: Vec<String>,
    pub bitrate: i32,
    pub format: AudioFormat,
    pub stream_url: Option<String>,
    pub audio_features: Option<AudioFeatures>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Playlist {
    pub id: String,
    pub source_id: String,
    pub platform: Platform,
    pub name: String,
    pub description: Option<String>,
    pub cover_url: String,
    pub track_count: i64,
    pub is_owner: bool,
    pub collaborative: bool,
    pub last_modified_ms: Option<i64>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct LibrarySummary {
    pub platform: Platform,
    pub total_playlists: i64,
    pub total_tracks: i64,
    pub total_albums: i64,
    pub total_artists: i64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct StreamOption {
    pub url: String,
    /// kbit/s
    pub bitrate: i32,
    pub format: String,
    pub mime_type: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct StreamConfig {
    pub url: String,
    pub bitrate: i32,
    pub format: String,
    pub expires_at_ms: i64,
    pub streams: Vec<StreamOption>,
}

/// Five colour roles, each 0xAARRGGBB.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct ColorPalette {
    pub primary: u32,
    pub secondary: u32,
    pub accent: u32,
    pub background: u32,
    pub surface: u32,
}

pub const PLACEHOLDER_COVER: &str = "https://via.placeholder.com/300";
