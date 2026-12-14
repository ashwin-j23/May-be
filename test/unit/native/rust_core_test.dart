// Checks the Rust core (rust/) against the Dart code it replaces on native
// builds, through the real flutter_rust_bridge bindings.
//
// Needs a host build of the crate: `cargo build --release` in rust/ (CI does
// this before `flutter test`). Without it the tests are skipped.

import 'dart:convert';
import 'dart:io' as io;
import 'dart:io'
    show File, HttpRequest, HttpServer, InternetAddress, ContentType;
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/quality_selector.dart';
import 'package:maybe/core/auth/token_vault.dart';
import 'package:maybe/core/native/maybe_core.dart';
import 'package:maybe/core/platform/rust_platform_adapter.dart';
import 'package:maybe/core/theme/album_color_extractor.dart';
import 'package:maybe/core/theme/mood_detector.dart';
import 'package:maybe/core/theme/mood_palette_blender.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/src/rust/api/theme.dart' as rs;

String? _findLibrary() {
  final fromEnv = io.Platform.environment['MAYBE_CORE_LIB'];
  if (fromEnv != null && File(fromEnv).existsSync()) return fromEnv;
  final name = io.Platform.isMacOS
      ? 'libmaybe_core.dylib'
      : io.Platform.isWindows
          ? 'maybe_core.dll'
          : 'libmaybe_core.so';
  for (final dir in ['rust/target/release', 'rust/target/debug']) {
    final f = File('$dir/$name');
    if (f.existsSync()) return f.path;
  }
  return null;
}

class _FakeVault extends TokenVault {
  _FakeVault(this.tokens) : super(const FlutterSecureStorage());
  final Map<String, TokenSet> tokens;
  @override
  Future<TokenSet?> getTokens(String platform) async => tokens[platform];
  @override
  Future<void> deleteTokens(String platform) async => tokens.remove(platform);
}

UnifiedTrack _track(AudioFeatures? f) => UnifiedTrack(
      id: 't',
      sourceId: 't',
      platform: Platform.spotify,
      title: 'T',
      artists: const [],
      album: UnifiedAlbum(
        id: 'a',
        sourceId: 'a',
        platform: Platform.spotify,
        title: 'A',
        coverUrl: '',
        releaseDate: DateTime(2020),
      ),
      durationMs: 1,
      lastPlayed: DateTime(2020),
      audioFeatures: f,
    );

/// Runs [body] once on the Dart path and once on the Rust path.
(T, T) _both<T>(T Function() body) {
  MaybeCore.setEnabledForTesting(false);
  final dart = body();
  MaybeCore.setEnabledForTesting(true);
  final rust = body();
  return (dart, rust);
}

void _closeColor(Color a, Color b, String why) {
  final x = a.toARGB32(), y = b.toARGB32();
  for (final shift in [16, 8, 0]) {
    final d = ((x >> shift) & 0xFF) - ((y >> shift) & 0xFF);
    expect(d.abs(), lessThanOrEqualTo(1),
        reason: '$why: ${x.toRadixString(16)} vs ${y.toRadixString(16)}');
  }
}

