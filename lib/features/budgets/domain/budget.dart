import '../../../core/errors/domain_exception.dart';
import '../../transactions/domain/transaction_record.dart';

/// Supported budget period granularity.
enum BudgetPeriod {
  monthly('monthly');

  const BudgetPeriod(this.value);
  final String value;

  static BudgetPeriod fromValue(String raw) {
    return BudgetPeriod.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => throw ValidationException('Invalid budget period: $raw'),
    );
  }
}

/// Monthly overall or category-specific spending budget entity.
class Budget {
  const Budget({
    required this.id,
    required this.userId,
    this.categoryId,
    this.period = BudgetPeriod.monthly,
    required this.periodStart,
    required this.amountMinor,
    required this.currencyCode,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pendingCreate,
    this.lastSyncedAt,
    this.serverVersion = 0,
  });

  final String id;
  final String userId;
  final String? categoryId;
  final BudgetPeriod period;
  final DateTime periodStart;
  final int amountMinor;
  final String currencyCode;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;
  final DateTime? lastSyncedAt;
  final int serverVersion;

  bool get isOverall => categoryId == null;

  Budget copyWith({
    String? categoryId,
    bool clearCategoryId = false,
    DateTime? periodStart,
    int? amountMinor,
    String? currencyCode,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncStatus? syncStatus,
    DateTime? lastSyncedAt,
    int? serverVersion,
  }) {
    return Budget(
      id: id,
      userId: userId,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      period: period,
      periodStart: periodStart ?? this.periodStart,
      amountMinor: amountMinor ?? this.amountMinor,
      currencyCode: currencyCode ?? this.currencyCode,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      serverVersion: serverVersion ?? this.serverVersion,
    );
  }
}

/// Validates budget invariants and month normalization.
abstract final class BudgetValidator {
  static DateTime normalizeMonthStart(DateTime date) {
    return DateTime(date.year, date.month);
  }

  static void validate(Budget budget) {
    if (budget.id.trim().isEmpty) {
      throw const ValidationException('Budget ID is required.');
    }
    if (budget.userId.trim().isEmpty) {
      throw const ValidationException('User ID is required.');
    }
    if (budget.amountMinor <= 0) {
      throw const ValidationException(
        'Budget limit must be greater than zero.',
      );
    }
    if (budget.currencyCode.trim().length != 3) {
      throw const ValidationException(
        'Currency code must be a 3-letter ISO code.',
      );
    }
    if (budget.periodStart.day != 1 ||
        budget.periodStart.hour != 0 ||
        budget.periodStart.minute != 0 ||
        budget.periodStart.second != 0) {
      throw const ValidationException(
        'Budget periodStart must be normalized to the first day of the month.',
      );
    }
  }
}

/// Contract for persisting and querying budgets.
abstract interface class BudgetRepository {
  Stream<List<Budget>> watchBudgetsForMonth({
    required String userId,
    required DateTime monthStart,
  });

  Future<List<Budget>> getBudgetsForMonth({
    required String userId,
    required DateTime monthStart,
  });

  Future<Budget?> getById(String id);

  Future<void> upsert(Budget budget);

  Future<void> softDelete(String id);
}
