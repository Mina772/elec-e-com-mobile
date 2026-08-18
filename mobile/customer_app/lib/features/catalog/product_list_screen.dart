import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../wishlist/wishlist_repository.dart';
import 'catalog_repository.dart';
import 'filter_sheet.dart';

/// Grid of products driven entirely by server-side filtering/sorting.
class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key, required this.initialFilter, this.title});

  final ProductFilter initialFilter;
  final String? title;

  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        ref.read(productListProvider(widget.initialFilter).notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(productListProvider(widget.initialFilter));
    final notifier = ref.read(productListProvider(widget.initialFilter).notifier);
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width > 900 ? 4 : (width > 600 ? 3 : 2);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'Products'),
        actions: [
          IconButton(
            tooltip: 'Sort',
            icon: const Icon(Icons.swap_vert),
            onPressed: () => _showSortSheet(context, state, notifier),
          ),
          Badge(
            isLabelVisible: state.filter.activeRefinements > 0,
            label: Text('${state.filter.activeRefinements}'),
            child: IconButton(
              tooltip: 'Filters',
              icon: const Icon(Icons.tune),
              onPressed: () async {
                final updated = await showFilterSheet(context, ref, state.filter);
                if (updated != null) notifier.applyFilter(updated);
              },
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.loading && state.items.isEmpty) {
            return GridView.builder(
              padding: const EdgeInsets.all(AppSpacing.md),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                mainAxisExtent: 300,
              ),
              itemCount: 6,
              itemBuilder: (_, __) => const SkeletonBox(radius: AppRadius.lg, height: 280),
            );
          }
          if (state.error != null && state.items.isEmpty) {
            return ErrorState(
              message: 'Could not load products.\nCheck your connection and try again.',
              onRetry: notifier.load,
            );
          }
          if (state.items.isEmpty) {
            return EmptyState(
              title: 'No products found',
              subtitle: 'Try adjusting your filters or search term.',
              icon: Icons.manage_search,
              actionLabel: 'Reset filters',
              action: () =>
                  notifier.applyFilter(state.filter.copyWith(clearRefinements: true)),
            );
          }
          return RefreshIndicator(
            onRefresh: notifier.load,
            child: GridView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(AppSpacing.md),
              physics: const AlwaysScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                mainAxisExtent: 300,
              ),
              itemCount: state.items.length + (state.loadingMore ? 2 : 0),
              itemBuilder: (context, i) {
                if (i >= state.items.length) {
                  return const SkeletonBox(radius: AppRadius.lg);
                }
                final product = state.items[i];
                final wished = ref
                        .watch(wishlistControllerProvider)
                        .valueOrNull
                        ?.any((p) => p.id == product.id) ??
                    false;
                return ProductCard(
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
            ),
          );
        },
      ),
    );
  }

  void _showSortSheet(
    BuildContext context,
    ProductListState state,
    ProductListNotifier notifier,
  ) {
    const options = {
      'relevance': 'Relevance',
      'newest': 'Newest',
      'price_asc': 'Price: low to high',
      'price_desc': 'Price: high to low',
      'rating': 'Highest rated',
      'popularity': 'Most popular',
      'discount': 'Biggest discount',
    };
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.entries
              .map(
                (e) => RadioListTile<String>(
                  title: Text(e.value),
                  value: e.key,
                  groupValue: state.filter.sort,
                  onChanged: (v) {
                    Navigator.pop(context);
                    notifier.applyFilter(state.filter.copyWith(sort: v));
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
