import 'package:material_ui/material_ui.dart';

/// Core brand and semantic color tokens for SpendWise.
abstract final class AppColors {
  static const Color seed = Color(0xFF0F766E);

  // Light semantic finance colors
  static const Color incomeLight = Color(0xFF15803D);
  static const Color incomeContainerLight = Color(0xFFDCFCE7);
  static const Color expenseLight = Color(0xFFB91C1C);
  static const Color expenseContainerLight = Color(0xFFFEE2E2);
  static const Color warningLight = Color(0xFFB45309);
  static const Color warningContainerLight = Color(0xFFFEF3C7);

  // Dark semantic finance colors
  static const Color incomeDark = Color(0xFF4ADE80);
  static const Color incomeContainerDark = Color(0xFF14532D);
  static const Color expenseDark = Color(0xFFF87171);
  static const Color expenseContainerDark = Color(0xFF7F1D1D);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color warningContainerDark = Color(0xFF78350F);
}

/// Theme extension exposing semantic financial status colors.
@immutable
class SpendWiseColors extends ThemeExtension<SpendWiseColors> {
  const SpendWiseColors({
    required this.income,
    required this.incomeContainer,
    required this.expense,
    required this.expenseContainer,
    required this.warning,
    required this.warningContainer,
  });

  final Color income;
  final Color incomeContainer;
  final Color expense;
  final Color expenseContainer;
  final Color warning;
  final Color warningContainer;

  static const SpendWiseColors light = SpendWiseColors(
    income: AppColors.incomeLight,
    incomeContainer: AppColors.incomeContainerLight,
    expense: AppColors.expenseLight,
    expenseContainer: AppColors.expenseContainerLight,
    warning: AppColors.warningLight,
    warningContainer: AppColors.warningContainerLight,
  );

  static const SpendWiseColors dark = SpendWiseColors(
    income: AppColors.incomeDark,
    incomeContainer: AppColors.incomeContainerDark,
    expense: AppColors.expenseDark,
    expenseContainer: AppColors.expenseContainerDark,
    warning: AppColors.warningDark,
    warningContainer: AppColors.warningContainerDark,
  );

  @override
  SpendWiseColors copyWith({
    Color? income,
    Color? incomeContainer,
    Color? expense,
    Color? expenseContainer,
    Color? warning,
    Color? warningContainer,
  }) {
    return SpendWiseColors(
      income: income ?? this.income,
      incomeContainer: incomeContainer ?? this.incomeContainer,
      expense: expense ?? this.expense,
      expenseContainer: expenseContainer ?? this.expenseContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
    );
  }

  @override
  SpendWiseColors lerp(
    covariant ThemeExtension<SpendWiseColors>? other,
    double t,
  ) {
    if (other is! SpendWiseColors) return this;
    return SpendWiseColors(
      income: Color.lerp(income, other.income, t) ?? income,
      incomeContainer:
          Color.lerp(incomeContainer, other.incomeContainer, t) ??
          incomeContainer,
      expense: Color.lerp(expense, other.expense, t) ?? expense,
      expenseContainer:
          Color.lerp(expenseContainer, other.expenseContainer, t) ??
          expenseContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
          warningContainer,
    );
  }
}

extension SpendWiseThemeX on BuildContext {
  /// Access semantic financial colors from the active [ThemeData].
  SpendWiseColors get financeColors =>
      Theme.of(this).extension<SpendWiseColors>() ?? SpendWiseColors.light;
}
