import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../auth/auth_repository.dart';
import '../cart/cart_repository.dart';
import 'wishlist_repository.dart';

class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Wishlist')),
        body: EmptyState(
          icon: Icons.lock_outline,
          title: 'Sign in to view your wishlist',
          actionLabel: 'Sign in',
          action: () => context.go('/login'),
        ),
      );
    }
    final wishlistAsync = ref.watch(wishlistControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Wishlist')),
      body: wishlistAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorState(
          message: 'Could not load your wishlist.',
          onRetry: () => ref.invalidate(wishlistControllerProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.favorite_border,
              title: 'No favorites yet',
              subtitle: 'Tap the heart on any product to save it here.',
              actionLabel: 'Browse products',
              action: () => context.go('/home'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, i) {
              final product = items[i];
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: () => context.push('/product/${product.slug}'),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Row(
                      children: [
                        AppImage(product.primaryImage,
                            width: 80, height: 80, radius: AppRadius.md),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                Formatters.compactMoney(product.price),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12),
                                    ),
                                    onPressed: product.inStock
                                        ? () async {
                                            try {
                                              await ref
                                                  .read(cartControllerProvider
                                                      .notifier)
                                                  .add(product.id);
                                              await ref
                                                  .read(wishlistControllerProvider
                                                      .notifier)
                                                  .toggle(product);
                                              if (context.mounted) {
                                                showAppSnackBar(
                                                    context, 'Moved to cart');
                                              }
                                            } on ApiException catch (e) {
                                              if (context.mounted) {
                                                showAppSnackBar(context, e.message,
                                                    error: true);
                                              }
                                            }
                                          }
                                        : null,
                                    icon: const Icon(Icons.shopping_cart_outlined,
                                        size: 16),
                                    label: Text(product.inStock
                                        ? 'Move to cart'
                                        : 'Out of stock'),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Remove',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => ref
                                        .read(wishlistControllerProvider.notifier)
                                        .toggle(product),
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
            },
          );
        },
      ),
    );
  }
}
