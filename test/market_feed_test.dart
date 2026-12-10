import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/market/market_feed.dart';
import 'package:trading_app/data/market/quote.dart';
import 'package:trading_app/data/market/stocks.dart';

void main() {
  late MockMarketFeed feed;

  setUp(() => feed = MockMarketFeed(random: Random(42)));
  tearDown(() => feed.dispose());

  test('exposes all 10 stocks at their start price', () {
    expect(feed.symbols, kStocks.map((s) => s.symbol).toList());
    for (final s in kStocks) {
      expect(feed.quoteOf(s.symbol).ltp, s.startPrice);
    }
    expect(() => feed.watch('NOPE'), throwsArgumentError);
  });

  test('prices stay on the 5 paise tick grid and inside the price band', () {
    for (var i = 0; i < 200; i++) {
      feed.generateTicks(50);
      feed.publish();
    }
    for (final s in kStocks) {
      final q = feed.quoteOf(s.symbol);
      expect(q.ltp.paise % 5, 0);
      expect(q.ltp.paise, greaterThanOrEqualTo(s.startPrice.paise * 80 ~/ 100));
      expect(q.ltp.paise, lessThanOrEqualTo(s.startPrice.paise * 120 ~/ 100));
    }
  });

  test('a burst of ticks is coalesced into one notification per symbol', () {
    var tcsNotifications = 0;
    var batches = 0;
    feed.watch('TCS').addListener(() => tcsNotifications++);
    feed.onBatch.addListener(() => batches++);

    feed.generateTicks(5000); // way more than one frame's worth
    feed.publish();

    expect(tcsNotifications, lessThanOrEqualTo(1));
    expect(batches, 1);
  });

  test('only symbols that changed notify their listeners', () {
    var infy = 0;
    var tcs = 0;
    feed.watch('INFY').addListener(() => infy++);
    feed.watch('TCS').addListener(() => tcs++);

    feed.setPrice('INFY', Money.parse('1900'));

    expect(infy, 1);
    expect(tcs, 0);
    final q = feed.quoteOf('INFY');
    expect(q.direction, TickDirection.up);
    expect(q.change, Money.parse('1900') - kStocksBySymbol['INFY']!.startPrice);
  });

  test('quotes report direction relative to the previous tick', () {
    feed.setPrice('ITC', Money.parse('470'));
    feed.setPrice('ITC', Money.parse('469.95'));
    final q = feed.quoteOf('ITC');
    expect(q.direction, TickDirection.down);
    expect(q.previousLtp, Money.parse('470'));
  });

  test('tick rate is configurable and sanitised', () {
    feed.ticksPerSecondPerStock = 10;
    expect(feed.tickRate.value, 10);
    feed.ticksPerSecondPerStock = -1;
    expect(feed.tickRate.value, greaterThan(0));
  });
}
