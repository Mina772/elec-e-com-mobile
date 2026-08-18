import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers/core_providers.dart';
import '../auth/auth_repository.dart';

class WishlistRepository {
  WishlistRepository(this._ref);

  final Ref _ref;

  Future<List<Product>> fetch() async {
    final res =
        await _ref.read(apiClientProvider).get<Map<String, dynamic>>('/wishlist');
    final data = res['data'];
    final list = data is Map ? (data['products'] as List? ?? []) : (data as List? ?? []);
    return list
        .map((p) => Product.fromJson((p as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<void> add(String productId) async {
    await _ref
        .read(apiClientProvider)
        .post('/wishlist', body: {'productId': productId});
  }

  Future<void> remove(String productId) async {
    await _ref.read(apiClientProvider).delete('/wishlist/$productId');
  }
}

final wishlistRepositoryProvider =
    Provider<WishlistRepository>((ref) => WishlistRepository(ref));

class WishlistController extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) return const [];
    return ref.read(wishlistRepositoryProvider).fetch();
  }

  bool contains(String productId) =>
      state.valueOrNull?.any((p) => p.id == productId) ?? false;

  /// Optimistic toggle with rollback on failure.
  Future<void> toggle(Product product) async {
    final current = state.valueOrNull ?? const <Product>[];
    final exists = current.any((p) => p.id == product.id);
    state = AsyncData(
      exists
          ? current.where((p) => p.id != product.id).toList()
          : [...current, product],
    );
    try {
      final repo = ref.read(wishlistRepositoryProvider);
      exists ? await repo.remove(product.id) : await repo.add(product.id);
    } catch (_) {
      state = AsyncData(current); // rollback
      rethrow;
    }
  }
}

final wishlistControllerProvider =
    AsyncNotifierProvider<WishlistController, List<Product>>(WishlistController.new);
