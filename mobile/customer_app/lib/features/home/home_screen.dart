import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../auth/auth_repository.dart';
import '../catalog/catalog_repository.dart';
import '../wishlist/wishlist_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(bannersProvider);
    ref.invalidate(categoriesProvider);
    ref.invalidate(brandsProvider);
    ref.invalidate(flashDealsProvider);
    ref.invalidate(featuredProductsProvider);
    ref.invalidate(newArrivalsProvider);
    ref.invalidate(bestSellersProvider);
    await Future.wait([
      ref.read(bannersProvider.future),
      ref.read(featuredProductsProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md, AppSpacing.md, AppSpacing.md, 0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user == null
                                  ? 'Welcome 👋'
                                  : 'Hi, ${user.name.split(' ').first} 👋',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              'Find your next device',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: () => context.push('/notifications'),
                        icon: const Icon(Icons.notifications_none_rounded),
                        tooltip: 'Notifications',
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: _SearchBar(onTap: () => context.push('/search')),
                ),
              ),
              const SliverToBoxAdapter(child: _BannerCarousel()),
              const SliverToBoxAdapter(child: _CategoryStrip()),
              SliverToBoxAdapter(
                child: _ProductRail(
                  title: '⚡ Flash deals',
                  provider: flashDealsProvider,
                  onSeeAll: () => context.push('/products?onSale=true&title=Flash deals'),
                ),
              ),
              SliverToBoxAdapter(
                child: _ProductRail(
                  title: 'Featured',
                  provider: featuredProductsProvider,
                  onSeeAll: () =>
                      context.push('/products?featured=true&title=Featured'),
                ),
              ),
              const SliverToBoxAdapter(child: _BrandStrip()),
              SliverToBoxAdapter(
                child: _ProductRail(
                  title: 'New arrivals',
                  provider: newArrivalsProvider,
                  onSeeAll: () =>
                      context.push('/products?sort=newest&title=New arrivals'),
                ),
              ),
              SliverToBoxAdapter(
                child: _ProductRail(
                  title: 'Best sellers',
                  provider: bestSellersProvider,
                  onSeeAll: () =>
                      context.push('/products?sort=popularity&title=Best sellers'),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Search products',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: Theme.of(context).dividerTheme.color!),
          ),
          child: Row(
            children: [
              Icon(Icons.search, color: Theme.of(context).textTheme.bodySmall?.color),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Search products, brands…',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BannerCarousel extends ConsumerStatefulWidget {
  const _BannerCarousel();

  @override
  ConsumerState<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends ConsumerState<_BannerCarousel> {
  final _controller = PageController(viewportFraction: 0.92);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banners = ref.watch(bannersProvider);
    return banners.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: SkeletonBox(height: 160, radius: AppRadius.lg),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          children: [
            SizedBox(
              height: 168,
              child: PageView.builder(
                controller: _controller,
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final banner = items[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      onTap: () {
                        if (banner.targetType == 'category') {
                          context.push(
                            '/products?category=${banner.targetValue}&title=${banner.title}',
                          );
                        } else if (banner.targetType == 'product') {
                          context.push('/product/${banner.targetValue}');
                        }
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(banner.image, radius: AppRadius.lg),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Colors.black.withOpacity(0.55),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 20,
                            top: 0,
                            bottom: 0,
                            right: 100,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  banner.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                if (banner.subtitle != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    banner.subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.85),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SmoothPageIndicator(
              controller: _controller,
              count: items.length,
              effect: ScrollingDotsEffect(
                dotHeight: 6,
                dotWidth: 6,
                activeDotColor: AppColors.primary,
                dotColor: AppColors.primary.withOpacity(0.25),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryStrip extends ConsumerWidget {
  const _CategoryStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Categories',
          onSeeAll: () => context.go('/categories'),
        ),
        SizedBox(
          height: 104,
          child: categories.when(
            loading: () => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: 6,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (_, __) => const Column(
                children: [
                  SkeletonBox(width: 64, height: 64, radius: 32),
                  SizedBox(height: 8),
                  SkeletonBox(width: 56, height: 12),
                ],
              ),
            ),
            error: (_, __) => const SizedBox.shrink(),
            data: (items) {
              final top = items.where((c) => c.parent == null).toList();
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                itemCount: top.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, i) {
                  final cat = top[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () => context
                        .push('/products?category=${cat.slug}&title=${cat.name}'),
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          ClipOval(
                            child: SizedBox(
                              width: 64,
                              height: 64,
                              child: AppImage(cat.image ?? ''),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            cat.name,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BrandStrip extends ConsumerWidget {
  const _BrandStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brands = ref.watch(brandsProvider);
    return brands.maybeWhen(
      data: (items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Brands'),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, i) {
                final brand = items[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => context
                      .push('/products?brand=${brand.slug}&title=${brand.name}'),
                  child: Container(
                    width: 96,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border:
                          Border.all(color: Theme.of(context).dividerTheme.color!),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppImage(brand.logo ?? '', width: 32, height: 32, radius: 16),
                        const SizedBox(height: 4),
                        Text(
                          brand.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _ProductRail extends ConsumerWidget {
  const _ProductRail({
    required this.title,
    required this.provider,
    this.onSeeAll,
  });

  final String title;
  final FutureProvider<List<Product>> provider;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(provider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title, onSeeAll: onSeeAll),
        SizedBox(
          height: 324,
          child: products.when(
            loading: () => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (_, __) =>
                  const SkeletonBox(width: 180, height: 290, radius: AppRadius.lg),
            ),
            error: (e, _) => ErrorState(
              message: 'Could not load products.',
              onRetry: () => ref.invalidate(provider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const EmptyState(
                  title: 'Nothing here yet',
                  icon: Icons.storefront_outlined,
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, i) {
                  final product = items[i];
                  final wishlist = ref.watch(wishlistControllerProvider);
                  final wished =
                      wishlist.valueOrNull?.any((p) => p.id == product.id) ?? false;
                  return ProductCard(
                    width: 180,
                    product: product,
                    isWishlisted: wished,
                    onTap: () => context.push('/product/${product.slug}'),
                    onWishlistToggle: () => ref
                        .read(wishlistControllerProvider.notifier)
                        .toggle(product)
                        .catchError(
                          (_) => showAppSnackBar(
                            context,
                            'Sign in to use your wishlist',
                            error: true,
                          ),
                        ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
