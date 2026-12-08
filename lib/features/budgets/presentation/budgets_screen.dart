import 'package:animated_icon/animated_icon.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/month_selector_card.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icon_mapper.dart';
import '../../categories/presentation/category_providers.dart';
import '../domain/budget_progress.dart';
import 'budget_providers.dart';

/// Monthly overall and category budgets overview screen.
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedMonth = ref.watch(selectedBudgetMonthProvider);
    final progressAsync = ref.watch(budgetProgressListProvider);
    final categoryMap = ref.watch(categoryMapProvider);

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: MonthSelectorCard(
              monthStart: selectedMonth,
              onPrevious: () => ref
                  .read(selectedBudgetMonthProvider.notifier)
                  .previousMonth(),
              onNext: () =>
                  ref.read(selectedBudgetMonthProvider.notifier).nextMonth(),
            ),
          ),
          Expanded(
            child: progressAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => EmptyStateView(
                icon: Icons.error_outline,
                title: 'Unable to load budgets',
                message: error.toString(),
                action: FilledButton(
                  onPressed: () =>
                      ref.invalidate(budgetsForSelectedMonthProvider),
                  child: const Text('Retry'),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.account_balance_wallet_outlined,
                    animatedIcon: AnimateIcons.calendar,
                    title:
                        'No budgets for '
                        '${AppDateUtils.formatShortMonthYear(selectedMonth)}',
                    message:
                        'Set a monthly overall limit or category spending '
                        'targets to stay ahead of expenses.',
                    action: FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.budgetNew),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Budget'),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final category = item.budget.categoryId == null
                        ? null
                        : categoryMap[item.budget.categoryId!];
                    return BudgetProgressCard(
                          progress: item,
                          category: category,
                          onTap: () => context.push(
                            AppRoutes.budgetEditPath(item.budget.id),
                          ),
                        )
                        .animate(delay: (index.clamp(0, 6) * 40).ms)
                        .fadeIn(duration: 220.ms)
                        .slideY(
                          begin: 0.05,
                          end: 0,
                          curve: Curves.easeOutCubic,
                        );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'budgets_add_fab',
        onPressed: () => context.push(AppRoutes.budgetNew),
        icon: const Icon(Icons.add),
        label: const Text('Add Budget'),
      ),
    );
  }
}

/// Reusable card visualizing budget limit, spent amount, remaining, and state.
class BudgetProgressCard extends StatelessWidget {
  const BudgetProgressCard({
    super.key,
    required this.progress,
    this.category,
    this.onTap,
  });

  final BudgetProgress progress;
  final Category? category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final financeColors = context.financeColors;
    final budget = progress.budget;

    final String title;
    final IconData icon;
    final Color accentColor;
    if (budget.isOverall) {
      title = 'Overall Monthly Budget';
      icon = Icons.account_balance_wallet_outlined;
      accentColor = theme.colorScheme.primary;
    } else if (category != null) {
      title = category!.name;
      icon = iconForCategoryKey(category!.iconKey);
      accentColor = Color(category!.colorValue);
    } else {
      title = 'Archived Category';
      icon = Icons.category_outlined;
      accentColor = theme.colorScheme.outline;
    }

    final (statusColor, statusBg) = switch (progress.status) {
      BudgetHealthStatus.onTrack => (
        financeColors.income,
        financeColors.incomeContainer,
      ),
      BudgetHealthStatus.approachingLimit => (
        financeColors.warning,
        financeColors.warningContainer,
      ),
      BudgetHealthStatus.exceeded => (
        financeColors.expense,
        financeColors.expenseContainer,
      ),
    };

    final spentFormatted = MoneyUtils.formatMinorUnits(
      progress.spentMinor,
      currencyCode: budget.currencyCode,
    );
    final limitFormatted = MoneyUtils.formatMinorUnits(
      budget.amountMinor,
      currencyCode: budget.currencyCode,
    );
    final remainingText = progress.remainingMinor >= 0
        ? '${MoneyUtils.formatMinorUnits(progress.remainingMinor, currencyCode: budget.currencyCode)} left'
        : 'Over by ${MoneyUtils.formatMinorUnits(progress.remainingMinor.abs(), currencyCode: budget.currencyCode)}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: accentColor.withValues(alpha: 0.14),
                    foregroundColor: accentColor,
                    child: Icon(icon, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${progress.status.label} · ${progress.utilizationPercent}%',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                label:
                    '$title: $spentFormatted spent of $limitFormatted, '
                    '${progress.utilizationPercent} percent used, '
                    '${progress.status.label}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: progress.progressFraction,
                    ),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedValue, _) {
                      return LinearProgressIndicator(
                        value: animatedValue,
                        minHeight: 10,
                        color: statusColor,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$spentFormatted of $limitFormatted',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    remainingText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: progress.remainingMinor < 0
                          ? financeColors.expense
                          : theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
