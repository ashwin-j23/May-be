import 'package:flutter/foundation.dart';

class AudioQualityConfig {
  final String name;
  final int bitrate;
  final List<String> formats;

  const AudioQualityConfig({
    required this.name,
    required this.bitrate,
    required this.formats,
  });

  AudioQualityConfig copyWith({
    String? name,
    int? bitrate,
    List<String>? formats,
  }) {
    return AudioQualityConfig(
      name: name ?? this.name,
      bitrate: bitrate ?? this.bitrate,
      formats: formats ?? this.formats,
    );
  }
}
