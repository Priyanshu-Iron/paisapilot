import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/money.dart';

void main() {
  group('parseRupees', () {
    const accepted = {
      '250': 25000,
      '250.5': 25050,
      '250.05': 25005,
      '1,808': 180800,
      '1,00,000.00': 10000000,
      ' ₹ 20 ': 2000,
      '0.01': 1,
      '₹1,00,00,000': maxAmountPaise,
      '₹ १,००,००,०००.००': maxAmountPaise,
      '०.०१': 1,
      '१२,३४५.६७': 1234567,
      '২৫০': 25000,
      '₹ ੧,੨੩੪.੫੬': 123456,
      '૨૫૦.૫': 25050,
      '୨୫୦': 25000,
      '௨௫௦': 25000,
      '౨౫౦': 25000,
      '೨೫೦': 25000,
      '൨൫൦': 25000,
      '10,000,000': maxAmountPaise,
    };
    accepted.forEach((text, paise) {
      test('reads "$text"', () => expect(parseRupees(text), paise));
    });

    for (final text in [
      '', '0', '0.00', '-5', '1.234', '12.', '.5', '1e5', 'abc', '5 6', //
      '12₹34', '₹₹50', '12₹', '₹ 1,00,00,000.01', '१,२३४,५६,७८९',
      '1,23,45',
      '123,45,678',
      '1,2,345',
      '২৫০.০০১',
      '০',
      '1,,0',
      '1,23',
      ',100',
      '100,',
      r'$5',
      '10000000.01',
      '99999999999999999999',
    ]) {
      test('refuses "$text"', () => expect(parseRupees(text), isNull));
    }
  });

  group('formatPaise', () {
    const shown = {
      0: '₹0',
      5: '₹0.05',
      25000: '₹250',
      25050: '₹250.50',
      178800: '₹1,788',
      10000000: '₹1,00,000',
      1234567800: '₹1,23,45,678',
      -2000: '−₹20',
    };
    shown.forEach((paise, text) {
      test('shows $paise as $text', () => expect(formatPaise(paise), text));
    });
  });
}
