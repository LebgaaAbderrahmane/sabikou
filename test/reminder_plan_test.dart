import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/domain/habit.dart';
import 'package:sabikou/domain/quotes.dart';
import 'package:sabikou/domain/reminder_plan.dart';

void main() {
  group('when a habit reminder fires', () {
    final fridayMorning = DateTime(2026, 11, 27, 7);

    test('a daily habit fires later the same day', () {
      final times = nextHabitReminders(
        minutes: 8 * 60,
        weekdays: const {},
        daily: true,
        now: fridayMorning,
      );
      expect(times.first, DateTime(2026, 11, 27, 8));
      expect(times.length, 3);
    });

    test('a time already passed moves to tomorrow', () {
      final times = nextHabitReminders(
        minutes: 6 * 60,
        weekdays: const {},
        daily: true,
        now: fridayMorning,
      );
      expect(times.first, DateTime(2026, 11, 28, 6));
    });

    test('a weekday habit skips the days it does not run', () {
      // Friday 10:00, habit on Mondays and Thursdays at 8:00.
      final times = nextHabitReminders(
        minutes: 8 * 60,
        weekdays: const {DateTime.monday, DateTime.thursday},
        daily: false,
        now: DateTime(2026, 11, 27, 10),
      );
      expect(times, [
        DateTime(2026, 11, 30, 8), // الاثنين
        DateTime(2026, 12, 3, 8), // الخميس
        DateTime(2026, 12, 7, 8),
      ]);
    });

    test('a weekly-only habit never schedules', () {
      final times = nextHabitReminders(
        minutes: 8 * 60,
        weekdays: const {},
        daily: false,
        now: fridayMorning,
      );
      expect(times, isEmpty);
    });
  });

  group('what a reminder says', () {
    const habit = HabitConfig(
      key: 'quran',
      nameAr: 'الورد القرآني',
      remindMinutes: 20 * 60,
      remindMessage: 'صفحة واحدة تكفي',
    );

    test('the admin message comes first', () {
      final body = reminderBody(habit: habit, quote: null);
      expect(body, 'صفحة واحدة تكفي');
    });

    test('a verse is appended with its reference', () {
      final body = reminderBody(
        habit: habit,
        quote: quoteById('hasanat'),
      );
      expect(body, contains('صفحة واحدة تكفي'));
      expect(body, contains('هود: 114'));
    });

    test('an empty message falls back to a plain nudge', () {
      const silent = HabitConfig(key: 'x', nameAr: 'أذكار الصباح');
      expect(reminderBody(habit: silent, quote: null), 'حان وقت أذكار الصباح');
    });
  });

  group('quote catalogue', () {
    test('every built-in quote carries a reference', () {
      for (final quote in reminderQuotes) {
        expect(quote.text.trim(), isNotEmpty);
        expect(quote.source.trim(), isNotEmpty);
      }
    });

    test('unknown ids resolve to null', () {
      expect(quoteById('nope'), isNull);
      expect(quoteById(''), isNull);
      expect(quoteById(null), isNull);
    });
  });
}
