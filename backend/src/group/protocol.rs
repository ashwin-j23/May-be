//! Group Speaker wire protocol (JSON over WebSocket), ported from protocol.ts.

use serde::{Deserialize, Serialize};
use serde_json::Number;

/// Characters used in join codes. No 0/O, 1/I/L to avoid misreading.
pub const CODE_ALPHABET: &str = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
pub const CODE_LENGTH: usize = 6;
pub const MAX_MEMBERS: usize = 16;
pub const MAX_QUEUE: usize = 200;
/// Big enough for a full queue (200 tracks with long signed URLs).
pub const MAX_MESSAGE_BYTES: usize = 640 * 1024;
const MAX_TRACK_MS: i64 = 6 * 60 * 60 * 1000;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum SpeakerRole {
    Stereo,
    Left,
    Right,
    Center,
    Bass,
    Muted,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GroupTrack {
    pub id: String,
    pub title: String,
    #[serde(default)]
    pub artist: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub art_url: Option<String>,
    pub duration_ms: i64,
    pub stream_url: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub platform: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Resume {
    pub member_id: String,
    pub resume_token: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum CmdAction {
    Play,
    Pause,
    Seek,
    Next,
    Prev,
    Jump,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum QueueOp {
    Set,
    Add,
    Remove,
    Move,
}

fn default_device() -> String {
    "phone".into()
}

#[derive(Debug, Clone, Deserialize)]
#[serde(
    tag = "type",
    rename_all = "camelCase",
    rename_all_fields = "camelCase"
)]
pub enum ClientMessage {
    Hello {
        code: String,
        name: String,
        #[serde(default = "default_device")]
        device: String,
        host_token: Option<String>,
        resume: Option<Resume>,
    },
    Ping {
        t0: Number,
    },
    Ready {
        track_id: String,
    },
    Report {
        error_ms: f64,
        rtt_ms: f64,
    },
    #[serde(rename = "self")]
    SelfLatency {
        latency_ms: i64,
    },
    Leave,
    // Host-only messages below.
    Cmd {
        action: CmdAction,
        position_ms: Option<i64>,
        index: Option<usize>,
    },
    Queue {
        op: QueueOp,
        tracks: Option<Vec<GroupTrack>>,
        index: Option<usize>,
        to: Option<usize>,
    },
    Member {
        member_id: String,
        role: Option<SpeakerRole>,
        volume: Option<f64>,
        zone: Option<String>,
    },
    AutoArrange,
    Zone {
        name: String,
        volume: f64,
        delay_ms: i64,
    },
    Kick {
        member_id: String,
    },
    TransferHost {
        member_id: String,
    },
}

impl ClientMessage {
    pub fn is_host_only(&self) -> bool {
        matches!(
            self,
            Self::Cmd { .. }
                | Self::Queue { .. }
                | Self::Member { .. }
                | Self::AutoArrange
                | Self::Zone { .. }
                | Self::Kick { .. }
                | Self::TransferHost { .. }
        )
    }

    /// Parses and validates one message, upper-casing the join code.
    pub fn parse(raw: &str) -> Result<Self, String> {
        let mut msg: Self = serde_json::from_str(raw).map_err(|e| e.to_string())?;
        msg.validate()?;
        if let Self::Hello { code, .. } = &mut msg {
            *code = code.to_uppercase();
        }
        Ok(msg)
    }

    fn validate(&self) -> Result<(), String> {
        fn len(field: &str, v: &str, min: usize, max: usize) -> Result<(), String> {
            let n = v.chars().count();
            if n < min || n > max {
                Err(format!("{field} must be {min}-{max} characters"))
            } else {
                Ok(())
            }
        }
        fn unit(field: &str, v: f64) -> Result<(), String> {
            if (0.0..=1.0).contains(&v) {
                Ok(())
            } else {
                Err(format!("{field} must be between 0 and 1"))
            }
        }
        match self {
            Self::Hello {
                code,
                name,
                device,
                host_token,
                resume,
            } => {
                if code.chars().count() != CODE_LENGTH {
                    return Err(format!("code must be {CODE_LENGTH} characters"));
                }
                len("name", name, 1, 40)?;
                len("device", device, 0, 60)?;
                if let Some(t) = host_token {
                    len("hostToken", t, 0, 100)?;
                }
                if let Some(r) = resume {
                    len("memberId", &r.member_id, 0, 60)?;
                    len("resumeToken", &r.resume_token, 0, 100)?;
                }
                Ok(())
            }
            Self::Ping { .. } | Self::Leave | Self::AutoArrange => Ok(()),
            Self::Ready { track_id } => len("trackId", track_id, 0, 200),
            Self::Report { error_ms, rtt_ms } => {
                if !error_ms.is_finite() || !rtt_ms.is_finite() || *rtt_ms < 0.0 {
                    Err("invalid report".into())
                } else {
                    Ok(())
                }
            }
            Self::SelfLatency { latency_ms } => {
                if (-500..=1000).contains(latency_ms) {
                    Ok(())
                } else {
                    Err("latencyMs out of range".into())
                }
            }
            Self::Cmd { position_ms, .. } => match position_ms {
                Some(p) if *p < 0 => Err("positionMs must be >= 0".into()),
                _ => Ok(()),
            },
            Self::Queue { tracks, .. } => {
                if let Some(ts) = tracks {
                    if ts.len() > MAX_QUEUE {
                        return Err("too many tracks".into());
                    }
                    ts.iter().try_for_each(validate_track)?;
                }
                Ok(())
            }
            Self::Member {
                member_id,
                volume,
                zone,
                ..
            } => {
                len("memberId", member_id, 0, 60)?;
                if let Some(v) = volume {
                    unit("volume", *v)?;
                }
                if let Some(z) = zone {
                    len("zone", z, 0, 30)?;
                }
                Ok(())
            }
            Self::Zone {
                name,
                volume,
                delay_ms,
            } => {
                len("name", name, 1, 30)?;
                unit("volume", *volume)?;
                if (0..=500).contains(delay_ms) {
                    Ok(())
                } else {
                    Err("delayMs out of range".into())
                }
            }
            Self::Kick { member_id } | Self::TransferHost { member_id } => {
                len("memberId", member_id, 0, 60)
            }
        }
    }
}

pub fn validate_track(t: &GroupTrack) -> Result<(), String> {
    let n = t.id.chars().count();
    if n == 0 || n > 200 {
        return Err("track id must be 1-200 characters".into());
    }
    if t.title.chars().count() > 300 || t.artist.chars().count() > 300 {
        return Err("track title/artist too long".into());
    }
    if t.art_url.as_ref().is_some_and(|u| u.len() > 2048) {
        return Err("artUrl too long".into());
    }
    if t.duration_ms <= 0 || t.duration_ms > MAX_TRACK_MS {
        return Err("durationMs out of range".into());
    }
    if t.platform.as_ref().is_some_and(|p| p.chars().count() > 40) {
        return Err("platform too long".into());
    }
    let u = &t.stream_url;
    let host_ok = u
        .strip_prefix("https://")
        .and_then(|rest| rest.split(['/', '?', '#']).next())
        .is_some_and(|h| !h.is_empty() && !h.contains(char::is_whitespace));
    if u.len() > 2048 || !host_ok {
        return Err("stream URL must use https".into());
    }
    Ok(())
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum PlaybackStatus {
    Idle,
    Preparing,
    Playing,
    Paused,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PlaybackSnapshot {
    pub status: PlaybackStatus,
    pub track_index: usize,
    /// Track position at `anchor_server_ms`.
    pub position_ms: i64,
    /// Server time when the track is at `position_ms`.
    pub anchor_server_ms: i64,
    pub playing: bool,
    /// Bumped on every change, so clients can drop stale updates.
    pub epoch: u64,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct MemberSnapshot {
    pub id: String,
    pub name: String,
    pub device: String,
    pub role: SpeakerRole,
    pub volume: f64,
    pub zone: String,
    pub latency_ms: i64,
    pub is_host: bool,
    pub connected: bool,
    pub loaded_track_id: Option<String>,
    pub sync_error_ms: Option<i64>,
    pub rtt_ms: Option<i64>,
    pub joined_at: i64,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ZoneSnapshot {
    pub name: String,
    pub volume: f64,
    pub delay_ms: i64,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SessionSnapshot {
    pub code: String,
    pub host_id: Option<String>,
    pub queue: Vec<GroupTrack>,
    pub playback: PlaybackSnapshot,
    pub members: Vec<MemberSnapshot>,
    pub zones: Vec<ZoneSnapshot>,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(
    tag = "type",
    rename_all = "camelCase",
    rename_all_fields = "camelCase"
)]
pub enum ServerMessage {
    Welcome {
        member_id: String,
        resume_token: String,
        server_time: i64,
        session: SessionSnapshot,
    },
    Pong {
        t0: Number,
        ts: i64,
    },
    State {
        server_time: i64,
        session: SessionSnapshot,
    },
    Prepare {
        epoch: u64,
        track: GroupTrack,
    },
    Error {
        code: String,
        message: String,
    },
    Kicked,
    Ended,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn track(url: &str) -> String {
        format!(
            r#"{{"type":"queue","op":"set","tracks":[{{"id":"a","title":"A","durationMs":1000,"streamUrl":"{url}"}}]}}"#
        )
    }

    #[test]
    fn rejects_non_https_stream_urls() {
        assert!(ClientMessage::parse(&track("http://10.0.0.1/x")).is_err());
        assert!(ClientMessage::parse(&track("https://")).is_err());
        assert!(ClientMessage::parse(&track("https://cdn.example.com/a.mp3")).is_ok());
    }

    #[test]
    fn hello_uppercases_code_and_defaults_device() {
        match ClientMessage::parse(r#"{"type":"hello","code":"abcdef","name":"Me"}"#).unwrap() {
            ClientMessage::Hello { code, device, .. } => {
                assert_eq!(code, "ABCDEF");
                assert_eq!(device, "phone");
            }
            _ => panic!(),
        }
    }

    #[test]
    fn self_message_uses_reserved_word() {
        assert!(matches!(
            ClientMessage::parse(r#"{"type":"self","latencyMs":40}"#).unwrap(),
            ClientMessage::SelfLatency { latency_ms: 40 }
        ));
        assert!(ClientMessage::parse(r#"{"type":"self","latencyMs":4000}"#).is_err());
    }

    #[test]
    fn server_messages_match_ts_shape() {
        let v = serde_json::to_value(ServerMessage::Pong {
            t0: 42.into(),
            ts: 7,
        })
        .unwrap();
        assert_eq!(v, serde_json::json!({ "type": "pong", "t0": 42, "ts": 7 }));
        let v = serde_json::to_value(ServerMessage::Kicked).unwrap();
        assert_eq!(v, serde_json::json!({ "type": "kicked" }));
    }
}
