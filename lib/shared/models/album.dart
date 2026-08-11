import 'package:flutter/foundation.dart';
import 'platform.dart';

class UnifiedAlbum {
  final String id;
  final String sourceId;
  final Platform platform;
  final String title;
  final String coverUrl;
  final DateTime releaseDate;
  final List<dynamic> tracks;

  const UnifiedAlbum({
    required this.id,
    required this.sourceId,
    required this.platform,
    required this.title,
    required this.coverUrl,
    required this.releaseDate,
    this.tracks = const [],
  });

  UnifiedAlbum copyWith({
    String? id,
    String? sourceId,
    Platform? platform,
    String? title,
    String? coverUrl,
    DateTime? releaseDate,
    List<dynamic>? tracks,
  }) {
    return UnifiedAlbum(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      platform: platform ?? this.platform,
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      releaseDate: releaseDate ?? this.releaseDate,
      tracks: tracks ?? this.tracks,
    );
  }
}
