import 'package:intl/intl.dart';

/// Currency & date formatting helpers (locale-aware).
class Formatters {
  Formatters._();

  static String money(double value, {String currency = 'EGP'}) {
    final formatted = NumberFormat('#,##0.00').format(value);
    return '$formatted $currency';
  }

  static String compactMoney(double value, {String currency = 'EGP'}) {
    final formatted = value == value.roundToDouble()
        ? NumberFormat('#,##0').format(value)
        : NumberFormat('#,##0.00').format(value);
    return '$formatted $currency';
  }

  static String date(DateTime d) => DateFormat.yMMMd().format(d.toLocal());
  static String dateTime(DateTime d) =>
      DateFormat.yMMMd().add_jm().format(d.toLocal());

  static String orderStatusLabel(String status) {
    const labels = {
      'pending': 'Pending',
      'confirmed': 'Confirmed',
      'processing': 'Processing',
      'packed': 'Packed',
      'shipped': 'Shipped',
      'out_for_delivery': 'Out for delivery',
      'delivered': 'Delivered',
      'cancelled': 'Cancelled',
      'returned': 'Returned',
    };
    return labels[status] ?? status;
  }
}
