import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/quality_selector.dart';
import 'package:maybe/core/platform/platform_adapter_factory.dart';
import 'package:maybe/shared/models/unified.dart';

import '../../helpers/fake_platform_adapter.dart';

void _register(StreamConfig config) {
  PlatformAdapterFactory.registerAdapter(
    Platform.spotify,
    FakePlatformAdapter(streamConfig: config),
  );
}

StreamConfig _config({List<StreamOption>? streams}) => StreamConfig(
      url: 'https://example.com/stream.mp3',
      bitrate: 320,
      format: 'mp3',
      expiresAt: DateTime(2030, 1, 1),
      streams: streams,
    );

void main() {
  final selector = QualitySelector();
  final track = fakeTrack(streamUrl: 'https://example.com/local.mp3');

  setUp(() async => PlatformAdapterFactory.logoutAll());

  group('QualitySelector.selectBestStream', () {
    test('falls back to the track stream when no adapter is registered',
        () async {
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.premium);
      expect(result.url, 'https://example.com/local.mp3');
      expect(result.bitrate, track.bitrate);
      expect(result.format, 'mp3');
    });

    test('returns the adapter config when it lists no stream options',
        () async {
      _register(_config());
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.premium);
      expect(result.url, 'https://example.com/stream.mp3');
    });

    test('returns the adapter config when the option list is empty', () async {
      _register(_config(streams: const []));
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.premium);
      expect(result.url, 'https://example.com/stream.mp3');
    });

    test('caps free users at 160 kbps', () async {
      _register(_config(streams: const [
        StreamOption(url: 'u320', bitrate: 320, format: 'mp3'),
        StreamOption(url: 'u160', bitrate: 160, format: 'mp3'),
        StreamOption(url: 'u128', bitrate: 128, format: 'mp3'),
      ]));
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.free);
      expect(result.url, 'u160');
      expect(result.bitrate, 160);
    });

    test('gives premium users the highest bitrate', () async {
      _register(_config(streams: const [
        StreamOption(url: 'u160', bitrate: 160, format: 'mp3'),
        StreamOption(url: 'u1411', bitrate: 1411, format: 'flac'),
      ]));
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.premium);
      expect(result.url, 'u1411');
      expect(result.format, 'flac');
    });

    test('prefers mp3 over aac at the same bitrate', () async {
      _register(_config(streams: const [
        StreamOption(url: 'aac', bitrate: 320, format: 'aac'),
        StreamOption(url: 'mp3', bitrate: 320, format: 'mp3'),
      ]));
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.premium);
      expect(result.url, 'mp3');
    });

    test('uses the full list when nothing fits the free tier', () async {
      _register(_config(streams: const [
        StreamOption(url: 'u320', bitrate: 320, format: 'mp3'),
      ]));
      final result =
          await selector.selectBestStream(track, UserSubscriptionTier.free);
      expect(result.url, 'u320');
    });
  });

  group('QualitySelector helpers', () {
    test('getPreferredQuality maps tiers', () {
      expect(selector.getPreferredQuality(UserSubscriptionTier.premium),
          AudioQuality.lossless);
      expect(selector.getPreferredQuality(UserSubscriptionTier.free),
          AudioQuality.high);
    });

    test('isStreamUrlExpired treats the last five minutes as expired', () {
      final soon = StreamConfig(
        url: '',
        bitrate: 0,
        format: 'mp3',
        expiresAt: DateTime.now().add(const Duration(minutes: 2)),
      );
      final later = StreamConfig(
        url: '',
        bitrate: 0,
        format: 'mp3',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
      expect(selector.isStreamUrlExpired(soon), isTrue);
      expect(selector.isStreamUrlExpired(later), isFalse);
    });
  });
}
