//! Mood from audio features. Same thresholds as the Dart MoodDetector.

use super::models::{AudioFeatures, MoodTag};

pub fn detect(features: Option<&AudioFeatures>) -> MoodTag {
    let Some(f) = features else {
        return MoodTag::Chill;
    };

    // High energy + positive valence = energetic/happy
    if f.energy > 0.8 && f.valence > 0.6 {
        return if f.tempo > 120.0 {
            MoodTag::Energetic
        } else {
            MoodTag::Happy
        };
    }
    // Low energy + low valence = sad/calm
    if f.energy < 0.3 && f.valence < 0.4 {
        return if f.tempo < 100.0 {
            MoodTag::Sad
        } else {
            MoodTag::Calm
        };
    }
    if f.valence < 0.3 && f.tempo < 100.0 {
        return MoodTag::Sad;
    }
    if f.valence > 0.7 && f.tempo > 120.0 {
        return MoodTag::Happy;
    }
    if f.acousticness < 0.3 && f.energy > 0.7 {
        return MoodTag::Dark;
    }
    if f.acousticness > 0.7 && f.energy < 0.4 {
        return MoodTag::Calm;
    }
    MoodTag::Chill
}

pub fn detect_all(features: Option<&AudioFeatures>) -> Vec<MoodTag> {
    let Some(f) = features else {
        return vec![MoodTag::Chill];
    };
    let mut moods = Vec::new();
    if f.energy > 0.7 {
        moods.push(MoodTag::Energetic);
    }
    if f.valence > 0.6 {
        moods.push(MoodTag::Happy);
    }
    if f.valence < 0.4 {
        moods.push(MoodTag::Sad);
    }
    if f.energy < 0.3 && f.acousticness > 0.5 {
        moods.push(MoodTag::Calm);
    }
    if f.acousticness < 0.3 && f.energy > 0.6 {
        moods.push(MoodTag::Dark);
    }
    if f.tempo < 80.0 && f.valence > 0.5 {
        moods.push(MoodTag::Romantic);
    }
    if moods.is_empty() {
        moods.push(MoodTag::Chill);
    }
    moods
}

#[cfg(test)]
mod tests {
    use super::*;

    fn f(energy: f64, valence: f64, acousticness: f64, tempo: f64) -> AudioFeatures {
        AudioFeatures {
            danceability: 0.5,
            energy,
            valence,
            acousticness,
            tempo,
        }
    }

    #[test]
    fn detect_matches_dart_rules() {
        assert_eq!(detect(None), MoodTag::Chill);
        assert_eq!(detect(Some(&f(0.9, 0.8, 0.1, 130.0))), MoodTag::Energetic);
        assert_eq!(detect(Some(&f(0.9, 0.8, 0.1, 100.0))), MoodTag::Happy);
        assert_eq!(detect(Some(&f(0.2, 0.2, 0.5, 80.0))), MoodTag::Sad);
        assert_eq!(detect(Some(&f(0.2, 0.2, 0.5, 110.0))), MoodTag::Calm);
        assert_eq!(detect(Some(&f(0.5, 0.2, 0.5, 90.0))), MoodTag::Sad);
        assert_eq!(detect(Some(&f(0.5, 0.8, 0.5, 130.0))), MoodTag::Happy);
        assert_eq!(detect(Some(&f(0.75, 0.5, 0.1, 110.0))), MoodTag::Dark);
        assert_eq!(detect(Some(&f(0.35, 0.5, 0.8, 110.0))), MoodTag::Calm);
        assert_eq!(detect(Some(&f(0.5, 0.5, 0.5, 110.0))), MoodTag::Chill);
    }

    #[test]
    fn detect_all_collects_every_match() {
        assert_eq!(detect_all(None), vec![MoodTag::Chill]);
        assert_eq!(
            detect_all(Some(&f(0.8, 0.7, 0.2, 128.0))),
            vec![MoodTag::Energetic, MoodTag::Happy, MoodTag::Dark]
        );
        assert_eq!(
            detect_all(Some(&f(0.2, 0.55, 0.9, 70.0))),
            vec![MoodTag::Calm, MoodTag::Romantic]
        );
        assert_eq!(
            detect_all(Some(&f(0.5, 0.5, 0.5, 100.0))),
            vec![MoodTag::Chill]
        );
    }
}
