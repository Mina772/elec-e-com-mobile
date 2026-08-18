import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/models/models.dart';
import '../../core/providers/core_providers.dart';

/// Server-side filter parameters — every field maps to a real backend query.
class ProductFilter {
  const ProductFilter({
    this.search,
    this.category,
    this.brand,
    this.minPrice,
    this.maxPrice,
    this.minRating,
    this.inStock,
    this.onSale,
    this.featured,
    this.ram,
    this.storage,
    this.screenSize,
    this.color,
    this.connectivity,
    this.os,
    this.sort = 'relevance',
    this.page = 1,
  });

  final String? search;
  final String? category;
  final String? brand;
  final double? minPrice;
  final double? maxPrice;
  final double? minRating;
  final bool? inStock;
  final bool? onSale;
  final bool? featured;
  final String? ram;
  final String? storage;
  final String? screenSize;
  final String? color;
  final String? connectivity;
  final String? os;
  final String sort;
  final int page;

  ProductFilter copyWith({
    String? search,
    String? category,
    String? brand,
    double? minPrice,
    double? maxPrice,
    double? minRating,
    bool? inStock,
    bool? onSale,
    bool? featured,
    String? ram,
    String? storage,
    String? screenSize,
    String? color,
    String? connectivity,
    String? os,
    String? sort,
    int? page,
    bool clearRefinements = false,
  }) {
    if (clearRefinements) {
      return ProductFilter(
        search: search ?? this.search,
        category: category ?? this.category,
        sort: sort ?? this.sort,
        page: 1,
      );
    }
    return ProductFilter(
      search: search ?? this.search,
      category: category ?? this.category,
      brand: brand ?? this.brand,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      minRating: minRating ?? this.minRating,
      inStock: inStock ?? this.inStock,
      onSale: onSale ?? this.onSale,
      featured: featured ?? this.featured,
      ram: ram ?? this.ram,
      storage: storage ?? this.storage,
      screenSize: screenSize ?? this.screenSize,
      color: color ?? this.color,
      connectivity: connectivity ?? this.connectivity,
      os: os ?? this.os,
      sort: sort ?? this.sort,
      page: page ?? this.page,
    );
  }

  Map<String, dynamic> toQuery() => {
        if (search != null && search!.isNotEmpty) 'search': search,
        if (category != null) 'category': category,
        if (brand != null) 'brand': brand,
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
        if (minRating != null) 'minRating': minRating,
        if (inStock == true) 'inStock': 'true',
        if (onSale == true) 'onSale': 'true',
        if (featured == true) 'featured': 'true',
        if (ram != null) 'ram': ram,
        if (storage != null) 'storage': storage,
        if (screenSize != null) 'screenSize': screenSize,
        if (color != null) 'color': color,
        if (connectivity != null) 'connectivity': connectivity,
        if (os != null) 'os': os,
        'sort': sort,
        'page': page,
        'limit': AppConfig.pageSize,
      };

  @override
  bool operator ==(Object other) =>
      other is ProductFilter &&
      other.search == search &&
      other.category == category &&
      other.brand == brand &&
      other.minPrice == minPrice &&
      other.maxPrice == maxPrice &&
      other.minRating == minRating &&
      other.inStock == inStock &&
      other.onSale == onSale &&
      other.featured == featured &&
      other.ram == ram &&
      other.storage == storage &&
      other.screenSize == screenSize &&
      other.color == color &&
      other.connectivity == connectivity &&
      other.os == os &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(search, category, brand, minPrice, maxPrice,
      minRating, inStock, onSale, featured, ram, storage, screenSize, color,
      connectivity, os, sort);

  int get activeRefinements => [
        brand,
        minPrice,
        maxPrice,
        minRating,
        inStock,
        onSale,
        ram,
        storage,
        screenSize,
        color,
        connectivity,
        os,
      ].where((v) => v != null && v != false).length;
}

class CatalogRepository {
  CatalogRepository(this._ref);

  final Ref _ref;

