import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/data/repositories/portfolio_repository.dart';
import 'package:trading_app/data/storage/key_value_store.dart';

void main() {
  late InMemoryStore store;
  late PortfolioRepository repo;

  setUp(() {
    store = InMemoryStore();
    repo = PortfolioRepository(store, initialBalance: Money.parse('100000'))..load();
  });

  Order buy(String symbol, int qty, String ltp) => repo.placeMarketOrder(
      symbol: symbol, side: OrderSide.buy, quantity: qty, ltp: Money.parse(ltp));

  Order sell(String symbol, int qty, String ltp) => repo.placeMarketOrder(
      symbol: symbol, side: OrderSide.sell, quantity: qty, ltp: Money.parse(ltp));

  test('buy deducts qty x LTP and creates a holding', () {
    final order = buy('TCS', 10, '4120.30');
    expect(order.value, Money.parse('41203'));
    expect(repo.balance, Money.parse('58797'));
    final h = repo.holdingOf('TCS')!;
    expect(h.quantity, 10);
    expect(h.avgCost, Money.parse('4120.30'));
    expect(repo.orders.single.id, order.id);
  });

  test('second buy updates quantity and average cost', () {
    buy('ITC', 10, '467.75');
    buy('ITC', 5, '470.05');
    final h = repo.holdingOf('ITC')!;
    expect(h.quantity, 15);
    // 4677.50 + 2350.25, kept exact
    expect(h.totalCost, Money.parse('7027.75'));
    // 7027.75 / 15 = 468.5166.. -> displayed 468.52
    expect(h.avgCost, Money.parse('468.52'));
  });

  test('partial sell keeps average cost and credits balance', () {
    buy('SBIN', 10, '823.40');
    final before = repo.balance;
    sell('SBIN', 4, '830.00');
    final h = repo.holdingOf('SBIN')!;
    expect(h.quantity, 6);
    expect(h.avgCost, Money.parse('823.40'));
    expect(repo.balance, before + Money.parse('3320'));
  });

  test('selling everything removes the holding', () {
    buy('LT', 2, '3648.20');
    sell('LT', 2, '3650.00');
    expect(repo.holdingOf('LT'), isNull);
    expect(repo.holdings, isEmpty);
  });

  test('rejects buy beyond balance and sell beyond holdings without side effects', () {
    expect(() => buy('TCS', 1000, '4120.30'), throwsA(isA<OrderRejected>()));
    expect(() => sell('TCS', 1, '4120.30'), throwsA(isA<OrderRejected>()));
    buy('TCS', 1, '4120.30');
    expect(() => sell('TCS', 2, '4120.30'), throwsA(isA<OrderRejected>()));
    expect(repo.orders.length, 1);
    expect(repo.holdingOf('TCS')!.quantity, 1);
  });

  test('balance, holdings and orders survive a restart', () async {
    buy('INFY', 3, '1876.45');
    sell('INFY', 1, '1880.00');
    await repo.pendingSave;

    final restored = PortfolioRepository(store, initialBalance: Money.parse('100000'))..load();
    expect(restored.balance, repo.balance);
    expect(restored.holdingOf('INFY')!.quantity, 2);
    expect(restored.holdingOf('INFY')!.totalCost, repo.holdingOf('INFY')!.totalCost);
    expect(restored.orders.map((o) => o.id), repo.orders.map((o) => o.id));
  });

  test('corrupt storage falls back to a fresh portfolio', () {
    final bad = InMemoryStore({PortfolioRepository.storageKey: '{not json'});
    final r = PortfolioRepository(bad, initialBalance: Money.parse('5'))..load();
    expect(r.balance, Money.parse('5'));
    expect(r.holdings, isEmpty);
  });

  test('reset restores the initial balance', () {
    buy('TCS', 1, '4120.30');
    repo.reset();
    expect(repo.balance, Money.parse('100000'));
    expect(repo.holdings, isEmpty);
    expect(repo.orders, isEmpty);
  });
}
