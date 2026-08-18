import 'package:flutter_test/flutter_test.dart';
import 'package:electromart/features/catalog/catalog_repository.dart';

void main() {
  group('ProductFilter', () {
    test('serializes only active filters into query params', () {
      const filter = ProductFilter(
        search: 'iphone',
        brand: 'apple',
        minPrice: 1000,
        onSale: true,
        ram: '8GB',
        sort: 'price_asc',
        page: 2,
      );
      final query = filter.toQuery();
      expect(query['search'], 'iphone');
      expect(query['brand'], 'apple');
      expect(query['minPrice'], 1000);
      expect(query['onSale'], 'true');
      expect(query['ram'], '8GB');
      expect(query['sort'], 'price_asc');
      expect(query['page'], 2);
      expect(query.containsKey('maxPrice'), isFalse);
      expect(query.containsKey('category'), isFalse);
    });

    test('clearRefinements keeps search/category/sort only', () {
      const filter = ProductFilter(
        search: 'laptop',
        category: 'laptops',
        brand: 'dell',
        minRating: 4,
        inStock: true,
        sort: 'rating',
      );
      final cleared = filter.copyWith(clearRefinements: true);
      expect(cleared.search, 'laptop');
      expect(cleared.category, 'laptops');
      expect(cleared.sort, 'rating');
      expect(cleared.brand, isNull);
      expect(cleared.minRating, isNull);
      expect(cleared.inStock, isNull);
      expect(cleared.activeRefinements, 0);
    });

    test('counts active refinements', () {
      const filter = ProductFilter(brand: 'hp', inStock: true, ram: '16GB');
      expect(filter.activeRefinements, 3);
    });

    test('equality is value-based (family provider key)', () {
      const a = ProductFilter(search: 'tv', sort: 'newest');
      const b = ProductFilter(search: 'tv', sort: 'newest');
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });
  });
}
