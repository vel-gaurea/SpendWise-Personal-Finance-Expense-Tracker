/// Centralized route paths and names for SpendWise navigation.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String dashboard = '/dashboard';
  static const String transactions = '/transactions';
  static const String transactionNew = '/transactions/new';
  static const String transactionEdit = '/transactions/:id/edit';
  static const String budgets = '/budgets';
  static const String budgetNew = '/budgets/new';
  static const String budgetEdit = '/budgets/:id/edit';
  static const String analytics = '/analytics';
  static const String settings = '/settings';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  static String transactionEditPath(String id) => '/transactions/$id/edit';
  static String budgetEditPath(String id) => '/budgets/$id/edit';
}
