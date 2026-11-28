import 'habit.dart';
import 'quotes.dart';

/// The next few moments a habit reminder should fire.
///
/// Pure and testable: a daily habit simply repeats, while a Mondays-and-Thursdays
/// habit needs concrete dates. We schedule a few ahead and re-arm on next launch,
/// which keeps the alarm count small without a server.
List<DateTime> nextHabitReminders({
  required int minutes,
  required Set<int> weekdays,
  required bool daily,
  required DateTime now,
  int count = 3,
  int lookAheadDays = 21,
}) {
  final times = <DateTime>[];
  for (
    var offset = 0;
    offset <= lookAheadDays && times.length < count;
    offset++
  ) {
    final at = DateTime(
      now.year,
      now.month,
      now.day + offset,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!at.isAfter(now)) continue;
    if (!daily && !weekdays.contains(at.weekday)) continue;
    times.add(at);
  }
  return times;
}

/// What one habit reminder should say.
String reminderBody({required HabitConfig habit, ReminderQuote? quote}) {
  final written = habit.remindQuoteText.trim();
  final extra = written.isNotEmpty
      ? written
      : quote == null
      ? ''
      : '${quote.text}\n${quote.source}';
  final parts = <String>[
    habit.remindMessage.trim().isEmpty
        ? 'حان وقت ${habit.nameAr}'
        : habit.remindMessage.trim(),
    if (extra.isNotEmpty) extra,
  ];
  return parts.join('\n\n');
}
