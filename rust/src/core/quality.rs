//! Stream quality choice, ported from `QualitySelector` in Dart.

use super::models::{AudioQuality, StreamConfig, StreamOption, SubscriptionTier};

/// Free listeners get streams up to this bitrate (kbit/s).
pub const FREE_TIER_MAX_KBPS: i32 = 160;
/// A stream URL counts as expired this long before its real expiry.
pub const EXPIRY_BUFFER_MS: i64 = 5 * 60 * 1000;

fn format_priority(format: &str) -> i32 {
    match format {
        "flac" => 0,
        "alac" => 1,
        "mp3" => 2,
        "aac" => 3,
        "mp4" => 4,
        _ => 999,
    }
}

/// Picks the best stream the tier allows: highest bitrate first, then the
/// better format. Free listeners keep streams up to 160 kbit/s, and get the
/// full list when none is that small. Returns `config` unchanged when it
/// lists no streams.
pub fn select_best_stream(config: &StreamConfig, tier: SubscriptionTier) -> StreamConfig {
    if config.streams.is_empty() {
        return config.clone();
    }
    let mut pool: Vec<&StreamOption> = config
        .streams
        .iter()
        .filter(|s| tier == SubscriptionTier::Premium || s.bitrate <= FREE_TIER_MAX_KBPS)
        .collect();
    if pool.is_empty() {
        pool = config.streams.iter().collect();
    }
    // Stable sort, like Dart's List.sort on equal keys in practice.
    pool.sort_by(|a, b| {
        b.bitrate
            .cmp(&a.bitrate)
            .then(format_priority(&a.format).cmp(&format_priority(&b.format)))
    });
    let best = pool[0];
    StreamConfig {
        url: best.url.clone(),
        bitrate: best.bitrate,
        format: best.format.clone(),
        expires_at_ms: config.expires_at_ms,
        streams: config.streams.clone(),
    }
}

pub fn preferred_quality(tier: SubscriptionTier) -> AudioQuality {
    match tier {
        SubscriptionTier::Premium => AudioQuality::Lossless,
        SubscriptionTier::Free => AudioQuality::High,
    }
}

/// One step down the quality ladder; Medium stays Medium.
pub fn next_quality(current: AudioQuality) -> AudioQuality {
    match current {
        AudioQuality::Lossless => AudioQuality::VeryHigh,
        AudioQuality::VeryHigh => AudioQuality::High,
        AudioQuality::High | AudioQuality::Medium => AudioQuality::Medium,
    }
}

pub fn is_expired(config: &StreamConfig, now_ms: i64) -> bool {
    now_ms > config.expires_at_ms - EXPIRY_BUFFER_MS
}

#[cfg(test)]
mod tests {
    use super::*;

    fn opt(bitrate: i32, format: &str) -> StreamOption {
        StreamOption {
            url: format!("{format}-{bitrate}"),
            bitrate,
            format: format.into(),
            mime_type: None,
        }
    }

    fn cfg(streams: Vec<StreamOption>) -> StreamConfig {
        StreamConfig {
            url: "orig".into(),
            bitrate: 0,
            format: "mp3".into(),
            expires_at_ms: 1_000_000,
            streams,
        }
    }

    #[test]
    fn premium_takes_highest_bitrate_then_format() {
        let c = cfg(vec![
            opt(320, "aac"),
            opt(1411, "alac"),
            opt(1411, "flac"),
            opt(128, "mp3"),
        ]);
        let best = select_best_stream(&c, SubscriptionTier::Premium);
        assert_eq!(best.url, "flac-1411");
        assert_eq!(best.streams.len(), 4);
        assert_eq!(best.expires_at_ms, 1_000_000);
    }

    #[test]
    fn free_is_capped_at_160() {
        let c = cfg(vec![opt(320, "mp3"), opt(160, "aac"), opt(128, "mp3")]);
        assert_eq!(
            select_best_stream(&c, SubscriptionTier::Free).url,
            "aac-160"
        );
    }

    #[test]
    fn free_falls_back_to_all_streams() {
        let c = cfg(vec![opt(320, "mp3"), opt(256, "aac")]);
        assert_eq!(
            select_best_stream(&c, SubscriptionTier::Free).url,
            "mp3-320"
        );
    }

    #[test]
    fn no_streams_returns_input() {
        let c = cfg(vec![]);
        assert_eq!(select_best_stream(&c, SubscriptionTier::Free), c);
    }

    #[test]
    fn ladder_and_expiry() {
        assert_eq!(next_quality(AudioQuality::Lossless), AudioQuality::VeryHigh);
        assert_eq!(next_quality(AudioQuality::Medium), AudioQuality::Medium);
        assert_eq!(
            preferred_quality(SubscriptionTier::Free),
            AudioQuality::High
        );
        let c = cfg(vec![]);
        assert!(!is_expired(&c, 1_000_000 - EXPIRY_BUFFER_MS));
        assert!(is_expired(&c, 1_000_000 - EXPIRY_BUFFER_MS + 1));
    }
}
