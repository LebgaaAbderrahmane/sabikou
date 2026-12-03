import '../core/dates.dart';
import 'weight.dart';

/// A group challenge: a recurring, time-boxed intention such as
/// «الصلاة على النبي ٣٥٠ مرة» every Friday.
///
/// Recurrence is by weekday plus a window inside that day, so the admin sets it
/// once and it comes back every week. There is no calendar date to maintain and
/// no timezone to agree on: the window is in each member's own local day, the
/// same rule the rest of the app uses.
class Challenge {
  const Challenge({
    required this.id,
    required this.title,
    this.details = '',
    this.target = 1,
    this.weekdays = const <int>{DateTime.friday},
    this.startMinutes = 0,
    this.endMinutes = 24 * 60,
    this.startWeekday,
    this.endWeekday,
    this.active = true,
    this.weight = 1,
  });

  final String id;
  final String title;
  final String details;

  /// How many times the challenge asks for. 1 means a plain "done" tick.
  final int target;

  /// 1 = Monday … 7 = Sunday.
  final Set<int> weekdays;

  /// Minutes from local midnight. The window is [startMinutes, endMinutes), so
  /// 24:00 means "to the end of the day" without losing the last minute.
  final int startMinutes;
  final int endMinutes;
  final bool active;

  /// Points added once, to the week's leaderboard, when the target is reached.
  /// Set by the group's admin, 1..10.
  final int weight;

  /// The first and last weekday of a continuous window, 1 = Monday … 7 = Sunday.
  ///
  /// Null on the left pair means a challenge written before multi-day windows:
  /// each of [weekdays] then runs its own daily window. New challenges always
  /// set both, even when the start and end are the same day.
  final int? startWeekday;
  final int? endWeekday;

  /// A window that crosses midnight into a later weekday.
  bool get spansDays =>
      startWeekday != null && endWeekday != null && startWeekday != endWeekday;

  /// How many calendar days the window covers after its first day.
  int get spanLength => spansDays ? (endWeekday! - startWeekday! + 7) % 7 : 0;

  /// Whether a window covers [day], regardless of the active switch. Scoring
  /// uses this so switching a challenge off does not erase past points.
  bool coversDay(int day) {
    if (startWeekday == null || endWeekday == null) {
      return weekdays.contains(Dates.weekday(day));
    }
    return _spanOffset(day) <= spanLength;
  }

  /// The day an occurrence begins, when scoring a whole week. Only the first
  /// day of a multi-day occurrence counts, so one window cannot earn twice.
  bool startsOccurrenceOn(int day) =>
      coversDay(day) && occurrenceStart(day) == day;

  bool runsOn(int day) {
    if (!active) return false;
    return coversDay(day);
  }

  int _spanOffset(int day) =>
      (Dates.weekday(day) - (startWeekday ?? Dates.weekday(day)) + 7) % 7;

  bool isOpenAt(int day, int minutes) {
    if (!runsOn(day)) return false;
    if (startWeekday == null || endWeekday == null) {
      if (endMinutes <= startMinutes) return false;
      return minutes >= startMinutes && minutes < endMinutes;
    }
    if (!spansDays) {
      if (endMinutes <= startMinutes) return false;
      return minutes >= startMinutes && minutes < endMinutes;
    }
    final offset = _spanOffset(day);
    if (offset == 0) return minutes >= startMinutes;
    if (offset == spanLength) return minutes < endMinutes;
    return true;
  }

  /// Minutes until the window closes, or null when it is not open.
  int? minutesLeft(int day, int minutes) =>
      isOpenAt(day, minutes) ? endMinutes - minutes : null;

  /// The date the current occurrence started, used as the key for the
  /// challenge's entries so every day of a multi-day window counts together.
  int occurrenceStart(int day) {
    if (!spansDays) return day;
    return day - _spanOffset(day);
  }

  /// The moment the currently open window ends.
  DateTime? windowEnd(DateTime now) {
    final day = Dates.of(now);
    final minutes = now.hour * 60 + now.minute;
    if (!isOpenAt(day, minutes)) return null;
    final endDay = spansDays ? occurrenceStart(day) + spanLength : day;
    final date = Dates.toDate(endDay);
    return DateTime(
      date.year,
      date.month,
      date.day,
      endMinutes ~/ 60,
      endMinutes % 60,
    );
  }

  /// Seconds left, for the countdown.
  int? secondsLeftAt(DateTime now) {
    final end = windowEnd(now);
    if (end == null) return null;
    return end.difference(now).inSeconds;
  }

