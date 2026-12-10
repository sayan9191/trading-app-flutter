import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/formatters.dart';
import 'package:trading_app/core/money.dart';

void main() {
  group('Money', () {
    test('parses rupee strings exactly', () {
      expect(Money.parse('2950').paise, 295000);
      expect(Money.parse('2950.5').paise, 295050);
      expect(Money.parse('2950.55').paise, 295055);
      expect(Money.parse('-0.05').paise, -5);
      expect(() => Money.parse('1.234'), throwsFormatException);
      expect(() => Money.parse('abc'), throwsFormatException);
    });

    test('has no floating point drift', () {
      // 0.1 + 0.2 in doubles is 0.30000000000000004
      expect(Money.parse('0.10') + Money.parse('0.20'), Money.parse('0.30'));
      var sum = Money.zero;
      for (var i = 0; i < 1000; i++) {
        sum += Money.parse('0.10');
      }
      expect(sum, Money.parse('100'));
    });

    test('times and dividedBy', () {
      expect(Money.parse('1234.55').times(3), Money.parse('3703.65'));
      expect(Money.paise(100).dividedBy(3), Money.paise(33));
      expect(Money.paise(200).dividedBy(3), Money.paise(67));
      expect(Money.paise(-200).dividedBy(3), Money.paise(-67));
    });
  });

  group('Fmt', () {
    test('formats INR with Indian grouping', () {
      expect(Fmt.inr(Money.parse('1234567.8')), '₹12,34,567.80');
      expect(Fmt.inr(Money.parse('999')), '₹999.00');
      expect(Fmt.inr(Money.parse('100000')), '₹1,00,000.00');
      expect(Fmt.inr(Money.parse('-1500.05')), '-₹1,500.05');
      expect(Fmt.inr(Money.parse('12.5'), showPlus: true), '+₹12.50');
      expect(Fmt.inr(Money.zero, showPlus: true), '₹0.00');
    });

    test('formats percentages with rounding', () {
      expect(Fmt.percent(Money.parse('1'), Money.parse('3')), '+33.33%');
      expect(Fmt.percent(Money.parse('2'), Money.parse('3')), '+66.67%');
      expect(Fmt.percent(Money.parse('-5'), Money.parse('200')), '-2.50%');
      expect(Fmt.percent(Money.parse('5'), Money.zero), '0.00%');
    });

    test('formats quantities', () {
      expect(Fmt.quantity(100000), '1,00,000');
      expect(Fmt.quantity(12), '12');
    });
  });
}