void main() {
  final lib = _findLibrary();
  final skip = lib == null
      ? 'Rust core not built (run cargo build --release in rust/)'
      : false;

  setUpAll(() async {
    if (lib == null) return;
    final ok = await MaybeCore.init(externalLibrary: ExternalLibrary.open(lib));
    expect(ok, isTrue);
  });

  tearDownAll(() => MaybeCore.setEnabledForTesting(false));

  test('mood detection matches the Dart rules', () {
    final rnd = Random(7);
    final grid = [
      0.0,
      0.2,
      0.29,
      0.3,
      0.31,
      0.5,
      0.6,
      0.61,
      0.7,
      0.71,
      0.8,
      0.81,
      1.0
    ];
    for (var i = 0; i < 2000; i++) {
      double pick() => grid[rnd.nextInt(grid.length)];
      final f = AudioFeatures(
        danceability: pick(),
        energy: pick(),
        valence: pick(),
        acousticness: pick(),
        tempo: [
          60.0,
          79.0,
          80.0,
          99.0,
          100.0,
          120.0,
          121.0,
          160.0
        ][rnd.nextInt(8)],
      );
      final (d, r) = _both(() => MoodDetector.detect(_track(f)));
      expect(r, d, reason: '$f');
      final (da, ra) = _both(() => MoodDetector.detectAll(_track(f)));
      expect(ra, da);
    }
    final (d, r) = _both(() => MoodDetector.detect(_track(null)));
    expect(r, d);
  }, skip: skip);

  test('palette blending matches the Dart maths', () {
    final rnd = Random(11);
    Color c() => Color(0xFF000000 | rnd.nextInt(0xFFFFFF));
    for (var i = 0; i < 500; i++) {
      final extracted = ColorPalette(
          primary: c(),
          secondary: c(),
          accent: c(),
          background: c(),
          surface: c());
      final mood = MoodTag.values[rnd.nextInt(MoodTag.values.length)];
      final features = AudioFeatures(
          danceability: 0.5,
          energy: rnd.nextDouble() * 1.4 - 0.2,
          valence: 0.5,
          acousticness: 0.5,
          tempo: 120);
      final (d, r) = _both(() => MoodPaletteBlender.blend(
          extracted: extracted, mood: mood, features: features));
      _closeColor(r.primary, d.primary, 'primary');
      _closeColor(r.secondary, d.secondary, 'secondary');
      _closeColor(r.accent, d.accent, 'accent');
      _closeColor(r.background, d.background, 'background');
      _closeColor(r.surface, d.surface, 'surface');
    }
  }, skip: skip);

  test('cover colour ranking and palette match the Dart code', () async {
    final rnd = Random(3);
    for (var i = 0; i < 40; i++) {
      final px = Uint8List(64 * 4);
      final base = List.generate(4, (_) => rnd.nextInt(256));
      for (var p = 0; p < 64; p++) {
        final k = rnd.nextInt(4);
        px[p * 4] = (base[k] + p) % 256;
        px[p * 4 + 1] = (base[(k + 1) % 4] * 3) % 256;
        px[p * 4 + 2] = (base[(k + 2) % 4] + k * 40) % 256;
        px[p * 4 + 3] = rnd.nextInt(10) == 0 ? 0 : 255;
      }
      final dart = AlbumColorExtractor.dominantColors(px);
      final rust = await rs.dominantColors(rgba: px);
      expect(rust, dart);
      final ranked = dart.map(Color.new).toList();
      final dp = AlbumColorExtractor.paletteFrom(ranked);
      final rp = rs.paletteFromRanked(ranked: dart);
      _closeColor(Color(rp.primary), dp.primary, 'primary');
      _closeColor(Color(rp.secondary), dp.secondary, 'secondary');
      _closeColor(Color(rp.accent), dp.accent, 'accent');
      _closeColor(Color(rp.background), dp.background, 'background');
      _closeColor(Color(rp.surface), dp.surface, 'surface');
    }
  }, skip: skip);

  test('stream expiry and quality ladder match', () {
    final selector = QualitySelector();
    for (final mins in [-10, 0, 4, 5, 6, 60]) {
      final cfg = StreamConfig(
          url: 'u',
          bitrate: 1,
          format: 'mp3',
          expiresAt: DateTime.now().add(Duration(minutes: mins, seconds: 2)));
      final (d, r) = _both(() => selector.isStreamUrlExpired(cfg));
      expect(r, d, reason: 'expires in $mins min');
    }
  }, skip: skip);

  test('Spotify adapter in Rust talks to the API and maps the models',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final seen = <HttpRequest>[];
    server.listen((req) {
      seen.add(req);
      final body = switch (req.uri.path) {
        '/me/playlists' => {
            'total': 1,
            'items': [
              {
                'id': 'p1',
                'name': 'Road trip',
                'images': [
                  {'url': 'https://i/p.jpg'}
                ],
                'tracks': {'total': 12},
                'owner': {'id': 'someone'},
              }
            ],
          },
        '/search' => {
            'tracks': {
              'items': [
                {
                  'id': 't1',
                  'name': 'Song',
                  'duration_ms': 200000,
                  'artists': [
                    {'id': 'a1', 'name': 'Artist'}
                  ],
                  'album': {
                    'id': 'al1',
                    'name': 'Album',
                    'images': [
                      {'url': 'https://i/c.jpg'}
                    ],
                    'release_date': '2021-05-01',
                  },
                }
              ]
            }
          },
        _ => null,
      };
      req.response.statusCode = body == null ? 404 : 200;
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(body ?? {}));
      req.response.close();
    });
    addTearDown(() => server.close(force: true));

    final vault = _FakeVault({
      'spotify': TokenSet(
          accessToken: 'tok',
          expiresAt: DateTime.now().add(const Duration(hours: 1))),
    });
    final adapter = RustPlatformAdapter(Platform.spotify, vault,
        baseUrl: 'http://127.0.0.1:${server.port}');
    expect(await adapter.isAuthenticated(), isTrue);

    final playlists = await adapter.fetchPlaylists(limit: 5);
    expect(playlists.single.name, 'Road trip');
    expect(playlists.single.trackCount, 12);
    expect(playlists.single.platform, Platform.spotify);

    final tracks = await adapter.search('song', limit: 3);
    expect(tracks.single.title, 'Song');
    expect(tracks.single.artists.single.name, 'Artist');
    expect(tracks.single.album.coverUrl, 'https://i/c.jpg');
    expect(tracks.single.album.releaseDate, DateTime.utc(2021, 5, 1).toLocal());
    expect(tracks.single.durationMs, 200000);

    expect(seen.first.headers.value('authorization'), 'Bearer tok');
    expect(seen.first.uri.queryParameters['limit'], '5');

    await expectLater(adapter.fetchSavedTracks(), throwsA(anything));

    final signedOut = RustPlatformAdapter(Platform.spotify, _FakeVault({}),
        baseUrl: 'http://127.0.0.1:1');
    expect(await signedOut.searchSuggestions('x'), isEmpty);
    await expectLater(signedOut.fetchPlaylists(), throwsException);
  }, skip: skip);
}
