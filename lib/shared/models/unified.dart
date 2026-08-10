enum Platform { spotify, youtubeMusic, appleMusic, unknown }
enum AudioFormat { mp3, aac, mp4, flac, alac, unknown }
enum AudioQuality { lossless, veryHigh, high, medium }
enum UserSubscriptionTier { free, premium }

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
    );
  }

  String get artistNames => artists.map((a) => a.name).join(', ');
}

class UnifiedArtist {
  final String id;
  final String sourceId;
  final Platform platform;
  final String name;
  final String? imageUrl;
  final List<String> genres;

  const UnifiedArtist({
    required this.id,
    required this.sourceId,
    required this.platform,
    required this.name,
    this.imageUrl,
    this.genres = const [],
  });
}

class UnifiedAlbum {
  final String id;
  final String sourceId;
  final Platform platform;
  final String title;
  final String coverUrl;
  final DateTime releaseDate;
  final List<UnifiedTrack> tracks;

  const UnifiedAlbum({
    required this.id,
    required this.sourceId,
    required this.platform,
    required this.title,
    required this.coverUrl,
    required this.releaseDate,
    this.tracks = const [],
  });
}

class UnifiedPlaylist {
  final String id;
  final String sourceId;
  final Platform platform;
  final String name;
  final String? description;
  final String coverUrl;
  final int trackCount;
  final List<UnifiedTrack> tracks;
  final bool isOwner;
  final bool collaborative;
  final DateTime lastModified;

  const UnifiedPlaylist({
    required this.id,
    required this.sourceId,
    required this.platform,
    required this.name,
    this.description,
    required this.coverUrl,
    required this.trackCount,
    this.tracks = const [],
    required this.isOwner,
    required this.collaborative,
    required this.lastModified,
  });
}

class ColorPalette {
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;

  const ColorPalette({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
  });
}

class AudioFeatures {
  final double danceability;
  final double energy;
  final double valence;
  final double acousticness;
  final double tempo;

  const AudioFeatures({
    required this.danceability,
    required this.energy,
    required this.valence,
    required this.acousticness,
    required this.tempo,
  });
}

class TokenSet {
  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;

  const TokenSet({
    required this.accessToken,
    this.refreshToken,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt.toIso8601String(),
      };

  factory TokenSet.fromJson(Map<String, dynamic> json) => TokenSet(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String?,
        expiresAt: DateTime.parse(json['expires_at'] as String),
      );
}

class StreamConfig {
  final String url;
  final int bitrate;
  final String format;
  final DateTime expiresAt;
  final List<StreamOption>? streams;

  const StreamConfig({
    required this.url,
    required this.bitrate,
    required this.format,
    required this.expiresAt,
    this.streams,
  });
}

class StreamOption {
  final String url;
  final int bitrate;
  final String format;
  final String? mimeType;

  const StreamOption({
    required this.url,
    required this.bitrate,
    required this.format,
    this.mimeType,
  });
}

class LibrarySummary {
  final Platform platform;
  final int totalPlaylists;
  final int totalTracks;
  final int totalArtists;
  final int totalAlbums;

  const LibrarySummary({
    required this.platform,
    required this.totalPlaylists,
    required this.totalTracks,
    required this.totalArtists,
    required this.totalAlbums,
  });
}

enum MoodTag { happy, sad, energetic, calm, dark, romantic, chill }

class MoodThemeConfig {
  final Color primary;
  final Color secondary;
  final Color background;
  final double animationSpeed;
  final BlurStyle blurStyle;

  const MoodThemeConfig({
    required this.primary,
    required this.secondary,
    required this.background,
    required this.animationSpeed,
    this.blurStyle = BlurStyle.normal,
  });

  static const Map<MoodTag, MoodThemeConfig> presets = {
    MoodTag.happy: MoodThemeConfig(
      primary: Color(0xFFFFD93D),
      secondary: Color(0xFFFF6B6B),
      background: Color(0xFFFFF9E6),
      animationSpeed: 1.2,
    ),
    MoodTag.sad: MoodThemeConfig(
      primary: Color(0xFF6C5B7B),
      secondary: Color(0xFF355C7D),
      background: Color(0xFF1A1A2E),
      animationSpeed: 0.8,
    ),
    MoodTag.energetic: MoodThemeConfig(
      primary: Color(0xFFFF006E),
      secondary: Color(0xFFFB5607),
      background: Color(0xFF2D00F7),
      animationSpeed: 1.5,
    ),
    MoodTag.calm: MoodThemeConfig(
      primary: Color(0xFF57A773),
      secondary: Color(0xFF38B000),
      background: Color(0xFFE8F5E9),
      animationSpeed: 0.7,
    ),
    MoodTag.dark: MoodThemeConfig(
      primary: Color(0xFF7400B8),
      secondary: Color(0xFF6930C3),
      background: Color(0xFF10002B),
      animationSpeed: 0.9,
      blurStyle: BlurStyle.outer,
    ),
    MoodTag.chill: MoodThemeConfig(
      primary: Color(0xFF4895EF),
      secondary: Color(0xFF4CC9F0),
      background: Color(0xFFF8F9FA),
      animationSpeed: 1.0,
    ),
    MoodTag.romantic: MoodThemeConfig(
      primary: Color(0xFFFF6B9D),
      secondary: Color(0xFFFF9F1C),
      background: Color(0xFFFFF0F5),
      animationSpeed: 0.9,
    ),
  };
}

class AudioQualityConfig {
  final String name;
  final int bitrate;
  final List<String> formats;

  const AudioQualityConfig({
    required this.name,
    required this.bitrate,
    required this.formats,
  });
}