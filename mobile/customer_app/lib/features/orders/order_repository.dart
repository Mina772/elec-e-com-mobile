import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/providers/core_providers.dart';

class CheckoutResult {
  const CheckoutResult({required this.order, this.checkoutUrl, this.paymentId});

  final Order order;

  /// Paymob hosted checkout URL (null for cash-on-delivery).
  final String? checkoutUrl;
  final String? paymentId;
}

class OrderRepository {
  OrderRepository(this._ref);

  final Ref _ref;

  /// Creates the order server-side. The backend recomputes all totals from
  /// the persisted cart — nothing price-related is trusted from the client.
  /// An idempotency key protects against duplicate submission (double-tap,
  /// network retry).
  Future<CheckoutResult> checkout({
    required Address shippingAddress,
    required String shippingMethod,
    required String paymentMethod, // 'paymob' | 'cod'
    String? couponCode,
    String? notes,
  }) async {
    final idempotencyKey = const Uuid().v4();
    final res = await _ref.read(apiClientProvider).post<Map<String, dynamic>>(
      '/orders',
      body: {
        'shippingAddress': shippingAddress.toJson(),
        'shippingMethod': shippingMethod,
        'paymentMethod': paymentMethod,
        if (couponCode != null && couponCode.isNotEmpty) 'couponCode': couponCode,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
      headers: {'X-Idempotency-Key': idempotencyKey},
    );
    final data = (res['data'] as Map).cast<String, dynamic>();
    final order = Order.fromJson((data['order'] as Map).cast<String, dynamic>());

    // Order creation returns only the order. For Paymob orders a payment
    // session is initiated as a second, explicit server call.
    String? checkoutUrl;
    String? paymentId;
    if (paymentMethod == 'paymob') {
      final pay = await _ref.read(apiClientProvider).post<Map<String, dynamic>>(
        '/payments/orders/${order.id}/initiate',
      );
      final payData = (pay['data'] as Map).cast<String, dynamic>();
      checkoutUrl = payData['checkoutUrl'] as String?;
      paymentId = payData['paymentId']?.toString();
    }
    return CheckoutResult(order: order, checkoutUrl: checkoutUrl, paymentId: paymentId);
  }

  Future<Paged<Order>> list({int page = 1, String? status}) async {
    final res = await _ref.read(apiClientProvider).get<Map<String, dynamic>>(
      '/orders',
      query: {'page': page, if (status != null) 'status': status},
    );
    return Paged.fromEnvelope(res, Order.fromJson);
  }

  Future<Order> byId(String id) async {
    final res =
        await _ref.read(apiClientProvider).get<Map<String, dynamic>>('/orders/$id');
    final data = (res['data'] as Map).cast<String, dynamic>();
    return Order.fromJson(
        ((data['order'] ?? data) as Map).cast<String, dynamic>());
  }

  Future<Order> cancel(String id, {String? reason}) async {
    final res = await _ref.read(apiClientProvider).post<Map<String, dynamic>>(
      '/orders/$id/cancel',
      body: {if (reason != null) 'reason': reason},
    );
    final data = (res['data'] as Map).cast<String, dynamic>();
    return Order.fromJson(
        ((data['order'] ?? data) as Map).cast<String, dynamic>());
  }

  Future<void> reorder(String id) async {
    await _ref.read(apiClientProvider).post('/orders/$id/reorder');
  }

  /// Re-initiates a Paymob payment for a pending/failed order.
  Future<String> retryPayment(String orderId) async {
    final res = await _ref.read(apiClientProvider).post<Map<String, dynamic>>(
      '/payments/orders/$orderId/initiate',
    );
    final data = (res['data'] as Map).cast<String, dynamic>();
    return data['checkoutUrl'] as String;
  }

  /// Polls server-side payment status after the Paymob WebView closes.
  /// Payment truth always comes from the backend (webhook), never the client.
  Future<String> paymentStatus(String orderId) async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/payments/orders/$orderId/status');
    final data = (res['data'] as Map).cast<String, dynamic>();
    return (data['paymentStatus'] ?? data['status'] ?? 'pending') as String;
  }
}

final orderRepositoryProvider = Provider<OrderRepository>((ref) => OrderRepository(ref));

final ordersProvider = FutureProvider.autoDispose<Paged<Order>>(
  (ref) => ref.watch(orderRepositoryProvider).list(),
);

final orderDetailsProvider = FutureProvider.autoDispose.family<Order, String>(
  (ref, id) => ref.watch(orderRepositoryProvider).byId(id),
);
