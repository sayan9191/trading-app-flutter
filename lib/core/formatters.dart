import 'money.dart';

/// Display helpers. All functions are pure and use integer arithmetic only.
abstract final class Fmt {
  /// `₹12,34,567.89` (Indian digit grouping). Negative values get `-₹`.
  /// With [showPlus], positive values get `+₹`.
  static String inr(Money value, {bool showPlus = false}) {
    final sign = value.isNegative ? '-' : (showPlus && value.isPositive ? '+' : '');
    return '$sign₹${_amount(value.paise.abs())}';
  }

  /// Same as [inr] without the currency symbol, e.g. `+12.35`.
  static String price(Money value, {bool showPlus = false}) {
    final sign = value.isNegative ? '-' : (showPlus && value.isPositive ? '+' : '');
    return '$sign${_amount(value.paise.abs())}';
  }

  /// Percentage of [part] relative to [base] with two decimals, e.g. `+1.27%`.
  /// Returns `0.00%` when [base] is zero.
  static String percent(Money part, Money base, {bool showPlus = true}) {
    if (base.isZero) return '0.00%';
    // Basis points (1/100 of a percent), rounded half away from zero.
    final bp = divideRounded(part.paise * 10000, base.paise);
    final sign = bp < 0 ? '-' : (showPlus && bp > 0 ? '+' : '');
    final abs = bp.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}%';
  }

  /// Whole number with Indian grouping, e.g. `1,00,000`.
  static String quantity(int value) {
    final sign = value < 0 ? '-' : '';
    return '$sign${_group(value.abs())}';
  }

  static String time(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  static String dateTime(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${time(t)}';
  }

  static String _amount(int absPaise) =>
      '${_group(absPaise ~/ 100)}.${(absPaise % 100).toString().padLeft(2, '0')}';

  /// Indian grouping: last three digits, then groups of two.
  static String _group(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last3';
  }
}
