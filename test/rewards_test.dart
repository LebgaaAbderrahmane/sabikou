import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/domain/rewards.dart';

void main() {
  group('reward stats', () {
    test('sums points, days and the best run', () {
      final stats = computeRewardStats({
        1: {'fajr', 'witr'},
        2: {'fajr'},
        3: {'fajr', 'qiyam', 'duha'},
        5: {'fajr'},
      }, today: 5);

      expect(stats.totalPoints, 7);
      expect(stats.daysTouched, 4);
      expect(stats.bestStreak, 3);
      expect(stats.currentStreak, 1);
    });

    test('a run counts even when today has not been logged yet', () {
      final stats = computeRewardStats({
        8: {'fajr'},
        9: {'fajr'},
        10: {'fajr'},
      }, today: 11);
      expect(stats.currentStreak, 3);
    });

    test('a missed day breaks the current run', () {
      final stats = computeRewardStats({
        8: {'fajr'},
        10: {'fajr'},
      }, today: 10);
      expect(stats.currentStreak, 1);
      expect(stats.bestStreak, 1);
    });

    test('empty history is empty', () {
      final stats = computeRewardStats(const {}, today: 10);
      expect(stats.totalPoints, 0);
      expect(stats.daysTouched, 0);
      expect(stats.currentStreak, 0);
      expect(stats.bestStreak, 0);
    });
  });

  group('levels', () {
    test('start at zero', () {
      expect(levelFor(0), 0);
      expect(levelProgress(0), 0);
      expect(pointsToNextLevel(0), 100);
    });

    test('a threshold promotes', () {
      expect(levelFor(99), 0);
      expect(levelFor(100), 1);
      expect(levelFor(2500), 6);
    });

    test('the top level stops asking for more', () {
      expect(levelFor(99999), rewardLevels.length - 1);
      expect(pointsToNextLevel(99999), isNull);
      expect(levelProgress(99999), 1);
    });

    test('progress is measured between the two thresholds', () {
      expect(levelProgress(150), closeTo(0.333, 0.01));
    });
  });

  group('badges', () {
    test('nothing is earned before the first day', () {
      expect(earnedBadges(RewardStats.empty), isEmpty);
    });

    test('milestones unlock in order', () {
      final stats = computeRewardStats({
        for (var day = 1; day <= 10; day++) day: {'fajr', 'qiyam'},
      }, today: 10);
      final badges = earnedBadges(stats);
      expect(badges, contains('first'));
      expect(badges, contains('days10'));
      expect(badges, contains('streak7'));
      expect(badges, isNot(contains('days50')));
      expect(badges, isNot(contains('streak30')));
      expect(badges.indexOf('first'), lessThan(badges.indexOf('days10')));
    });

    test('points are counted across days', () {
      final stats = computeRewardStats({
        1: {'a', 'b'},
        2: {'a', 'b'},
        3: {'a'},
      }, today: 3);
      expect(hasBadge('points100', stats), isFalse);
      expect(
        hasBadge(
          'points100',
          const RewardStats(totalPoints: 100, daysTouched: 30),
        ),
        isTrue,
      );
    });
  });
}
