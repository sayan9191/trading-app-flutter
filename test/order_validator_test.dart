import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/domain/order_validator.dart';

void main() {
  OrderCheck check(String qty,
          {OrderSide side = OrderSide.buy,
          String ltp = '100',
          String balance = '1000',
          int held = 0}) =>
      OrderValidator.check(
        symbol: 'TCS',
        side: side,
        quantityText: qty,
        ltp: Money.parse(ltp),
        balance: Money.parse(balance),
        heldQuantity: held,
      );

  group('quantity parsing', () {
    test('rejects empty, zero, negative, fractional and junk input', () {
      expect(check('').isValid, isFalse);
      expect(check('0').error, contains('greater than zero'));
      expect(check('000').error, contains('greater than zero'));
      expect(check('-5').error, contains('greater than zero'));
      expect(check('1.5').error, contains('whole number'));
      expect(check('2.').error, contains('whole number'));
      expect(check('1,5').error, contains('whole number'));
      expect(check('abc').error, 'Enter a valid number');
      expect(check('99999999999999999999').isValid, isFalse);
    });

    test('accepts whole positive numbers', () {
      final c = check(' 5 ');
      expect(c.isValid, isTrue);
      expect(c.quantity, 5);
      expect(c.orderValue, Money.parse('500'));
    });
  });

  group('buy', () {
    test('blocks orders larger than the balance', () {
      final c = check('11');
      expect(c.isValid, isFalse);
      expect(c.error, contains('Insufficient balance'));
    });

    test('allows an order exactly equal to the balance', () {
      expect(check('10').isValid, isTrue);
    });

    test('uses exact paise math', () {
      final c = check('3', ltp: '333.35', balance: '1000.05');
      expect(c.isValid, isTrue);
      expect(c.orderValue, Money.parse('1000.05'));
    });
  });

  group('sell', () {
    test('blocks when nothing is held', () {
      expect(check('1', side: OrderSide.sell).error, contains("don't hold"));
    });

    test('blocks selling more than held', () {
      expect(check('6', side: OrderSide.sell, held: 5).error, contains('at most 5'));
    });

    test('allows selling up to the held quantity regardless of balance', () {
      expect(check('5', side: OrderSide.sell, held: 5, balance: '0').isValid, isTrue);
    });
  });
}
