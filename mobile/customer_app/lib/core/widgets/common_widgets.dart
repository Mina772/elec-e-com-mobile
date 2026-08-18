import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Network image with caching, shimmer placeholder and graceful fallback.
class AppImage extends StatelessWidget {
  const AppImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final placeholderColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    Widget child;
    if (url.isEmpty) {
      child = Container(
        width: width,
        height: height,
        color: placeholderColor,
        child: const Icon(Icons.devices_other_outlined, size: 32),
      );
    } else {
      child = CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        placeholder: (_, __) => Shimmer.fromColors(
          baseColor: placeholderColor,
          highlightColor: placeholderColor.withOpacity(0.4),
          child: Container(width: width, height: height, color: Colors.white),
        ),
        errorWidget: (_, __, ___) => Container(
          width: width,
          height: height,
          color: placeholderColor,
          child: const Icon(Icons.broken_image_outlined, size: 28),
        ),
      );
    }
    if (radius > 0) {
      child = ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
    }
    return child;
  }
}

/// Skeleton block used while content loads.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: base.withOpacity(0.35),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// Full-screen friendly error state with retry.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.icon = Icons.cloud_off_outlined,
  });

  final String message;
  final VoidCallback? onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Friendly empty state.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.actionLabel,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: action, child: Text(actionLabel ?? 'Explore')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Price row with sale styling.
class PriceText extends StatelessWidget {
  const PriceText({
    super.key,
    required this.price,
    this.compareAtPrice,
    this.currency = 'EGP',
    this.large = false,
  });

  final double price;
  final double? compareAtPrice;
  final String currency;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final onSale = compareAtPrice != null && compareAtPrice! > price;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      children: [
        Text(
          Formatters.compactMoney(price, currency: currency),
          style: TextStyle(
            fontSize: large ? 22 : 15,
            fontWeight: FontWeight.w800,
            color: onSale ? AppColors.sale : null,
            letterSpacing: -0.3,
          ),
        ),
        if (onSale)
          Text(
            Formatters.compactMoney(compareAtPrice!, currency: currency),
            style: TextStyle(
              fontSize: large ? 15 : 12,
              decoration: TextDecoration.lineThrough,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
      ],
    );
  }
}

/// Star rating display.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.count, this.size = 14});

  final double rating;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: size + 2, color: AppColors.warning),
        const SizedBox(width: 2),
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w600),
        ),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text(
            '($count)',
            style: TextStyle(
              fontSize: size - 1,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ],
      ],
    );
  }
}

/// Quantity stepper with haptics.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.min = 1,
    this.max = 99,
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).dividerTheme.color!;
    Widget btn(IconData icon, VoidCallback? onTap) => InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 18, color: onTap == null ? border : null),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove, quantity > min ? () => onChanged(quantity - 1) : null),
          SizedBox(
            width: 36,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          btn(Icons.add, quantity < max ? () => onChanged(quantity + 1) : null),
        ],
      ),
    );
  }
}

/// Reusable premium product card (grid).
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.onWishlistToggle,
    this.isWishlisted = false,
    this.width,
  });

  final Product product;
  final VoidCallback onTap;
  final VoidCallback? onWishlistToggle;
  final bool isWishlisted;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 1.15,
                    child: AppImage(product.primaryImage),
                  ),
                  if (product.onSale)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.sale,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          '-${product.discountPercent}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (onWishlistToggle != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: WishlistHeart(
                        isWishlisted: isWishlisted,
                        onToggle: onWishlistToggle!,
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (product.brand != null)
                      Text(
                        product.brand!.name.toUpperCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                      ),
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.25),
                    ),
                    const SizedBox(height: 6),
                    RatingStars(rating: product.rating, count: product.reviewCount, size: 12),
                    const SizedBox(height: 6),
                    PriceText(
                      price: product.price,
                      compareAtPrice: product.compareAtPrice,
                      currency: product.currency,
                    ),
                    if (!product.inStock)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Out of stock',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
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
}

/// Animated heart with scale pop.
class WishlistHeart extends StatefulWidget {
  const WishlistHeart({super.key, required this.isWishlisted, required this.onToggle});

  final bool isWishlisted;
  final VoidCallback onToggle;

  @override
  State<WishlistHeart> createState() => _WishlistHeartState();
}

class _WishlistHeartState extends State<WishlistHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    lowerBound: 0.7,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
      child: IconButton(
        style: IconButton.styleFrom(
          backgroundColor: Theme.of(context).cardTheme.color?.withOpacity(0.9),
        ),
        icon: Icon(
          widget.isWishlisted ? Icons.favorite : Icons.favorite_border,
          color: widget.isWishlisted ? AppColors.sale : null,
          size: 20,
        ),
        tooltip: widget.isWishlisted ? 'Remove from wishlist' : 'Add to wishlist',
        onPressed: () {
          HapticFeedback.lightImpact();
          _controller.forward(from: 0.7);
          widget.onToggle();
        },
      ),
    );
  }
}

/// Section header with optional "See all".
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.sm, AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: const Text('See all')),
        ],
      ),
    );
  }
}

void showAppSnackBar(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.danger : null,
      ),
    );
}
