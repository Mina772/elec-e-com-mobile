import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers/core_providers.dart';
import '../auth/auth_repository.dart';

/// All cart mutations round-trip through the backend, which is the single
/// source of truth for prices, stock and totals.
class CartRepository {
  CartRepository(this._ref);

  final Ref _ref;

  Cart _parse(Map<String, dynamic> envelope) =>
      Cart.fromJson((envelope['data'] as Map).cast<String, dynamic>());

  Future<Cart> fetch() async =>
      _parse(await _ref.read(apiClientProvider).get('/cart'));

  Future<Cart> addItem(String productId, {int quantity = 1, String? variantSku}) async =>
      _parse(await _ref.read(apiClientProvider).post('/cart/items', body: {
        'productId': productId,
        'quantity': quantity,
        if (variantSku != null) 'variantSku': variantSku,
      }));

  Future<Cart> updateQuantity(String productId, int quantity, {String? variantSku}) async =>
      _parse(await _ref.read(apiClientProvider).patch('/cart/items', body: {
        'productId': productId,
        'quantity': quantity,
        if (variantSku != null) 'variantSku': variantSku,
      }));

  Future<Cart> removeItem(String productId, {String? variantSku}) async =>
      _parse(await _ref.read(apiClientProvider).delete(
            '/cart/items/$productId'
            '${variantSku != null ? '?variantSku=${Uri.encodeQueryComponent(variantSku)}' : ''}',
          ));

  Future<Cart> applyCoupon(String code) async =>
      _parse(await _ref.read(apiClientProvider).post('/cart/coupon', body: {'code': code}));

  Future<Cart> removeCoupon() async =>
      _parse(await _ref.read(apiClientProvider).delete('/cart/coupon'));

  Future<Cart> clear() async =>
      _parse(await _ref.read(apiClientProvider).delete('/cart'));
}

final cartRepositoryProvider = Provider<CartRepository>((ref) => CartRepository(ref));

class CartController extends AsyncNotifier<Cart> {
  @override
  Future<Cart> build() async {
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) return Cart.empty;
    return ref.read(cartRepositoryProvider).fetch();
  }

  Future<void> _mutate(Future<Cart> Function(CartRepository repo) op) async {
    final repo = ref.read(cartRepositoryProvider);
    state = await AsyncValue.guard(() => op(repo));
  }

  Future<void> add(String productId, {int quantity = 1, String? variantSku}) =>
      _mutate((r) => r.addItem(productId, quantity: quantity, variantSku: variantSku));

  Future<void> updateQuantity(String productId, int quantity, {String? variantSku}) =>
      _mutate((r) => r.updateQuantity(productId, quantity, variantSku: variantSku));

  Future<void> remove(String productId, {String? variantSku}) =>
      _mutate((r) => r.removeItem(productId, variantSku: variantSku));

  Future<void> applyCoupon(String code) => _mutate((r) => r.applyCoupon(code));

  Future<void> removeCoupon() => _mutate((r) => r.removeCoupon());

  Future<void> clear() => _mutate((r) => r.clear());

  Future<void> reload() => _mutate((r) => r.fetch());
}

final cartControllerProvider =
    AsyncNotifierProvider<CartController, Cart>(CartController.new);

final cartCountProvider = Provider<int>((ref) {
  return ref.watch(cartControllerProvider).valueOrNull?.itemCount ?? 0;
});
