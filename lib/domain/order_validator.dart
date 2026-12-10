import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../core/formatters.dart';
import '../core/money.dart';
import '../data/models/order.dart';

/// Result of validating an order ticket.
@immutable
class OrderCheck {
  const OrderCheck.valid({required int this.quantity, required Money this.orderValue})
      : error = null;
  const OrderCheck.invalid(String this.error, {this.quantity, this.orderValue});

  final int? quantity;
  final Money? orderValue;
  final String? error;

  bool get isValid => error == null;
}

/// Pure validation rules shared by the ticket UI (inline errors) and the
/// portfolio repository (final check at execution time).
abstract final class OrderValidator {
  static const emptyQuantityError = 'Enter a quantity';

  /// Parses user input into a whole, positive share quantity.
  static ({int? quantity, String? error}) parseQuantity(String input) {
    final text = input.trim();
    if (text.isEmpty) return (quantity: null, error: emptyQuantityError);
    if (text.startsWith('-')) {
      return (quantity: null, error: 'Quantity must be greater than zero');
    }
    if (RegExp(r'^\d*[.,]\d*$').hasMatch(text)) {
      return (quantity: null, error: 'Quantity must be a whole number of shares');
    }
    if (!RegExp(r'^\d+$').hasMatch(text)) {
      return (quantity: null, error: 'Enter a valid number');
    }
    // Reject absurdly long input before parsing to avoid overflow.
    final digits = text.replaceFirst(RegExp(r'^0+'), '');
    if (digits.length > 9) {
      return (
        quantity: null,
        error: 'Maximum ${Fmt.quantity(AppConfig.maxOrderQuantity)} shares per order'
      );
    }
    final qty = digits.isEmpty ? 0 : int.parse(digits);
    if (qty == 0) return (quantity: null, error: 'Quantity must be greater than zero');
    if (qty > AppConfig.maxOrderQuantity) {
      return (
        quantity: null,
        error: 'Maximum ${Fmt.quantity(AppConfig.maxOrderQuantity)} shares per order'
      );
    }
    return (quantity: qty, error: null);
  }

  static OrderCheck check({
    required String symbol,
    required OrderSide side,
    required String quantityText,
    required Money ltp,
    required Money balance,
    required int heldQuantity,
  }) {
    final parsed = parseQuantity(quantityText);
    final qty = parsed.quantity;
    if (qty == null) return OrderCheck.invalid(parsed.error!);
    return checkQuantity(
      symbol: symbol,
      side: side,
      quantity: qty,
      ltp: ltp,
      balance: balance,
      heldQuantity: heldQuantity,
    );
  }

  static OrderCheck checkQuantity({
    required String symbol,
    required OrderSide side,
    required int quantity,
    required Money ltp,
    required Money balance,
    required int heldQuantity,
  }) {
    if (quantity <= 0) {
      return const OrderCheck.invalid('Quantity must be greater than zero');
    }
    if (quantity > AppConfig.maxOrderQuantity) {
      return OrderCheck.invalid(
          'Maximum ${Fmt.quantity(AppConfig.maxOrderQuantity)} shares per order');
    }
    if (!ltp.isPositive) {
      return const OrderCheck.invalid('Price unavailable, try again');
    }
    final value = ltp.times(quantity);
    switch (side) {
      case OrderSide.buy:
        if (value > balance) {
          return OrderCheck.invalid(
            'Insufficient balance: order value ${Fmt.inr(value)} exceeds '
            'available ${Fmt.inr(balance)}',
            quantity: quantity,
            orderValue: value,
          );
        }
      case OrderSide.sell:
        if (heldQuantity <= 0) {
          return OrderCheck.invalid('You don\'t hold any $symbol to sell',
              quantity: quantity, orderValue: value);
        }
        if (quantity > heldQuantity) {
          return OrderCheck.invalid(
            'You can sell at most ${Fmt.quantity(heldQuantity)} '
            '${heldQuantity == 1 ? 'share' : 'shares'}',
            quantity: quantity,
            orderValue: value,
          );
        }
    }
    return OrderCheck.valid(quantity: quantity, orderValue: value);
  }
}
