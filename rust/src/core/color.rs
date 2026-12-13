//! Colour maths for adaptive theming: album-art palette extraction and
//! blending with mood presets. HSL and luminance match Flutter's
//! `HSLColor` and `Color.computeLuminance` so results line up with the UI.

use std::collections::HashMap;

use super::models::{ColorPalette, MoodTag};

const MAX_COLORS: usize = 5;
const QUANTIZATION: u32 = 16;
pub const MAX_IMAGE_SIZE: u32 = 160;

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Hsl {
    pub alpha: f64,
    pub hue: f64,
    pub saturation: f64,
    pub lightness: f64,
}

fn channels(argb: u32) -> (f64, f64, f64, f64) {
    (
        ((argb >> 24) & 0xFF) as f64 / 255.0,
        ((argb >> 16) & 0xFF) as f64 / 255.0,
        ((argb >> 8) & 0xFF) as f64 / 255.0,
        (argb & 0xFF) as f64 / 255.0,
    )
}

impl Hsl {
    pub fn from_argb(argb: u32) -> Self {
        let (alpha, r, g, b) = channels(argb);
        let max = r.max(g).max(b);
        let min = r.min(g).min(b);
        let delta = max - min;
        let mut hue = if max == 0.0 {
            0.0
        } else if max == r {
            60.0 * ((g - b) / delta).rem_euclid(6.0)
        } else if max == g {
            60.0 * ((b - r) / delta + 2.0)
        } else {
            60.0 * ((r - g) / delta + 4.0)
        };
        if hue.is_nan() {
            hue = 0.0;
        }
        let lightness = (max + min) / 2.0;
        let saturation = if lightness == 1.0 {
            0.0
        } else {
            (delta / (1.0 - (2.0 * lightness - 1.0).abs())).clamp(0.0, 1.0)
        };
        let saturation = if saturation.is_nan() { 0.0 } else { saturation };
        Self {
            alpha,
            hue,
            saturation,
            lightness,
        }
    }

    pub fn to_argb(self) -> u32 {
        let chroma = (1.0 - (2.0 * self.lightness - 1.0).abs()) * self.saturation;
        let h = self.hue;
        let secondary = chroma * (1.0 - ((h / 60.0).rem_euclid(2.0) - 1.0).abs());
        let m = self.lightness - chroma / 2.0;
        let (r, g, b) = if h < 60.0 {
            (chroma, secondary, 0.0)
        } else if h < 120.0 {
            (secondary, chroma, 0.0)
        } else if h < 180.0 {
            (0.0, chroma, secondary)
        } else if h < 240.0 {
            (0.0, secondary, chroma)
        } else if h < 300.0 {
            (secondary, 0.0, chroma)
        } else {
            (chroma, 0.0, secondary)
        };
        let c = |v: f64| ((v * 255.0).round().clamp(0.0, 255.0)) as u32;
        (c(self.alpha) << 24) | (c(r + m) << 16) | (c(g + m) << 8) | c(b + m)
    }

    fn with_hue(mut self, hue: f64) -> Self {
        self.hue = hue;
        self
    }
    fn with_lightness(mut self, l: f64) -> Self {
        self.lightness = l;
        self
    }
    fn with_saturation(mut self, s: f64) -> Self {
        self.saturation = s;
        self
    }
}

/// Relative luminance, as Flutter's `Color.computeLuminance`.
pub fn luminance(argb: u32) -> f64 {
    let lin = |c: f64| {
        if c <= 0.03928 {
            c / 12.92
        } else {
            ((c + 0.055) / 1.055).powf(2.4)
        }
    };
    let (_, r, g, b) = channels(argb);
    0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
}

pub fn is_light(argb: u32) -> bool {
    luminance(argb) > 0.5
}

