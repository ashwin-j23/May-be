import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import '../../shared/models/unified.dart';
import '../../shared/constants/app_config.dart';

class BackendApiClient {
  static final BackendApiClient _instance = BackendApiClient._internal();
  factory BackendApiClient() => _instance;
  BackendApiClient._internal();

  late final Dio _dio;
  bool _initialized = false;

  void initialize() {
    if (_initialized) return;
    _initialized = true;
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.current.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
    ));
    if (AppConfig.current.enableLogging) {
      _dio.interceptors.add(PrettyDioLogger(
        requestHeader: true,
        requestBody: true,
        responseHeader: false,
        responseBody: false,
        error: true,
        compact: true,
      ));
    }
  }

  // Generic HTTP methods for API clients
  Future<T> get<T>(String path, {Map<String, dynamic>? queryParameters}) async {
    final response = await _dio.get(path, queryParameters: queryParameters);
    return response.data as T;
  }

  Future<T> post<T>(String path,
      {dynamic data, Map<String, dynamic>? queryParameters}) async {
    final response =
        await _dio.post(path, data: data, queryParameters: queryParameters);
    return response.data as T;
  }

  Future<T> put<T>(String path, {dynamic data}) async {
    final response = await _dio.put(path, data: data);
    return response.data as T;
  }

  Future<T> delete<T>(String path) async {
    final response = await _dio.delete(path);
    return response.data as T;
  }

  // Existing API methods
  Future<Map<String, dynamic>> searchTracks(String query,
      {Platform platform = Platform.unknown, int limit = 20}) async {
    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'track',
      'platform': platform.name,
      'limit': limit,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> searchArtists(String query,
      {Platform platform = Platform.unknown, int limit = 20}) async {
    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'artist',
      'platform': platform.name,
      'limit': limit,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> searchAlbums(String query,
      {Platform platform = Platform.unknown, int limit = 20}) async {
    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'album',
      'platform': platform.name,
      'limit': limit,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getTrack(
      String sourceId, Platform platform) async {
    final response = await _dio.get('/tracks/$sourceId', queryParameters: {
      'platform': platform.name,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPlaylist(String playlistId, Platform platform,
      {int limit = 50, int offset = 0}) async {
    final response = await _dio.get('/playlists/$playlistId', queryParameters: {
      'platform': platform.name,
      'limit': limit,
      'offset': offset,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> proxyStream(String trackId, Platform platform,
      {AudioQuality quality = AudioQuality.high}) async {
    final response = await _dio.get('/stream/proxy', queryParameters: {
      'trackId': trackId,
      'platform': platform.name,
      'quality': quality.name,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getLibrarySummary(Platform platform) async {
    final response = await _dio.get('/library/summary', queryParameters: {
      'platform': platform.name,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getSavedTracks(Platform platform,
      {int limit = 50, int offset = 0}) async {
    final response = await _dio.get('/library/tracks', queryParameters: {
      'platform': platform.name,
      'limit': limit,
      'offset': offset,
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPlaylists(Platform platform,
      {int limit = 50, int offset = 0}) async {
    final response = await _dio.get('/library/playlists', queryParameters: {
      'platform': platform.name,
      'limit': limit,
      'offset': offset,
    });
    return response.data as Map<String, dynamic>;
  }
}
