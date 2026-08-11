import 'package:soundbridge/shared/utils/logger.dart';
import 'package:soundbridge/shared/utils/result.dart';
import 'backend_api_client.dart';
import 'models.dart';

class SupporterApi {
  static const _statusPath = '/supporter/status';
  static const _tiersPath = '/supporter/tiers';
  static const _checkoutPath = '/supporter/checkout';

  final BackendApiClient _client;

  SupporterApi(BackendApiClient client) : _client = client;

  Future<AppResult<SupporterStatus>> getSupporterStatus() async {
    final result = await _client.get<Map<String, dynamic>>(
      _statusPath,
    );

    return result.map((data) {
      NetworkLogger.d('Supporter status fetched: ${data['tier']}');
      return SupporterStatus.fromJson(data);
    });
  }

  Future<AppResult<List<SupporterTier>>> getSupporterTiers() async {
    final result = await _client.get<Map<String, dynamic>>(
      _tiersPath,
    );

    return result.map((data) {
      final tiersJson = data['tiers'] as List<dynamic>;
      NetworkLogger.d('Supporter tiers fetched: ${tiersJson.length} tiers');
      return tiersJson
          .map((e) => SupporterTier.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<AppResult<CheckoutSession>> createCheckoutSession({
    required String tier,
    String provider = 'stripe',
  }) async {
    final result = await _client.post<Map<String, dynamic>>(
      _checkoutPath,
      data: {
        'tier': tier,
        'provider': provider,
      },
    );

    return result.map((data) {
      NetworkLogger.d('Checkout session created for tier: $tier');
      return CheckoutSession.fromJson(data);
    });
  }
}
