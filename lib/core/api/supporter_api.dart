import 'package:maybe/shared/utils/logger.dart';
import 'package:maybe/shared/utils/result.dart';
import 'backend_api_client.dart';
import 'models.dart';

class SupporterApi {
  static const _statusPath = '/supporter/status';
  static const _tiersPath = '/supporter/tiers';
  static const _checkoutPath = '/supporter/checkout';

  final BackendApiClient _client;

  SupporterApi(BackendApiClient client) : _client = client;

  Future<AppResult<SupporterStatus>> getSupporterStatus() async {
    try {
      final data = await _client.get<Map<String, dynamic>>(_statusPath);

      NetworkLogger.d('Supporter status fetched: ${data['tier']}');
      return Success(SupporterStatus.fromJson(data));
    } catch (e, stackTrace) {
      NetworkLogger.e('getSupporterStatus failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.network);
    }
  }

  Future<AppResult<List<SupporterTier>>> getSupporterTiers() async {
    try {
      final data = await _client.get<Map<String, dynamic>>(_tiersPath);

      final tiersJson = data['tiers'] as List<dynamic>;
      NetworkLogger.d('Supporter tiers fetched: ${tiersJson.length} tiers');
      return Success(tiersJson
          .map((e) => SupporterTier.fromJson(e as Map<String, dynamic>))
          .toList());
    } catch (e, stackTrace) {
      NetworkLogger.e('getSupporterTiers failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.network);
    }
  }

  Future<AppResult<CheckoutSession>> createCheckoutSession({
    required String tier,
    String provider = 'stripe',
  }) async {
    try {
      final data = await _client.post<Map<String, dynamic>>(
        _checkoutPath,
        data: {
          'tier': tier,
          'provider': provider,
        },
      );

      NetworkLogger.d('Checkout session created for tier: $tier');
      return Success(CheckoutSession.fromJson(data));
    } catch (e, stackTrace) {
      NetworkLogger.e('createCheckoutSession failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.network);
    }
  }
}
