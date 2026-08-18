import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Admin API client with token attach + single-flight refresh.
class AdminApiException implements Exception {
  const AdminApiException(this.message, {this.code = 'UNKNOWN', this.statusCode});

  final String message;
  final String code;
  final int? statusCode;

  bool get isAuth => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

class AdminApiClient {
  AdminApiClient({Dio? dio, FlutterSecureStorage? storage, this.onSessionExpired})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ),
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: const String.fromEnvironment(
                  'API_BASE_URL',
                  defaultValue: 'http://10.0.2.2:5000/api/v1',
                ),
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 20),
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['noAuth'] != true) {
            final token = await _storage.read(key: _kAccess);
            if (token != null) options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.contains('/auth/refresh') &&
              error.requestOptions.extra['retried'] != true) {
            if (await _refresh()) {
              try {
                final opts = error.requestOptions..extra['retried'] = true;
                opts.headers['Authorization'] =
                    'Bearer ${await _storage.read(key: _kAccess)}';
                return handler.resolve(await _dio.fetch(opts));
              } on DioException catch (e) {
                return handler.next(e);
              }
            }
            onSessionExpired?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  static const _kAccess = 'em_access_token';
  static const _kRefresh = 'em_refresh_token';

  final Dio _dio;
  final FlutterSecureStorage _storage;
  final void Function()? onSessionExpired;
  Completer<bool>? _refreshing;

  Future<void> saveTokens(String access, String refresh) async {
    await _storage.write(key: _kAccess, value: access);
    await _storage.write(key: _kRefresh, value: refresh);
  }

  Future<void> clearTokens() async {
    await _storage.delete(key: _kAccess);
    await _storage.delete(key: _kRefresh);
  }

  Future<bool> hasSession() async => await _storage.read(key: _kAccess) != null;

  Future<bool> _refresh() async {
    if (_refreshing != null) return _refreshing!.future;
    final completer = _refreshing = Completer<bool>();
    try {
      final refresh = await _storage.read(key: _kRefresh);
      if (refresh == null) {
        completer.complete(false);
      } else {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: {'refreshToken': refresh},
          options: Options(extra: {'noAuth': true}),
        );
        final data = res.data?['data'] as Map<String, dynamic>?;
        if (data?['accessToken'] != null) {
          await saveTokens(
            data!['accessToken'] as String,
            data['refreshToken'] as String,
          );
          completer.complete(true);
        } else {
          await clearTokens();
          completer.complete(false);
        }
      }
    } catch (_) {
      await clearTokens();
      completer.complete(false);
    } finally {
      _refreshing = null;
    }
    return completer.future;
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _run(() => _dio.get(path, queryParameters: query));

  Future<Map<String, dynamic>> post(String path, {Object? body}) =>
      _run(() => _dio.post(path, data: body));

  Future<Map<String, dynamic>> patch(String path, {Object? body}) =>
      _run(() => _dio.patch(path, data: body));

  Future<Map<String, dynamic>> delete(String path, {Object? body}) =>
      _run(() => _dio.delete(path, data: body));

  Future<Map<String, dynamic>> upload(String path, FormData form) =>
      _run(() => _dio.post(path, data: form));

  Future<Map<String, dynamic>> _run(Future<Response> Function() call) async {
    try {
      final res = await call();
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw const AdminApiException(
          'Cannot reach the server. Check your connection.',
          code: 'NETWORK',
        );
      }
      final data = e.response?.data;
      if (data is Map && data['error'] is Map) {
        final err = data['error'] as Map;
        throw AdminApiException(
          (err['message'] ?? 'Request failed') as String,
          code: (err['code'] ?? 'UNKNOWN') as String,
          statusCode: e.response?.statusCode,
        );
      }
      throw AdminApiException(
        'Unexpected error (${e.response?.statusCode ?? '??'})',
        statusCode: e.response?.statusCode,
      );
    }
  }
}

final adminSessionExpiredProvider = StateProvider<void Function()?>((ref) => null);

final adminApiProvider = Provider<AdminApiClient>((ref) {
  return AdminApiClient(
    onSessionExpired: () => ref.read(adminSessionExpiredProvider)?.call(),
  );
});
