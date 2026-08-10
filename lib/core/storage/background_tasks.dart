import 'package:workmanager/workmanager.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../storage/offline_schema.dart';
import '../auth/token_vault.dart';
import '../platform/platform_adapter_factory.dart';

class BackgroundTaskManager {
  static const String _tokenRefreshTask = 'token_refresh_task';
  static const String _metadataSyncTask = 'metadata_sync_task';
  static const String _downloadProcessTask = 'download_process_task';

  static Future<void> initialize() async {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false,
    );

    // Register periodic token refresh (every hour)
    await Workmanager().registerPeriodicTask(
      _tokenRefreshTask,
      _tokenRefreshTask,
      frequency: const Duration(hours: 1),
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
    );

    // Register periodic metadata sync (every 6 hours)
    await Workmanager().registerPeriodicTask(
      _metadataSyncTask,
      _metadataSyncTask,
      frequency: const Duration(hours: 6),
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
    );

    // Register download processing (every 15 minutes)
    await Workmanager().registerPeriodicTask(
      _downloadProcessTask,
      _downloadProcessTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
    );
  }

  static Future<void> initializeBackgroundService() async {
    final service = FlutterBackgroundService();
    
    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onStart,
        autoStart: true,
        isForegroundMode: true,
        notificationChannelId: 'com.soundbridge.background',
        initialNotificationTitle: 'SoundBridge',
        initialNotificationContent: 'Running in background',
        foregroundServiceTypes: [AndroidForegroundType.mediaPlayback],
      ),
      iosConfiguration: IosConfiguration(
        autoStart: true,
        onForeground: onStart,
        onBackground: onIosBackground,
      ),
    );

    service.startService();
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    switch (task) {
      case 'token_refresh_task':
        await _refreshTokens();
        return true;
      case 'metadata_sync_task':
        await _syncMetadata();
        return true;
      case 'download_process_task':
        await _processDownloads();
        return true;
      default:
        return false;
    }
  });
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  // Keep service alive
  while (true) {
    await Future.delayed(const Duration(seconds: 30));
    
    if (service is AndroidServiceInstance) {
      if (await service.isForegroundService()) {
        service.setForegroundNotificationInfo(
          title: 'SoundBridge',
          content: 'Ready to play',
        );
      }
    }
  }
}

Future<void> _refreshTokens() async {
  // Token refresh would be handled by the platform adapters
  // This is a placeholder for the actual implementation
  print('Background: Refreshing tokens...');
}

Future<void> _syncMetadata() async {
  // Metadata sync would fetch latest playlists/tracks
  print('Background: Syncing metadata...');
}

Future<void> _processDownloads() async {
  // Process any queued downloads
  print('Background: Processing downloads...');
}