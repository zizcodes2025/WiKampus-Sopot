/// Date and time helpers. Kept in-house so the app needs no extra
/// formatting package.
library;

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Parses a Supabase `timestamptz` value into local time.
DateTime parseTimestamp(Object? value) =>
    DateTime.parse(value as String).toLocal();

DateTime? parseOptionalTimestamp(Object? value) =>
    value == null ? null : parseTimestamp(value);

/// For example: `Tue 8 Dec 2026`.
String formatDate(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day} '
    '${_months[date.month - 1]} ${date.year}';

/// Short month name, for example: `Dec`.
String formatMonth(DateTime date) => _months[date.month - 1];

/// 24-hour time, for example: `14:05`.
String formatTime(DateTime date) =>
    '${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';

/// For example: `Tue 8 Dec 2026, 14:05`.
String formatDateTime(DateTime date) =>
    '${formatDate(date)}, ${formatTime(date)}';

/// `Today`, `Yesterday`, `Tomorrow`, `3 days ago`, or a short date.
String formatRelativeDay(DateTime date, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(date.year, date.month, date.day);
  final difference = today.difference(day).inDays;

  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  if (difference == -1) return 'Tomorrow';
  if (difference > 1 && difference < 7) return '$difference days ago';
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}
