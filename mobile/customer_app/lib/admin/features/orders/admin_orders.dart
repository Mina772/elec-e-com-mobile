import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';

const orderStatuses = [
  'pending',
  'confirmed',
  'processing',
  'packed',
  'shipped',
  'out_for_delivery',
  'delivered',
  'cancelled',
  'returned',
];

class AdminOrderQuery {
  const AdminOrderQuery({this.status, this.search = '', this.page = 1});

  final String? status;
  final String search;
  final int page;

  @override
  bool operator ==(Object other) =>
      other is AdminOrderQuery &&
      other.status == status &&
      other.search == search &&
      other.page == page;

  @override
  int get hashCode => Object.hash(status, search, page);
}

final adminOrdersProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, AdminOrderQuery>((ref, q) async {
  return ref.watch(adminApiProvider).get('/admin/orders', query: {
    if (q.status != null) 'status': q.status,
    if (q.search.isNotEmpty) 'q': q.search,
    'page': q.page,
    'limit': 20,
  });
});

final adminOrderDetailsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) async {
  final res = await ref.watch(adminApiProvider).get('/admin/orders/$id');
  return ((res['data'] as Map)['order'] as Map).cast<String, dynamic>();
});

class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key, this.initialStatus});

  final String? initialStatus;

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  late String? _status = widget.initialStatus;
  String _search = '';
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final query = AdminOrderQuery(status: _status, search: _search, page: _page);
    final ordersAsync = ref.watch(adminOrdersProvider(query));
    final money = NumberFormat('#,##0');
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search order number, customer…',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (v) => setState(() {
                _search = v.trim();
                _page = 1;
              }),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: _status == null,
                    onSelected: (_) => setState(() {
                      _status = null;
                      _page = 1;
                    }),
                  ),
                ),
                ...orderStatuses.map(
                  (s) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      label: Text(s),
                      selected: _status == s,
                      onSelected: (_) => setState(() {
                        _status = s;
                        _page = 1;
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ordersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(e is AdminApiException ? e.message : 'Failed to load'),
              ),
              data: (res) {
                final items = (((res['data'] as Map?)?['items']) as List? ?? [])
                    .map((e) => (e as Map).cast<String, dynamic>())
                    .toList();
                if (items.isEmpty) {
                  return const Center(child: Text('No orders match'));
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(adminOrdersProvider(query)),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final o = items[i];
                      final user = (o['user'] is Map) ? o['user'] as Map : null;
                      return Card(
                        child: ListTile(
                          title: Text('${o['orderNumber']}'),
                          subtitle: Text(
                            '${user?['name'] ?? 'Customer'} · ${o['paymentStatus']} · '
                            '${money.format((o['total'] as num?) ?? 0)} EGP',
                          ),
                          trailing: _StatusChip(status: '${o['status']}'),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdminOrderDetailsScreen(orderId: '${o['_id']}'),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'delivered' => AdminColors.success,
      'cancelled' || 'returned' => AdminColors.danger,
      'shipped' || 'out_for_delivery' => AdminColors.info,
      _ => AdminColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class AdminOrderDetailsScreen extends ConsumerWidget {
  const AdminOrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  Future<void> _updateStatus(
      BuildContext context, WidgetRef ref, String current) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: orderStatuses
              .map(
                (s) => ListTile(
                  title: Text(s),
                  trailing: s == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, s),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (selected == null || selected == current) return;
    try {
      await ref.read(adminApiProvider).patch(
        '/admin/orders/$orderId',
        body: {'status': selected},
      );
      ref.invalidate(adminOrderDetailsProvider(orderId));
      ref.invalidate(adminOrdersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Status → $selected')));
      }
    } on AdminApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  Future<void> _updateTracking(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final tracking = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tracking number'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'e.g. EG123456789'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (tracking == null || tracking.isEmpty) return;
    try {
      await ref.read(adminApiProvider).patch(
        '/admin/orders/$orderId',
        body: {'trackingNumber': tracking},
      );
      ref.invalidate(adminOrderDetailsProvider(orderId));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Tracking updated')));
      }
    } on AdminApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(adminOrderDetailsProvider(orderId));
    final money = NumberFormat('#,##0.00');
    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(e is AdminApiException ? e.message : 'Failed to load'),
        ),
        data: (o) {
          final items = (o['items'] as List? ?? [])
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList();
          final address =
              (o['shippingAddress'] as Map?)?.cast<String, dynamic>();
          final user = (o['user'] as Map?)?.cast<String, dynamic>();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${o['orderNumber']}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  _StatusChip(status: '${o['status']}'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Payment: ${o['paymentMethod']} — ${o['paymentStatus']}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              if (user != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text('${user['name']}'),
                    subtitle: Text('${user['email']}'),
                  ),
                ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ...items.map(
                      (item) => ListTile(
                        dense: true,
                        title: Text(
                          '${item['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('×${item['quantity']}'),
                        trailing: Text(
                          '${money.format((item['lineTotal'] as num?) ?? 0)} EGP',
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text(
                        'Total',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      trailing: Text(
                        '${money.format((o['total'] as num?) ?? 0)} EGP',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (address != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text('${address['fullName']} — ${address['phone']}'),
                    subtitle: Text(
                      '${address['line1']}, ${address['city']}, ${address['country'] ?? 'Egypt'}',
                    ),
                  ),
                ),
              if (o['trackingNumber'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Tracking: ${o['trackingNumber']}'),
                ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => _updateStatus(context, ref, '${o['status']}'),
                icon: const Icon(Icons.sync),
                label: const Text('Update status'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _updateTracking(context, ref),
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Set tracking number'),
              ),
            ],
          );
        },
      ),
    );
  }
}
