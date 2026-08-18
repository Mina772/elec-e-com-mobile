import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../auth/auth_repository.dart';
import '../notifications/notification_repository.dart';
import 'address_form.dart';
import 'user_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: EmptyState(
          icon: Icons.person_outline,
          title: 'You are not signed in',
          actionLabel: 'Sign in',
          action: () => context.go('/login'),
        ),
      );
    }
    final adminPath = switch (user.role) {
      'admin' || 'manager' => '/admin',
      'inventory_manager' => '/admin/products',
      'support' => '/admin/orders',
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primary.withOpacity(0.12),
                child: Text(
                  user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
              ),
              title: Text(user.name,
                  style: Theme.of(context).textTheme.titleMedium),
              subtitle: Text(user.email),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
            if (adminPath != null)
            _tile(context, Icons.admin_panel_settings_outlined, 'Admin panel',
                  () => context.push(adminPath)),
          _tile(context, Icons.receipt_long_outlined, 'My orders',
              () => context.push('/orders')),
          _tile(context, Icons.favorite_border, 'Wishlist',
              () => context.go('/wishlist')),
          _tile(context, Icons.place_outlined, 'Addresses',
              () => context.push('/addresses')),
          _tile(context, Icons.notifications_none, 'Notifications',
              () => context.push('/notifications')),
          _tile(context, Icons.settings_outlined, 'Settings',
              () => context.push('/settings')),
          _tile(context, Icons.lock_outline, 'Security',
              () => context.push('/security')),
          _tile(context, Icons.help_outline, 'Help & support', () {
            showAppSnackBar(context, 'Contact support@electromart.dev');
          }),
          _tile(context, Icons.info_outline, 'About', () {
            showAboutDialog(
              context: context,
              applicationName: 'ElectroMart',
              applicationVersion: '1.0.0',
              applicationLegalese: 'Premium electronics, delivered.',
            );
          }),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }

  Widget _tile(
      BuildContext context, IconData icon, String title, VoidCallback onTap) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesAsync = ref.watch(addressesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Addresses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final added = await showAddressForm(context, ref);
          if (added != null) ref.invalidate(addressesProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('Add address'),
      ),
      body: addressesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorState(
          message: 'Could not load addresses.',
          onRetry: () => ref.invalidate(addressesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.place_outlined,
              title: 'No addresses yet',
              subtitle: 'Add a delivery address for faster checkout.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              final address = items[i];
              return Card(
                child: ListTile(
                  leading: Icon(
                    address.isDefault ? Icons.home : Icons.place_outlined,
                    color: address.isDefault ? AppColors.primary : null,
                  ),
                  title: Text('${address.label} — ${address.fullName}'),
                  subtitle: Text('${address.summary}\n${address.phone}'),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'edit') {
                        final updated =
                            await showAddressForm(context, ref, existing: address);
                        if (updated != null) ref.invalidate(addressesProvider);
                      } else if (action == 'delete') {
                        try {
                          await ref
                              .read(userRepositoryProvider)
                              .deleteAddress(address.id!);
                          ref.invalidate(addressesProvider);
                        } on ApiException catch (e) {
                          if (context.mounted) {
                            showAppSnackBar(context, e.message, error: true);
                          }
                        }
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Column(
              children: ThemeMode.values
                  .map(
                    (mode) => RadioListTile<ThemeMode>(
                      title: Text(switch (mode) {
                        ThemeMode.system => 'System default',
                        ThemeMode.light => 'Light',
                        ThemeMode.dark => 'Dark',
                      }),
                      value: mode,
                      groupValue: themeMode,
                      onChanged: (m) =>
                          ref.read(themeModeProvider.notifier).setMode(m!),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Language', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Column(
              children: [
                RadioListTile<String?>(
                  title: const Text('System default'),
                  value: null,
                  groupValue: locale?.languageCode,
                  onChanged: (_) =>
                      ref.read(localeProvider.notifier).setLocale(null),
                ),
                RadioListTile<String?>(
                  title: const Text('English'),
                  value: 'en',
                  groupValue: locale?.languageCode,
                  onChanged: (_) => ref
                      .read(localeProvider.notifier)
                      .setLocale(const Locale('en')),
                ),
                RadioListTile<String?>(
                  title: const Text('العربية'),
                  value: 'ar',
                  groupValue: locale?.languageCode,
                  onChanged: (_) => ref
                      .read(localeProvider.notifier)
                      .setLocale(const Locale('ar')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (_next.text.length < 8) {
      showAppSnackBar(context, 'New password must be at least 8 characters',
          error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      _current.clear();
      _next.clear();
      if (mounted) showAppSnackBar(context, 'Password updated');
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAccount() async {
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'This permanently deactivates your account. Enter your password to confirm.'),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .deleteAccount(passwordController.text);
      if (mounted) {
        ref.invalidate(authControllerProvider);
        context.go('/login');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Security')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text('Change password', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _current,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Current password'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _next,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password'),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _saving ? null : _changePassword,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('Update password'),
          ),
          const Divider(height: AppSpacing.xxl),
          Text('Danger zone', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete account'),
            onPressed: _deleteAccount,
          ),
        ],
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(notificationRepositoryProvider).markAllRead();
              ref.invalidate(notificationsProvider);
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: notificationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(
          message: e is ApiException && e.isAuth
              ? 'Sign in to view notifications.'
              : 'Could not load notifications.',
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (page) {
          if (page.items.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none,
              title: 'No notifications',
              subtitle: 'Order and promotion updates will appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: page.items.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              final n = page.items[i];
              return Card(
                child: ListTile(
                  leading: Icon(
                    switch (n.type) {
                      'order' => Icons.receipt_long_outlined,
                      'payment' => Icons.credit_card,
                      'promotion' => Icons.local_offer_outlined,
                      'stock' => Icons.inventory_2_outlined,
                      _ => Icons.notifications_none,
                    },
                    color: n.read ? null : AppColors.primary,
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                        fontWeight: n.read ? FontWeight.w500 : FontWeight.w800),
                  ),
                  subtitle: Text('${n.message}\n${Formatters.dateTime(n.createdAt)}'),
                  isThreeLine: true,
                  onTap: () async {
                    await ref.read(notificationRepositoryProvider).markRead(n.id);
                    ref.invalidate(notificationsProvider);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
