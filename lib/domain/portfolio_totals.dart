import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../data/market/quote.dart';
import '../data/models/holding.dart';

/// Aggregate figures for a set of holdings at one price snapshot.
@immutable
class PortfolioTotals {
  const PortfolioTotals({required this.invested, required this.current});

  final Money invested;
  final Money current;

  Money get pnl => current - invested;

  static PortfolioTotals compute(
      Iterable<Holding> holdings, Quote Function(String symbol) quoteOf) {
    var invested = Money.zero;
    var current = Money.zero;
    for (final h in holdings) {
      invested += h.totalCost;
      current += h.currentValue(quoteOf(h.symbol).ltp);
    }
    return PortfolioTotals(invested: invested, current: current);
  }
}
