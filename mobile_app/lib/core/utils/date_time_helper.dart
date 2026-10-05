import 'package:intl/intl.dart';

/// Date and time formatting used across the UI.
///
/// SQLite has no date type, so ICAS stores every timestamp as an ISO-8601
/// string in UTC. [toStorage] and [fromStorage] are the only two places that
/// conversion happens, which keeps the database consistent.
class DateTimeHelper {
  const DateTimeHelper._();

  static final DateFormat _timeFormat = DateFormat('h:mm a');
  static final DateFormat _dateFormat = DateFormat('d MMM yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('d MMM yyyy, h:mm a');

  /// `2:45 PM`
  static String formatTime(DateTime value) =>
      _timeFormat.format(value.toLocal());

  /// `12 Sep 2026`
  static String formatDate(DateTime value) =>
      _dateFormat.format(value.toLocal());

  /// `12 Sep 2026, 2:45 PM`
  static String formatDateTime(DateTime value) =>
      _dateTimeFormat.format(value.toLocal());

  /// Short human description such as `just now` or `5 min ago`.
  static String relative(DateTime value) {
    final difference = DateTime.now().difference(value);

    if (difference.isNegative || difference.inSeconds < 45) return 'just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
    if (difference.inHours < 24) return '${difference.inHours} h ago';
    if (difference.inDays == 1) return 'yesterday';
    if (difference.inDays < 7) return '${difference.inDays} days ago';
    return formatDate(value);
  }

  /// Converts a timestamp into the string stored in SQLite.
  static String toStorage(DateTime value) => value.toUtc().toIso8601String();

  /// Reads a timestamp back out of SQLite.
  ///
  /// Falls back to the current time rather than throwing, because a single
  /// unreadable row must never crash the history screen.
  static DateTime fromStorage(String? value) {
    if (value == null || value.isEmpty) return DateTime.now();
    return DateTime.tryParse(value)?.toLocal() ?? DateTime.now();
  }

  /// True when [value] happened on today's calendar date.
  static bool isToday(DateTime value) {
    final now = DateTime.now();
    final local = value.toLocal();
    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }
}
