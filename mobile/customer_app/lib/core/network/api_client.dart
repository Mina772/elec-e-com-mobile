import 'dart:async';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Central HTTP client.
///
/// - Attaches the access token to every request.
/// - Transparently refreshes an expired access token (single-flight) and
///   retries the failed request once.
/// - Normalizes backend envelope errors into [ApiException].
class ApiClient {
  ApiClient({required TokenStorage tokenStorage, Dio? dio, this.onSessionExpired})
      : _tokens = tokenStorage,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
                headers: {'Accept': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['noAuth'] != true) {
            final token = await _tokens.accessToken;
            if (token != null) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final response = error.response;
          final isRefreshCall =
              error.requestOptions.path.contains('/auth/refresh');
          if (response?.statusCode == 401 &&
              !isRefreshCall &&
              error.requestOptions.extra['retried'] != true) {
            final refreshed = await _refreshTokens();
            if (refreshed) {
              try {
                final opts = error.requestOptions..extra['retried'] = true;
                final token = await _tokens.accessToken;
                opts.headers['Authorization'] = 'Bearer $token';
                final result = await _dio.fetch(opts);
                return handler.resolve(result);
              } on DioException catch (e) {
                return handler.next(e);
              }
            } else {
              onSessionExpired?.call();
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  final TokenStorage _tokens;
  void Function()? onSessionExpired;

  Completer<bool>? _refreshing;

  /// Single-flight refresh: concurrent 401s share one refresh call.
  Future<bool> _refreshTokens() async {
    if (_refreshing != null) return _refreshing!.future;
    final completer = _refreshing = Completer<bool>();
    try {
      final refresh = await _tokens.refreshToken;
      if (refresh == null) {
        completer.complete(false);
        return completer.future;
      }
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refresh},
        options: Options(extra: {'noAuth': true}),
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      final access = data?['accessToken'] as String?;
      final newRefresh = data?['refreshToken'] as String?;
      if (access != null && newRefresh != null) {
        await _tokens.saveTokens(access: access, refresh: newRefresh);
        completer.complete(true);
      } else {
        await _tokens.clear();
        completer.complete(false);
      }
    } catch (_) {
      await _tokens.clear();
      completer.complete(false);
    } finally {
      _refreshing = null;
    }
    return completer.future;
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _request<T>(() => _dio.get(path, queryParameters: query));

  Future<T> post<T>(String path, {Object? body, Map<String, String>? headers}) =>
      _request<T>(
        () => _dio.post(path, data: body, options: Options(headers: headers)),
      );

  Future<T> patch<T>(String path, {Object? body}) =>
      _request<T>(() => _dio.patch(path, data: body));

  Future<T> put<T>(String path, {Object? body}) =>
      _request<T>(() => _dio.put(path, data: body));

  Future<T> delete<T>(String path, {Object? body}) =>
      _request<T>(() => _dio.delete(path, data: body));

  /// Returns the full envelope map: {success, data, message, meta?}.
  Future<T> _request<T>(Future<Response> Function() run) async {
    try {
      final res = await run();
      return res.data as T;
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  ApiException _toApiException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          message: 'The request timed out. Please try again.',
          code: 'TIMEOUT',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'Cannot reach the server. Check your internet connection.',
          code: 'NETWORK',
        );
      default:
        break;
    }
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final error = data['error'];
      if (error is Map<String, dynamic>) {
        return ApiException(
          message: (error['message'] ?? 'Something went wrong.') as String,
          code: (error['code'] ?? 'UNKNOWN') as String,
          statusCode: e.response?.statusCode,
          details: error['details'],
        );
      }
      if (data['message'] is String) {
        return ApiException(
          message: data['message'] as String,
          statusCode: e.response?.statusCode,
        );
      }
    }
    return ApiException(
      message: 'Unexpected server error. Please try again.',
      code: 'SERVER',
      statusCode: e.response?.statusCode,
    );
  }
}
