import 'package:flutter_test/flutter_test.dart';
import 'package:electromart/core/models/models.dart';

void main() {
  group('Product model', () {
    final json = {
      '_id': 'p1',
      'name': 'iPhone 15 Pro',
      'slug': 'iphone-15-pro',
      'sku': 'APL-IP15P',
      'price': 72000,
      'discountPrice': 64800,
      'stock': 3,
      'ratingAverage': 4.7,
      'reviewCount': 128,
      'brand': {'_id': 'b1', 'name': 'Apple', 'slug': 'apple'},
      // Backend image shape: objects with url/thumbnailUrl/isPrimary.
      'images': [
        {'url': 'https://example.com/a.jpg', 'isPrimary': true},
      ],
      // Backend specification shape: list of {group, key, value}.
      'specifications': [
        {'group': 'Memory', 'key': 'ram', 'value': '8GB'},
      ],
      'variants': [
        {'sku': 'APL-IP15P-256-BLK', 'color': 'Black', 'storage': '256GB', 'price': 64800, 'stock': 2},
      ],
      'warrantyMonths': 12,
      'currency': 'EGP',
    };

    test('parses and derives sale fields', () {
      final p = Product.fromJson(json);
      expect(p.onSale, isTrue);
      expect(p.price, 64800);
      expect(p.compareAtPrice, 72000);
      expect(p.discountPercent, 10);
      expect(p.rating, 4.7);
      expect(p.lowStock, isTrue);
      expect(p.inStock, isTrue);
      expect(p.brand?.name, 'Apple');
      expect(p.specifications['ram'], '8GB');
      expect(p.warranty, '12 months');
      expect(p.variants.single.label, contains('Black'));
      expect(p.variants.single.effectivePrice(p.price), 64800);
      expect(p.primaryImage, 'https://example.com/a.jpg');
    });

    test('handles missing optional fields', () {
      final p = Product.fromJson({
        '_id': 'p2',
        'name': 'Cable',
        'slug': 'cable',
        'sku': 'C1',
        'price': 100,
        'stock': 0,
      });
      expect(p.onSale, isFalse);
      expect(p.discountPercent, 0);
      expect(p.inStock, isFalse);
      expect(p.currency, 'EGP');
      expect(p.variants, isEmpty);
    });
  });

  group('Cart model', () {
    test('parses backend cart view (flat lines + issues)', () {
      final cart = Cart.fromJson({
        'cartId': 'c1',
        'couponCode': 'WELCOME10',
        'lines': [
          {
            'productId': 'p1',
            'name': 'X',
            'slug': 'x',
            'sku': 'X1',
            'image': 'https://example.com/x.jpg',
            'unitPrice': 100,
            'quantity': 2,
            'lineTotal': 200,
            'available': 5,
          },
          {
            'productId': 'p2',
            'name': 'Y',
            'slug': 'y',
            'sku': 'Y1',
            'unitPrice': 50,
            'quantity': 1,
            'lineTotal': 50,
            'available': 1,
          },
        ],
        'issues': [
          {'productId': 'p2', 'code': 'PARTIAL_STOCK', 'message': 'Only 1 left'},
        ],
        'totals': {'subtotal': 250, 'discount': 25, 'shippingFee': 60, 'tax': 35, 'total': 320},
      });
      expect(cart.itemCount, 3);
      expect(cart.totals.total, 320);
      expect(cart.totals.couponCode, 'WELCOME10');
      expect(cart.isEmpty, isFalse);
      expect(cart.items.first.product.name, 'X');
      expect(cart.items.first.product.primaryImage, 'https://example.com/x.jpg');
      expect(cart.items.last.issue, 'PARTIAL_STOCK');
      expect(cart.warnings, contains('Only 1 left'));
    });
  });

  group('Order model', () {
    test('cancellability and retry rules', () {
      final pending = Order.fromJson({
        '_id': 'o1',
        'orderNumber': 'EM-1001',
        'status': 'pending',
        'paymentStatus': 'pending',
        'paymentMethod': 'paymob',
        'createdAt': '2025-01-01T10:00:00Z',
        'subtotal': 100,
        'total': 174,
      });
      expect(pending.canCancel, isTrue);
      expect(pending.canRetryPayment, isTrue);

      final delivered = Order.fromJson({
        '_id': 'o2',
        'orderNumber': 'EM-1002',
        'status': 'delivered',
        'paymentStatus': 'paid',
        'paymentMethod': 'cod',
        'createdAt': '2025-01-01T10:00:00Z',
        'total': 174,
      });
      expect(delivered.canCancel, isFalse);
      expect(delivered.canRetryPayment, isFalse);
    });
  });

  group('Paged envelope', () {
    test('parses meta and computes hasMore', () {
      final page = Paged.fromEnvelope({
        'success': true,
        'data': {
          'items': [
            {'_id': 'p1', 'name': 'A', 'slug': 'a', 'sku': 'A1', 'price': 10, 'stock': 1},
          ],
        },
        'meta': {
          'pagination': {'page': 1, 'limit': 20, 'totalPages': 3, 'total': 41},
        },
      }, Product.fromJson);
      expect(page.items.length, 1);
      expect(page.hasMore, isTrue);
      expect(page.total, 41);
    });

    test('parses inline paging (notifications style)', () {
      final page = Paged.fromEnvelope({
        'success': true,
        'data': {
          'items': [
            {'_id': 'n1', 'title': 'Hi', 'message': 'Hello', 'type': 'system', 'isRead': false},
          ],
          'page': 1,
          'limit': 25,
          'total': 30,
        },
      }, AppNotification.fromJson);
      expect(page.items.single.read, isFalse);
      expect(page.totalPages, 2);
      expect(page.hasMore, isTrue);
    });
  });
}
