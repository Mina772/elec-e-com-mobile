import 'package:flutter_test/flutter_test.dart';

import 'package:electromart/admin/app/admin_router.dart';
import 'package:electromart/admin/features/auth/admin_auth.dart';
import 'package:electromart/admin/features/orders/admin_orders.dart';

void main() {
  group('AdminUser', () {
    test('parses JSON and detects staff roles', () {
      final admin = AdminUser.fromJson({
        '_id': 'abc123',
        'name': 'Admin',
        'email': 'admin@electromart.dev',
        'role': 'admin',
      });
      expect(admin.id, 'abc123');
      expect(admin.isStaff, isTrue);

      final customer = AdminUser.fromJson({
        'id': 'u1',
        'name': 'Customer',
        'email': 'c@example.dev',
        'role': 'customer',
      });
      expect(customer.isStaff, isFalse);
    });

    test('every staff role is recognised', () {
      for (final role in ['admin', 'manager', 'inventory_manager', 'support']) {
        expect(
          AdminUser.fromJson({'id': '1', 'name': '', 'email': '', 'role': role})
              .isStaff,
          isTrue,
          reason: '$role must be staff',
        );
      }
    });
  });

  group('Role-aware menu', () {
    test('admin sees everything', () {
      expect(visibleMenuFor('admin').length, adminMenu.length);
    });

    test('support sees only orders, customers and reviews', () {
      final labels = visibleMenuFor('support').map((m) => m.label).toList();
      expect(labels, ['Orders', 'Customers', 'Reviews']);
    });

    test('inventory manager sees products, orders and inventory', () {
      final labels =
          visibleMenuFor('inventory_manager').map((m) => m.label).toList();
      expect(labels, ['Products', 'Orders', 'Inventory']);
    });

    test('customer role sees nothing', () {
      expect(visibleMenuFor('customer'), isEmpty);
    });
  });

  group('AdminOrderQuery', () {
    test('value equality for provider family keys', () {
      const a = AdminOrderQuery(status: 'pending', search: 'x', page: 2);
      const b = AdminOrderQuery(status: 'pending', search: 'x', page: 2);
      const c = AdminOrderQuery(status: 'shipped', search: 'x', page: 2);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });

    test('order statuses match backend state machine', () {
      expect(orderStatuses, [
        'pending',
        'confirmed',
        'processing',
        'packed',
        'shipped',
        'out_for_delivery',
        'delivered',
        'cancelled',
        'returned',
      ]);
    });
  });
}
