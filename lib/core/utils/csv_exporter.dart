import '../../features/categories/domain/category.dart';
import '../../features/transactions/domain/transaction_record.dart';
import 'money_utils.dart';

/// Pure Dart RFC-4180 CSV exporter with spreadsheet formula-injection defense.
abstract final class CsvExporter {
  static const List<String> _headers = [
    'ID',
    'Date (UTC)',
    'Type',
    'Category',
    'Amount',
    'Currency',
    'Payment Method',
    'Note',
  ];

  static String exportTransactions({
    required List<TransactionRecord> transactions,
    required Map<String, Category> categories,
  }) {
    final buffer = StringBuffer()..writeln(_headers.join(','));

    for (final tx in transactions) {
      if (tx.deletedAt != null) continue;
      final categoryName = categories[tx.categoryId]?.name ?? 'Uncategorized';
      final amount = MoneyUtils.formatMinorUnits(
        tx.amountMinor,
        currencyCode: tx.currencyCode,
        includeSymbol: false,
      ).replaceAll(',', '');

      final cells = [
        tx.id,
        tx.occurredAt.toUtc().toIso8601String(),
        tx.type.value,
        categoryName,
        amount,
        tx.currencyCode,
        tx.paymentMethod?.label ?? '',
        tx.note ?? '',
      ];
      buffer.writeln(cells.map(_escapeCell).join(','));
    }

    return buffer.toString();
  }

  static String _escapeCell(String raw) {
    var safe = raw;
    if (safe.isNotEmpty && _isFormulaPrefix(safe[0])) {
      safe = "'$safe";
    }
    final needsQuotes =
        safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r');
    if (!needsQuotes) return safe;
    return '"${safe.replaceAll('"', '""')}"';
  }

  static bool _isFormulaPrefix(String char) {
    return char == '=' || char == '+' || char == '-' || char == '@';
  }
}
