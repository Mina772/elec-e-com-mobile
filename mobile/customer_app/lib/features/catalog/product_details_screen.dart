import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../cart/cart_repository.dart';
import '../wishlist/wishlist_repository.dart';
import 'catalog_repository.dart';

class ProductDetailsScreen extends ConsumerStatefulWidget {
  const ProductDetailsScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  int _imageIndex = 0;
  int _quantity = 1;
  ProductVariant? _variant;
  bool _addingToCart = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(recentlyViewedProvider.notifier).add(widget.slug);
    });
  }

  Future<void> _addToCart(Product product, {bool buyNow = false}) async {
    if (product.variants.isNotEmpty && _variant == null) {
      showAppSnackBar(context, 'Please select a variant first', error: true);
      return;
    }
    setState(() => _addingToCart = true);
    try {
      HapticFeedback.mediumImpact();
      await ref.read(cartControllerProvider.notifier).add(
            product.id,
            quantity: _quantity,
            variantSku: _variant?.sku,
          );
      if (!mounted) return;
      if (buyNow) {
        context.push('/cart');
      } else {
        showAppSnackBar(context, 'Added to cart ✓');
      }
    } on ApiException catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          e.isAuth ? 'Sign in to add items to your cart' : e.message,
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _addingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productDetailsProvider(widget.slug));
    return Scaffold(
      body: productAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => SafeArea(
          child: Column(
            children: [
              AppBar(leading: const BackButton()),
              Expanded(
                child: ErrorState(
                  message: e is ApiException && e.statusCode == 404
                      ? 'This product is no longer available.'
                      : 'Could not load product details.',
                  onRetry: () => ref.invalidate(productDetailsProvider(widget.slug)),
                ),
              ),
            ],
          ),
        ),
        data: (product) => _buildDetails(context, product),
      ),
      bottomNavigationBar: productAsync.maybeWhen(
        data: (product) => _buildBottomBar(context, product),
        orElse: () => null,
      ),
    );
  }

  Widget _buildDetails(BuildContext context, Product product) {
    final wished = ref
            .watch(wishlistControllerProvider)
            .valueOrNull
            ?.any((p) => p.id == product.id) ??
        false;
    final images = product.images.isNotEmpty
        ? product.images
        : [if (product.primaryImage.isNotEmpty) product.primaryImage];
    final effectiveStock = _variant?.stock ?? product.stock;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 360,
          actions: [
            WishlistHeart(
              isWishlisted: wished,
              onToggle: () => ref
                  .read(wishlistControllerProvider.notifier)
                  .toggle(product)
                  .catchError(
                    (_) => showAppSnackBar(
                      context,
                      'Sign in to use your wishlist',
                      error: true,
                    ),
                  ),
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share',
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(text: 'Check out ${product.name} on ElectroMart!'),
                );
                showAppSnackBar(context, 'Product link copied');
              },
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Column(
              children: [
                Expanded(
                  child: images.isEmpty
                      ? const AppImage('')
                      : GestureDetector(
                          onTap: () => _openZoom(context, images),
                          child: PageView.builder(
                            itemCount: images.length,
                            onPageChanged: (i) => setState(() => _imageIndex = i),
                            itemBuilder: (_, i) =>
                                AppImage(images[i], fit: BoxFit.contain),
                          ),
                        ),
                ),
                if (images.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        images.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _imageIndex ? 20 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _imageIndex
                                ? AppColors.primary
                                : AppColors.primary.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (product.brand != null)
                      Text(
                        product.brand!.name.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.primary,
                        ),
                      ),
                    const Spacer(),
                    Text(
                      'SKU: ${_variant?.sku ?? product.sku}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(product.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    RatingStars(rating: product.rating, count: product.reviewCount),
                    const Spacer(),
                    _StockBadge(stock: effectiveStock, lowThreshold: 5),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                PriceText(
                  price: _variant?.effectivePrice(product.price) ?? product.price,
                  compareAtPrice: product.compareAtPrice,
                  currency: product.currency,
                  large: true,
                ),
                if (product.variants.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text('Options', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: product.variants
                        .map(
                          (v) => ChoiceChip(
                            label: Text(
                              v.stock == 0 ? '${v.label} (out)' : v.label,
                            ),
                            selected: _variant?.sku == v.sku,
                            onSelected: v.stock == 0
                                ? null
                                : (sel) =>
                                    setState(() => _variant = sel ? v : null),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Text('Quantity', style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    QuantityStepper(
                      quantity: _quantity,
                      max: effectiveStock.clamp(1, 10),
                      onChanged: (q) => setState(() => _quantity = q),
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.xl),
                _InfoTile(
                  icon: Icons.verified_outlined,
                  title: 'Warranty',
                  value: product.warranty ?? '1 year local warranty',
                ),
                const _InfoTile(
                  icon: Icons.local_shipping_outlined,
                  title: 'Shipping',
                  value: 'Free shipping on orders over 5,000 EGP',
                ),
                const _InfoTile(
                  icon: Icons.replay_outlined,
                  title: 'Returns',
                  value: '14-day hassle-free returns',
                ),
                const Divider(height: AppSpacing.xl),
                Text('Description', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(product.description,
                    style: Theme.of(context).textTheme.bodyMedium),
                if (product.specifications.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text('Specifications',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: Column(
                      children: product.specifications.entries
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 10,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      _prettyKey(e.key),
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      e.value.toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: _ReviewsSection(productId: product.id)),
        SliverToBoxAdapter(child: _RelatedSection(productId: product.id)),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, Product product) {
    final effectiveStock = _variant?.stock ?? product.stock;
    final available = effectiveStock > 0;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: available && !_addingToCart
                    ? () => _addToCart(product)
                    : null,
                icon: _addingToCart
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_shopping_cart),
                label: Text(available ? 'Add to cart' : 'Out of stock'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: FilledButton.icon(
                onPressed: available && !_addingToCart
                    ? () => _addToCart(product, buyNow: true)
                    : null,
                icon: const Icon(Icons.bolt),
                label: const Text('Buy now'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openZoom(BuildContext context, List<String> images) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: PageView.builder(
            controller: PageController(initialPage: _imageIndex),
            itemCount: images.length,
            itemBuilder: (_, i) => InteractiveViewer(
              maxScale: 4,
              child: Center(child: AppImage(images[i], fit: BoxFit.contain)),
            ),
          ),
        ),
      ),
    );
  }

  String _prettyKey(String key) => key
      .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.stock, required this.lowThreshold});

  final int stock;
  final int lowThreshold;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (stock == 0) {
      color = AppColors.danger;
      label = 'Out of stock';
    } else if (stock <= lowThreshold) {
      color = AppColors.warning;
      label = 'Only $stock left';
    } else {
      color = AppColors.success;
      label = 'In stock';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: AppSpacing.md),
          Text('$title: ', style: Theme.of(context).textTheme.titleSmall),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _ReviewsSection extends ConsumerWidget {
  const _ReviewsSection({required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(productReviewsProvider(productId));
    return reviews.maybeWhen(
      data: (page) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: 'Reviews (${page.total})'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.rate_review_outlined),
                label: const Text('Write a review'),
                onPressed: () => _showReviewForm(context, ref),
              ),
            ),
            ...page.items.take(3).map(
                  (r) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                RatingStars(rating: r.rating.toDouble()),
                                const SizedBox(width: AppSpacing.sm),
                                if (r.verifiedPurchase)
                                  const Tooltip(
                                    message: 'Verified purchase',
                                    child: Icon(
                                      Icons.verified,
                                      size: 16,
                                      color: AppColors.success,
                                    ),
                                  ),
                                const Spacer(),
                                Text(
                                  Formatters.date(r.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(r.title,
                                style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 4),
                            Text(r.comment,
                                style: Theme.of(context).textTheme.bodyMedium),
                            const SizedBox(height: 4),
                            Text('— ${r.userName}',
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }

  void _showReviewForm(BuildContext context, WidgetRef ref) {
    int rating = 5;
    final titleController = TextEditingController();
    final commentController = TextEditingController();
    bool submitting = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.md,
            right: AppSpacing.md,
            top: AppSpacing.md,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Write a review',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    icon: Icon(
                      i < rating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: AppColors.warning,
                      size: 32,
                    ),
                    onPressed: () => setState(() => rating = i + 1),
                  ),
                ),
              ),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: commentController,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Your review'),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        if (titleController.text.trim().isEmpty ||
                            commentController.text.trim().isEmpty) {
                          showAppSnackBar(context, 'Add a title and a comment',
                              error: true);
                          return;
                        }
                        setState(() => submitting = true);
                        try {
                          await ref
                              .read(catalogRepositoryProvider)
                              .submitReview(
                                productId: productId,
                                rating: rating,
                                title: titleController.text.trim(),
                                comment: commentController.text.trim(),
                              );
                          if (context.mounted) {
                            Navigator.pop(context);
                            showAppSnackBar(context,
                                'Review submitted — pending moderation');
                            ref.invalidate(productReviewsProvider(productId));
                          }
                        } on ApiException catch (e) {
                          if (context.mounted) {
                            showAppSnackBar(context, e.message, error: true);
                          }
                        } finally {
                          if (context.mounted) {
                            setState(() => submitting = false);
                          }
                        }
                      },
                child: submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Submit review'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RelatedSection extends ConsumerWidget {
  const _RelatedSection({required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(relatedProductsProvider(productId));
    return related.maybeWhen(
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'Related products'),
            SizedBox(
              height: 324,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, i) => ProductCard(
                  width: 180,
                  product: items[i],
                  onTap: () => context.push('/product/${items[i].slug}'),
                ),
              ),
            ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
