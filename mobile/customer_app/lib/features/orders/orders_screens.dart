import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import 'order_repository.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: ordersAsync.when(
        loading: () => ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: 4,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, __) => const SkeletonBox(height: 110, radius: AppRadius.lg),
        ),
        error: (e, _) => ErrorState(
          message: e is ApiException && e.isAuth
              ? 'Sign in to view your orders.'
              : 'Could not load your orders.',
          onRetry: () => ref.invalidate(ordersProvider),
        ),
        data: (page) {
          if (page.items.isEmpty) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              subtitle: 'Your purchases will appear here.',
              actionLabel: 'Start shopping',
              action: () => context.go('/home'),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(ordersProvider.future),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: page.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, i) {
                final order = page.items[i];
                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    onTap: () => context.push('/order/${order.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  order.orderNumber,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              OrderStatusChip(status: order.status),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            '${order.items.length} item(s) · ${Formatters.money(order.totals.total)}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            Formatters.dateTime(order.createdAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (order.canRetryPayment) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              '⚠ Payment ${order.paymentStatus} — tap to retry',
                              style: const TextStyle(
                                color: AppColors.warning,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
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

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'delivered' => AppColors.success,
      'cancelled' || 'returned' => AppColors.danger,
      'shipped' || 'out_for_delivery' => AppColors.primary,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Text(
        Formatters.orderStatusLabel(status),
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class OrderDetailsScreen extends ConsumerWidget {
  const OrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  static const _timeline = [
    'pending',
    'confirmed',
    'processing',
    'packed',
    'shipped',
    'out_for_delivery',
    'delivered',
  ];

  Future<void> _cancel(BuildContext context, WidgetRef ref, Order order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel order?'),
        content: Text('Order ${order.orderNumber} will be cancelled and any '
            'reserved stock released.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(orderRepositoryProvider).cancel(order.id);
      ref.invalidate(orderDetailsProvider(orderId));
      ref.invalidate(ordersProvider);
      if (context.mounted) showAppSnackBar(context, 'Order cancelled');
    } on ApiException catch (e) {
      if (context.mounted) showAppSnackBar(context, e.message, error: true);
    }
  }

  Future<void> _retryPayment(
      BuildContext context, WidgetRef ref, Order order) async {
    try {
      final url = await ref.read(orderRepositoryProvider).retryPayment(order.id);
      if (context.mounted) {
        context.push('/payment', extra: {
          'checkoutUrl': url,
          'orderId': order.id,
          'orderNumber': order.orderNumber,
        });
      }
    } on ApiException catch (e) {
      if (context.mounted) showAppSnackBar(context, e.message, error: true);
    }
  }

  Future<void> _reorder(BuildContext context, WidgetRef ref, Order order) async {
    try {
      await ref.read(orderRepositoryProvider).reorder(order.id);
      if (context.mounted) {
        showAppSnackBar(context, 'Items added to cart');
        context.push('/cart');
      }
    } on ApiException catch (e) {
      if (context.mounted) showAppSnackBar(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(orderDetailsProvider(orderId));
    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorState(
          message: 'Could not load this order.',
          onRetry: () => ref.invalidate(orderDetailsProvider(orderId)),
        ),
        data: (order) => RefreshIndicator(
          onRefresh: () => ref.refresh(orderDetailsProvider(orderId).future),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(order.orderNumber,
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  OrderStatusChip(status: order.status),
                ],
              ),
              Text(
                Formatters.dateTime(order.createdAt),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (order.status != 'cancelled' && order.status != 'returned') ...[
                Text('Tracking', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: _Timeline(order: order, stages: _timeline),
                  ),
                ),
                if (order.trackingNumber != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text('Tracking number: ${order.trackingNumber}'),
                  ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Text('Items', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Card(
                child: Column(
                  children: order.items
                      .map(
                        (item) => ListTile(
                          leading: AppImage(item.image,
                              width: 48, height: 48, radius: 8),
                          title: Text(item.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                              '×${item.quantity} · ${Formatters.compactMoney(item.unitPrice)}'),
                          trailing: Text(
                            Formatters.compactMoney(item.lineTotal),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Payment', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      _row(context, 'Method',
                          order.paymentMethod == 'cod' ? 'Cash on delivery' : 'Paymob'),
                      _row(context, 'Status', order.paymentStatus),
                      const Divider(),
                      _row(context, 'Subtotal',
                          Formatters.money(order.totals.subtotal)),
                      if (order.totals.discount > 0)
                        _row(context, 'Discount',
                            '-${Formatters.money(order.totals.discount)}'),
                      _row(context, 'Shipping',
                          Formatters.money(order.totals.shipping)),
                      _row(context, 'Tax', Formatters.money(order.totals.tax)),
                      _row(context, 'Total', Formatters.money(order.totals.total),
                          bold: true),
                    ],
                  ),
                ),
              ),
              if (order.shippingAddress != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Text('Delivery address',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(order.shippingAddress!.fullName),
                    subtitle: Text(
                        '${order.shippingAddress!.summary}\n${order.shippingAddress!.phone}'),
                    isThreeLine: true,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              if (order.canRetryPayment)
                FilledButton.icon(
                  onPressed: () => _retryPayment(context, ref, order),
                  icon: const Icon(Icons.credit_card),
                  label: const Text('Retry payment'),
                ),
              if (order.canCancel) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                  onPressed: () => _cancel(context, ref, order),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel order'),
                ),
              ],
              if (order.status == 'delivered') ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => _reorder(context, ref, order),
                  icon: const Icon(Icons.replay),
                  label: const Text('Reorder'),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label,
              style: bold
                  ? Theme.of(context).textTheme.titleSmall
                  : Theme.of(context).textTheme.bodySmall),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 16 : 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order, required this.stages});

  final Order order;
  final List<String> stages;

  @override
  Widget build(BuildContext context) {
    final currentIndex = stages.indexOf(order.status);
    final eventByStatus = {
      for (final e in order.statusHistory) e.status: e,
    };
    return Column(
      children: List.generate(stages.length, (i) {
        final reached = i <= currentIndex;
        final event = eventByStatus[stages[i]];
        final isLast = i == stages.length - 1;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: reached
                          ? AppColors.success
                          : Theme.of(context).dividerTheme.color,
                    ),
                    child: reached
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: i < currentIndex
                            ? AppColors.success
                            : Theme.of(context).dividerTheme.color,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Formatters.orderStatusLabel(stages[i]),
                        style: TextStyle(
                          fontWeight: reached ? FontWeight.w700 : FontWeight.w500,
                          color: reached
                              ? null
                              : Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                      if (event != null)
                        Text(
                          Formatters.dateTime(event.at),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
