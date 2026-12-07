import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/core/utils/csv_exporter.dart';
import 'package:spendwise/features/categories/domain/category.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

void main() {
  test('CsvExporter formats transactions and neutralizes formula prefixes', () {
    final now = DateTime.utc(2026, 12, 5, 10, 30);
    final categories = {
      'cat-exp-food': Category(
        id: 'cat-exp-food',
        name: 'Food & Dining',
        type: CategoryType.expense,
        iconKey: 'restaurant',
        colorValue: 0xFFEA580C,
        isDefault: true,
        createdAt: now,
        updatedAt: now,
      ),
    };

    final txs = [
      TransactionRecord(
        id: 'tx-1',
        userId: 'local-user',
        categoryId: 'cat-exp-food',
        type: TransactionType.expense,
        amountMinor: 12550,
        currencyCode: 'INR',
        occurredAt: now,
        note: '=CMD("calc"), lunch',
        paymentMethod: PaymentMethod.upi,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final csv = CsvExporter.exportTransactions(
      transactions: txs,
      categories: categories,
    );

    expect(csv, contains('ID,Date (UTC),Type,Category,Amount,Currency'));
    expect(
      csv,
      contains(
        'tx-1,2026-12-05T10:30:00.000Z,expense,Food & Dining,125.50,INR,UPI,"\'=CMD(""calc""), lunch"',
      ),
    );
  });
}
