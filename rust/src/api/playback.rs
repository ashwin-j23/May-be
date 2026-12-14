//! Stream quality choice.

use crate::core::models::{AudioQuality, StreamConfig, SubscriptionTier};
use crate::core::quality;

pub use crate::core::models::StreamOption;

#[flutter_rust_bridge::frb(sync)]
pub fn select_best_stream(config: StreamConfig, tier: SubscriptionTier) -> StreamConfig {
    quality::select_best_stream(&config, tier)
}

#[flutter_rust_bridge::frb(sync)]
pub fn preferred_quality(tier: SubscriptionTier) -> AudioQuality {
    quality::preferred_quality(tier)
}

#[flutter_rust_bridge::frb(sync)]
pub fn next_quality(current: AudioQuality) -> AudioQuality {
    quality::next_quality(current)
}

#[flutter_rust_bridge::frb(sync)]
pub fn is_stream_expired(config: StreamConfig, now_ms: i64) -> bool {
    quality::is_expired(&config, now_ms)
}
