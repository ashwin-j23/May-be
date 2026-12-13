import 'platform.dart';
import 'color_palette.dart';
import 'artist.dart';
import 'album.dart';
import 'mood.dart';
import 'audio_features.dart';

class UnifiedTrack {
  final String id;
  final String sourceId;
  final Platform platform;
  final String title;
  final List<UnifiedArtist> artists;
  final UnifiedAlbum album;
  final int durationMs;
  final List<String> genres;
  final List<MoodTag> mood;
  final ColorPalette? colorPalette;
  final int bitrate;
  final AudioFormat format;
  final String? streamUrl;
  final int playCount;
  final DateTime lastPlayed;
  final bool isLocal;
  final AudioFeatures? audioFeatures;

  const UnifiedTrack({
    required this.id,
    required this.sourceId,
    required this.platform,
    required this.title,
    required this.artists,
    required this.album,
    required this.durationMs,
    this.genres = const [],
    this.mood = const [],
    this.colorPalette,
    this.bitrate = 320,
    this.format = AudioFormat.mp3,
    this.streamUrl,
    this.playCount = 0,
    required this.lastPlayed,
    this.isLocal = false,
    this.audioFeatures,
  });

  UnifiedTrack copyWith({
    String? id,
    String? sourceId,
    Platform? platform,
    String? title,
    List<UnifiedArtist>? artists,
    UnifiedAlbum? album,
    int? durationMs,
    List<String>? genres,
    List<MoodTag>? mood,
    ColorPalette? colorPalette,
    int? bitrate,
    AudioFormat? format,
    String? streamUrl,
    int? playCount,
    DateTime? lastPlayed,
    bool? isLocal,
    AudioFeatures? audioFeatures,
  }) {
    return UnifiedTrack(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      platform: platform ?? this.platform,
      title: title ?? this.title,
      artists: artists ?? this.artists,
      album: album ?? this.album,
      durationMs: durationMs ?? this.durationMs,
      genres: genres ?? this.genres,
      mood: mood ?? this.mood,
      colorPalette: colorPalette ?? this.colorPalette,
      bitrate: bitrate ?? this.bitrate,
      format: format ?? this.format,
      streamUrl: streamUrl ?? this.streamUrl,
      playCount: playCount ?? this.playCount,
      lastPlayed: lastPlayed ?? this.lastPlayed,
      isLocal: isLocal ?? this.isLocal,
      audioFeatures: audioFeatures ?? this.audioFeatures,
    );
  }

  String get artistNames => artists.map((a) => a.name).join(', ');
}
