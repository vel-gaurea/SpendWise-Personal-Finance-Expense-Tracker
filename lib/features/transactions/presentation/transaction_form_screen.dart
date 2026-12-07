import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/errors/domain_exception.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icon_mapper.dart';
import '../../categories/presentation/category_providers.dart';
import '../domain/transaction_record.dart';
import 'transaction_providers.dart';

/// Screen for creating or editing a transaction offline.
class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.transactionId,
    this.initialType,
  });

  final String? transactionId;
  final TransactionType? initialType;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late TransactionType _type;
  String? _selectedCategoryId;
  DateTime _occurredAt = DateTime.now();
  PaymentMethod? _paymentMethod = PaymentMethod.upi;
  String _currencyCode = MoneyUtils.defaultCurrencyCode;

  TransactionRecord? _existing;
  bool _isLoadingExisting = false;
  bool _isSubmitting = false;
  String? _loadError;

  bool get _isEditing => widget.transactionId != null;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType ?? TransactionType.expense;
    _currencyCode = ref.read(defaultCurrencyProvider);
    if (_isEditing) {
      _loadExisting();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    setState(() {
      _isLoadingExisting = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(transactionRepositoryProvider);
      final record = await repo.getById(widget.transactionId!);
      if (!mounted) return;
      if (record == null) {
        setState(() {
          _isLoadingExisting = false;
          _loadError = 'Transaction could not be found.';
        });
        return;
      }

      setState(() {
        _existing = record;
        _type = record.type;
        _selectedCategoryId = record.categoryId;
        _occurredAt = record.occurredAt.toLocal();
        _paymentMethod = record.paymentMethod;
        _currencyCode = record.currencyCode;
        _amountController.text = MoneyUtils.formatMinorUnits(
          record.amountMinor,
          currencyCode: record.currencyCode,
          includeSymbol: false,
        ).replaceAll(',', '');
        _noteController.text = record.note ?? '';
        _isLoadingExisting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingExisting = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _occurredAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _occurredAt.hour,
        _occurredAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _occurredAt = DateTime(
        _occurredAt.year,
        _occurredAt.month,
        _occurredAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit(List<Category> categoriesForType) async {
    if (!_formKey.currentState!.validate()) return;

    final categoryId = _resolvedCategoryId(categoriesForType);
    if (categoryId == null) {
      _showMessage('Please choose a category.');
      return;
    }

    late final int amountMinor;
    try {
      amountMinor = MoneyUtils.parseToMinorUnits(
        _amountController.text,
        currencyCode: _currencyCode,
      );
    } on ValidationException catch (e) {
      _showMessage(e.message);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(transactionControllerProvider.notifier)
          .saveTransaction(
            existing: _existing,
            categoryId: categoryId,
            type: _type,
            amountMinor: amountMinor,
            currencyCode: _currencyCode,
            occurredAt: _occurredAt,
            note: _noteController.text,
            paymentMethod: _paymentMethod,
          );
      if (mounted) {
        context.pop();
      }
    } on DomainException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('Could not save transaction: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _confirmAndDelete() async {
    final existing = _existing;
    if (existing == null) return;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete transaction?',
      message:
          'This transaction will be removed from your balances and budgets.',
      confirmLabel: 'Delete',
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(transactionControllerProvider.notifier)
          .deleteTransaction(existing.id);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      _showMessage('Could not delete transaction: $e');
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  String? _resolvedCategoryId(List<Category> categoriesForType) {
    if (_selectedCategoryId != null &&
        categoriesForType.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId;
    }
    return categoriesForType.isNotEmpty ? categoriesForType.first.id : null;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final currencySpec = MoneyUtils.specFor(_currencyCode);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Transaction' : 'Add Transaction'),
        actions: [
          if (_isEditing && _existing != null)
            IconButton(
              tooltip: 'Delete transaction',
              icon: const Icon(Icons.delete_outline),
              onPressed: _isSubmitting ? null : _confirmAndDelete,
            ),
        ],
      ),
      body: _isLoadingExisting
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_loadError!),
              ),
            )
          : categoriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) =>
                  Center(child: Text('Failed to load categories: $error')),
              data: (allCategories) {
                final categoriesForType = allCategories
                    .where((c) => c.type.value == _type.value)
                    .toList(growable: false);
                final effectiveCategoryId = _resolvedCategoryId(
                  categoriesForType,
                );

                return Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            SegmentedButton<TransactionType>(
                              segments: const [
                                ButtonSegment(
                                  value: TransactionType.expense,
                                  label: Text('Expense'),
                                  icon: Icon(Icons.arrow_upward),
                                ),
                                ButtonSegment(
                                  value: TransactionType.income,
                                  label: Text('Income'),
                                  icon: Icon(Icons.arrow_downward),
                                ),
                              ],
                              selected: {_type},
                              onSelectionChanged: (selection) {
                                final nextType = selection.first;
                                if (nextType == _type) return;
                                setState(() {
                                  _type = nextType;
                                  _selectedCategoryId = null;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Amount',
                                prefixText: '${currencySpec.symbol} ',
                                hintText: '0.00',
                              ),
                              validator: (value) {
                                try {
                                  MoneyUtils.parseToMinorUnits(
                                    value ?? '',
                                    currencyCode: _currencyCode,
                                  );
                                  return null;
                                } on ValidationException catch (e) {
                                  return e.message;
                                }
                              },
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Category',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final category in categoriesForType)
                                  ChoiceChip(
                                    avatar: Icon(
                                      iconForCategoryKey(category.iconKey),
                                      size: 18,
                                      color: Color(category.colorValue),
                                    ),
                                    label: Text(category.name),
                                    selected:
                                        effectiveCategoryId == category.id,
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedCategoryId = category.id;
                                      });
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _pickDate,
                                    icon: const Icon(
                                      Icons.calendar_today_outlined,
                                    ),
                                    label: Text(
                                      AppDateUtils.formatShortDate(_occurredAt),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _pickTime,
                                    icon: const Icon(Icons.schedule_outlined),
                                    label: Text(
                                      AppDateUtils.formatTime(_occurredAt),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<PaymentMethod?>(
                              initialValue: _paymentMethod,
                              decoration: const InputDecoration(
                                labelText: 'Payment Method',
                              ),
                              items: [
                                const DropdownMenuItem<PaymentMethod?>(
                                  value: null,
                                  child: Text('Unspecified'),
                                ),
                                for (final method in PaymentMethod.values)
                                  DropdownMenuItem<PaymentMethod?>(
                                    value: method,
                                    child: Text(method.label),
                                  ),
                              ],
                              onChanged: (value) {
                                setState(() => _paymentMethod = value);
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _noteController,
                              maxLength: 240,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Note (optional)',
                                hintText: 'Add a short description',
                              ),
                            ),
                          ],
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _submit(categoriesForType),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  _isSubmitting
                                      ? 'Saving...'
                                      : (_isEditing
                                            ? 'Save Changes'
                                            : 'Save Transaction'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
