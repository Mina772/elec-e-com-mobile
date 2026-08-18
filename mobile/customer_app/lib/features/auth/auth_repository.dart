import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/core_providers.dart';
import '../../core/storage/token_storage.dart';

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  Future<AppUser> login({required String email, required String password}) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    return _persistSession(res);
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/register',
      body: {
        'name': name,
        'email': email,
        'password': password,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      },
    );
    return _persistSession(res);
  }

  Future<AppUser> _persistSession(Map<String, dynamic> envelope) async {
    final data = (envelope['data'] as Map).cast<String, dynamic>();
    final tokenPayload = data['tokens'];
    final tokens = tokenPayload is Map
        ? tokenPayload.cast<String, dynamic>()
        : data;
    await _tokens.saveTokens(
      access: tokens['accessToken'] as String,
      refresh: tokens['refreshToken'] as String,
    );
    return AppUser.fromJson((data['user'] as Map).cast<String, dynamic>());
  }

  Future<AppUser?> currentUser() async {
    final access = await _tokens.accessToken;
    if (access == null) return null;
    final res = await _api.get<Map<String, dynamic>>('/auth/me');
    return AppUser.fromJson(
      ((res['data'] as Map)['user'] as Map? ?? res['data'] as Map)
          .cast<String, dynamic>(),
    );
  }

  Future<void> logout() async {
    try {
      final refresh = await _tokens.refreshToken;
      if (refresh != null) {
        await _api.post('/auth/logout', body: {'refreshToken': refresh});
      }
    } catch (_) {
      // Best effort — local session is cleared regardless.
    } finally {
      await _tokens.clear();
    }
  }

  Future<void> forgotPassword(String email) async {
    await _api.post('/auth/forgot-password', body: {'email': email});
  }

  Future<void> resetPassword({required String token, required String password}) async {
    await _api.post('/auth/reset-password', body: {'token': token, 'password': password});
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _api.post(
      '/auth/change-password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  Future<void> deleteAccount(String password) async {
    await _api.delete('/auth/account', body: {'password': password});
    await _tokens.clear();
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  );
});

/// Global auth state: null = signed out.
class AuthController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    // Register global session-expired handling for the ApiClient.
    ref.read(apiClientProvider).onSessionExpired = () {
      state = const AsyncData(null);
    };
    try {
      return await ref.read(authRepositoryProvider).currentUser();
    } catch (_) {
      return null; // Offline / expired session → start signed out.
    }
  }

  Future<void> login(String email, String password) async {
    final user =
        await ref.read(authRepositoryProvider).login(email: email, password: password);
    state = AsyncData(user);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    final user = await ref
        .read(authRepositoryProvider)
        .register(name: name, email: email, password: password, phone: phone);
    state = AsyncData(user);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  Future<void> refreshProfile() async {
    final user = await ref.read(authRepositoryProvider).currentUser();
    state = AsyncData(user);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AppUser?>(AuthController.new);
