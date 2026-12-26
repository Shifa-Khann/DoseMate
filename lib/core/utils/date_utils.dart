import 'package:intl/intl.dart';

/// Pure-Dart calendar-date and time formatting helpers.
///
/// Day arithmetic uses UTC midnights so daylight saving transitions never shift
/// a calendar day forward or backward.
abstract final class AppDateUtils {
  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');
  static final DateFormat _displayDate = DateFormat('EEE, d MMM yyyy');
  static final DateFormat _shortDate = DateFormat('d MMM yyyy');
  static final DateFormat _displayTime = DateFormat('h:mm a');

  /// Strips the time-of-day component, returning a local midnight date.
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Formats a calendar date as `YYYY-MM-DD` for Postgres `date` columns.
  static String toIsoDate(DateTime value) => _isoDate.format(dateOnly(value));

  /// Parses a `YYYY-MM-DD` string as a local calendar date.
  static DateTime parseIsoDate(String value) {
    final parts = value.split('T').first.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid ISO date string: $value');
    }
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    return DateTime(year, month, day);
  }

  /// Whole calendar days from [start] to [end] (`end - start`).
  ///
  /// Immune to DST 23-hour / 25-hour days.
  static int daysBetween(DateTime start, DateTime end) {
    final startUtc = DateTime.utc(start.year, start.month, start.day);
    final endUtc = DateTime.utc(end.year, end.month, end.day);
    return endUtc.difference(startUtc).inDays;
  }

  /// Adds [days] calendar days without DST drift.
  static DateTime addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// Formats a date as e.g. `Fri, 25 Dec 2026`.
  static String formatDisplayDate(DateTime date) =>
      _displayDate.format(dateOnly(date));

  /// Formats a date as e.g. `25 Dec 2026`.
  static String formatShortDate(DateTime date) =>
      _shortDate.format(dateOnly(date));

  /// Formats a `DateTime` time component as e.g. `8:30 AM`.
  static String formatDisplayTime(DateTime dateTime) =>
      _displayTime.format(dateTime);

  /// Formats a Postgres `time` value (`HH:mm` or `HH:mm:ss`) as `h:mm a`.
  static String formatTimeString(String time) {
    final parts = time.split(':');
    final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    return _displayTime.format(DateTime(2000, 1, 1, hour, minute));
  }

  /// Normalizes a Postgres `time` value (`HH:mm:ss` or `HH:mm`) to `HH:mm`.
  static String normalizeTime(String time) {
    final parts = time.split(':');
    final hour = (int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0)
        .toString()
        .padLeft(2, '0');
    final minute = (int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0)
        .toString()
        .padLeft(2, '0');
    return '$hour:$minute';
  }
}
