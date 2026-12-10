import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/market/quote.dart';
import 'package:trading_app/data/models/holding.dart';
import 'package:trading_app/domain/portfolio_totals.dart';
import 'package:trading_app/features/holdings/holdings_sort.dart';

void main() {
  final prices = <String, Money>{};
  Quote quoteOf(String s) => Quote(
        symbol: s,
        ltp: prices[s]!,
        previousLtp: prices[s]!,
        prevClose: prices[s]!,
        sequence: 0,
        timestamp: DateTime(2026),
      );

  final holdings = [
    Holding(symbol: 'TCS', quantity: 2, totalCost: Money.parse('8000')),
    Holding(symbol: 'ITC', quantity: 10, totalCost: Money.parse('4700')),
    Holding(symbol: 'SBIN', quantity: 5, totalCost: Money.parse('4100')),
  ];

  setUp(() {
    prices
      ..['TCS'] = Money.parse('4100') // +200
      ..['ITC'] = Money.parse('460') // -100
      ..['SBIN'] = Money.parse('830'); // +50
  });

  List<String> order(HoldingsSort s) =>
      sortHoldings(holdings, s, quoteOf).map((h) => h.symbol).toList();

  test('default P&L sort is descending', () {
    expect(order(HoldingsSort.pnl), ['TCS', 'SBIN', 'ITC']);
  });

  test('P&L order updates when a row crosses from loss to gain', () {
    prices['ITC'] = Money.parse('500'); // now +300
    expect(order(HoldingsSort.pnl), ['ITC', 'TCS', 'SBIN']);
  });

  test('symbol and current value sorts', () {
    expect(order(HoldingsSort.symbol), ['ITC', 'SBIN', 'TCS']);
    expect(order(HoldingsSort.currentValue), ['TCS', 'ITC', 'SBIN']);
  });

  test('aggregate equals the sum of rows', () {
    final totals = PortfolioTotals.compute(holdings, quoteOf);
    final rowPnl = holdings.fold<Money>(
        Money.zero, (sum, h) => sum + h.pnl(quoteOf(h.symbol).ltp));
    expect(totals.pnl, rowPnl);
    expect(totals.invested, Money.parse('16800'));
    expect(totals.current, Money.parse('16950'));
  });
}
