import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:soundbridge/shared/constants/app_config.dart';
import 'package:soundbridge/shared/utils/logger.dart';
import 'package:soundbridge/shared/utils/result.dart';

abstract class AuthTokenProvider {
  Future<String?> getAppToken();
  Future<void> clearAppToken();
}

class BackendApiClient {
  late final Dio _dio;
  final AuthTokenProvider _tokenProvider;

  BackendApiClient({
    required AuthTokenProvider tokenProvider,
    Dio? dio,
  }) : _tokenProvider = tokenProvider {
    _dio = dio ??
        Dio(
          BaseOptions(
            baseUrl: AppConfig.current.baseUrl,
            contentType: 'application/json',
            responseType: ResponseType.json,
          ),
        );

    _dio.interceptors.add(_createAuthInterceptor());

    if (AppConfig.current.enableLogging) {
      _dio.interceptors.add(
        PrettyDioLogger(
          requestHeader: true,
          requestBody: true,
          responseBody: true,
          responseHeader: false,
          compact: false,
        ),
      );
    }
  }

  Dio get dio => _dio;

  Interceptor _createAuthInterceptor() => InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenProvider.getAppToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          if (error.response?.statusCode == 401) {
            await _tokenProvider.clearAppToken();
          }
          return handler.next(error);
        },
      );

  AppError _mapError(DioException error) {
    NetworkLogger.e('Request failed', error: error);

    if (error.type == DioExceptionType.badResponse) {
      final status = error.response?.statusCode ?? 0;
      if (status >= 500) return AppError.serverError;
      if (status == 401 || status == 403) return AppError.authExpired;
      if (status == 404 || status == 422) return AppError.invalidInput;
    }

    return AppError.unknown;
  }

  Future<AppResult<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
      return Success(response.data as T);
    } on DioException catch (e) {
      return Failure(_mapError(e));
    } catch (e, stackTrace) {
      NetworkLogger.e('Unexpected GET error', error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }

  Future<AppResult<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return Success(response.data as T);
    } on DioException catch (e) {
      return Failure(_mapError(e));
    } catch (e, stackTrace) {
      NetworkLogger.e('Unexpected POST error', error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }

  Future<AppResult<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return Success(response.data as T);
    } on DioException catch (e) {
      return Failure(_mapError(e));
    } catch (e, stackTrace) {
      NetworkLogger.e('Unexpected PUT error', error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }

  Future<AppResult<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return Success(response.data as T);
    } on DioException catch (e) {
      return Failure(_mapError(e));
    } catch (e, stackTrace) {
      NetworkLogger.e('Unexpected DELETE error', error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }

  Future<AppResult<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return Success(response.data as T);
    } on DioException catch (e) {
      return Failure(_mapError(e));
    } catch (e, stackTrace) {
      NetworkLogger.e('Unexpected PATCH error', error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }

  Future<void> dispose() async {
    await _dio.close();
  }
}