  Future<Paged<Product>> products(ProductFilter filter) async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/products', query: filter.toQuery());
    return Paged.fromEnvelope(res, Product.fromJson);
  }

  Future<Product> productBySlug(String slug) async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/products/$slug');
    final data = (res['data'] as Map).cast<String, dynamic>();
    // Detail envelope: {data: {product, related}}
    final productJson = data['product'] is Map
        ? (data['product'] as Map).cast<String, dynamic>()
        : data;
    return Product.fromJson(productJson);
  }

  Future<List<Product>> related(String idOrSlug) async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/products/$idOrSlug');
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? {};
    return (data['related'] as List? ?? [])
        .map((p) => Product.fromJson((p as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<List<String>> suggestions(String query) async {
    final res = await _ref.read(apiClientProvider).get<Map<String, dynamic>>(
      '/products/suggestions',
      query: {'q': query},
    );
    // Envelope: {data: {products: [{name,...}], brands: [...], categories: [...]}}
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? {};
    final out = <String>[];
    for (final key in const ['products', 'brands', 'categories']) {
      for (final e in (data[key] as List? ?? [])) {
        final name = e is Map ? (e['name'] ?? '').toString() : e.toString();
        if (name.isNotEmpty && !out.contains(name)) out.add(name);
      }
    }
    return out;
  }

  Future<List<Category>> categories() async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/categories');
    final data = res['data'];
    final list = data is Map ? (data['categories'] as List? ?? []) : (data as List? ?? []);
    return list
        .map((c) => Category.fromJson((c as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<List<Brand>> brands() async {
    final res =
        await _ref.read(apiClientProvider).get<Map<String, dynamic>>('/brands');
    final data = res['data'];
    final list = data is Map ? (data['brands'] as List? ?? []) : (data as List? ?? []);
    return list
        .map((b) => Brand.fromJson((b as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<List<BannerModel>> banners() async {
    final res =
        await _ref.read(apiClientProvider).get<Map<String, dynamic>>('/banners');
    final data = res['data'];
    final list = data is Map ? (data['banners'] as List? ?? []) : (data as List? ?? []);
    return list
        .map((b) => BannerModel.fromJson((b as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<Paged<Review>> reviews(String productId, {int page = 1, String sort = 'newest'}) async {
    final res = await _ref.read(apiClientProvider).get<Map<String, dynamic>>(
      '/products/$productId/reviews',
      query: {'page': page, 'sort': sort},
    );
    return Paged.fromEnvelope(res, Review.fromJson);
  }

  Future<void> submitReview({
    required String productId,
    required int rating,
    required String title,
    required String comment,
  }) async {
    await _ref.read(apiClientProvider).post(
      '/reviews',
      body: {
        'productId': productId,
        'rating': rating,
        if (title.isNotEmpty) 'title': title,
        if (comment.isNotEmpty) 'comment': comment,
      },
    );
  }
}

final catalogRepositoryProvider =
    Provider<CatalogRepository>((ref) => CatalogRepository(ref));

// ---- Reactive catalog data providers ----

final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(catalogRepositoryProvider).categories(),
);

final brandsProvider = FutureProvider<List<Brand>>(
  (ref) => ref.watch(catalogRepositoryProvider).brands(),
);

final bannersProvider = FutureProvider<List<BannerModel>>(
  (ref) => ref.watch(catalogRepositoryProvider).banners(),
);

final productDetailsProvider = FutureProvider.family<Product, String>(
  (ref, slug) => ref.watch(catalogRepositoryProvider).productBySlug(slug),
);

final relatedProductsProvider = FutureProvider.family<List<Product>, String>(
  (ref, productId) => ref.watch(catalogRepositoryProvider).related(productId),
);

final productReviewsProvider = FutureProvider.family<Paged<Review>, String>(
  (ref, productId) => ref.watch(catalogRepositoryProvider).reviews(productId),
);

/// Home sections — each hits the real backend with its own server-side filter.
final flashDealsProvider = FutureProvider<List<Product>>((ref) async {
  final page = await ref
      .watch(catalogRepositoryProvider)
      .products(const ProductFilter(onSale: true, sort: 'discount'));
  return page.items;
});

final featuredProductsProvider = FutureProvider<List<Product>>((ref) async {
  final page = await ref
      .watch(catalogRepositoryProvider)
      .products(const ProductFilter(featured: true));
  return page.items;
});

final newArrivalsProvider = FutureProvider<List<Product>>((ref) async {
  final page = await ref
      .watch(catalogRepositoryProvider)
      .products(const ProductFilter(sort: 'newest'));
  return page.items;
});

final bestSellersProvider = FutureProvider<List<Product>>((ref) async {
  final page = await ref
      .watch(catalogRepositoryProvider)
      .products(const ProductFilter(sort: 'popularity'));
  return page.items;
});

/// Recently viewed products (persisted locally as slugs).
class RecentlyViewedNotifier extends StateNotifier<List<String>> {
  RecentlyViewedNotifier(this._prefs)
      : super(_prefs.getStringList(_key) ?? const []);

  static const _key = 'recently_viewed';
  final SharedPreferences _prefs;

  Future<void> add(String slug) async {
    final next = [slug, ...state.where((s) => s != slug)].take(12).toList();
    state = next;
    await _prefs.setStringList(_key, next);
  }
}

final recentlyViewedProvider =
    StateNotifierProvider<RecentlyViewedNotifier, List<String>>(
  (ref) => RecentlyViewedNotifier(ref.watch(sharedPrefsProvider)),
);

/// Recent search history (persisted locally).
class SearchHistoryNotifier extends StateNotifier<List<String>> {
  SearchHistoryNotifier(this._prefs)
      : super(_prefs.getStringList(_key) ?? const []);

  static const _key = 'search_history';
  final SharedPreferences _prefs;

  Future<void> add(String term) async {
    final t = term.trim();
    if (t.isEmpty) return;
    final next = [t, ...state.where((s) => s.toLowerCase() != t.toLowerCase())]
        .take(10)
        .toList();
    state = next;
    await _prefs.setStringList(_key, next);
  }

  Future<void> clear() async {
    state = const [];
    await _prefs.remove(_key);
  }
}

final searchHistoryProvider =
    StateNotifierProvider<SearchHistoryNotifier, List<String>>(
  (ref) => SearchHistoryNotifier(ref.watch(sharedPrefsProvider)),
);

/// Paginated, filterable product list state.
class ProductListState {
  const ProductListState({
    this.items = const [],
    this.filter = const ProductFilter(),
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.hasMore = true,
    this.total = 0,
  });

  final List<Product> items;
  final ProductFilter filter;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final bool hasMore;
  final int total;

  ProductListState copyWith({
    List<Product>? items,
    ProductFilter? filter,
    bool? loading,
    bool? loadingMore,
    String? error,
    bool? hasMore,
    int? total,
    bool clearError = false,
  }) =>
      ProductListState(
        items: items ?? this.items,
        filter: filter ?? this.filter,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        error: clearError ? null : (error ?? this.error),
        hasMore: hasMore ?? this.hasMore,
        total: total ?? this.total,
      );
}

class ProductListNotifier extends StateNotifier<ProductListState> {
  ProductListNotifier(this._ref, ProductFilter initial)
      : super(ProductListState(filter: initial)) {
    load();
  }

  final Ref _ref;

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final page = await _ref
          .read(catalogRepositoryProvider)
          .products(state.filter.copyWith(page: 1));
      state = state.copyWith(
        items: page.items,
        loading: false,
        hasMore: page.hasMore,
        total: page.total,
        filter: state.filter.copyWith(page: 1),
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || !state.hasMore || state.loading) return;
    state = state.copyWith(loadingMore: true);
    try {
      final nextFilter = state.filter.copyWith(page: state.filter.page + 1);
      final page = await _ref.read(catalogRepositoryProvider).products(nextFilter);
      state = state.copyWith(
        items: [...state.items, ...page.items],
        loadingMore: false,
        hasMore: page.hasMore,
        filter: nextFilter,
      );
    } catch (_) {
      state = state.copyWith(loadingMore: false);
    }
  }

  void applyFilter(ProductFilter filter) {
    state = state.copyWith(filter: filter.copyWith(page: 1));
    load();
  }
}

final productListProvider = StateNotifierProvider.autoDispose
    .family<ProductListNotifier, ProductListState, ProductFilter>(
  (ref, initial) => ProductListNotifier(ref, initial),
);
