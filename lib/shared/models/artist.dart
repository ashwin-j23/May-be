import 'package:flutter/foundation.dart';
import 'platform.dart';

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

  UnifiedArtist copyWith({
    String? id,
    String? sourceId,
    Platform? platform,
    String? name,
    String? imageUrl,
    List<String>? genres,
  }) {
    return UnifiedArtist(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      platform: platform ?? this.platform,
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      genres: genres ?? this.genres,
    );
  }
}
