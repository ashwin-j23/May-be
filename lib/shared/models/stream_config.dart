import 'package:flutter/foundation.dart';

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

  StreamConfig copyWith({
    String? url,
    int? bitrate,
    String? format,
    DateTime? expiresAt,
    List<StreamOption>? streams,
  }) {
    return StreamConfig(
      url: url ?? this.url,
      bitrate: bitrate ?? this.bitrate,
      format: format ?? this.format,
      expiresAt: expiresAt ?? this.expiresAt,
      streams: streams ?? this.streams,
    );
  }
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

  StreamOption copyWith({
    String? url,
    int? bitrate,
    String? format,
    String? mimeType,
  }) {
    return StreamOption(
      url: url ?? this.url,
      bitrate: bitrate ?? this.bitrate,
      format: format ?? this.format,
      mimeType: mimeType ?? this.mimeType,
    );
  }
}
