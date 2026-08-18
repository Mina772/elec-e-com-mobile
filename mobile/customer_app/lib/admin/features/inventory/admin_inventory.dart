import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';

final lowStockProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async {
    final res = await ref.watch(adminApiProvider).get('/admin/inventory/low-stock');
    return (((res['data'] as Map?)?['products']) as List? ?? [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
  },
);

final stockHistoryProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, productId) async {
  final res = await ref
      .watch(adminApiProvider)
      .get('/admin/inventory/history', query: {'productId': productId});
  return (((res['data'] as Map?)?['items']) as List? ?? [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

class AdminInventoryScreen extends ConsumerWidget {
  const AdminInventoryScreen({super.key});

  Future<void> _adjustStock(
      BuildContext context, WidgetRef ref, Map<String, dynamic> product) async {
    final qtyController = TextEditingController();
    final reasonController = TextEditingController();
    final result = await showDialog<(int, String)>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Adjust stock — ${product['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Current stock: ${product['stock']}'),
            const SizedBox(height: 12),
            TextField(
              controller: qtyController,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(
                labelText: 'Adjustment (+/-)',
                hintText: 'e.g. +50 or -3',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final qty = int.tryParse(qtyController.text.replaceAll('+', ''));
              if (qty == null || qty == 0) return;
              Navigator.pop(context, (qty, reasonController.text.trim()));
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (result == null) return;
    try {
      await ref.read(adminApiProvider).post(
        '/admin/inventory/adjust',
        body: {
          'productId': product['_id'],
          'delta': result.$1,
          if (result.$2.isNotEmpty) 'note': result.$2,
        },
      );
      ref.invalidate(lowStockProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Stock adjusted')));
      }
    } on AdminApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  void _showHistory(
      BuildContext context, WidgetRef ref, Map<String, dynamic> product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        builder: (context, scroll) => Consumer(
          builder: (context, ref, _) {
            final history =
                ref.watch(stockHistoryProvider('${product['_id']}'));
            return history.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) =>
                  const Center(child: Text('Could not load history')),
              data: (items) => ListView(
                controller: scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Stock history — ${product['name']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty) const Text('No transactions yet'),
                  ...items.map(
                    (t) => ListTile(
                      dense: true,
                      leading: Icon(
                        ((t['quantity'] as num?) ?? 0) >= 0
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        color: ((t['quantity'] as num?) ?? 0) >= 0
                            ? AdminColors.success
                            : AdminColors.danger,
                      ),
                      title: Text('${t['type']} · ${t['quantity']}'),
                      subtitle: Text(
                        '${t['note'] ?? t['reference'] ?? ''} ${t['createdAt'] ?? ''}',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lowStock = ref.watch(lowStockProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory — low stock')),
      body: lowStock.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(e is AdminApiException ? e.message : 'Failed to load'),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text('✅ No products below their low-stock threshold'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(lowStockProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final p = items[i];
                return Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.warning_amber_rounded,
                      color: AdminColors.warning,
                    ),
                    title: Text('${p['name']}'),
                    subtitle: Text(
                      'SKU ${p['sku']} · stock ${p['stock']} '
                      '(threshold ${p['lowStockThreshold'] ?? 5})',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (a) {
                        if (a == 'adjust') _adjustStock(context, ref, p);
                        if (a == 'history') _showHistory(context, ref, p);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'adjust', child: Text('Adjust stock')),
                        PopupMenuItem(value: 'history', child: Text('History')),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
