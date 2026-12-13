import 'package:maybe/shared/utils/logger.dart';
import 'package:maybe/shared/utils/result.dart';
import 'backend_api_client.dart';
import 'models.dart';

class AnalyticsApi {
  static const _trackPath = '/analytics/track';
  static const _batchPath = '/analytics/track/batch';
  static const _summaryPath = '/analytics/summary';

  final BackendApiClient _client;

  AnalyticsApi(BackendApiClient client) : _client = client;

  Future<AppResult<bool>> trackEvent(AnalyticsEventPayload event) async {
    try {
      final data = await _client.post<Map<String, dynamic>>(
        _trackPath,
        data: event.toJson(),
      );

      NetworkLogger.d('Analytics event tracked: ${event.eventName}');
      return Success(data['success'] == true);
    } catch (e, stackTrace) {
      NetworkLogger.e('Analytics trackEvent failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.network);
    }
  }

  Future<AppResult<int>> trackBatchEvents(
      List<BatchEventPayload> events) async {
    try {
      final data = await _client.post<Map<String, dynamic>>(
        _batchPath,
        data: {'events': events.map((e) => e.toJson()).toList()},
      );

      final count = data['count'] as int?;
      NetworkLogger.d('Analytics batch tracked: ${events.length} events');
      return Success(count ?? events.length);
    } catch (e, stackTrace) {
      NetworkLogger.e('Analytics trackBatchEvents failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.network);
    }
  }

  Future<AppResult<AnalyticsSummary>> getAnalyticsSummary() async {
    try {
      final data = await _client.get<Map<String, dynamic>>(_summaryPath);

      NetworkLogger.d('Analytics summary fetched');
      return Success(AnalyticsSummary.fromJson(data));
    } catch (e, stackTrace) {
      NetworkLogger.e('Analytics getAnalyticsSummary failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.network);
    }
  }
}
