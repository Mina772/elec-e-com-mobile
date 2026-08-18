import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../admin/app/admin_router.dart';
import '../../admin/features/catalog/admin_catalog.dart';
import '../../admin/features/coupons/admin_coupons.dart';
import '../../admin/features/customers/admin_customers.dart';
import '../../admin/features/dashboard/dashboard_screen.dart';
import '../../admin/features/inventory/admin_inventory.dart';
import '../../admin/features/orders/admin_orders.dart';
import '../../admin/features/products/admin_products.dart';
import '../../admin/features/reviews/admin_reviews.dart';
import '../../features/auth/auth_repository.dart';
import '../../features/auth/auth_screens.dart';
import '../../features/cart/cart_screen.dart';
import '../../features/catalog/catalog_repository.dart';
import '../../features/catalog/categories_screen.dart';
import '../../features/catalog/product_details_screen.dart';
import '../../features/catalog/product_list_screen.dart';
import '../../features/catalog/search_screen.dart';
import '../../features/checkout/checkout_screen.dart';
import '../../features/checkout/order_confirmation_screen.dart';
import '../../features/checkout/payment_webview_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/orders/orders_screens.dart';
import '../../features/profile/profile_screens.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/wishlist/wishlist_screen.dart';
import 'shell_scaffold.dart';

String? _staffRedirect(Ref ref, Set<String> roles) {
  final role = ref.read(authControllerProvider).valueOrNull?.role;
  return roles.contains(role) ? null : '/home';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen()),

      // Main shell with bottom navigation.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/categories',
                builder: (_, __) => const CategoriesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/wishlist', builder: (_, __) => const WishlistScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          ]),
        ],
      ),

      GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
      GoRoute(
        path: '/products',
        builder: (context, state) {
          final q = state.uri.queryParameters;
          double? parseD(String? v) => v == null ? null : double.tryParse(v);
          return ProductListScreen(
            title: q['title'],
            initialFilter: ProductFilter(
              search: q['search'],
              category: q['category'],
              brand: q['brand'],
              onSale: q['onSale'] == 'true' ? true : null,
              featured: q['featured'] == 'true' ? true : null,
              minPrice: parseD(q['minPrice']),
              maxPrice: parseD(q['maxPrice']),
              sort: q['sort'] ?? 'relevance',
            ),
          );
        },
      ),
      GoRoute(
        path: '/product/:slug',
        builder: (context, state) =>
            ProductDetailsScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(path: '/checkout', builder: (_, __) => const CheckoutScreen()),
      GoRoute(
        path: '/payment',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return PaymentWebViewScreen(
            checkoutUrl: extra['checkoutUrl'] as String,
            orderId: extra['orderId'] as String,
            orderNumber: extra['orderNumber'] as String? ?? '',
          );
        },
      ),
      GoRoute(
        path: '/order-confirmation/:id',
        builder: (context, state) =>
            OrderConfirmationScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/orders', builder: (_, __) => const OrdersScreen()),
      GoRoute(
        path: '/order/:id',
        builder: (context, state) =>
            OrderDetailsScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/addresses', builder: (_, __) => const AddressesScreen()),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
      GoRoute(path: '/security', builder: (_, __) => const SecurityScreen()),
      GoRoute(
          path: '/notifications',
          builder: (_, __) => const NotificationsScreen()),
      ShellRoute(
        builder: (context, state, child) => AdminShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/admin',
            redirect: (_, __) =>
                _staffRedirect(ref, const {'admin', 'manager'}),
            builder: (_, __) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/admin/products',
            redirect: (_, __) => _staffRedirect(
              ref,
              const {'admin', 'manager', 'inventory_manager'},
            ),
            builder: (_, __) => const AdminProductsScreen(),
          ),
          GoRoute(
            path: '/admin/orders',
            redirect: (_, __) => _staffRedirect(
              ref,
              const {'admin', 'manager', 'inventory_manager', 'support'},
            ),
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
            path: '/admin/customers',
            redirect: (_, __) => _staffRedirect(
              ref,
              const {'admin', 'manager', 'support'},
            ),
            builder: (_, __) => const AdminCustomersScreen(),
          ),
          GoRoute(
            path: '/admin/inventory',
            redirect: (_, __) => _staffRedirect(
              ref,
              const {'admin', 'manager', 'inventory_manager'},
            ),
            builder: (_, __) => const AdminInventoryScreen(),
          ),
          GoRoute(
            path: '/admin/catalog',
            redirect: (_, __) =>
                _staffRedirect(ref, const {'admin', 'manager'}),
            builder: (_, __) => const AdminCatalogScreen(),
          ),
          GoRoute(
            path: '/admin/coupons',
            redirect: (_, __) =>
                _staffRedirect(ref, const {'admin', 'manager'}),
            builder: (_, __) => const AdminCouponsScreen(),
          ),
          GoRoute(
            path: '/admin/reviews',
            redirect: (_, __) => _staffRedirect(
              ref,
              const {'admin', 'manager', 'support'},
            ),
            builder: (_, __) => const AdminReviewsScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: Center(child: Text('Page not found: ${state.uri}')),
    ),
  );
});
