import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/config.dart';
import '../../core/money.dart';
import '../../domain/order_validator.dart';
import '../models/holding.dart';
import '../models/order.dart';
import '../storage/key_value_store.dart';

class OrderRejected implements Exception {
  OrderRejected(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Wallet balance, holdings and order history.
///
/// Everything is persisted as a single JSON document so the three pieces can
/// never get out of sync with each other (e.g. balance deducted but holding
/// missing after a crash between two writes).
class PortfolioRepository extends ChangeNotifier {
  PortfolioRepository(this._store, {Money? initialBalance})
      : _initialBalance = initialBalance ?? AppConfig.initialBalance,
        _balance = initialBalance ?? AppConfig.initialBalance;

  static const storageKey = 'portfolio.v1';

  final KeyValueStore _store;
  final Money _initialBalance;
  Money _balance;
  final Map<String, Holding> _holdings = {};
  final List<Order> _orders = []; // newest first
  int _idCounter = 0;

  Money get balance => _balance;

  /// Holdings in insertion order.
  List<Holding> get holdings => List.unmodifiable(_holdings.values);

  Holding? holdingOf(String symbol) => _holdings[symbol];

  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  /// Order history, newest first.
  List<Order> get orders => List.unmodifiable(_orders);

  void load() {
    final raw = _store.getString(storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final balance = Money.paise(json['balancePaise'] as int);
      final holdings = (json['holdings'] as List)
          .map((e) => Holding.fromJson(e as Map<String, dynamic>))
          .where((h) => h.quantity > 0)
          .toList();
      final orders = (json['orders'] as List)
          .map((e) => Order.fromJson(e as Map<String, dynamic>))
          .toList();
      _balance = balance;
      _holdings
        ..clear()
        ..addEntries(holdings.map((h) => MapEntry(h.symbol, h)));
      _orders
        ..clear()
        ..addAll(orders);
    } catch (e, st) {
      debugPrint('Portfolio data corrupted, starting fresh: $e\n$st');
    }
    notifyListeners();
  }

  /// Executes a market order at [ltp] (the LTP at the moment of submission).
  ///
  /// Throws [OrderRejected] if the order fails validation. The update is
  /// applied atomically in memory, then persisted; persistence failures are
  /// reported through [saveError] rather than undoing an executed order.
  Order placeMarketOrder({
    required String symbol,
    required OrderSide side,
    required int quantity,
    required Money ltp,
  }) {
    final check = OrderValidator.checkQuantity(
      symbol: symbol,
      side: side,
      quantity: quantity,
      ltp: ltp,
      balance: _balance,
      heldQuantity: heldQuantity(symbol),
    );
    if (!check.isValid) throw OrderRejected(check.error!);

    final value = ltp.times(quantity);
    final existing = _holdings[symbol];

    switch (side) {
      case OrderSide.buy:
        _balance -= value;
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: (existing?.quantity ?? 0) + quantity,
          totalCost: (existing?.totalCost ?? Money.zero) + value,
        );
      case OrderSide.sell:
        final held = existing!; // validated above
        _balance += value;
        final remaining = held.quantity - quantity;
        if (remaining == 0) {
          _holdings.remove(symbol);
        } else {
          // Selling keeps the average cost unchanged: remove the sold
          // shares' proportional cost.
          final remainingCost = Money.paise(
              divideRounded(held.totalCost.paise * remaining, held.quantity));
          _holdings[symbol] = Holding(
              symbol: symbol, quantity: remaining, totalCost: remainingCost);
        }
    }

    final order = Order(
      id: 'ORD${DateTime.now().millisecondsSinceEpoch}${_idCounter++}',
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: ltp,
      timestamp: DateTime.now(),
    );
    _orders.insert(0, order);
    notifyListeners();
    _save();
    return order;
  }

  /// Clears holdings and history and restores the starting balance.
  void reset() {
    _balance = _initialBalance;
    _holdings.clear();
    _orders.clear();
    notifyListeners();
    _save();
  }

  /// Latest persistence error, or null once a save succeeds.
  final ValueNotifier<String?> saveError = ValueNotifier(null);

  /// Completes when the most recent save has finished (useful in tests).
  Future<void> get pendingSave => _pendingSave;
  Future<void> _pendingSave = Future.value();

  void _save() {
    final snapshot = jsonEncode({
      'balancePaise': _balance.paise,
      'holdings': _holdings.values.map((h) => h.toJson()).toList(),
      'orders': _orders.map((o) => o.toJson()).toList(),
    });
    // Chain writes so they land in order.
    _pendingSave = _pendingSave.then((_) async {
      try {
        await _store.setString(storageKey, snapshot);
        saveError.value = null;
      } catch (e) {
        debugPrint('Failed to save portfolio: $e');
        saveError.value = 'Could not save your portfolio. Recent changes may be lost on restart.';
      }
    });
  }

  @override
  void dispose() {
    saveError.dispose();
    super.dispose();
  }
}
