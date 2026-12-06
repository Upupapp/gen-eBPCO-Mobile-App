/// The app's ONE date module (standards round, 6 Dec 2026). Every date a
/// citizen reads is the Asia/Manila day, whatever zone the phone is set to
/// (EV-03/EV-04: a list once read "Submitted 2026-11-03" for an application
/// filed at 1:40 AM on Nov 4), in the two shapes both portals use (design
/// review I22): "Nov 4, 2026", and "Nov 4, 2026 · 4:00 PM" where the time
/// matters. Never a raw "2026-11-04" on screen.
///
/// The Philippines keeps UTC+8 all year (no daylight saving), so Manila's
/// wall clock is the UTC instant plus eight hours. A calendar day the server
/// sends as "YYYY-MM-DD" (a date of birth, a due date, `issuedOn`) is that day
/// and is never shifted.
library;

import 'package:intl/intl.dart';

import 'display.dart';

const _manilaOffset = Duration(hours: 8);
final _dayFormat = DateFormat('MMM d, y');
final _timeFormat = DateFormat('h:mm a');
final _calendarDayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// [instant] as Manila's wall clock: a UTC [DateTime] whose fields read as
/// the time in Manila. For formatting only, never for arithmetic on instants.
DateTime manilaWallClock(DateTime instant) => instant.toUtc().add(_manilaOffset);

/// A real calendar day written "YYYY-MM-DD" (UTC fields), or null.
DateTime? _calendarDay(String text) {
  final match = _calendarDayPattern.firstMatch(text);
  if (match == null) return null;
  final year = int.parse(match[1]!), month = int.parse(match[2]!), day = int.parse(match[3]!);
  final date = DateTime.utc(year, month, day);
  return date.year == year && date.month == month && date.day == day ? date : null;
}

/// A server value as Manila wall-clock fields: a calendar day stays that
/// day; an instant becomes its time in Manila; null when it is not a date.
DateTime? _manila(String? text) {
  final value = text?.trim() ?? '';
  if (value.isEmpty) return null;
  final day = _calendarDay(value);
  if (day != null) return day;
  final parsed = DateTime.tryParse(value);
  return parsed == null ? null : manilaWallClock(parsed);
}

/// Whether [text] is a calendar day ("YYYY-MM-DD") that really exists.
bool isCalendarDay(String text) => _calendarDay(text.trim()) != null;

/// "Nov 4, 2026": an instant's Manila day, or a calendar day as it is. "—"
/// when there is none; the text as given when it is not a date.
String formatDate(String? iso) {
  if (iso == null || iso.trim().isEmpty) return emptyValue;
  final when = _manila(iso);
  return when == null ? iso : _dayFormat.format(when);
}

/// "Nov 4, 2026 · 4:00 PM" in Manila; a calendar day (no time) as
/// [formatDate]. "—" when there is none; the text as given when not a date.
String formatDateTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) return emptyValue;
  final value = iso.trim();
  if (_calendarDay(value) != null) return formatDate(value);
  final parsed = DateTime.tryParse(value);
  return parsed == null ? iso : formatMoment(parsed);
}

/// The instant [when] as "Nov 4, 2026 · 4:00 PM" in Manila (a document's
/// "Generated" line).
String formatMoment(DateTime when) {
  final manila = manilaWallClock(when);
  return '${_dayFormat.format(manila)} · ${_timeFormat.format(manila)}';
}

/// The instant [when] as "4:00 PM" in Manila.
String formatTime(DateTime when) => _timeFormat.format(manilaWallClock(when));

/// A day's own fields as "YYYY-MM-DD" (a date picker's choice, a Manila wall
/// clock), with no zone conversion.
String isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// Today in Manila, "YYYY-MM-DD" — the day the server also calls today.
String manilaToday([DateTime? now]) => isoDay(manilaWallClock(now ?? DateTime.now()));

/// Today in Manila as a plain date, for a date picker's `lastDate` /
/// `initialDate` (a phone set to another zone must not offer tomorrow).
DateTime manilaTodayDate([DateTime? now]) {
  final manila = manilaWallClock(now ?? DateTime.now());
  return DateTime(manila.year, manila.month, manila.day);
}

/// The Manila day of a server value as "YYYY-MM-DD", or null.
String? manilaDayOf(String? text) {
  final manila = _manila(text);
  return manila == null ? null : isoDay(manila);
}

/// A server value's Manila day as a plain date for a date picker, or null.
DateTime? pickerDayOf(String? text) {
  final manila = _manila(text);
  return manila == null ? null : DateTime(manila.year, manila.month, manila.day);
}

/// Whole days from Manila's today to the Manila day of [text]: 0 today,
/// negative once past; null when it is not a date.
int? daysFromManilaToday(String? text, [DateTime? now]) {
  final day = _manila(text);
  if (day == null) return null;
  final today = _calendarDay(manilaToday(now))!;
  return DateTime.utc(day.year, day.month, day.day).difference(today).inDays;
}
