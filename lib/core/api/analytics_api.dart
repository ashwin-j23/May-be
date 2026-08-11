import 'package:soundbridge/shared/utils/logger.dart';
import 'package:soundbridge/shared/utils/result.dart';
import 'backend_api_client.dart';
import 'models.dart';

class AnalyticsApi {
  static const _trackPath = '/analytics/track';
  static const _batchPath = '/analytics/track/batch';
  static const _summaryPath = '/analytics/summary';

  final BackendApiClient _client;

  AnalyticsApi(BackendApiClient client) : _client = client;

  Future<AppResult<bool>> trackEvent(AnalyticsEventPayload event) async {
    final result = await _client.post<Map<String, dynamic>>(
      _trackPath,
      data: event.toJson(),
    );

    return result.map((data) {
      NetworkLogger.d('Analytics event tracked: ${event.eventName}');
      return data['success'] == true;
    });
  }

  Future<AppResult<int>> trackBatchEvents(List<BatchEventPayload> events) async {
    final result = await _client.post<Map<String, dynamic>>(
      _batchPath,
      data: {'events': events.map((e) => e.toJson()).toList()},
    );

    return result.map((data) {
      final count = data['count'] as int?;
      NetworkLogger.d('Analytics batch tracked: ${events.length} events');
      return count ?? events.length;
    });
  }

  Future<AppResult<AnalyticsSummary>> getAnalyticsSummary() async {
    final result = await _client.get<Map<String, dynamic>>(
      _summaryPath,
    );

    return result.map((data) {
      NetworkLogger.d('Analytics summary fetched');
      return AnalyticsSummary.fromJson(data);
    });
  }
}
