import 'package:material_ui/material_ui.dart';

/// Core brand and semantic color tokens for SpendWise.
abstract final class AppColors {
  static const Color seed = Color(0xFF0284C7);

  // Deep Slate & Ocean Blue dark palette
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurfaceLow = Color(0xFF162033);
  static const Color darkSurfaceCard = Color(0xFF1E293B);
  static const Color darkSurfaceHigh = Color(0xFF273549);
  static const Color darkSurfaceHighest = Color(0xFF334155);
  static const Color darkOutlineVariant = Color(0xFF334155);
  static const Color darkPrimary = Color(0xFF38BDF8);
  static const Color darkOnPrimary = Color(0xFF082F49);
  static const Color darkPrimaryContainer = Color(0xFF0C4A6E);
  static const Color darkOnPrimaryContainer = Color(0xFFBAE6FD);

  // Crisp Cool Slate light palette
  static const Color lightBackground = Color(0xFFF5F7FB);
  static const Color lightSurfaceCard = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEEF2F8);
  static const Color lightOutlineVariant = Color(0xFFDCE3EE);

  // Light semantic finance colors
  static const Color incomeLight = Color(0xFF15803D);
  static const Color incomeContainerLight = Color(0xFFDCFCE7);
  static const Color expenseLight = Color(0xFFB91C1C);
  static const Color expenseContainerLight = Color(0xFFFEE2E2);
  static const Color warningLight = Color(0xFFB45309);
  static const Color warningContainerLight = Color(0xFFFEF3C7);

  // Dark semantic finance colors
  static const Color incomeDark = Color(0xFF34D399);
  static const Color incomeContainerDark = Color(0xFF064E3B);
  static const Color expenseDark = Color(0xFFFB7185);
  static const Color expenseContainerDark = Color(0xFF4C0519);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color warningContainerDark = Color(0xFF451A03);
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
