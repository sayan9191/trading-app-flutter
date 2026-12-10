import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/data/market/market_feed.dart';
import 'package:trading_app/data/repositories/portfolio_repository.dart';
import 'package:trading_app/data/repositories/watchlist_repository.dart';
import 'package:trading_app/data/storage/key_value_store.dart';

void main() {
  testWidgets('app starts on the default watchlist with live rows', (tester) async {
    final store = InMemoryStore();
    final feed = MockMarketFeed(); // not started: no timers in tests
    addTearDown(feed.dispose);

    await tester.pumpWidget(TradingApp(
      feed: feed,
      watchlists: WatchlistRepository(store)..load(),
      portfolio: PortfolioRepository(store)..load(),
    ));

    expect(find.text('Watchlists'), findsOneWidget);
    expect(find.text('My Watchlist (4)'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
