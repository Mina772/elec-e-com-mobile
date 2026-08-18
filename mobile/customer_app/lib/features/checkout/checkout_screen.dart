import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../cart/cart_repository.dart';
import '../orders/order_repository.dart';
import '../profile/user_repository.dart';
import '../profile/address_form.dart';

/// Multi-step checkout: Address → Shipping → Review & Pay.
/// Totals shown are always the server-computed cart totals; the final
/// authoritative calculation happens server-side at order creation.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  int _step = 0;
  Address? _address;
  String _shippingMethod = 'standard';
  String _paymentMethod = 'paymob';
  bool _placing = false;

  static const _shippingOptions = [
    ('standard', 'Standard delivery', '2–4 business days', 60.0),
    ('express', 'Express delivery', 'Next business day', 120.0),
    ('pickup', 'Store pickup', 'Ready within 24 hours', 0.0),
  ];

  Future<void> _placeOrder() async {
    if (_address == null) return;
    setState(() => _placing = true);
    try {
      final result = await ref.read(orderRepositoryProvider).checkout(
            shippingAddress: _address!,
            shippingMethod: _shippingMethod,
            paymentMethod: _paymentMethod,
            couponCode: ref
                .read(cartControllerProvider)
                .valueOrNull
                ?.totals
                .couponCode,
          );
      // Refresh cart (server clears it on successful order creation).
      await ref.read(cartControllerProvider.notifier).reload();
      if (!mounted) return;
      if (result.checkoutUrl != null) {
        // Paymob: open hosted checkout, then poll server-side status.
        context.pushReplacement(
          '/payment',
          extra: {
            'checkoutUrl': result.checkoutUrl,
            'orderId': result.order.id,
            'orderNumber': result.order.orderNumber,
          },
        );
      } else {
        context.pushReplacement('/order-confirmation/${result.order.id}');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartControllerProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: cart == null || cart.isEmpty
          ? EmptyState(
              title: 'Your cart is empty',
              icon: Icons.shopping_cart_outlined,
              actionLabel: 'Back to store',
              action: () => context.go('/home'),
            )
          : Stepper(
              currentStep: _step,
              type: StepperType.vertical,
              controlsBuilder: (context, details) {
                final isLast = _step == 2;
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _placing
                              ? null
                              : isLast
                                  ? _placeOrder
                                  : () {
                                      if (_step == 0 && _address == null) {
                                        showAppSnackBar(
                                          context,
                                          'Select or add a delivery address',
                                          error: true,
                                        );
                                        return;
                                      }
                                      setState(() => _step += 1);
                                    },
                          child: _placing
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5),
                                )
                              : Text(isLast
                                  ? (_paymentMethod == 'paymob'
                                      ? 'Pay securely'
                                      : 'Place order')
                                  : 'Continue'),
                        ),
                      ),
                      if (_step > 0) ...[
                        const SizedBox(width: AppSpacing.sm),
                        TextButton(
                          onPressed:
                              _placing ? null : () => setState(() => _step -= 1),
                          child: const Text('Back'),
                        ),
                      ],
                    ],
                  ),
                );
              },
              steps: [
                Step(
                  title: const Text('Delivery address'),
                  isActive: _step >= 0,
                  state: _address != null ? StepState.complete : StepState.indexed,
                  content: _AddressStep(
                    selected: _address,
                    onSelected: (a) => setState(() => _address = a),
                  ),
                ),
                Step(
                  title: const Text('Shipping method'),
                  isActive: _step >= 1,
                  content: Column(
                    children: _shippingOptions
                        .map(
                          (o) => Card(
                            child: RadioListTile<String>(
                              value: o.$1,
                              groupValue: _shippingMethod,
                              onChanged: (v) =>
                                  setState(() => _shippingMethod = v!),
                              title: Text(o.$2),
                              subtitle: Text(o.$3),
                              secondary: Text(
                                o.$4 == 0 ? 'Free' : Formatters.compactMoney(o.$4),
                                style:
                                    const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                Step(
                  title: const Text('Review & payment'),
                  isActive: _step >= 2,
                  content: _ReviewStep(
                    cart: cart,
                    address: _address,
                    shippingMethod: _shippingMethod,
                    paymentMethod: _paymentMethod,
                    onPaymentMethodChanged: (v) =>
                        setState(() => _paymentMethod = v),
                  ),
                ),
              ],
            ),
    );
  }
}

class _AddressStep extends ConsumerWidget {
  const _AddressStep({required this.selected, required this.onSelected});

  final Address? selected;
  final ValueChanged<Address> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressesProvider);
    return addresses.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => ErrorState(
        message: 'Could not load addresses.',
        onRetry: () => ref.invalidate(addressesProvider),
      ),
      data: (items) => Column(
        children: [
          ...items.map(
            (a) => Card(
              child: RadioListTile<String>(
                value: a.id ?? a.summary,
                groupValue: selected?.id ?? selected?.summary,
                onChanged: (_) => onSelected(a),
                title: Text('${a.label} — ${a.fullName}'),
                subtitle: Text('${a.summary}\n${a.phone}'),
                isThreeLine: true,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add new address'),
            onPressed: () async {
              final added = await showAddressForm(context, ref);
              if (added != null) {
                ref.invalidate(addressesProvider);
                onSelected(added);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep({
    required this.cart,
    required this.address,
    required this.shippingMethod,
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
  });

  final Cart cart;
  final Address? address;
  final String shippingMethod;
  final String paymentMethod;
  final ValueChanged<String> onPaymentMethodChanged;

  @override
  Widget build(BuildContext context) {
    final t = cart.totals;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...cart.items.map(
          (l) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                AppImage(l.product.primaryImage, width: 44, height: 44, radius: 8),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${l.product.name} ×${l.quantity}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                Text(
                  Formatters.compactMoney(l.lineTotal),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: AppSpacing.lg),
        if (address != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.place_outlined),
            title: Text(address!.label),
            subtitle: Text(address!.summary),
            dense: true,
          ),
        const SizedBox(height: AppSpacing.sm),
        Text('Payment method', style: Theme.of(context).textTheme.titleSmall),
        Card(
          child: RadioListTile<String>(
            value: 'paymob',
            groupValue: paymentMethod,
            onChanged: (v) => onPaymentMethodChanged(v!),
            title: const Text('Pay online (Paymob)'),
            subtitle: const Text('Cards, wallets — secure hosted checkout'),
            secondary: const Icon(Icons.credit_card),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Card(
          child: RadioListTile<String>(
            value: 'cod',
            groupValue: paymentMethod,
            onChanged: (v) => onPaymentMethodChanged(v!),
            title: const Text('Cash on delivery'),
            subtitle: const Text('Pay when your order arrives'),
            secondary: const Icon(Icons.payments_outlined),
          ),
        ),
        const Divider(height: AppSpacing.lg),
        _totalRow(context, 'Subtotal', t.subtotal),
        if (t.discount > 0) _totalRow(context, 'Discount', -t.discount),
        _totalRow(context, 'Tax (14% VAT)', t.tax),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              const Text('Shipping'),
              const Spacer(),
              Text(
                'Calculated at order',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const Divider(),
        Text(
          'Final totals (including shipping) are confirmed by the server when '
          'you place the order.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _totalRow(BuildContext context, String label, double value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text(label),
            const Spacer(),
            Text(
              Formatters.money(value.abs()),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}
