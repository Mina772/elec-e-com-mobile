import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/admin_theme.dart';

const staffRoles = {'admin', 'manager', 'inventory_manager', 'support'};

class AdminUser {
  const AdminUser({required this.id, required this.name, required this.email, required this.role});

  final String id;
  final String name;
  final String email;
  final String role;

  bool get isStaff => staffRoles.contains(role);

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
        id: (json['_id'] ?? json['id']).toString(),
        name: (json['name'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        role: (json['role'] ?? '') as String,
      );
}

class AdminAuthController extends AsyncNotifier<AdminUser?> {
  @override
  Future<AdminUser?> build() async {
    ref.read(adminSessionExpiredProvider.notifier).state = () {
      state = const AsyncData(null);
    };
    final api = ref.read(adminApiProvider);
    if (!await api.hasSession()) return null;
    try {
      final res = await api.get('/auth/me');
      final userJson =
          ((res['data'] as Map)['user'] ?? res['data']) as Map;
      final user = AdminUser.fromJson(userJson.cast<String, dynamic>());
      return user.isStaff ? user : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> login(String email, String password) async {
    final api = ref.read(adminApiProvider);
    final res = await api.post('/auth/login', body: {'email': email, 'password': password});
    final data = (res['data'] as Map).cast<String, dynamic>();
    final user = AdminUser.fromJson((data['user'] as Map).cast<String, dynamic>());
    if (!user.isStaff) {
      throw const AdminApiException(
        'This account does not have staff access.',
        code: 'FORBIDDEN',
        statusCode: 403,
      );
    }
    final tokens = (data['tokens'] as Map).cast<String, dynamic>();
    await api.saveTokens(tokens['accessToken'] as String, tokens['refreshToken'] as String);
    state = AsyncData(user);
  }

  Future<void> logout() async {
    await ref.read(adminApiProvider).clearTokens();
    state = const AsyncData(null);
  }
}

final adminAuthProvider =
    AsyncNotifierProvider<AdminAuthController, AdminUser?>(AdminAuthController.new);

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      await ref
          .read(adminAuthProvider.notifier)
          .login(_email.text.trim(), _password.text);
      if (mounted) context.go('/dashboard');
    } on AdminApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.admin_panel_settings,
                    size: 64, color: AdminColors.primary),
                const SizedBox(height: 16),
                Text(
                  'ElectroMart Admin',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Staff sign-in',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _password,
                  obscureText: _obscure,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Sign in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
