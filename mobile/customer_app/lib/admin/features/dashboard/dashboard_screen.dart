import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';
import '../auth/admin_auth.dart';

final dashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async {
    final res = await ref.watch(adminApiProvider).get('/admin/dashboard');
    return (res['data'] as Map).cast<String, dynamic>();
  },
);

final salesSeriesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async {
    final res = await ref
        .watch(adminApiProvider)
        .get('/admin/analytics/sales', query: {'period': 'daily', 'days': 14});
    return (((res['data'] as Map?)?['series']) as List? ?? [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
  },
);

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    final user = ref.watch(adminAuthProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          if (user != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: Chip(
                  avatar: const Icon(Icons.badge_outlined, size: 16),
                  label: Text(user.role),
                ),
              ),
            ),
        ],
      ),
      body: dash.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(e is AdminApiException ? e.message : 'Failed to load dashboard'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(dashboardProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (data) {
          final money = NumberFormat('#,##0');
          num n(String key) => (data[key] as num?) ?? 0;
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(dashboardProvider);
              ref.invalidate(salesSeriesProvider);
              await ref.read(dashboardProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                GridView.count(
                  crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.5,
                  children: [
                    _KpiCard(
                      label: 'Revenue (EGP)',
                      value: money.format(n('revenue')),
                      icon: Icons.payments_outlined,
                      color: AdminColors.success,
                    ),
                    _KpiCard(
                      label: 'Orders',
                      value: money.format(n('totalOrders')),
                      icon: Icons.receipt_long_outlined,
                      color: AdminColors.primary,
                      onTap: () => context.push('/admin/orders'),
                    ),
                    _KpiCard(
                      label: 'Customers',
                      value: money.format(n('customers')),
                      icon: Icons.people_outline,
                      color: AdminColors.info,
                      onTap: () => context.push('/admin/customers'),
                    ),
                    _KpiCard(
                      label: 'Products',
                      value: money.format(n('products')),
                      icon: Icons.inventory_2_outlined,
                      color: AdminColors.warning,
                      onTap: () => context.push('/admin/products'),
                    ),
                    _KpiCard(
                      label: 'Pending orders',
                      value: money.format(n('pendingOrders')),
                      icon: Icons.hourglass_top,
                      color: AdminColors.warning,
                      onTap: () => context.push('/admin/orders?status=pending'),
                    ),
                    _KpiCard(
                      label: 'Low stock',
                      value: money
                          .format((data['lowStockProducts'] as List? ?? []).length),
                      icon: Icons.warning_amber_outlined,
                      color: AdminColors.danger,
                      onTap: () => context.push('/admin/inventory'),
                    ),
                    _KpiCard(
                      label: 'Failed payments',
                      value: money.format(n('failedPayments')),
                      icon: Icons.credit_card_off_outlined,
                      color: AdminColors.danger,
                    ),
                    _KpiCard(
                      label: 'Avg order (EGP)',
                      value: money.format(n('averageOrderValue')),
                      icon: Icons.trending_up,
                      color: AdminColors.success,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Sales — last 14 days',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                const _SalesChart(),
                const SizedBox(height: 24),
                Text('Top products', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                ...((data['topProducts'] as List? ?? []).map((p) {
                  final prod = (p as Map).cast<String, dynamic>();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.star_outline),
                      title: Text('${prod['name'] ?? 'Product'}'),
                      trailing: Text(
                        '${prod['soldCount'] ?? 0} sold',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  );
                })),
                const SizedBox(height: 24),
                Text('Recent orders', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                ...((data['recentOrders'] as List? ?? []).map((o) {
                  final order = (o as Map).cast<String, dynamic>();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text('${order['orderNumber']}'),
                      subtitle: Text('${order['status']}'),
                      trailing: Text(
                        '${money.format((order['total'] as num?) ?? 0)} EGP',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onTap: () => context.push('/admin/orders/${order['_id']}'),
                    ),
                  );
                })),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const Spacer(),
              Text(
                value,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _SalesChart extends ConsumerWidget {
  const _SalesChart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(salesSeriesProvider);
    return SizedBox(
      height: 220,
      child: series.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Chart unavailable')),
        data: (points) {
          if (points.isEmpty) {
            return const Center(child: Text('No sales data yet'));
          }
          final spots = <FlSpot>[];
          for (var i = 0; i < points.length; i++) {
            spots.add(
              FlSpot(i.toDouble(), ((points[i]['revenue'] as num?) ?? 0).toDouble()),
            );
          }
          return Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 20, 8),
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      strokeWidth: 0.6,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles:
                        const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles:
                        const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: (points.length / 4).clamp(1, 100).toDouble(),
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= points.length) {
                            return const SizedBox.shrink();
                          }
                          final label = '${points[i]['period'] ?? i}';
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              label.length > 5
                                  ? label.substring(label.length - 5)
                                  : label,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 46,
                        getTitlesWidget: (v, meta) => Text(
                          NumberFormat.compact().format(v),
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: AdminColors.primary,
                      barWidth: 3,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AdminColors.primary.withOpacity(0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
