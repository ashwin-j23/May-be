import 'package:flutter/foundation.dart';
import 'platform.dart';
import 'track.dart';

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

  UnifiedPlaylist copyWith({
    String? id,
    String? sourceId,
    Platform? platform,
    String? name,
    String? description,
    String? coverUrl,
    int? trackCount,
    List<UnifiedTrack>? tracks,
    bool? isOwner,
    bool? collaborative,
    DateTime? lastModified,
  }) {
    return UnifiedPlaylist(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      platform: platform ?? this.platform,
      name: name ?? this.name,
      description: description ?? this.description,
      coverUrl: coverUrl ?? this.coverUrl,
      trackCount: trackCount ?? this.trackCount,
      tracks: tracks ?? this.tracks,
      isOwner: isOwner ?? this.isOwner,
      collaborative: collaborative ?? this.collaborative,
      lastModified: lastModified ?? this.lastModified,
    );
  }
}
