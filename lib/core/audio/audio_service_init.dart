import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'audio_handler.dart';

Future<void> initAudioService() async {
  final config = AudioServiceConfig(
    androidNotificationChannelId: kIsWeb
        ? ''
        : 'com.soundbridge.channel.audio',
    androidNotificationChannelName:
        kIsWeb ? '' : 'SoundBridge Playback',
    androidNotificationOngoing: true,
    androidShowNotificationBadge: true,
    androidNotificationIcon:
        kIsWeb ? '' : 'mipmap/ic_launcher',
    fastForwardInterval: const Duration(seconds: 10),
    rewindInterval: const Duration(seconds: 10),
  );

  await AudioService.init(
    builder: () => SoundBridgeAudioHandler(),
    config: config,
  );
}