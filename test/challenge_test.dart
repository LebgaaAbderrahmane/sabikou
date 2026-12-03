import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/core/dates.dart';
import 'package:sabikou/domain/challenge.dart';

final friday = DateTime(2026, 11, 27, 10); // الجمعة
final saturday = DateTime(2026, 11, 28, 10);

void main() {
  group('when a challenge is open', () {
    const allDayFriday = Challenge(id: 'c1', title: 'الصلاة على النبي');

    test('runs on its weekday only', () {
      expect(allDayFriday.runsOn(Dates.of(friday)), isTrue);
      expect(allDayFriday.runsOn(Dates.of(saturday)), isFalse);
    });

    test('an all-day window is open from 00:00 to 23:59', () {
      expect(allDayFriday.isOpenAt(Dates.of(friday), 0), isTrue);
      expect(allDayFriday.isOpenAt(Dates.of(friday), 23 * 60 + 59), isTrue);
      expect(allDayFriday.isOpenAt(Dates.of(saturday), 12 * 60), isFalse);
    });

    test('a time window excludes the end minute', () {
      const evening = Challenge(
        id: 'c2',
        title: 'قيام',
        startMinutes: 18 * 60,
        endMinutes: 20 * 60,
      );
      expect(evening.isOpenAt(Dates.of(friday), 17 * 60 + 59), isFalse);
      expect(evening.isOpenAt(Dates.of(friday), 18 * 60), isTrue);
      expect(evening.isOpenAt(Dates.of(friday), 19 * 60 + 59), isTrue);
      expect(evening.isOpenAt(Dates.of(friday), 20 * 60), isFalse);
    });

    test('a paused challenge is closed even on its day', () {
      const paused = Challenge(id: 'c3', title: 'x', active: false);
      expect(paused.isOpenAt(Dates.of(friday), 12 * 60), isFalse);
    });

    test('a backwards window never opens', () {
      const broken = Challenge(
        id: 'c4',
        title: 'x',
        startMinutes: 20 * 60,
        endMinutes: 18 * 60,
      );
      expect(broken.isOpenAt(Dates.of(friday), 19 * 60), isFalse);
    });
  });

  group('countdown', () {
    const allDayFriday = Challenge(id: 'c1', title: 'x');

    test('seconds left counts down to the window end', () {
      final seconds = allDayFriday.secondsLeftAt(friday);
      // Friday 10:00 → window ends at 23:59.
      expect(seconds, (24 * 60 - 600) * 60);
    });

    test('no countdown outside the window', () {
      expect(allDayFriday.secondsLeftAt(saturday), isNull);
    });

    test('labels read naturally', () {
      expect(countdownLabel(0), 'انتهى');
      expect(countdownLabel(-5), 'انتهى');
      expect(countdownLabel(3 * 3600 + 20 * 60), '3 ساعة و20 دقيقة');
      expect(countdownLabel(2 * 3600), '2 ساعة');
      expect(countdownLabel(120), '2 دقيقة');
      expect(countdownLabel(30), 'أقل من دقيقة');
    });
  });

  group('next notification', () {
    test('before the window, it opens today', () {
      const later = Challenge(
        id: 'c',
        title: 'x',
        startMinutes: 18 * 60,
        endMinutes: 20 * 60,
      );
      final next = later.nextStart(friday);
      expect(next, DateTime(2026, 11, 27, 18));
    });

    test('after the start, it moves to the next week', () {
      const allDay = Challenge(id: 'c', title: 'x');
      final next = allDay.nextStart(friday);
      expect(next, DateTime(2026, 12, 4)); // الجمعة القادمة
    });

    test('a paused challenge is never scheduled', () {
      const paused = Challenge(id: 'c', title: 'x', active: false);
      expect(paused.nextStart(friday), isNull);
    });

    test('a broken window is never scheduled', () {
      const broken = Challenge(
        id: 'c',
        title: 'x',
        startMinutes: 20 * 60,
        endMinutes: 18 * 60,
      );
      expect(broken.nextStart(friday), isNull);
    });
  });

  group('display', () {
    test('an all-day window reads as such', () {
      const allDay = Challenge(id: 'c', title: 'x');
      expect(allDay.windowLabel, 'اليوم كله');
      expect(allDay.weekdaysLabel, 'الجمعة');
    });

    test('two days are joined', () {
      const two = Challenge(
        id: 'c',
        title: 'x',
        weekdays: {DateTime.monday, DateTime.thursday},
      );
      expect(two.weekdaysLabel, 'الاثنين، الخميس');
    });

    test('every day is recognised', () {
      const every = Challenge(
        id: 'c',
        title: 'x',
        weekdays: {1, 2, 3, 4, 5, 6, 7},
      );
      expect(every.weekdaysLabel, 'كل يوم');
    });
  });

  spanTests();
}

