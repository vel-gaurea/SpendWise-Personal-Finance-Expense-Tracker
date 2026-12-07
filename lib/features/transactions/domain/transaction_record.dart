import '../../../core/errors/domain_exception.dart';

/// Transaction flow direction.
enum TransactionType {
  income('income'),
  expense('expense');

  const TransactionType(this.value);
  final String value;

  static TransactionType fromValue(String raw) {
    return TransactionType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => throw ValidationException('Invalid transaction type: $raw'),
    );
  }
}

/// Payment instrument used for a transaction.
enum PaymentMethod {
  cash('cash', 'Cash'),
  upi('upi', 'UPI'),
  debitCard('debit_card', 'Debit Card'),
  creditCard('credit_card', 'Credit Card'),
  bankTransfer('bank_transfer', 'Bank Transfer'),
  other('other', 'Other');

  const PaymentMethod(this.value, this.label);
  final String value;
  final String label;

  static PaymentMethod? fromValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final method in PaymentMethod.values) {
      if (method.value == raw) return method;
    }
    return PaymentMethod.other;
  }
}

/// Local synchronization status for offline-first records.
enum SyncStatus {
  synced('synced'),
  pendingCreate('pending_create'),
  pendingUpdate('pending_update'),
  pendingDelete('pending_delete'),
  conflict('conflict');

  const SyncStatus(this.value);
  final String value;

  static SyncStatus fromValue(String raw) {
    return SyncStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => SyncStatus.pendingCreate,
    );
  }
}

/// Immutable transaction domain entity.
class TransactionRecord {
  const TransactionRecord({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.type,
    required this.amountMinor,
    required this.currencyCode,
    required this.occurredAt,
    this.note,
    this.paymentMethod,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pendingCreate,
    this.lastSyncedAt,
    this.serverVersion = 0,
  });

  final String id;
  final String userId;
  final String categoryId;
  final TransactionType type;
  final int amountMinor;
  final String currencyCode;
  final DateTime occurredAt;
  final String? note;
  final PaymentMethod? paymentMethod;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;
  final DateTime? lastSyncedAt;
  final int serverVersion;

  TransactionRecord copyWith({
    String? categoryId,
    TransactionType? type,
    int? amountMinor,
    String? currencyCode,
    DateTime? occurredAt,
    String? note,
    bool clearNote = false,
    PaymentMethod? paymentMethod,
    bool clearPaymentMethod = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncStatus? syncStatus,
    DateTime? lastSyncedAt,
    int? serverVersion,
  }) {
    return TransactionRecord(
      id: id,
      userId: userId,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      amountMinor: amountMinor ?? this.amountMinor,
      currencyCode: currencyCode ?? this.currencyCode,
      occurredAt: occurredAt ?? this.occurredAt,
      note: clearNote ? null : (note ?? this.note),
      paymentMethod: clearPaymentMethod
          ? null
          : (paymentMethod ?? this.paymentMethod),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      serverVersion: serverVersion ?? this.serverVersion,
    );
  }
}

/// Sort options for transaction queries.
enum TransactionSort { dateDesc, dateAsc, amountDesc, amountAsc }

/// Filter criteria for querying transactions.
class TransactionFilter {
  const TransactionFilter({
    this.searchQuery,
    this.type,
    this.categoryId,
    this.startDate,
    this.endDate,
    this.sort = TransactionSort.dateDesc,
  });

  final String? searchQuery;
  final TransactionType? type;
  final String? categoryId;
  final DateTime? startDate;
  final DateTime? endDate;
  final TransactionSort sort;

  TransactionFilter copyWith({
    String? searchQuery,
    bool clearSearchQuery = false,
    TransactionType? type,
    bool clearType = false,
    String? categoryId,
    bool clearCategoryId = false,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    TransactionSort? sort,
  }) {
    return TransactionFilter(
      searchQuery: clearSearchQuery ? null : (searchQuery ?? this.searchQuery),
      type: clearType ? null : (type ?? this.type),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      sort: sort ?? this.sort,
    );
  }
}

/// Pure domain validation rules for [TransactionRecord].
abstract final class TransactionValidator {
  static void validate(TransactionRecord record) {
    if (record.id.trim().isEmpty) {
      throw const ValidationException('Transaction ID is required.');
    }
    if (record.userId.trim().isEmpty) {
      throw const ValidationException('User ID is required.');
    }
    if (record.categoryId.trim().isEmpty) {
      throw const ValidationException('Please select a category.');
    }
    if (record.amountMinor <= 0) {
      throw const ValidationException('Amount must be greater than zero.');
    }
    if (record.currencyCode.trim().length != 3) {
      throw const ValidationException(
        'Currency code must be a 3-letter ISO code.',
      );
    }
    final note = record.note;
    if (note != null && note.length > 240) {
      throw const ValidationException('Note must be 240 characters or fewer.');
    }
  }
}

/// Contract for persisting and querying transactions.
abstract interface class TransactionRepository {
  Stream<List<TransactionRecord>> watchTransactions({
    required String userId,
    TransactionFilter filter = const TransactionFilter(),
  });

  Future<List<TransactionRecord>> getTransactions({
    required String userId,
    TransactionFilter filter = const TransactionFilter(),
  });

  Future<TransactionRecord?> getById(String id);

  Future<void> create(TransactionRecord record);

  Future<void> update(TransactionRecord record);

  Future<void> softDelete(String id);
}
