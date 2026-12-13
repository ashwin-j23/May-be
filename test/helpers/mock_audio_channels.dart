import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _audioChannels = [
  'com.ryanheise.audio_session',
  'com.ryanheise.av_audio_session',
  'com.ryanheise.android_audio_manager',
  'com.ryanheise.just_audio.methods',
  'com.ryanheise.audio_service.client.methods',
  'com.ryanheise.audio_service.handler.methods',
];

/// Stubs the native channels used by just_audio, audio_session,
/// audio_service and path_provider so audio classes can be constructed in
/// VM tests. Every call returns null except path lookups, which return a
/// temp directory.
void mockAudioPlatformChannels() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final name in _audioChannels) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
      return null;
    });
  }
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => '/tmp',
  );
}
