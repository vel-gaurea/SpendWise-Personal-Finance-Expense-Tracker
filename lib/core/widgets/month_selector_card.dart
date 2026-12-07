import 'package:material_ui/material_ui.dart';

import '../utils/app_date_utils.dart';

/// Compact month stepper card used on budget overview and budget form screens.
class MonthSelectorCard extends StatelessWidget {
  const MonthSelectorCard({
    super.key,
    required this.monthStart,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime monthStart;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                AppDateUtils.formatMonthYear(monthStart),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}
