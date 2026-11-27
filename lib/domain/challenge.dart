import '../core/dates.dart';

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
    this.active = true,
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

  bool runsOn(int day) => active && weekdays.contains(Dates.weekday(day));

  bool isOpenAt(int day, int minutes) {
    if (!runsOn(day)) return false;
    if (endMinutes <= startMinutes) return false;
    return minutes >= startMinutes && minutes < endMinutes;
  }

  /// Minutes until the window closes, or null when it is not open.
  int? minutesLeft(int day, int minutes) =>
      isOpenAt(day, minutes) ? endMinutes - minutes : null;

  /// Seconds left, for the countdown.
  int? secondsLeftAt(DateTime now) {
    final day = Dates.of(now);
    final minutes = now.hour * 60 + now.minute;
    final left = minutesLeft(day, minutes);
    if (left == null) return null;
    return left * 60 - now.second;
  }

  /// The next moment this challenge opens, for scheduling a notification.
  DateTime? nextStart(DateTime now) {
    if (!active || weekdays.isEmpty || endMinutes <= startMinutes) return null;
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

  String get weekdaysLabel {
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
    bool? active,
  }) {
    return Challenge(
      id: id,
      title: title ?? this.title,
      details: details ?? this.details,
      target: target ?? this.target,
      weekdays: weekdays ?? this.weekdays,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      active: active ?? this.active,
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    'details': details,
    'target': target,
    'weekdays': (weekdays.toList()..sort()),
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    'active': active,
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
      active: map['active'] as bool? ?? true,
    );
  }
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
