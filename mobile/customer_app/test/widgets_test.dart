import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:electromart/core/theme/app_theme.dart';
import 'package:electromart/core/utils/formatters.dart';
import 'package:electromart/core/widgets/common_widgets.dart';

void main() {
  Widget wrap(Widget child) =>
      MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

  group('Formatters', () {
    test('money formats with thousands separators and currency', () {
      expect(Formatters.money(65999.5), '65,999.50 EGP');
      expect(Formatters.compactMoney(1000), '1,000 EGP');
    });

    test('order status labels', () {
      expect(Formatters.orderStatusLabel('out_for_delivery'), 'Out for delivery');
      expect(Formatters.orderStatusLabel('unknown_x'), 'unknown_x');
    });
  });

  group('PriceText', () {
    testWidgets('shows sale price with strikethrough compare price',
        (tester) async {
      await tester.pumpWidget(
        wrap(const PriceText(price: 900, compareAtPrice: 1000)),
      );
      expect(find.text('900 EGP'), findsOneWidget);
      expect(find.text('1,000 EGP'), findsOneWidget);
    });
  });

  group('QuantityStepper', () {
    testWidgets('increments and respects max', (tester) async {
      int qty = 1;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => QuantityStepper(
              quantity: qty,
              max: 2,
              onChanged: (v) => setState(() => qty = v),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(qty, 2);
      // At max: + should be disabled → qty stays 2.
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(qty, 2);
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();
      expect(qty, 1);
    });
  });

  group('EmptyState', () {
    testWidgets('renders title, subtitle and action', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        wrap(
          EmptyState(
            title: 'Nothing here',
            subtitle: 'Try later',
            actionLabel: 'Go',
            action: () => tapped = true,
          ),
        ),
      );
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.text('Try later'), findsOneWidget);
      await tester.tap(find.text('Go'));
      expect(tapped, isTrue);
    });
  });

  group('ErrorState', () {
    testWidgets('retry callback fires', (tester) async {
      bool retried = false;
      await tester.pumpWidget(
        wrap(ErrorState(message: 'Boom', onRetry: () => retried = true)),
      );
      await tester.tap(find.text('Try again'));
      expect(retried, isTrue);
    });
  });
}
