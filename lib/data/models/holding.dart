import 'package:flutter/foundation.dart';

import '../../core/money.dart';

/// A position in one stock.
///
/// We store the exact [totalCost] (sum paid for the shares still held)
/// rather than a rounded average price, so P&L is always exact.
/// [avgCost] is derived and rounded to the paisa for display only.
@immutable
class Holding {
  const Holding({required this.symbol, required this.quantity, required this.totalCost});

  final String symbol;
  final int quantity;
  final Money totalCost;

  Money get avgCost => totalCost.dividedBy(quantity);

  Money currentValue(Money ltp) => ltp.times(quantity);

  Money pnl(Money ltp) => currentValue(ltp) - totalCost;

  Map<String, dynamic> toJson() =>
      {'symbol': symbol, 'quantity': quantity, 'totalCostPaise': totalCost.paise};

  factory Holding.fromJson(Map<String, dynamic> json) => Holding(
        symbol: json['symbol'] as String,
        quantity: json['quantity'] as int,
        totalCost: Money.paise(json['totalCostPaise'] as int),
      );
}
