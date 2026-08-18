import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';
import '../auth/admin_auth.dart';

final adminCustomersProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, search) async {
  return ref.watch(adminApiProvider).get('/admin/users', query: {
    if (search.isNotEmpty) 'q': search,
    'limit': 30,
  });
});

class AdminCustomersScreen extends ConsumerStatefulWidget {
  const AdminCustomersScreen({super.key});

  @override
  ConsumerState<AdminCustomersScreen> createState() =>
      _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends ConsumerState<AdminCustomersScreen> {
  String _search = '';

  Future<void> _toggleActive(Map<String, dynamic> customer) async {
    final active = customer['isActive'] != false;
    try {
      await ref.read(adminApiProvider).patch(
        '/admin/users/${customer['_id']}/status',
        body: {'isActive': !active},
      );
      ref.invalidate(adminCustomersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(active ? 'Account deactivated' : 'Account activated'),
          ),
        );
      }
    } on AdminApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  Future<void> _changeRole(Map<String, dynamic> customer) async {
    const roles = ['customer', 'support', 'inventory_manager', 'manager', 'admin'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: roles
              .map(
                (r) => ListTile(
                  title: Text(r),
                  trailing:
                      r == customer['role'] ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, r),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (selected == null || selected == customer['role']) return;
    try {
      await ref.read(adminApiProvider).patch(
        '/admin/users/${customer['_id']}/role',
        body: {'role': selected},
      );
      ref.invalidate(adminCustomersProvider);
    } on AdminApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(adminCustomersProvider(_search));
    final me = ref.watch(adminAuthProvider).valueOrNull;
    final isAdmin = me?.role == 'admin';
    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search name or email…',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (v) => setState(() => _search = v.trim()),
            ),
          ),
          Expanded(
            child: customersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(e is AdminApiException ? e.message : 'Failed to load'),
              ),
              data: (res) {
                final items = (((res['data'] as Map?)?['items']) as List? ?? [])
                    .map((e) => (e as Map).cast<String, dynamic>())
                    .toList();
                if (items.isEmpty) {
                  return const Center(child: Text('No customers found'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final c = items[i];
                    final active = c['isActive'] != false;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            '${c['name']}'.isNotEmpty
                                ? '${c['name']}'[0].toUpperCase()
                                : '?',
                          ),
                        ),
                        title: Text('${c['name']}'),
                        subtitle: Text(
                          '${c['email']} · ${c['role']}'
                          '${active ? '' : ' · DEACTIVATED'}',
                          style: TextStyle(
                            color: active ? null : AdminColors.danger,
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'toggle') _toggleActive(c);
                            if (action == 'role') _changeRole(c);
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'toggle',
                              child: Text(active ? 'Deactivate' : 'Activate'),
                            ),
                            if (isAdmin)
                              const PopupMenuItem(
                                value: 'role',
                                child: Text('Change role'),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
