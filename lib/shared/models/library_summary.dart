import 'package:flutter/foundation.dart';
import 'platform.dart';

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

  LibrarySummary copyWith({
    Platform? platform,
    int? totalPlaylists,
    int? totalTracks,
    int? totalArtists,
    int? totalAlbums,
  }) {
    return LibrarySummary(
      platform: platform ?? this.platform,
      totalPlaylists: totalPlaylists ?? this.totalPlaylists,
      totalTracks: totalTracks ?? this.totalTracks,
      totalArtists: totalArtists ?? this.totalArtists,
      totalAlbums: totalAlbums ?? this.totalAlbums,
    );
  }
}
