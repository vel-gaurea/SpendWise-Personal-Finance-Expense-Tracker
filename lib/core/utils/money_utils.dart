import '../errors/domain_exception.dart';

/// Metadata for supported currencies with integer minor-unit scaling.
class CurrencySpec {
  const CurrencySpec({
    required this.code,
    required this.symbol,
    required this.decimalDigits,
  });

  final String code;
  final String symbol;
  final int decimalDigits;

  int get minorFactor {
    var factor = 1;
    for (var i = 0; i < decimalDigits; i++) {
      factor *= 10;
    }
    return factor;
  }
}

/// Pure integer-arithmetic money parsing and formatting helpers.
///
/// Never uses binary floating-point arithmetic (`double`) for financial math.
abstract final class MoneyUtils {
  static const String defaultCurrencyCode = 'INR';

  static const Map<String, CurrencySpec> supportedCurrencies = {
    'INR': CurrencySpec(code: 'INR', symbol: '₹', decimalDigits: 2),
    'USD': CurrencySpec(code: 'USD', symbol: r'$', decimalDigits: 2),
    'EUR': CurrencySpec(code: 'EUR', symbol: '€', decimalDigits: 2),
    'GBP': CurrencySpec(code: 'GBP', symbol: '£', decimalDigits: 2),
    'JPY': CurrencySpec(code: 'JPY', symbol: '¥', decimalDigits: 0),
  };

  static CurrencySpec specFor(String currencyCode) {
    final normalized = currencyCode.trim().toUpperCase();
    return supportedCurrencies[normalized] ??
        CurrencySpec(
          code: normalized,
          symbol: '$normalized ',
          decimalDigits: 2,
        );
  }

  /// Parses a human-entered decimal string (e.g., `"125.50"`) into minor units.
  ///
  /// Throws [ValidationException] if the input is malformed, negative, or zero
  /// when [allowZero] is false.
  static int parseToMinorUnits(
    String rawInput, {
    String currencyCode = defaultCurrencyCode,
    bool allowZero = false,
  }) {
    final spec = specFor(currencyCode);
    final sanitized = rawInput.trim().replaceAll(',', '');
    if (sanitized.isEmpty) {
      throw const ValidationException('Amount is required.');
    }
    if (sanitized.startsWith('-')) {
      throw const ValidationException('Amount cannot be negative.');
    }

    final pattern = RegExp(r'^\d+(?:\.(\d+))?$');
    final match = pattern.firstMatch(sanitized);
    if (match == null) {
      throw const ValidationException('Enter a valid numeric amount.');
    }

    final parts = sanitized.split('.');
    final wholePart = int.tryParse(parts[0]);
    if (wholePart == null) {
      throw const ValidationException('Amount is too large.');
    }

    var minorPart = 0;
    if (parts.length == 2) {
      final frac = parts[1];
      if (frac.length > spec.decimalDigits) {
        throw ValidationException(
          spec.decimalDigits == 0
              ? '${spec.code} does not support decimal places.'
              : 'Enter at most ${spec.decimalDigits} decimal places.',
        );
      }
      final padded = frac.padRight(spec.decimalDigits, '0');
      minorPart = padded.isEmpty ? 0 : int.parse(padded);
    }

    final totalMinor = wholePart * spec.minorFactor + minorPart;
    if (!allowZero && totalMinor <= 0) {
      throw const ValidationException('Amount must be greater than zero.');
    }
    return totalMinor;
  }

  /// Formats integer [amountMinor] cleanly using integer division/modulo.
  static String formatMinorUnits(
    int amountMinor, {
    String currencyCode = defaultCurrencyCode,
    bool includeSymbol = true,
    bool includeSign = false,
  }) {
    final spec = specFor(currencyCode);
    final isNegative = amountMinor < 0;
    final absMinor = amountMinor.abs();

    final prefix = isNegative
        ? '-'
        : includeSign && amountMinor > 0
        ? '+'
        : '';
    final symbol = includeSymbol ? spec.symbol : '';

    if (spec.decimalDigits == 0) {
      return '$prefix$symbol${_groupDigits(absMinor, currencyCode: spec.code)}';
    }

    final factor = spec.minorFactor;
    final whole = absMinor ~/ factor;
    final fraction = (absMinor % factor).toString().padLeft(
      spec.decimalDigits,
      '0',
    );
    final groupedWhole = _groupDigits(whole, currencyCode: spec.code);
    return '$prefix$symbol$groupedWhole.$fraction';
  }

  static String _groupDigits(int value, {required String currencyCode}) {
    final digits = value.toString();
    if (digits.length <= 3) return digits;

    if (currencyCode.toUpperCase() == 'INR') {
      // Indian numbering system: 12,34,567
      final lastThree = digits.substring(digits.length - 3);
      var rest = digits.substring(0, digits.length - 3);
      final groups = <String>[];
      while (rest.length > 2) {
        groups.add(rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) {
        groups.add(rest);
      }
      return '${groups.reversed.join(',')},$lastThree';
    }

    // Standard 3-digit grouping: 1,234,567
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
