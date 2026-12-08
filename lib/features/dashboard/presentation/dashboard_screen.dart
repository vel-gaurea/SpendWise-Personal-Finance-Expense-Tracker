import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../budgets/presentation/budget_providers.dart';
import '../../budgets/presentation/budgets_screen.dart';
import '../../categories/presentation/category_providers.dart';
import '../../transactions/presentation/widgets/transaction_list_tile.dart';
import '../domain/financial_summary.dart';
import 'dashboard_providers.dart';

/// Clean financial overview screen showing balance, cash flow, and recent items.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(dashboardPeriodProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final categoryMap = ref.watch(categoryMapProvider);
    final budgetProgress = ref.watch(currentMonthBudgetProgressProvider);

    return Scaffold(
      body: summaryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load dashboard',
          message: error.toString(),
          action: FilledButton(
            onPressed: () => ref.invalidate(allActiveTransactionsProvider),
            child: const Text('Retry'),
          ),
        ),
        data: (summary) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final period in DashboardPeriod.values) ...[
                      ChoiceChip(
                        label: Text(period.label),
                        selected: selectedPeriod == period,
                        onSelected: (_) {
                          ref
                              .read(dashboardPeriodProvider.notifier)
                              .setPeriod(period);
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    child: _BalanceOverviewCard(
                      key: ValueKey(selectedPeriod),
                      summary: summary,
                      periodLabel: selectedPeriod.label,
                    ),
                  )
                  .animate()
                  .fadeIn(duration: 240.ms)
                  .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
              const SizedBox(height: 12),
              Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => context.push(
                            '${AppRoutes.transactionNew}?type=expense',
                          ),
                          icon: const Icon(Icons.remove_circle_outline),
                          label: const Text('Expense'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => context.push(
                            '${AppRoutes.transactionNew}?type=income',
                          ),
                          icon: const Icon(Icons.add_circle_outline),
                          label: const Text('Income'),
                        ),
                      ),
                    ],
                  )
                  .animate(delay: 50.ms)
                  .fadeIn(duration: 240.ms)
                  .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
              if (budgetProgress.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeader(
                  title: 'Monthly Budgets',
                  actionLabel: 'Manage',
                  onAction: () => context.go(AppRoutes.budgets),
                ),
                const SizedBox(height: 6),
                BudgetProgressCard(
                      progress: budgetProgress.first,
                      category: budgetProgress.first.budget.categoryId == null
                          ? null
                          : categoryMap[budgetProgress
                                .first
                                .budget
                                .categoryId!],
                      onTap: () => context.go(AppRoutes.budgets),
                    )
                    .animate(delay: 90.ms)
                    .fadeIn(duration: 240.ms)
                    .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
              ],
              const SizedBox(height: 20),
              _SectionHeader(
                title: 'Recent Transactions',
                actionLabel: 'View all',
                onAction: () => context.go(AppRoutes.transactions),
              ),
              const SizedBox(height: 6),
              if (summary.recentTransactions.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No transactions in ${selectedPeriod.label.toLowerCase()}.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (
                        var i = 0;
                        i < summary.recentTransactions.length;
                        i++
                      ) ...[
                        if (i > 0) const Divider(height: 1),
                        TransactionListTile(
                          transaction: summary.recentTransactions[i],
                          category:
                              categoryMap[summary
                                  .recentTransactions[i]
                                  .categoryId],
                          onTap: () => context.push(
                            AppRoutes.transactionEditPath(
                              summary.recentTransactions[i].id,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'dashboard_add_fab',
        onPressed: () => context.push(AppRoutes.transactionNew),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}

class _BalanceOverviewCard extends StatelessWidget {
  const _BalanceOverviewCard({
    super.key,
    required this.summary,
    required this.periodLabel,
  });

  final FinancialSummary summary;
  final String periodLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final financeColors = context.financeColors;
    final netPositive = summary.periodNetMinor >= 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current Balance',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            _AnimatedMoneyText(
              amountMinor: summary.overallBalanceMinor,
              currencyCode: summary.currencyCode,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _MetricPill(
                    label: 'Income ($periodLabel)',
                    amountMinor: summary.periodIncomeMinor,
                    currencyCode: summary.currencyCode,
                    color: financeColors.income,
                    background: financeColors.incomeContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricPill(
                    label: 'Expenses ($periodLabel)',
                    amountMinor: summary.periodExpenseMinor,
                    currencyCode: summary.currencyCode,
                    color: financeColors.expense,
                    background: financeColors.expenseContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Net Cash Flow ($periodLabel)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _AnimatedMoneyText(
                  amountMinor: summary.periodNetMinor,
                  currencyCode: summary.currencyCode,
                  includeSign: true,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: netPositive
                        ? financeColors.income
                        : financeColors.expense,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.amountMinor,
    required this.currencyCode,
    required this.color,
    required this.background,
  });

  final String label;
  final int amountMinor;
  final String currencyCode;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          _AnimatedMoneyText(
            amountMinor: amountMinor,
            currencyCode: currencyCode,
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedMoneyText extends StatelessWidget {
  const _AnimatedMoneyText({
    required this.amountMinor,
    required this.currencyCode,
    this.includeSign = false,
    this.style,
  });

  final int amountMinor;
  final String currencyCode;
  final bool includeSign;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: amountMinor),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return Text(
          MoneyUtils.formatMinorUnits(
            value,
            currencyCode: currencyCode,
            includeSign: includeSign,
          ),
          style: style,
        );
      },
    );
  }
}
