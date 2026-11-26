import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/domain/entities.dart';
import 'package:sabikou/domain/scoring.dart';

Member member(String uid, String name, {String role = 'member'}) => Member(
  uid: uid,
  role: role,
  joinedDay: 0,
  displayName: name,
  avatar: 0,
);

void main() {
  test('ties share a rank and fall back to alphabetical order', () {
    final members = [
      member('1', 'سارة'),
      member('2', 'أحمد'),
      member('3', 'خالد'),
    ];
    final scores = {
      '1': const WeekScore(total: 10, max: 20, perHabit: {}),
      '2': const WeekScore(total: 10, max: 20, perHabit: {}),
      '3': const WeekScore(total: 4, max: 20, perHabit: {}),
    };

    final ranked = rankMembers(members, scores);

    expect(ranked.map((r) => r.member.displayName), ['أحمد', 'سارة', 'خالد']);
    expect(ranked.map((r) => r.rank), [1, 1, 3]);
  });

  test('a member with no score document is shown at zero, not missing', () {
    final members = [member('1', 'أحمد'), member('2', 'خالد')];
    final ranked = rankMembers(members, {
      '1': const WeekScore(total: 3, max: 7, perHabit: {}),
    });

    expect(ranked.length, 2);
    expect(ranked.last.score.total, 0);
    expect(ranked.last.rank, 2);
  });

  test('a zero-maximum week never divides by zero', () {
    const score = WeekScore(total: 0, max: 0, perHabit: {});
    expect(score.ratio, 0);
  });

  test('nobody scoring still produces a stable alphabetical list', () {
    final members = [member('1', 'يوسف'), member('2', 'بدر')];
    final ranked = rankMembers(members, {});
    expect(ranked.map((r) => r.member.displayName), ['بدر', 'يوسف']);
    expect(ranked.map((r) => r.rank), [1, 1]);
  });
}
