import '../../data/market/quote.dart';
import '../../data/models/holding.dart';

enum HoldingsSort {
  pnl('P&L (high → low)'),
  symbol('Symbol (A → Z)'),
  currentValue('Current value (high → low)');

  const HoldingsSort(this.label);
  final String label;
}

/// Returns [holdings] sorted by [sort] using live prices from [quoteOf].
/// Ties are broken by symbol so the order is stable between ticks.
List<Holding> sortHoldings(
  Iterable<Holding> holdings,
  HoldingsSort sort,
  Quote Function(String symbol) quoteOf,
) {
  final list = holdings.toList();
  final ltp = {for (final h in list) h.symbol: quoteOf(h.symbol).ltp};
  int bySymbol(Holding a, Holding b) => a.symbol.compareTo(b.symbol);
  int compare(Holding a, Holding b) {
    final primary = switch (sort) {
      HoldingsSort.pnl => b.pnl(ltp[b.symbol]!).compareTo(a.pnl(ltp[a.symbol]!)),
      HoldingsSort.currentValue => b
          .currentValue(ltp[b.symbol]!)
          .compareTo(a.currentValue(ltp[a.symbol]!)),
      HoldingsSort.symbol => 0,
    };
    return primary != 0 ? primary : bySymbol(a, b);
  }

  list.sort(compare);
  return list;
}
