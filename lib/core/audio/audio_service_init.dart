import 'package:audio_service/audio_service.dart';
import 'audio_handler.dart';

Future<void> initAudioService() async {
  await AudioService.init(
    builder: () => SoundBridgeAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.soundbridge.channel.audio',
      androidNotificationChannelName: 'SoundBridge Playback',
      androidNotificationOngoing: true,
      androidShowNotificationBadge: true,
      androidNotificationIcon: 'mipmap/ic_launcher',
      fastForwardInterval: Duration(seconds: 10),
      rewindInterval: Duration(seconds: 10),
    ),
  );
}