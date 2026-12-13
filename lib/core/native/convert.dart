import 'package:flutter/material.dart' show Color;

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show PlatformInt64, PlatformInt64Util;

import '../../shared/models/unified.dart';
import '../../src/rust/core/models.dart' as rs;

/// Moves the app's models to and from the Rust core's. Enum cases share
/// their names on both sides, so they convert by name.
class RustConvert {
  RustConvert._();

  static rs.Platform platform(Platform p) => rs.Platform.values.byName(p.name);
  static Platform platformFrom(rs.Platform p) => Platform.values.byName(p.name);

  static rs.MoodTag mood(MoodTag m) => rs.MoodTag.values.byName(m.name);
  static MoodTag moodFrom(rs.MoodTag m) => MoodTag.values.byName(m.name);

  static rs.AudioQuality quality(AudioQuality q) =>
      rs.AudioQuality.values.byName(q.name);
  static AudioQuality qualityFrom(rs.AudioQuality q) =>
      AudioQuality.values.byName(q.name);

  static rs.SubscriptionTier tier(UserSubscriptionTier t) =>
      rs.SubscriptionTier.values.byName(t.name);

  static AudioFormat formatFrom(rs.AudioFormat f) =>
      AudioFormat.values.byName(f.name);

  static DateTime _date(PlatformInt64? ms) => ms == null
      ? DateTime.now()
      : DateTime.fromMillisecondsSinceEpoch(ms.toInt());

  static rs.AudioFeatures? features(AudioFeatures? f) => f == null
      ? null
      : rs.AudioFeatures(
          danceability: f.danceability,
          energy: f.energy,
          valence: f.valence,
          acousticness: f.acousticness,
          tempo: f.tempo,
        );

  static AudioFeatures? featuresFrom(rs.AudioFeatures? f) => f == null
      ? null
      : AudioFeatures(
          danceability: f.danceability,
          energy: f.energy,
          valence: f.valence,
          acousticness: f.acousticness,
          tempo: f.tempo,
        );

  static rs.ColorPalette palette(ColorPalette p) => rs.ColorPalette(
        primary: p.primary.toARGB32(),
        secondary: p.secondary.toARGB32(),
        accent: p.accent.toARGB32(),
        background: p.background.toARGB32(),
        surface: p.surface.toARGB32(),
      );

  static ColorPalette paletteFrom(rs.ColorPalette p) => ColorPalette(
        primary: Color(p.primary),
        secondary: Color(p.secondary),
        accent: Color(p.accent),
        background: Color(p.background),
        surface: Color(p.surface),
      );

  static UnifiedArtist artistFrom(rs.Artist a) => UnifiedArtist(
        id: a.id,
        sourceId: a.sourceId,
        platform: platformFrom(a.platform),
        name: a.name,
        imageUrl: a.imageUrl,
        genres: a.genres,
      );

  static UnifiedAlbum albumFrom(rs.Album a) => UnifiedAlbum(
        id: a.id,
        sourceId: a.sourceId,
        platform: platformFrom(a.platform),
        title: a.title,
        coverUrl: a.coverUrl,
        releaseDate: _date(a.releaseDateMs),
        tracks: a.tracks.map(trackFrom).toList(),
      );

  static UnifiedTrack trackFrom(rs.Track t) => UnifiedTrack(
        id: t.id,
        sourceId: t.sourceId,
        platform: platformFrom(t.platform),
        title: t.title,
        artists: t.artists.map(artistFrom).toList(),
        album: albumFrom(t.album),
        durationMs: t.durationMs.toInt(),
        genres: t.genres,
        bitrate: t.bitrate,
        format: formatFrom(t.format),
        streamUrl: t.streamUrl,
        lastPlayed: DateTime.now(),
        audioFeatures: featuresFrom(t.audioFeatures),
      );

  static UnifiedPlaylist playlistFrom(rs.Playlist p) => UnifiedPlaylist(
        id: p.id,
        sourceId: p.sourceId,
        platform: platformFrom(p.platform),
        name: p.name,
        description: p.description,
        coverUrl: p.coverUrl,
        trackCount: p.trackCount.toInt(),
        isOwner: p.isOwner,
        collaborative: p.collaborative,
        lastModified: _date(p.lastModifiedMs),
      );

  static LibrarySummary summaryFrom(rs.LibrarySummary s) => LibrarySummary(
        platform: platformFrom(s.platform),
        totalPlaylists: s.totalPlaylists.toInt(),
        totalTracks: s.totalTracks.toInt(),
        totalArtists: s.totalArtists.toInt(),
        totalAlbums: s.totalAlbums.toInt(),
      );

  static rs.StreamConfig stream(StreamConfig c) => rs.StreamConfig(
        url: c.url,
        bitrate: c.bitrate,
        format: c.format,
        expiresAtMs: PlatformInt64Util.from(c.expiresAt.millisecondsSinceEpoch),
        streams: (c.streams ?? const [])
            .map((s) => rs.StreamOption(
                  url: s.url,
                  bitrate: s.bitrate,
                  format: s.format,
                  mimeType: s.mimeType,
                ))
            .toList(),
      );

  /// [keepNullStreams]: the Dart model uses null for "no list".
  static StreamConfig streamFrom(rs.StreamConfig c,
          {bool keepNullStreams = true}) =>
      StreamConfig(
        url: c.url,
        bitrate: c.bitrate,
        format: c.format,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(c.expiresAtMs.toInt()),
        streams: c.streams.isEmpty && keepNullStreams
            ? null
            : c.streams
                .map((s) => StreamOption(
                      url: s.url,
                      bitrate: s.bitrate,
                      format: s.format,
                      mimeType: s.mimeType,
                    ))
                .toList(),
      );
}
