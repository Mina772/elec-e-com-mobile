import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../auth/auth_repository.dart';
import 'cart_repository.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final _couponController = TextEditingController();
  bool _applyingCoupon = false;

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim();
    if (code.isEmpty) return;
    setState(() => _applyingCoupon = true);
    try {
      await ref.read(cartControllerProvider.notifier).applyCoupon(code);
      if (mounted) showAppSnackBar(context, 'Coupon applied 🎉');
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _applyingCoupon = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final cartAsync = ref.watch(cartControllerProvider);

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cart')),
        body: EmptyState(
          icon: Icons.lock_outline,
          title: 'Sign in to view your cart',
          actionLabel: 'Sign in',
          action: () => context.go('/login'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Cart')),
      body: cartAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(
          message: e is ApiException ? e.message : 'Could not load your cart.',
          onRetry: () => ref.read(cartControllerProvider.notifier).reload(),
        ),
        data: (cart) {
          if (cart.isEmpty) {
            return EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              subtitle: 'Browse the store and add products you love.',
              actionLabel: 'Start shopping',
              action: () => context.go('/home'),
            );
          }
          return Column(
            children: [
              if (cart.warnings.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(AppSpacing.md),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: cart.warnings
                        .map((w) => Text(
                              '⚠️ $w',
                              style: const TextStyle(fontSize: 13),
                            ))
                        .toList(),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => ref.read(cartControllerProvider.notifier).reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, i) => _CartLineTile(line: cart.items[i]),
                  ),
                ),
              ),
              _CartSummary(
                cart: cart,
                couponController: _couponController,
                applyingCoupon: _applyingCoupon,
                onApplyCoupon: _applyCoupon,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CartLineTile extends ConsumerWidget {
  const _CartLineTile({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(cartControllerProvider.notifier);
    return Dismissible(
      key: ValueKey('${line.product.id}-${line.variantSku}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) =>
          controller.remove(line.product.id, variantSku: line.variantSku),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(line.product.primaryImage,
                  width: 84, height: 84, radius: AppRadius.md),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    if (line.variantSku != null)
                      Text(
                        line.variantSku!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (line.issue != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          _issueLabel(line.issue!),
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Text(
                          Formatters.compactMoney(line.unitPrice),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        const Spacer(),
                        QuantityStepper(
                          quantity: line.quantity,
                          max: line.product.stock.clamp(1, 10),
                          onChanged: (q) => controller.updateQuantity(
                            line.product.id,
                            q,
                            variantSku: line.variantSku,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _issueLabel(String issue) => switch (issue) {
        'OUT_OF_STOCK' => 'Out of stock — remove to continue',
        'PARTIAL_STOCK' => 'Quantity reduced to available stock',
        'UNAVAILABLE' => 'No longer available',
        'PRICE_CHANGED' => 'Price was updated',
        _ => issue,
      };
}

class _CartSummary extends ConsumerWidget {
  const _CartSummary({
    required this.cart,
    required this.couponController,
    required this.applyingCoupon,
    required this.onApplyCoupon,
  });

  final Cart cart;
  final TextEditingController couponController;
  final bool applyingCoupon;
  final VoidCallback onApplyCoupon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = cart.totals;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t.couponCode == null)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: couponController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        hintText: 'Coupon code',
                        prefixIcon: Icon(Icons.local_offer_outlined),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: applyingCoupon ? null : onApplyCoupon,
                    style: FilledButton.styleFrom(minimumSize: const Size(90, 52)),
                    child: applyingCoupon
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Apply'),
                  ),
                ],
              )
            else
              Row(
                children: [
                  const Icon(Icons.local_offer, color: AppColors.success, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${t.couponCode} applied',
                    style: const TextStyle(
                        color: AppColors.success, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () =>
                        ref.read(cartControllerProvider.notifier).removeCoupon(),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.sm),
            _row(context, 'Subtotal', t.subtotal),
            if (t.discount > 0) _row(context, 'Discount', -t.discount, accent: true),
            _row(context, 'Shipping', t.shipping),
            _row(context, 'Tax (14% VAT)', t.tax),
            const Divider(),
            _row(context, 'Total', t.total, bold: true),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed:
                  cart.items.any((l) => l.issue == 'OUT_OF_STOCK' || l.issue == 'UNAVAILABLE')
                      ? null
                      : () => context.push('/checkout'),
              child: const Text('Checkout'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, double value,
      {bool bold = false, bool accent = false}) {
    final style = TextStyle(
      fontSize: bold ? 17 : 14,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: accent ? AppColors.success : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label, style: style),
          const Spacer(),
          Text(Formatters.money(value.abs()) , style: style),
        ],
      ),
    );
  }
}
