import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/app_scope.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/market/market_feed.dart';
import 'package:trading_app/data/repositories/portfolio_repository.dart';
import 'package:trading_app/data/repositories/watchlist_repository.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/features/ticket/order_ticket_screen.dart';

void main() {
  late MockMarketFeed feed; // never started: prices only move via setPrice
  late PortfolioRepository portfolio;
  late WatchlistRepository watchlists;
  late ValueNotifier<int> tab;

  setUp(() {
    feed = MockMarketFeed();
    final store = InMemoryStore();
    portfolio = PortfolioRepository(store, initialBalance: Money.parse('10000'))..load();
    watchlists = WatchlistRepository(store)..load();
    tab = ValueNotifier(0);
  });

  tearDown(() {
    feed.dispose();
    tab.dispose();
  });

  Future<void> pumpTicket(WidgetTester tester) async {
    await tester.pumpWidget(AppScope(
      feed: feed,
      watchlists: watchlists,
      portfolio: portfolio,
      tabIndex: tab,
      child: const MaterialApp(home: OrderTicketScreen(symbol: 'ITC')),
    ));
  }

  FilledButton submitButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const Key('submitOrder')));

  testWidgets('invalid quantities show inline errors and block submit', (tester) async {
    await pumpTicket(tester);
    expect(submitButton(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('quantityField')), '0');
    await tester.pump();
    expect(find.text('Quantity must be greater than zero'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('quantityField')), '1.5');
    await tester.pump();
    expect(find.text('Quantity must be a whole number of shares'), findsOneWidget);

    // ₹10,000 balance cannot buy 100 x ₹467.75
    await tester.enterText(find.byKey(const Key('quantityField')), '100');
    await tester.pump();
    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);
  });

  testWidgets('order value follows live LTP and fills at LTP on submit', (tester) async {
    await pumpTicket(tester);
    await tester.enterText(find.byKey(const Key('quantityField')), '2');
    await tester.pump();
    expect(find.text('₹935.50'), findsOneWidget); // 2 x 467.75

    feed.setPrice('ITC', Money.parse('470.05'));
    await tester.pump();
    expect(find.text('₹940.10'), findsOneWidget); // updated in real time

    await tester.tap(find.byKey(const Key('submitOrder')));
    await tester.pumpAndSettle();

    expect(find.text('Order executed'), findsOneWidget);
    expect(portfolio.balance, Money.parse('10000') - Money.parse('940.10'));
    expect(portfolio.holdingOf('ITC')!.quantity, 2);
    expect(portfolio.holdingOf('ITC')!.avgCost, Money.parse('470.05'));
  });
}
