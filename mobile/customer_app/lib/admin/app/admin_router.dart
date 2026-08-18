import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/admin_auth.dart';
import '../features/catalog/admin_catalog.dart';
import '../features/coupons/admin_coupons.dart';
import '../features/customers/admin_customers.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/inventory/admin_inventory.dart';
import '../features/orders/admin_orders.dart';
import '../features/products/admin_products.dart';
import '../features/reviews/admin_reviews.dart';

/// Notifies go_router when auth state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(adminAuthProvider, (_, __) => notifyListeners());
  }
}

final adminRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(adminAuthProvider);
      final loggedIn = auth.valueOrNull != null;
      final loggingIn = state.matchedLocation == '/login';
      if (auth.isLoading) return null;
      if (!loggedIn && !loggingIn) return '/login';
      if (loggedIn && loggingIn) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const AdminLoginScreen()),
      ShellRoute(
        builder: (context, state, child) => AdminShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const DashboardScreen()),
          GoRoute(
            path: '/products',
            builder: (_, __) => const AdminProductsScreen(),
          ),
          GoRoute(
            path: '/orders',
            builder: (_, state) => AdminOrdersScreen(
              initialStatus: state.uri.queryParameters['status'],
            ),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => AdminOrderDetailsScreen(
                  orderId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/customers',
            builder: (_, __) => const AdminCustomersScreen(),
          ),
          GoRoute(
            path: '/inventory',
            builder: (_, __) => const AdminInventoryScreen(),
          ),
          GoRoute(
            path: '/catalog',
            builder: (_, __) => const AdminCatalogScreen(),
          ),
          GoRoute(
            path: '/coupons',
            builder: (_, __) => const AdminCouponsScreen(),
          ),
          GoRoute(
            path: '/reviews',
            builder: (_, __) => const AdminReviewsScreen(),
          ),
        ],
      ),
    ],
  );
});

class MenuItemDef {
  const MenuItemDef(this.label, this.icon, this.path, this.roles);

  final String label;
  final IconData icon;
  final String path;

  /// Roles allowed to see this entry (UI convenience only —
  /// the backend enforces permissions regardless).
  final Set<String> roles;
}

const allStaffRoles = {'admin', 'manager', 'inventory_manager', 'support'};

const adminMenu = <MenuItemDef>[
  MenuItemDef('Dashboard', Icons.dashboard_outlined, '/admin', {'admin', 'manager'}),
  MenuItemDef('Products', Icons.inventory_2_outlined, '/admin/products',
      {'admin', 'manager', 'inventory_manager'}),
  MenuItemDef('Orders', Icons.receipt_long_outlined, '/admin/orders', allStaffRoles),
  MenuItemDef('Customers', Icons.people_outline, '/admin/customers',
      {'admin', 'manager', 'support'}),
  MenuItemDef('Inventory', Icons.warehouse_outlined, '/admin/inventory',
      {'admin', 'manager', 'inventory_manager'}),
  MenuItemDef('Catalog', Icons.category_outlined, '/admin/catalog',
      {'admin', 'manager'}),
  MenuItemDef('Coupons', Icons.local_offer_outlined, '/admin/coupons',
      {'admin', 'manager'}),
  MenuItemDef('Reviews', Icons.reviews_outlined, '/admin/reviews',
      {'admin', 'manager', 'support'}),
];

/// Menu entries visible for a given staff role.
List<MenuItemDef> visibleMenuFor(String role) =>
    adminMenu.where((m) => m.roles.contains(role)).toList();

class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(adminAuthProvider).valueOrNull;
    final visible = visibleMenuFor(user?.role ?? '');
    final wide = MediaQuery.sizeOf(context).width >= 900;
    var selectedIndex = visible.indexWhere(
      (m) => m.path == '/admin'
          ? location == '/admin'
          : location.startsWith(m.path),
    );
    if (selectedIndex < 0) selectedIndex = 0;

    final drawer = NavigationDrawer(
      selectedIndex: visible.isEmpty ? null : selectedIndex,
      onDestinationSelected: (i) {
        context.go(visible[i].path);
        if (!wide) Navigator.of(context).maybePop();
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ElectroMart Admin',
                  style: Theme.of(context).textTheme.titleMedium),
              if (user != null)
                Text('${user.name} · ${user.role}',
                    style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        ...visible.map(
          (m) => NavigationDrawerDestination(
            icon: Icon(m.icon),
            label: Text(m.label),
          ),
        ),
        const Divider(indent: 28, endIndent: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
          child: OutlinedButton.icon(
            onPressed: () => context.go('/home'),
            icon: const Icon(Icons.storefront_outlined),
            label: const Text('Back to store'),
          ),
        ),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(width: 280, child: drawer),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }
    return Scaffold(
      drawer: drawer,
      body: Builder(
        builder: (context) => Stack(
          children: [
            child,
            Positioned(
              top: MediaQuery.paddingOf(context).top + 4,
              left: 4,
              child: IconButton(
                icon: const Icon(Icons.menu),
                tooltip: 'Menu',
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