  /// The next moment this challenge opens, for scheduling a notification.
  DateTime? nextStart(DateTime now) {
    if (!active) return null;
    if (startWeekday == null || endWeekday == null) {
      if (weekdays.isEmpty || endMinutes <= startMinutes) return null;
      for (var offset = 0; offset <= 7; offset++) {
        final candidate = DateTime(
          now.year,
          now.month,
          now.day + offset,
          startMinutes ~/ 60,
          startMinutes % 60,
        );
        if (candidate.isBefore(now)) continue;
        if (!weekdays.contains(candidate.weekday)) continue;
        return candidate;
      }
      return null;
    }
    if (!spansDays && endMinutes <= startMinutes) return null;
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        startMinutes ~/ 60,
        startMinutes % 60,
      );
      if (candidate.isBefore(now)) continue;
      if (candidate.weekday != startWeekday) continue;
      return candidate;
    }
    return null;
  }

  String get weekdaysLabel {
    if (startWeekday != null && endWeekday != null) {
      if (spanLength == 6) return 'كل أيام الأسبوع';
      if (startWeekday == endWeekday) {
        return Dates.weekdayName(startWeekday!);
      }
      return '${Dates.weekdayName(startWeekday!)} – '
          '${Dates.weekdayName(endWeekday!)}';
    }
    if (weekdays.isEmpty) return '';
    final sorted = weekdays.toList()..sort();
    if (sorted.length == 7) return 'كل يوم';
    return sorted.map(Dates.weekdayName).join('، ');
  }

  String get windowLabel {
    String clock(int minutes) {
      final hour = minutes ~/ 60;
      final minute = minutes % 60;
      final suffix = hour < 12 ? 'ص' : 'م';
      final hour12 = hour % 12 == 0 ? 12 : hour % 12;
      return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
    }

    if (spansDays) {
      if (startMinutes == 0 && endMinutes >= 24 * 60) {
        return 'من ${Dates.weekdayName(startWeekday!)} '
            'إلى ${Dates.weekdayName(endWeekday!)}';
      }
      return 'من ${Dates.weekdayName(startWeekday!)} ${clock(startMinutes)} '
          'إلى ${Dates.weekdayName(endWeekday!)} '
          '${clock(endMinutes % (24 * 60))}';
    }
    if (startMinutes == 0 && endMinutes >= 24 * 60) return 'اليوم كله';
    return '${clock(startMinutes)} – ${clock(endMinutes % (24 * 60))}';
  }

  Challenge copyWith({
    String? title,
    String? details,
    int? target,
    Set<int>? weekdays,
    int? startMinutes,
    int? endMinutes,
    int? startWeekday,
    int? endWeekday,
    bool? active,
    int? weight,
  }) {
    return Challenge(
      id: id,
      title: title ?? this.title,
      details: details ?? this.details,
      target: target ?? this.target,
      weekdays: weekdays ?? this.weekdays,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      startWeekday: startWeekday ?? this.startWeekday,
      endWeekday: endWeekday ?? this.endWeekday,
      active: active ?? this.active,
      weight: weight ?? this.weight,
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    'details': details,
    'target': target,
    'weekdays': (weekdays.toList()..sort()),
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    if (startWeekday != null) 'startWeekday': startWeekday,
    if (endWeekday != null) 'endWeekday': endWeekday,
    'active': active,
    'weight': weight,
  };

  factory Challenge.fromMap(String id, Map<String, dynamic> map) {
    final rawDays = map['weekdays'];
    return Challenge(
      id: id,
      title: map['title'] as String? ?? '',
      details: map['details'] as String? ?? '',
      target: (map['target'] as num?)?.toInt() ?? 1,
      weekdays: rawDays is List
          ? {
              for (final day in rawDays)
                if (day is num) day.toInt(),
            }
          : const {DateTime.friday},
      startMinutes: (map['startMinutes'] as num?)?.toInt() ?? 0,
      endMinutes: (map['endMinutes'] as num?)?.toInt() ?? 24 * 60,
      startWeekday: (map['startWeekday'] as num?)?.toInt(),
      endWeekday: (map['endWeekday'] as num?)?.toInt(),
      active: map['active'] as bool? ?? true,
      weight: clampWeight(map['weight']),
    );
  }
}

/// The first and last day of a consecutive run of weekdays, or null when the
/// selection is not one continuous run. Weekends are handled circularly, so
/// {Sunday, Monday} is a valid Sunday→Monday window.
({int start, int end})? challengeSpan(Set<int> days) {
  if (days.isEmpty) return null;
  if (days.length == 1) return (start: days.first, end: days.first);
  final sorted = days.toList()..sort();
  var gapAt = 0;
  var gap = 0;
  for (var i = 0; i < sorted.length; i++) {
    final next = i == sorted.length - 1 ? sorted.first + 7 : sorted[i + 1];
    final size = next - sorted[i];
    if (size > gap) {
      gap = size;
      gapAt = i;
    }
  }
  // Every other gap must be one day; the largest gap is the wrap boundary.
  for (var i = 0; i < sorted.length; i++) {
    if (i == gapAt) continue;
    final next = i == sorted.length - 1 ? sorted.first + 7 : sorted[i + 1];
    if (next - sorted[i] != 1) return null;
  }
  if (gap <= 1) {
    // All seven days: a Monday→Sunday window.
    return (start: sorted.first, end: sorted.last);
  }
  return (start: sorted[(gapAt + 1) % sorted.length], end: sorted[gapAt]);
}

/// "٣ ساعات و٢٠ دقيقة" — a calm countdown label.
String countdownLabel(int seconds) {
  if (seconds <= 0) return 'انتهى';
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours > 0) {
    if (minutes == 0) return '$hours ساعة';
    return '$hours ساعة و$minutes دقيقة';
  }
  if (minutes > 0) return '$minutes دقيقة';
  return 'أقل من دقيقة';
}
