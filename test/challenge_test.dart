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
}
