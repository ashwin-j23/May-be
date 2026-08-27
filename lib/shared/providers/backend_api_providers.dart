import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/api/analytics_api.dart';
import '../../core/api/app_auth_token_provider.dart';
import '../../core/api/backend_api_client.dart';
import '../../core/api/supporter_api.dart';

final appAuthTokenProvider = Provider<AppAuthTokenProvider>((ref) {
  return AppAuthTokenProvider(const FlutterSecureStorage());
});

final backendApiClientProvider = Provider<BackendApiClient>((ref) {
  final tokenProvider = ref.watch(appAuthTokenProvider);
  return BackendApiClient(tokenProvider: tokenProvider);
});

final analyticsApiProvider = Provider<AnalyticsApi>((ref) {
  final client = ref.watch(backendApiClientProvider);
  return AnalyticsApi(client);
});

final supporterApiProvider = Provider<SupporterApi>((ref) {
  final client = ref.watch(backendApiClientProvider);
  return SupporterApi(client);
});
