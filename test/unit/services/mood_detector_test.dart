import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/core/theme/mood_detector.dart';

void main() {
  group('MoodDetector', () {
    track(AudioFeatures features, MoodTag expected) {
      final track = UnifiedTrack(
        id: 'track-1',
        sourceId: 'src-1',
        platform: Platform.spotify,
        title: 'Test',
        artists: [],
        album: UnifiedAlbum(
          id: 'a1',
          sourceId: 's1',
          platform: Platform.spotify,
          title: 'Album',
          coverUrl: '',
          releaseDate: DateTime.now(),
        ),
        durationMs: 180000,
        lastPlayed: DateTime.now(),
        audioFeatures: features,
      );

      expect(MoodDetector.detect(track), expected);
    }

    test('returns chill when audioFeatures is null', () {
      final t = UnifiedTrack(
        id: '1',
        sourceId: 's1',
        platform: Platform.spotify,
        title: 'T',
        artists: [],
        album: UnifiedAlbum(
          id: 'a',
          sourceId: 's',
          platform: Platform.spotify,
          title: 'A',
          coverUrl: '',
          releaseDate: DateTime.now(),
        ),
        durationMs: 1000,
        lastPlayed: DateTime.now(),
      );
      expect(MoodDetector.detect(t), MoodTag.chill);
    });

    test('detects energetic for high energy and positive valence', () {
      track(
          const AudioFeatures(
            danceability: 0.9,
            energy: 0.9,
            valence: 0.8,
            acousticness: 0.1,
            tempo: 130,
          ),
          MoodTag.energetic);
    });

    test('detects happy for high energy and positive valence with lower tempo',
        () {
      track(
          const AudioFeatures(
            danceability: 0.8,
            energy: 0.85,
            valence: 0.7,
            acousticness: 0.1,
            tempo: 110,
          ),
          MoodTag.happy);
    });

    test('detects calm for low energy and low valence with higher tempo', () {
      track(
          const AudioFeatures(
            danceability: 0.2,
            energy: 0.2,
            valence: 0.3,
            acousticness: 0.8,
            tempo: 110,
          ),
          MoodTag.calm);
    });

    test('detects sad for low energy and low valence with lower tempo', () {
      track(
          const AudioFeatures(
            danceability: 0.1,
            energy: 0.2,
            valence: 0.2,
            acousticness: 0.9,
            tempo: 80,
          ),
          MoodTag.sad);
    });

    test('detects dark for low acousticness and high energy', () {
      track(
          const AudioFeatures(
            danceability: 0.5,
            energy: 0.8,
            valence: 0.4,
            acousticness: 0.2,
            tempo: 140,
          ),
          MoodTag.dark);
    });

    test('detects calm for high acousticness and low energy', () {
      track(
          const AudioFeatures(
            danceability: 0.3,
            energy: 0.2,
            valence: 0.5,
            acousticness: 0.9,
            tempo: 90,
          ),
          MoodTag.calm);
    });

    test('returns chill for neutral features', () {
      track(
          const AudioFeatures(
            danceability: 0.5,
            energy: 0.5,
            valence: 0.5,
            acousticness: 0.5,
            tempo: 120,
          ),
          MoodTag.chill);
    });
  });

  group('MoodDetector.detectAll', () {
    test('returns [chill] when audioFeatures is null', () {
      final t = UnifiedTrack(
        id: '1',
        sourceId: 's1',
        platform: Platform.spotify,
        title: 'T',
        artists: [],
        album: UnifiedAlbum(
          id: 'a',
          sourceId: 's',
          platform: Platform.spotify,
          title: 'A',
          coverUrl: '',
          releaseDate: DateTime.now(),
        ),
        durationMs: 1000,
        lastPlayed: DateTime.now(),
      );
      expect(MoodDetector.detectAll(t), [MoodTag.chill]);
    });

    test('returns multiple moods for complex features', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: 's1',
        platform: Platform.spotify,
        title: 'T',
        artists: [],
        album: UnifiedAlbum(
          id: 'a',
          sourceId: 's',
          platform: Platform.spotify,
          title: 'A',
          coverUrl: '',
          releaseDate: DateTime.now(),
        ),
        durationMs: 1000,
        lastPlayed: DateTime.now(),
        audioFeatures: const AudioFeatures(
          danceability: 0.9,
          energy: 0.8,
          valence: 0.3,
          acousticness: 0.2,
          tempo: 140,
        ),
      );

      final moods = MoodDetector.detectAll(track);
      expect(moods, contains(MoodTag.energetic));
      expect(moods, contains(MoodTag.dark));
      expect(moods, isNot(contains(MoodTag.happy)));
    });

    test('returns romantic for low tempo and high valence', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: 's1',
        platform: Platform.spotify,
        title: 'T',
        artists: [],
        album: UnifiedAlbum(
          id: 'a',
          sourceId: 's',
          platform: Platform.spotify,
          title: 'A',
          coverUrl: '',
          releaseDate: DateTime.now(),
        ),
        durationMs: 1000,
        lastPlayed: DateTime.now(),
        audioFeatures: const AudioFeatures(
          danceability: 0.5,
          energy: 0.4,
          valence: 0.8,
          acousticness: 0.5,
          tempo: 70,
        ),
      );

      expect(MoodDetector.detectAll(track), contains(MoodTag.romantic));
    });

    test('returns chill when no moods match', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: 's1',
        platform: Platform.spotify,
        title: 'T',
        artists: [],
        album: UnifiedAlbum(
          id: 'a',
          sourceId: 's',
          platform: Platform.spotify,
          title: 'A',
          coverUrl: '',
          releaseDate: DateTime.now(),
        ),
        durationMs: 1000,
        lastPlayed: DateTime.now(),
        audioFeatures: const AudioFeatures(
          danceability: 0.5,
          energy: 0.5,
          valence: 0.5,
          acousticness: 0.5,
          tempo: 110,
        ),
      );

      expect(MoodDetector.detectAll(track), [MoodTag.chill]);
    });
  });
}
