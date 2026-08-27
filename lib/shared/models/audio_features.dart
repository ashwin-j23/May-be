import 'package:flutter/foundation.dart';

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

  AudioFeatures copyWith({
    double? danceability,
    double? energy,
    double? valence,
    double? acousticness,
    double? tempo,
  }) {
    return AudioFeatures(
      danceability: danceability ?? this.danceability,
      energy: energy ?? this.energy,
      valence: valence ?? this.valence,
      acousticness: acousticness ?? this.acousticness,
      tempo: tempo ?? this.tempo,
    );
  }
}