void spanTests() {
  group('multi-day windows', () {
    // Thursday 17:00 → Friday 15:00.
    final span = Challenge(
      id: 'span',
      title: 'ختم',
      weekdays: const {DateTime.thursday, DateTime.friday},
      startMinutes: 17 * 60,
      endMinutes: 15 * 60,
      startWeekday: DateTime.thursday,
      endWeekday: DateTime.friday,
    );
    final thursday = DateTime(2026, 11, 26, 12); // الخميس
    final fridayMorning = DateTime(2026, 11, 27, 10);
    final saturday = DateTime(2026, 11, 28, 10);

    test('the selected days form one continuous run', () {
      expect(challengeSpan({5, 6}), (start: 5, end: 6));
      expect(challengeSpan({7, 1}), (start: 7, end: 1));
      expect(challengeSpan({6, 7, 1}), (start: 6, end: 1));
      expect(challengeSpan({3, 5}), isNull);
      expect(challengeSpan({1, 3, 4}), isNull);
      expect(challengeSpan({1, 2, 3, 4, 5, 6, 7}), (start: 1, end: 7));
    });

    test('opens on the first day and closes on the second', () {
      expect(span.isOpenAt(Dates.of(thursday), 16 * 60 + 59), isFalse);
      expect(span.isOpenAt(Dates.of(thursday), 17 * 60), isTrue);
      expect(span.isOpenAt(Dates.of(thursday), 23 * 60), isTrue);
      expect(span.isOpenAt(Dates.of(fridayMorning), 2 * 60), isTrue);
      expect(span.isOpenAt(Dates.of(fridayMorning), 14 * 60 + 59), isTrue);
      expect(span.isOpenAt(Dates.of(fridayMorning), 15 * 60), isFalse);
      expect(span.isOpenAt(Dates.of(saturday), 10 * 60), isFalse);
    });

    test('all counts on the second day belong to the first day', () {
      expect(span.occurrenceStart(Dates.of(fridayMorning)), Dates.of(thursday));
      expect(span.occurrenceStart(Dates.of(thursday)), Dates.of(thursday));
    });

    test('the countdown points at the second day', () {
      final thursdayEvening = DateTime(2026, 11, 26, 20);
      expect(
        span.secondsLeftAt(thursdayEvening),
        DateTime(2026, 11, 27, 15).difference(thursdayEvening).inSeconds,
      );
      expect(
        span.secondsLeftAt(fridayMorning),
        DateTime(2026, 11, 27, 15).difference(fridayMorning).inSeconds,
      );
      expect(span.secondsLeftAt(saturday), isNull);
    });

    test('the next start is the next Thursday', () {
      final fridayAfternoon = DateTime(2026, 11, 27, 16);
      expect(span.nextStart(fridayAfternoon), DateTime(2026, 12, 3, 17));
    });

    test('Sunday to Monday wraps around the week', () {
      final sundayToMonday = Challenge(
        id: 's',
        title: 'x',
        weekdays: const {DateTime.sunday, DateTime.monday},
        startMinutes: 17 * 60,
        endMinutes: 15 * 60,
        startWeekday: DateTime.sunday,
        endWeekday: DateTime.monday,
      );
      final sunday = DateTime(2026, 11, 29, 18); // الأحد
      final monday = DateTime(2026, 11, 30, 10); // الاثنين
      expect(sundayToMonday.isOpenAt(Dates.of(sunday), 18 * 60), isTrue);
      expect(sundayToMonday.isOpenAt(Dates.of(monday), 10 * 60), isTrue);
      expect(
        sundayToMonday.occurrenceStart(Dates.of(monday)),
        Dates.of(sunday),
      );
      expect(sundayToMonday.secondsLeftAt(monday), 5 * 3600);
    });

    test('labels name both days', () {
      expect(span.weekdaysLabel, 'الخميس – الجمعة');
      expect(span.windowLabel, 'من الخميس 5:00 م إلى الجمعة 3:00 م');
    });

    test('a multi-day occurrence starts once, on its first day', () {
      final thursday = Dates.of(DateTime(2026, 11, 26));
      final friday = Dates.of(DateTime(2026, 11, 27));
      expect(span.startsOccurrenceOn(thursday), isTrue);
      expect(span.startsOccurrenceOn(friday), isFalse);
      expect(span.coversDay(friday), isTrue);
    });

    test('switching a challenge off does not erase its scheduled days', () {
      final off = Challenge(
        id: 'off',
        title: 'x',
        startWeekday: DateTime.thursday,
        endWeekday: DateTime.friday,
        active: false,
      );
      expect(off.runsOn(Dates.of(DateTime(2026, 11, 26))), isFalse);
      expect(off.coversDay(Dates.of(DateTime(2026, 11, 26))), isTrue);
      expect(off.startsOccurrenceOn(Dates.of(DateTime(2026, 11, 26))), isTrue);
    });
  });
}
