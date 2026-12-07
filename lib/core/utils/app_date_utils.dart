/// Pure Dart date and time formatting helpers for SpendWise UI.
abstract final class AppDateUtils {
  static const List<String> _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _fullMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String formatShortDate(DateTime date) {
    final local = date.toLocal();
    final month = _shortMonths[local.month - 1];
    return '$month ${local.day}, ${local.year}';
  }

  static String formatTime(DateTime date) {
    final local = date.toLocal();
    final hour24 = local.hour;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $period';
  }

  static String formatDateTime(DateTime date) {
    return '${formatShortDate(date)} · ${formatTime(date)}';
  }

  static String formatMonthYear(DateTime date) {
    final local = date.toLocal();
    return '${_fullMonths[local.month - 1]} ${local.year}';
  }

  static String formatShortMonthYear(DateTime date) {
    final local = date.toLocal();
    return '${_shortMonths[local.month - 1]} ${local.year}';
  }
}
