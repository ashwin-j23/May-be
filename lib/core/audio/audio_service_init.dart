import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'audio_handler.dart';

Future<void> initAudioService() async {
  final config = AudioServiceConfig(
    androidNotificationChannelId: kIsWeb
        ? null
        : 'com.soundbridge.channel.audio',
    androidNotificationChannelName:
        kIsWeb ? null : 'SoundBridge Playback',
    androidNotificationOngoing: true,
    androidShowNotificationBadge: true,
    androidNotificationIcon:
        kIsWeb ? null : 'mipmap/ic_launcher',
    androidNotificationColor: const Color(0xFF4895EF),
    androidNotificationChannelDescription:
        'Controls for music playback',
    fastForwardInterval: const Duration(seconds: 10),
    rewindInterval: const Duration(seconds: 10),
    notificationClickStartsActivity: true,
    notificationOngoing: true,
    allowsBackgroundPlayback: true,
    androidNotificationChannelImportance:
        NotificationChannelImportance.max,
    androidNotificationChannelShowBadge: true,
    androidNotificationChannelEnableVibration: true,
    androidNotificationChannelVibrationPattern: [0, 250, 250, 250],
    androidNotificationChannelLockScreenVisibility:
        AndroidNotificationVisibility.public,
  );

  await AudioService.init(
    builder: () => SoundBridgeAudioHandler(),
    config: config,
  );
}
