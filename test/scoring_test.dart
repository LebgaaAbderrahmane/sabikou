import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/core/dates.dart';
import 'package:sabikou/domain/catalog.dart';
import 'package:sabikou/domain/habit.dart';
import 'package:sabikou/domain/scoring.dart';

/// A Saturday, matching the default week start.
final int saturday = Dates.of(DateTime(2026, 11, 21));

int dayAt(int offset) => saturday + offset;

Map<int, Set<String>> checkinsFrom(Map<int, List<String>> raw) => {
  for (final entry in raw.entries) entry.key: entry.value.toSet(),
};

const callGrandma = HabitConfig(
  key: 'c_call_grandma',
  nameAr: 'الاتصال بالجدة',
  frequency: HabitFrequency.weekly,
  slot: DaySlot.anytime,
  isCustom: true,
);

final familyHabits = <HabitConfig>[
  morningAdhkar,
  eveningAdhkar,
  duha,
  quranWird,
  callGrandma,
];

void main() {
  group('weekly maximums from the PRD worked example', () {
    test('Friends: 12 catalog habits with fasting Mon+Thu is 79', () {
      final score = computeWeekScore(
        habits: catalog,
        checkinsByDay: const {},
        weekStart: saturday,
      );
      expect(score.max, 79);
      expect(score.total, 0);
      expect(score.perHabit, isEmpty);
      expect(score.ratio, 0);
    });

    test('Family: 4 daily habits plus one weekly habit is 29', () {
      final score = computeWeekScore(
        habits: familyHabits,
        checkinsByDay: const {},
        weekStart: saturday,
      );
      expect(score.max, 29);
    });
  });

  group('weights', () {
    test('a daily habit weight multiplies both sides of the fraction', () {
      const weighted = HabitConfig(
        key: 'c_weighted',
        nameAr: 'مثقّلة',
        weight: 3,
        isCustom: true,
      );
      final score = computeWeekScore(
        habits: const [weighted],
        checkinsByDay: checkinsFrom({
          dayAt(0): ['c_weighted'],
          dayAt(1): ['c_weighted'],
        }),
        weekStart: saturday,
      );
      expect(score.total, 6);
      expect(score.max, 21);
      expect(score.perHabit['c_weighted'], 6);
    });

    test('a weekly habit is worth its weight, once', () {
      const weighted = HabitConfig(
        key: 'c_weighted',
        nameAr: 'مثقّلة',
        frequency: HabitFrequency.weekly,
        weight: 2,
        isCustom: true,
      );
      final score = computeWeekScore(
        habits: const [weighted],
        checkinsByDay: checkinsFrom({
          dayAt(2): ['c_weighted'],
          dayAt(4): ['c_weighted'],
        }),
        weekStart: saturday,
      );
      expect(score.total, 2);
      expect(score.max, 2);
      expect(score.perHabit['c_weighted'], 2);
    });

    test('default weight keeps the old one-point behaviour', () {
      expect(const HabitConfig(key: 'x', nameAr: 'x').weight, 1);
    });
  });

  group('one tick, several groups', () {
    test('morning adhkar on Sunday scores +1 in Friends and +1 in Family', () {
      final checkins = checkinsFrom({
        dayAt(1): ['morning_adhkar'],
      });

      final friends = computeWeekScore(
        habits: catalog,
        checkinsByDay: checkins,
        weekStart: saturday,
      );
      final family = computeWeekScore(
        habits: familyHabits,
        checkinsByDay: checkins,
        weekStart: saturday,
      );

      expect(friends.total, 1);
      expect(family.total, 1);
      expect(friends.perHabit['morning_adhkar'], 1);
      expect(family.perHabit['morning_adhkar'], 1);
    });

    test('fasting on Thursday counts in Friends only', () {
      // Thursday is offset 5 from a Saturday start.
      expect(Dates.weekday(dayAt(5)), DateTime.thursday);
      final checkins = checkinsFrom({
        dayAt(5): ['fasting'],
      });

      final friends = computeWeekScore(
        habits: catalog,
        checkinsByDay: checkins,
        weekStart: saturday,
      );
      final family = computeWeekScore(
        habits: familyHabits,
        checkinsByDay: checkins,
        weekStart: saturday,
      );

      expect(friends.total, 1);
      expect(family.total, 0, reason: 'Family does not track fasting');
    });
  });

  group('frequency rules', () {
    test('weekday habit does not score outside its days', () {
      // Sunday is not Monday or Thursday.
      final checkins = checkinsFrom({
        dayAt(1): ['fasting'],
      });
      final score = computeWeekScore(
        habits: [fasting],
        checkinsByDay: checkins,
        weekStart: saturday,
      );
      expect(score.total, 0);
      expect(score.max, 2);
    });

    test('a weekly habit is worth one point even if ticked twice', () {
      final checkins = checkinsFrom({
        dayAt(0): ['c_call_grandma'],
        dayAt(3): ['c_call_grandma'],
      });
      final score = computeWeekScore(
        habits: [callGrandma],
        checkinsByDay: checkins,
        weekStart: saturday,
      );
      expect(score.total, 1);
      expect(score.max, 1);
      expect(score.perHabit['c_call_grandma'], 1);
    });

    test('a repeated tick on one day can never double count', () {
      final checkins = checkinsFrom({
        dayAt(2): ['morning_adhkar', 'morning_adhkar'],
      });
      final score = computeWeekScore(
        habits: [morningAdhkar],
        checkinsByDay: checkins,
        weekStart: saturday,
      );
      expect(score.total, 1);
      expect(score.max, 7);
    });
  });

  group('late joiners', () {
    test('only the score starts at the join date, the maximum is the week', () {
      // Joins on Friday, the last day of a Saturday-start week.
      final joined = dayAt(6);
      final checkins = checkinsFrom({
        dayAt(0): ['morning_adhkar'], // before joining: must not count
        dayAt(6): ['morning_adhkar'],
      });
      final score = computeWeekScore(
        habits: [morningAdhkar],
        checkinsByDay: checkins,
        weekStart: saturday,
        joinedDay: joined,
      );
      expect(score.max, 7, reason: 'a daily habit is out of 7 for everyone');
      expect(score.total, 1);
    });

    test('a Friday joiner cannot exceed their own maximum', () {
      final joined = dayAt(5);
      final checkins = checkinsFrom({
        for (var d = 0; d < 7; d++) dayAt(d): ['morning_adhkar'],
      });
      final score = computeWeekScore(
        habits: [morningAdhkar],
        checkinsByDay: checkins,
        weekStart: saturday,
        joinedDay: joined,
      );
      expect(score.max, 7);
      expect(score.total, 2, reason: 'only the two days since joining count');
      expect(score.total, lessThanOrEqualTo(score.max));
    });

    test('a joiner in the middle of the week gets the weekly habit too', () {
      final score = computeWeekScore(
        habits: familyHabits,
        checkinsByDay: const {},
        weekStart: saturday,
        joinedDay: dayAt(5),
      );
      expect(score.max, 4 * 7 + 1);
    });
  });

  group('habits added or removed mid-week', () {
    test('a habit added on Wednesday only counts from Wednesday', () {
      final added = morningAdhkar.copyWith(activeFrom: dayAt(4));
      final score = computeWeekScore(
        habits: [added],
        checkinsByDay: checkinsFrom({
          dayAt(1): ['morning_adhkar'],
          dayAt(4): ['morning_adhkar'],
        }),
        weekStart: saturday,
      );
      expect(score.max, 3, reason: 'Wednesday, Thursday, Friday');
      expect(score.total, 1);
    });

    test('a habit retired today keeps today\'s points', () {
      final retired = morningAdhkar.copyWith(activeTo: dayAt(2));
      final score = computeWeekScore(
        habits: [retired],
        checkinsByDay: checkinsFrom({
          dayAt(2): ['morning_adhkar'],
        }),
        weekStart: saturday,
      );
      expect(score.max, 3);
      expect(score.total, 1);
    });

    test('a habit retired before the week starts scores nothing', () {
      final retired = morningAdhkar.copyWith(activeTo: dayAt(-1));
      final score = computeWeekScore(
        habits: [retired],
        checkinsByDay: const {},
        weekStart: saturday,
      );
      expect(score.max, 0);
      expect(score.total, 0);
      expect(score.ratio, 0);
    });
  });

  group('week boundaries', () {
    test('week start follows the configured weekday', () {
      // 2026-11-21 is a Saturday.
      expect(Dates.weekday(saturday), DateTime.saturday);
      expect(Dates.weekStart(saturday, DateTime.saturday), saturday);
      expect(Dates.weekStart(saturday + 3, DateTime.saturday), saturday);
      // A Sunday start puts Saturday in the previous week.
      expect(Dates.weekStart(saturday, DateTime.sunday), saturday - 6);
    });

    test('a tick on the last day of the week belongs to that week', () {
      final lastDay = dayAt(6);
      expect(Dates.weekStart(lastDay, DateTime.saturday), saturday);
      expect(Dates.weekStart(lastDay + 1, DateTime.saturday), saturday + 7);
    });

    test('weeks cross month and year boundaries without drifting', () {
      final newYearEve = Dates.of(DateTime(2026, 12, 31));
      final start = Dates.weekStart(newYearEve, DateTime.saturday);
      expect(start, Dates.of(DateTime(2026, 12, 26)));
      expect(start + 6, Dates.of(DateTime(2027, 1, 1)));
    });

    test('ISO round-trips are exact', () {
      for (final d in [saturday, dayAt(6), Dates.of(DateTime(2027, 2, 28))]) {
        expect(Dates.parseIso(Dates.iso(d)), d);
      }
      expect(Dates.parseIso('not-a-date'), isNull);
      expect(Dates.parseIso(null), isNull);
    });

    test('day numbers ignore the time of day', () {
      final morning = DateTime(2026, 11, 21, 0, 5);
      final night = DateTime(2026, 11, 21, 23, 55);
      expect(Dates.of(morning), Dates.of(night));
    });
  });

  group('merging habits across groups', () {
    test('the same key appears once with chips for every counting group', () {
      final merged = mergeHabits(
        habitsByGroup: {
          'friends': [morningAdhkar, fasting],
          'family': [morningAdhkar, duha],
        },
        day: dayAt(1), // Sunday
      );

      expect(merged.length, 2);
      final morning = merged.firstWhere((m) => m.habit.key == 'morning_adhkar');
      expect(morning.activeGroupIds.toSet(), {'friends', 'family'});

      // Fasting is Sunday: tracked by Friends but not active today.
      expect(merged.any((m) => m.habit.key == 'fasting'), isFalse);
    });

    test('a habit active in one group only keeps a single chip', () {
      final strictFasting = fasting.copyWith(frequency: HabitFrequency.daily);
      final merged = mergeHabits(
        habitsByGroup: {
          'friends': [fasting],
          'family': [strictFasting],
        },
        day: dayAt(1),
      );
      final entry = merged.single;
      expect(entry.habit.key, 'fasting');
      expect(entry.activeGroupIds, ['family']);
      expect(entry.countsToday, isTrue);
    });
  });
}
