import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/app_date_utils.dart';
import '../../../../core/utils/money_utils.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/category_icon_mapper.dart';
import '../../domain/transaction_record.dart';

/// Reusable list item presenting a single income or expense transaction.
class TransactionListTile extends StatelessWidget {
  const TransactionListTile({
    super.key,
    required this.transaction,
    this.category,
    this.onTap,
  });

  final TransactionRecord transaction;
  final Category? category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final financeColors = context.financeColors;
    final isIncome = transaction.type == TransactionType.income;
    final amountColor = isIncome ? financeColors.income : financeColors.expense;

    final categoryName = category?.name ?? 'Uncategorized';
    final categoryColor = category != null
        ? Color(category!.colorValue)
        : theme.colorScheme.primary;
    final iconData = iconForCategoryKey(category?.iconKey ?? 'category');

    final signedFormatted = MoneyUtils.formatMinorUnits(
      isIncome ? transaction.amountMinor : -transaction.amountMinor,
      currencyCode: transaction.currencyCode,
      includeSign: true,
    );

    final subtitleParts = <String>[
      AppDateUtils.formatDateTime(transaction.occurredAt),
      if (transaction.paymentMethod != null) transaction.paymentMethod!.label,
    ];

    return Semantics(
      label:
          '${isIncome ? 'Income' : 'Expense'}: $categoryName, $signedFormatted',
      button: onTap != null,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: categoryColor.withValues(alpha: 0.14),
          foregroundColor: categoryColor,
          child: Icon(iconData),
        ),
        title: Text(
          transaction.note?.isNotEmpty == true
              ? transaction.note!
              : categoryName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (transaction.note?.isNotEmpty == true)
              Text(
                categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            Text(
              subtitleParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        trailing: Text(
          signedFormatted,
          style: theme.textTheme.titleSmall?.copyWith(
            color: amountColor,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