/// Black or white, whichever reads on top of `argb`.
pub fn contrast_color(argb: u32) -> u32 {
    if is_light(argb) {
        0xFF000000
    } else {
        0xFFFFFFFF
    }
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct MoodPreset {
    pub primary: u32,
    pub secondary: u32,
    pub accent: u32,
    pub background: u32,
    pub animation_speed: f64,
}

pub fn mood_preset(mood: MoodTag) -> MoodPreset {
    let p = |primary, secondary, accent, background, animation_speed| MoodPreset {
        primary,
        secondary,
        accent,
        background,
        animation_speed,
    };
    match mood {
        MoodTag::Happy => p(0xFFFFD93D, 0xFFFF6B6B, 0xFFFFE66D, 0xFFFFF9E6, 1.2),
        MoodTag::Sad => p(0xFF6C5B7B, 0xFF355C7D, 0xFFA8A4CE, 0xFF1A1A2E, 0.8),
        MoodTag::Energetic => p(0xFFFF006E, 0xFFFB5607, 0xFFFFBE0B, 0xFF2D00F7, 1.5),
        MoodTag::Calm => p(0xFF57A773, 0xFF38B000, 0xFF70E000, 0xFFE8F5E9, 0.7),
        MoodTag::Dark => p(0xFF7400B8, 0xFF6930C3, 0xFF5390D9, 0xFF10002B, 0.9),
        MoodTag::Chill => p(0xFF4895EF, 0xFF4CC9F0, 0xFF90E0EF, 0xFFF8F9FA, 1.0),
        MoodTag::Romantic => p(0xFFFF6B9D, 0xFFFF9F1C, 0xFFFFC8DD, 0xFFFFF0F5, 0.9),
    }
}

fn lerp(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

fn lerp_hue(mut a: f64, mut b: f64, t: f64) -> f64 {
    if (b - a).abs() > 180.0 {
        if a < b {
            a += 360.0;
        } else {
            b += 360.0;
        }
    }
    lerp(a, b, t).rem_euclid(360.0)
}

/// Moves `a` toward `b` by `weight`, turning the hue at most 24°.
pub fn lerp_color(a: u32, b: u32, weight: f64) -> u32 {
    let ha = Hsl::from_argb(a);
    let hb = Hsl::from_argb(b);
    let hue = lerp_hue(ha.hue, hb.hue, weight);
    let delta = ((hue - ha.hue + 540.0).rem_euclid(360.0) - 180.0).clamp(-24.0, 24.0);
    Hsl {
        alpha: 1.0,
        hue: (ha.hue + delta + 360.0).rem_euclid(360.0),
        saturation: lerp(ha.saturation, hb.saturation, weight),
        lightness: lerp(ha.lightness, hb.lightness, weight),
    }
    .to_argb()
}

/// Mixes the album palette with the mood preset. The album art leads; the
/// mood nudges it, energetic tracks a little further.
pub fn blend(extracted: &ColorPalette, mood: MoodTag, energy: f64) -> ColorPalette {
    let preset = mood_preset(mood);
    let e = energy.clamp(0.0, 1.0);
    ColorPalette {
        primary: lerp_color(extracted.primary, preset.primary, 0.18 + e * 0.10),
        secondary: lerp_color(extracted.secondary, preset.secondary, 0.22 + e * 0.10),
        accent: lerp_color(extracted.accent, preset.accent, 0.25 + e * 0.10),
        background: lerp_color(extracted.background, preset.background, 0.12),
        surface: lerp_color(extracted.surface, preset.background, 0.12),
    }
}

/// Night Gallery ember, used when there is no cover or it cannot be read.
pub fn default_palette() -> ColorPalette {
    ColorPalette {
        primary: 0xFFF2A65A,
        secondary: 0xFF5A2418,
        accent: 0xFFF2A65A,
        background: 0xFF0E0E11,
        surface: 0xFF1B1B21,
    }
}

/// Quantizes RGBA pixels and returns up to five distinct colours (ARGB),
/// ranked by area weighted by vividness. Near-black and near-white only
/// come in when nothing else exists.
pub fn dominant_colors(rgba: &[u8]) -> Vec<u32> {
    let mut order: Vec<u32> = Vec::new();
    let mut counts: HashMap<u32, u32> = HashMap::new();
    for px in rgba.as_chunks::<4>().0 {
        if px[3] < 128 {
            continue; // transparent
        }
        let q = |c: u8| (c as u32) / QUANTIZATION * QUANTIZATION;
        let key = (q(px[0]) << 16) | (q(px[1]) << 8) | q(px[2]);
        let n = counts.entry(key).or_insert(0);
        if *n == 0 {
            order.push(key);
        }
        *n += 1;
    }
    let mut scored = Vec::new();
    let mut fallback = Vec::new();
    for key in order {
        let argb = 0xFF000000 | key;
        let hsl = Hsl::from_argb(argb);
        let extreme = hsl.lightness < 0.1 || hsl.lightness > 0.92;
        let score = counts[&key] as f64 * (0.25 + hsl.saturation);
        if extreme { &mut fallback } else { &mut scored }.push((argb, score, hsl));
    }
    let by_score = |a: &(u32, f64, Hsl), b: &(u32, f64, Hsl)| b.1.total_cmp(&a.1);
    scored.sort_by(by_score);
    fallback.sort_by(by_score);

    let mut picked: Vec<(u32, f64, Hsl)> = Vec::new();
    for c in scored.into_iter().chain(fallback) {
        let distinct = picked.iter().all(|p| {
            let dh = (p.2.hue - c.2.hue).abs();
            let hue_gap = if dh > 180.0 { 360.0 - dh } else { dh };
            let greyish = p.2.saturation < 0.12 || c.2.saturation < 0.12;
            (!greyish && hue_gap > 18.0) || (p.2.lightness - c.2.lightness).abs() > 0.18
        });
        if distinct {
            picked.push(c);
        }
        if picked.len() == MAX_COLORS {
            break;
        }
    }
    picked.into_iter().map(|p| p.0).collect()
}

fn refine(argb: u32) -> u32 {
    let h = Hsl::from_argb(argb);
    Hsl {
        alpha: 1.0,
        hue: h.hue,
        saturation: h.saturation.clamp(0.0, 0.6),
        lightness: h.lightness.clamp(0.18, 0.75),
    }
    .to_argb()
}

/// Builds the five-role palette from colours ranked best first.
pub fn palette_from(ranked: &[u32]) -> ColorPalette {
    if ranked.is_empty() {
        return default_palette();
    }
    let colors: Vec<u32> = ranked.iter().copied().map(refine).collect();
    let primary = colors[0];
    let base = Hsl::from_argb(primary);
    // A mono cover: derive the others by rotating the hue.
    let secondary = colors
        .get(1)
        .copied()
        .unwrap_or_else(|| base.with_hue((base.hue + 32.0) % 360.0).to_argb());
    let accent = colors
        .get(2)
        .copied()
        .unwrap_or_else(|| base.with_hue((base.hue + 330.0) % 360.0).to_argb());
    ColorPalette {
        primary,
        secondary,
        accent,
        background: base
            .with_lightness(0.07)
            .with_saturation(base.saturation.clamp(0.0, 0.3))
            .to_argb(),
        surface: base
            .with_lightness(0.12)
            .with_saturation(base.saturation.clamp(0.0, 0.22))
            .to_argb(),
    }
}

/// Decodes an encoded image (JPEG, PNG, WebP, GIF), scales it to
/// 160x160 and returns its palette.
pub fn palette_from_image(bytes: &[u8]) -> Option<ColorPalette> {
    let img = image::load_from_memory(bytes).ok()?;
    let small = img.resize_exact(
        MAX_IMAGE_SIZE,
        MAX_IMAGE_SIZE,
        image::imageops::FilterType::Triangle,
    );
    Some(palette_from(&dominant_colors(small.to_rgba8().as_raw())))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hsl_round_trips() {
        for argb in [
            0xFFF2A65Au32,
            0xFF0E0E11,
            0xFFFFFFFF,
            0xFF000000,
            0xFF336699,
            0xFF7400B8,
        ] {
            assert_eq!(Hsl::from_argb(argb).to_argb(), argb, "{argb:08X}");
        }
    }

    #[test]
    fn hsl_matches_flutter() {
        // HSLColor.fromColor(Color(0xFFFF0000)) == (h 0, s 1, l 0.5)
        let red = Hsl::from_argb(0xFFFF0000);
        assert_eq!((red.hue, red.saturation, red.lightness), (0.0, 1.0, 0.5));
        let blue = Hsl::from_argb(0xFF0000FF);
        assert_eq!(blue.hue, 240.0);
        assert_eq!(Hsl::from_argb(0xFF808080).saturation, 0.0);
    }

    #[test]
    fn luminance_and_contrast() {
        assert_eq!(luminance(0xFFFFFFFF), 1.0);
        assert_eq!(luminance(0xFF000000), 0.0);
        assert_eq!(contrast_color(0xFFFFF9E6), 0xFF000000);
        assert_eq!(contrast_color(0xFF0E0E11), 0xFFFFFFFF);
    }

    #[test]
    fn lerp_caps_hue_turn_at_24_degrees() {
        // Amber toward green: the hue may move at most 24°.
        let out = lerp_color(0xFFF2A65A, 0xFF00FF00, 1.0);
        let (a, o) = (Hsl::from_argb(0xFFF2A65A).hue, Hsl::from_argb(out).hue);
        assert!((o - a).abs() <= 24.5, "{a} -> {o}");
        assert_eq!(lerp_color(0xFF336699, 0xFFFF0000, 0.0), 0xFF336699);
    }

    #[test]
    fn dominant_colors_rank_vivid_area_first() {
        let mut px = Vec::new();
        for _ in 0..60 {
            px.extend_from_slice(&[240, 32, 32, 255]); // red, vivid
        }
        for _ in 0..30 {
            px.extend_from_slice(&[32, 32, 240, 255]); // blue
        }
        for _ in 0..200 {
            px.extend_from_slice(&[0, 0, 0, 255]); // black, fallback only
        }
        for _ in 0..500 {
            px.extend_from_slice(&[255, 255, 255, 0]); // transparent, ignored
        }
        let c = dominant_colors(&px);
        assert_eq!(c[0], 0xFFF02020);
        assert_eq!(c[1], 0xFF2020F0);
        assert_eq!(c[2], 0xFF000000);
        assert_eq!(c.len(), 3);
        assert!(dominant_colors(&[]).is_empty());
    }

    #[test]
    fn mono_cover_derives_roles_by_rotating_hue() {
        let p = palette_from(&[0xFF3366CC]);
        assert_ne!(p.primary, p.secondary);
        assert_ne!(p.primary, p.accent);
        assert!(Hsl::from_argb(p.background).lightness < 0.1);
        assert_eq!(palette_from(&[]), default_palette());
    }

    #[test]
    fn blend_keeps_album_lead() {
        let base = palette_from(&[0xFFF2A65A, 0xFF5A2418, 0xFF2A5AF2]);
        let b = blend(&base, MoodTag::Calm, 0.5);
        let d = (Hsl::from_argb(b.primary).hue - Hsl::from_argb(base.primary).hue).abs();
        assert!(d <= 24.5);
    }

    #[test]
    fn decodes_png() {
        let mut img = image::RgbaImage::new(8, 8);
        for p in img.pixels_mut() {
            *p = image::Rgba([200, 60, 40, 255]);
        }
        let mut bytes = Vec::new();
        img.write_to(
            &mut std::io::Cursor::new(&mut bytes),
            image::ImageFormat::Png,
        )
        .unwrap();
        let p = palette_from_image(&bytes).unwrap();
        let h = Hsl::from_argb(p.primary);
        assert!(h.hue < 20.0, "{h:?}");
        assert!(palette_from_image(b"not an image").is_none());
    }
}
