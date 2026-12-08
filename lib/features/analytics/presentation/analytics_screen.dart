import 'package:animated_icon/animated_icon.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icon_mapper.dart';
import '../../categories/presentation/category_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../domain/analytics_summary.dart';
import 'analytics_providers.dart';

/// Analytics screen displaying income/expense trends and category breakdown.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  Future<void> _pickCustomRange(
    BuildContext context,
    WidgetRef ref,
    AnalyticsFilter filter,
  ) async {
    final now = DateTime.now();
    final initialStart =
        filter.customStart ?? DateTime(now.year, now.month - 2);
    final initialEnd =
        filter.customEndExclusive?.subtract(const Duration(days: 1)) ?? now;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
    );
    if (picked == null) return;

    ref
        .read(analyticsFilterProvider.notifier)
        .setCustomRange(
          startInclusive: DateTime(
            picked.start.year,
            picked.start.month,
            picked.start.day,
          ),
          endExclusive: DateTime(
            picked.end.year,
            picked.end.month,
            picked.end.day,
          ).add(const Duration(days: 1)),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analyticsFilterProvider);
    final reportAsync = ref.watch(analyticsReportProvider);
    final categoryMap = ref.watch(categoryMapProvider);

    return Scaffold(
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                for (final preset in AnalyticsRangePreset.values) ...[
                  ChoiceChip(
                    label: Text(
                      preset == AnalyticsRangePreset.custom &&
                              filter.preset == AnalyticsRangePreset.custom &&
                              filter.customStart != null &&
                              filter.customEndExclusive != null
                          ? '${AppDateUtils.formatShortDate(filter.customStart!)} - '
                                '${AppDateUtils.formatShortDate(filter.customEndExclusive!.subtract(const Duration(days: 1)))}'
                          : preset.label,
                    ),
                    selected: filter.preset == preset,
                    onSelected: (_) {
                      if (preset == AnalyticsRangePreset.custom) {
                        _pickCustomRange(context, ref, filter);
                      } else {
                        ref
                            .read(analyticsFilterProvider.notifier)
                            .setPreset(preset);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: reportAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => EmptyStateView(
                icon: Icons.error_outline,
                title: 'Unable to load analytics',
                message: error.toString(),
                action: FilledButton(
                  onPressed: () =>
                      ref.invalidate(allActiveTransactionsProvider),
                  child: const Text('Retry'),
                ),
              ),
              data: (report) {
                if (report.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.insights_outlined,
                    animatedIcon: AnimateIcons.activity,
                    title: 'No data for ${filter.preset.label}',
                    message:
                        'Add income or expense transactions in this range to '
                        'visualize trends and category breakdowns.',
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
                  children: [
                    _AnalyticsSummaryRow(report: report)
                        .animate()
                        .fadeIn(duration: 220.ms)
                        .slideY(
                          begin: 0.04,
                          end: 0,
                          curve: Curves.easeOutCubic,
                        ),
                    const SizedBox(height: 16),
                    if (report.monthlyBuckets.isNotEmpty) ...[
                      _IncomeExpenseTrendCard(report: report)
                          .animate(delay: 60.ms)
                          .fadeIn(duration: 240.ms)
                          .slideY(
                            begin: 0.04,
                            end: 0,
                            curve: Curves.easeOutCubic,
                          ),
                      const SizedBox(height: 16),
                    ],
                    if (report.categoryBreakdown.isNotEmpty)
                      _CategoryBreakdownCard(
                            report: report,
                            categoryMap: categoryMap,
                          )
                          .animate(delay: 120.ms)
                          .fadeIn(duration: 240.ms)
                          .slideY(
                            begin: 0.04,
                            end: 0,
                            curve: Curves.easeOutCubic,
                          )
                    else
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'No expenses recorded in this period to break '
                            'down by category.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsSummaryRow extends StatelessWidget {
  const _AnalyticsSummaryRow({required this.report});

  final AnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final financeColors = context.financeColors;
    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            label: 'Income',
            value: MoneyUtils.formatMinorUnits(
              report.totalIncomeMinor,
              currencyCode: report.currencyCode,
            ),
            valueColor: financeColors.income,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(
            label: 'Expenses',
            value: MoneyUtils.formatMinorUnits(
              report.totalExpenseMinor,
              currencyCode: report.currencyCode,
            ),
            valueColor: financeColors.expense,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(
            label: 'Net',
            value: MoneyUtils.formatMinorUnits(
              report.netMinor,
              currencyCode: report.currencyCode,
              includeSign: true,
            ),
            valueColor: report.netMinor >= 0
                ? financeColors.income
                : financeColors.expense,
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: valueColor,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IncomeExpenseTrendCard extends StatelessWidget {
  const _IncomeExpenseTrendCard({required this.report});

  final AnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final financeColors = context.financeColors;
    final buckets = report.monthlyBuckets;

    var maxMajor = 1.0;
    for (final bucket in buckets) {
      final incMajor = bucket.incomeMinor / 100.0;
      final expMajor = bucket.expenseMinor / 100.0;
      if (incMajor > maxMajor) maxMajor = incMajor;
      if (expMajor > maxMajor) maxMajor = expMajor;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Income vs. Expenses',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _LegendDot(color: financeColors.income, label: 'Income'),
                const SizedBox(width: 16),
                _LegendDot(color: financeColors.expense, label: 'Expenses'),
              ],
            ),
            const SizedBox(height: 16),
            Semantics(
              label:
                  'Monthly income versus expenses bar chart across '
                  '${buckets.length} months',
              child: RepaintBoundary(
                child: SizedBox(
                  height: 200,
                  child: BarChart(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    BarChartData(
                      maxY: maxMajor * 1.15,
                      gridData: const FlGridData(
                        show: true,
                        drawVerticalLine: false,
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= buckets.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  AppDateUtils.formatShortMonthYear(
                                    buckets[idx].monthStart,
                                  ).split(' ').first,
                                  style: theme.textTheme.labelSmall,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < buckets.length; i++)
                          BarChartGroupData(
                            x: i,
                            barsSpace: 4,
                            barRods: [
                              BarChartRodData(
                                toY: buckets[i].incomeMinor / 100.0,
                                color: financeColors.income,
                                width: 12,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              BarChartRodData(
                                toY: buckets[i].expenseMinor / 100.0,
                                color: financeColors.expense,
                                width: 12,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({
    required this.report,
    required this.categoryMap,
  });

  final AnalyticsReport report;
  final Map<String, Category> categoryMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = report.categoryBreakdown;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Expense Breakdown by Category',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              label:
                  'Expense breakdown pie chart showing ${items.length} categories',
              child: RepaintBoundary(
                child: SizedBox(
                  height: 180,
                  child: PieChart(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    PieChartData(
                      centerSpaceRadius: 42,
                      sectionsSpace: 2,
                      sections: [
                        for (final item in items)
                          PieChartSectionData(
                            value: item.totalMinor.toDouble(),
                            color: Color(
                              categoryMap[item.categoryId]?.colorValue ??
                                  theme.colorScheme.primary.toARGB32(),
                            ),
                            radius: 44,
                            title: item.sharePercent >= 8
                                ? '${item.sharePercent.round()}%'
                                : '',
                            titleStyle: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Highest-Spending Categories',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final item in items) ...[
              _CategoryBreakdownRow(
                item: item,
                category: categoryMap[item.categoryId],
                currencyCode: report.currencyCode,
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownRow extends StatelessWidget {
  const _CategoryBreakdownRow({
    required this.item,
    required this.category,
    required this.currencyCode,
  });

  final CategorySpendBreakdown item;
  final Category? category;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = category?.name ?? 'Archived Category';
    final color = category != null
        ? Color(category!.colorValue)
        : theme.colorScheme.primary;
    final formattedAmount = MoneyUtils.formatMinorUnits(
      item.totalMinor,
      currencyCode: currencyCode,
    );

    return Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: color.withValues(alpha: 0.14),
          foregroundColor: color,
          child: Icon(
            iconForCategoryKey(category?.iconKey ?? 'category'),
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$formattedAmount (${item.sharePercent.toStringAsFixed(1)}%)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (item.sharePercent / 100.0).clamp(0.0, 1.0),
                  minHeight: 6,
                  color: color,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
