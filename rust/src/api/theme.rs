//! Mood detection and adaptive colours.

use crate::core::color;
pub use crate::core::models::{AudioFeatures, ColorPalette, MoodTag};
use crate::core::mood;

#[flutter_rust_bridge::frb(sync)]
pub fn detect_mood(features: Option<AudioFeatures>) -> MoodTag {
    mood::detect(features.as_ref())
}

#[flutter_rust_bridge::frb(sync)]
pub fn detect_all_moods(features: Option<AudioFeatures>) -> Vec<MoodTag> {
    mood::detect_all(features.as_ref())
}

/// Nudges the album palette toward the mood preset; `energy` is 0..1.
#[flutter_rust_bridge::frb(sync)]
pub fn blend_palette(extracted: ColorPalette, mood: MoodTag, energy: f64) -> ColorPalette {
    color::blend(&extracted, mood, energy)
}

#[flutter_rust_bridge::frb(sync)]
pub fn default_palette() -> ColorPalette {
    color::default_palette()
}

#[flutter_rust_bridge::frb(sync)]
pub fn palette_from_ranked(ranked: Vec<u32>) -> ColorPalette {
    color::palette_from(&ranked)
}

#[flutter_rust_bridge::frb(sync)]
pub fn contrast_color(argb: u32) -> u32 {
    color::contrast_color(argb)
}

/// Decodes an encoded image (JPEG, PNG, WebP, GIF) and builds its palette.
/// None when the bytes don't decode.
pub fn palette_from_image(bytes: Vec<u8>) -> Option<ColorPalette> {
    color::palette_from_image(&bytes)
}

/// Ranks the colours of raw RGBA pixels, best first.
pub fn dominant_colors(rgba: Vec<u8>) -> Vec<u32> {
    color::dominant_colors(&rgba)
}
