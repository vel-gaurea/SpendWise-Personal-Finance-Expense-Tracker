import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/core/errors/domain_exception.dart';
import 'package:spendwise/core/utils/money_utils.dart';

void main() {
  group('MoneyUtils.parseToMinorUnits', () {
    test('parses valid INR amounts without floating point loss', () {
      expect(MoneyUtils.parseToMinorUnits('0.01'), 1);
      expect(MoneyUtils.parseToMinorUnits('19.99'), 1999);
      expect(MoneyUtils.parseToMinorUnits('125.5'), 12550);
      expect(MoneyUtils.parseToMinorUnits('1,23,456.78'), 12345678);
      expect(MoneyUtils.parseToMinorUnits('500'), 50000);
    });

    test('parses 0-decimal currencies like JPY', () {
      expect(MoneyUtils.parseToMinorUnits('1500', currencyCode: 'JPY'), 1500);
      expect(
        () => MoneyUtils.parseToMinorUnits('10.5', currencyCode: 'JPY'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('rejects empty, zero, negative, and malformed inputs', () {
      for (final invalid in ['', '  ', '0', '0.00', '-10', '12.345', 'abc']) {
        expect(
          () => MoneyUtils.parseToMinorUnits(invalid),
          throwsA(isA<ValidationException>()),
          reason: 'Expected "$invalid" to throw ValidationException',
        );
      }
    });
  });

  group('MoneyUtils.formatMinorUnits', () {
    test('formats INR with Indian digit grouping', () {
      expect(MoneyUtils.formatMinorUnits(500), '₹5.00');
      expect(MoneyUtils.formatMinorUnits(123456789), '₹12,34,567.89');
      expect(MoneyUtils.formatMinorUnits(-25050), '-₹250.50');
      expect(MoneyUtils.formatMinorUnits(10000, includeSign: true), '+₹100.00');
    });

    test('formats USD and JPY correctly', () {
      expect(
        MoneyUtils.formatMinorUnits(1234567, currencyCode: 'USD'),
        r'$12,345.67',
      );
      expect(MoneyUtils.formatMinorUnits(1500, currencyCode: 'JPY'), '¥1,500');
    });
  });
}
