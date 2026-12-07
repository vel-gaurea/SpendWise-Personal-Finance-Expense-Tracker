import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/errors/domain_exception.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/month_selector_card.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icon_mapper.dart';
import '../../categories/presentation/category_providers.dart';
import '../domain/budget.dart';
import 'budget_providers.dart';

/// Screen for creating or editing a monthly overall or category budget.
class BudgetFormScreen extends ConsumerStatefulWidget {
  const BudgetFormScreen({super.key, this.budgetId});

  final String? budgetId;

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();

  bool _isOverall = true;
  String? _selectedCategoryId;
  late DateTime _monthStart;
  String _currencyCode = MoneyUtils.defaultCurrencyCode;

  Budget? _existing;
  bool _isLoadingExisting = false;
  bool _isSubmitting = false;
  String? _loadError;

  bool get _isEditing => widget.budgetId != null;

  @override
  void initState() {
    super.initState();
    _monthStart = ref.read(selectedBudgetMonthProvider);
    _currencyCode = ref.read(defaultCurrencyProvider);
    if (_isEditing) {
      _loadExisting();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    setState(() {
      _isLoadingExisting = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(budgetRepositoryProvider);
      final budget = await repo.getById(widget.budgetId!);
      if (!mounted) return;
      if (budget == null) {
        setState(() {
          _isLoadingExisting = false;
          _loadError = 'Budget could not be found.';
        });
        return;
      }

      setState(() {
        _existing = budget;
        _isOverall = budget.isOverall;
        _selectedCategoryId = budget.categoryId;
        _monthStart = budget.periodStart;
        _currencyCode = budget.currencyCode;
        _amountController.text = MoneyUtils.formatMinorUnits(
          budget.amountMinor,
          currencyCode: budget.currencyCode,
          includeSymbol: false,
        ).replaceAll(',', '');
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

  void _shiftMonth(int delta) {
    setState(() {
      _monthStart = DateTime(_monthStart.year, _monthStart.month + delta);
    });
  }

  Future<void> _submit(List<Category> expenseCategories) async {
    if (!_formKey.currentState!.validate()) return;

    final String? categoryId;
    if (_isOverall) {
      categoryId = null;
    } else {
      categoryId =
          _selectedCategoryId ??
          (expenseCategories.isNotEmpty ? expenseCategories.first.id : null);
      if (categoryId == null) {
        _showMessage('Please choose an expense category.');
        return;
      }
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
          .read(budgetControllerProvider.notifier)
          .saveBudget(
            existing: _existing,
            categoryId: categoryId,
            monthStart: _monthStart,
            amountMinor: amountMinor,
            currencyCode: _currencyCode,
          );
      ref.read(selectedBudgetMonthProvider.notifier).setMonth(_monthStart);
      if (mounted) {
        context.pop();
      }
    } on DomainException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('Could not save budget: $e');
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
      title: 'Delete budget?',
      message:
          'Your transactions will remain intact, and only this monthly budget '
          'limit will be removed.',
      confirmLabel: 'Delete',
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(budgetControllerProvider.notifier)
          .deleteBudget(existing.id);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      _showMessage('Could not delete budget: $e');
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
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
        title: Text(_isEditing ? 'Edit Budget' : 'Add Budget'),
        actions: [
          if (_isEditing && _existing != null)
            IconButton(
              tooltip: 'Delete budget',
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
                final expenseCategories = allCategories
                    .where((c) => c.type == CategoryType.expense)
                    .toList(growable: false);
                final effectiveCategoryId =
                    _selectedCategoryId != null &&
                        expenseCategories.any(
                          (c) => c.id == _selectedCategoryId,
                        )
                    ? _selectedCategoryId
                    : (expenseCategories.isNotEmpty
                          ? expenseCategories.first.id
                          : null);

                return Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(
                                  value: true,
                                  label: Text('Overall Monthly'),
                                  icon: Icon(
                                    Icons.account_balance_wallet_outlined,
                                  ),
                                ),
                                ButtonSegment(
                                  value: false,
                                  label: Text('Category'),
                                  icon: Icon(Icons.category_outlined),
                                ),
                              ],
                              selected: {_isOverall},
                              onSelectionChanged: (selection) {
                                setState(() {
                                  _isOverall = selection.first;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            MonthSelectorCard(
                              monthStart: _monthStart,
                              onPrevious: () => _shiftMonth(-1),
                              onNext: () => _shiftMonth(1),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Monthly Limit',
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
                            if (!_isOverall) ...[
                              const SizedBox(height: 16),
                              Text(
                                'Expense Category',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final category in expenseCategories)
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
                            ],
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
                                  : () => _submit(expenseCategories),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  _isSubmitting
                                      ? 'Saving...'
                                      : (_isEditing
                                            ? 'Save Budget Changes'
                                            : 'Save Budget'),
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
