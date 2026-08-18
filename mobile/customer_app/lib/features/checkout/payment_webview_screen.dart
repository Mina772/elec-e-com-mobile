import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../orders/order_repository.dart';

/// Hosts the Paymob checkout page in a WebView.
///
/// SECURITY MODEL: the WebView never decides payment success. When the user
/// finishes (or closes) the hosted checkout, this screen polls the backend's
/// payment-status endpoint. The backend only marks a payment paid after
/// verifying Paymob's HMAC-signed webhook — the mobile client is untrusted.
class PaymentWebViewScreen extends ConsumerStatefulWidget {
  const PaymentWebViewScreen({
    super.key,
    required this.checkoutUrl,
    required this.orderId,
    required this.orderNumber,
  });

  final String checkoutUrl;
  final String orderId;
  final String orderNumber;

  @override
  ConsumerState<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends ConsumerState<PaymentWebViewScreen> {
  late final WebViewController _controller;
  bool _pageLoading = true;
  bool _verifying = false;
  Timer? _pollTimer;
  int _pollAttempts = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _pageLoading = false);
          },
          onNavigationRequest: (request) {
            // Paymob redirects to the merchant callback URL when the flow
            // completes — detect it and switch to server-side verification.
            final url = request.url;
            if (url.contains('/payments/redirect') ||
                url.contains('post_pay') ||
                url.contains('txn_response')) {
              _startVerification();
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startVerification() {
    if (_verifying) return;
    setState(() => _verifying = true);
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    _poll();
  }

  Future<void> _poll() async {
    _pollAttempts += 1;
    try {
      final status =
          await ref.read(orderRepositoryProvider).paymentStatus(widget.orderId);
      if (!mounted) return;
      if (status == 'paid') {
        _pollTimer?.cancel();
        context.pushReplacement('/order-confirmation/${widget.orderId}');
        return;
      }
      if (status == 'failed' || status == 'cancelled') {
        _pollTimer?.cancel();
        _showResult(success: false, pending: false);
        return;
      }
    } catch (_) {
      // Keep polling — transient network errors are expected here.
    }
    // Webhook may be delayed; after ~40s show "pending" rather than block.
    if (_pollAttempts >= 20 && mounted) {
      _pollTimer?.cancel();
      _showResult(success: false, pending: true);
    }
  }

  void _showResult({required bool success, required bool pending}) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: Icon(
          pending ? Icons.hourglass_top : Icons.error_outline,
          size: 48,
          color: pending ? AppColors.warning : AppColors.danger,
        ),
        title: Text(pending ? 'Payment pending' : 'Payment not completed'),
        content: Text(
          pending
              ? 'We are still confirming your payment with the provider. '
                  'Your order ${widget.orderNumber} will update automatically — '
                  'check "My orders" in a moment.'
              : 'The payment was not completed. You can retry payment from '
                  'your order at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.pushReplacement('/order/${widget.orderId}');
            },
            child: const Text('View order'),
          ),
          if (!pending)
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _verifying = false;
                  _pollAttempts = 0;
                });
                _controller.loadRequest(Uri.parse(widget.checkoutUrl));
              },
              child: const Text('Try again'),
            ),
        ],
      ),
    );
  }

  Future<bool> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel payment?'),
        content: const Text(
          'Your order is saved. You can retry the payment later from '
          '"My orders".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmExit() && mounted) {
          context.pushReplacement('/order/${widget.orderId}');
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Secure payment — ${widget.orderNumber}'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              if (await _confirmExit() && mounted) {
                context.pushReplacement('/order/${widget.orderId}');
              }
            },
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_pageLoading)
              const Center(child: CircularProgressIndicator()),
            if (_verifying)
              Container(
                color: Colors.black54,
                child: const Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: AppSpacing.md),
                          Text('Verifying payment…'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
