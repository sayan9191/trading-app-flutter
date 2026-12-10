import 'package:flutter/foundation.dart';

/// An immutable amount of Indian Rupees, stored as a whole number of paise.
///
/// All money arithmetic in the app goes through this type so that no
/// `double` is ever used for prices, balances or P&L. Integer paise are exact,
/// so there is no floating-point drift (e.g. 0.1 + 0.2 != 0.3).
@immutable
class Money implements Comparable<Money> {
  const Money.paise(this.paise);

  static const Money zero = Money.paise(0);

  /// Parses a rupee string such as `"2950"`, `"2950.5"` or `"-12.05"`.
  ///
  /// At most two decimal places are accepted. Throws [FormatException]
  /// for anything else.
  factory Money.parse(String input) {
    final text = input.trim();
    final match = RegExp(r'^(-)?(\d+)(?:\.(\d{1,2}))?$').firstMatch(text);
    if (match == null) {
      throw FormatException('Invalid rupee amount', input);
    }
    final negative = match.group(1) != null;
    final rupees = int.parse(match.group(2)!);
    final fraction = (match.group(3) ?? '').padRight(2, '0');
    final paise = rupees * 100 + int.parse(fraction);
    return Money.paise(negative ? -paise : paise);
  }

  final int paise;

  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;
  bool get isPositive => paise > 0;

  Money operator +(Money other) => Money.paise(paise + other.paise);
  Money operator -(Money other) => Money.paise(paise - other.paise);
  Money operator -() => Money.paise(-paise);

  /// Multiplies by a whole quantity (shares are always whole numbers).
  Money times(int quantity) => Money.paise(paise * quantity);

  /// Divides by a whole quantity, rounding half away from zero to the nearest
  /// paisa. Used only for *display* values such as average cost.
  Money dividedBy(int divisor) {
    if (divisor == 0) throw ArgumentError.value(divisor, 'divisor');
    return Money.paise(divideRounded(paise, divisor));
  }

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  /// Plain decimal string without currency or grouping, e.g. `-1234.50`.
  String toDecimalString() {
    final abs = paise.abs();
    final sign = paise < 0 ? '-' : '';
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  @override
  String toString() => 'Money(${toDecimalString()})';
}

/// Integer division that rounds half away from zero.
int divideRounded(int numerator, int denominator) {
  if (denominator == 0) throw ArgumentError.value(denominator, 'denominator');
  final negative = (numerator < 0) != (denominator < 0);
  final n = numerator.abs();
  final d = denominator.abs();
  final q = (n * 2 + d) ~/ (d * 2);
  return negative ? -q : q;
}

/// Clamps [value] to `[min, max]` keeping the `int` type.
int clampInt(int value, int min, int max) =>
    value < min ? min : (value > max ? max : value);
