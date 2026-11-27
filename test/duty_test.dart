import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/domain/duty.dart';
import 'package:sabikou/domain/entities.dart';

Member m(String uid, String name, {int joined = 0, String phone = ''}) =>
    Member(
      uid: uid,
      role: 'member',
      joinedDay: joined,
      displayName: name,
      avatar: 0,
      phone: phone,
    );

void main() {
  final members = [m('c', 'خالد', joined: 30), m('a', 'أحمد', joined: 10), m('b', 'بدر', joined: 20)];
  // Sorted by join date: a(10), b(20), c(30)

  test('rotation advances one member per night', () {
    expect(resolveCaller(members: members, nightDay: 0), 'a');
    expect(resolveCaller(members: members, nightDay: 1), 'b');
    expect(resolveCaller(members: members, nightDay: 2), 'c');
    expect(resolveCaller(members: members, nightDay: 3), 'a');
  });

  test('a decline skips to the next member and does not shift the rotation', () {
    const duty = Duty(declined: {'a'});
    expect(resolveCaller(members: members, nightDay: 0, duty: duty), 'b');
    // The next night still belongs to b, not to c: nobody skipped a night.
    expect(resolveCaller(members: members, nightDay: 1), 'b');
  });

  test('everyone declining still yields the rotation member', () {
    const duty = Duty(declined: {'a', 'b', 'c'});
    expect(resolveCaller(members: members, nightDay: 0, duty: duty), 'a');
  });

  test('an admin override wins', () {
    const duty = Duty(overrideUid: 'c');
    expect(resolveCaller(members: members, nightDay: 0, duty: duty), 'c');
  });

  test('a stale override for a departed member is ignored', () {
    const duty = Duty(overrideUid: 'gone');
    expect(resolveCaller(members: members, nightDay: 0, duty: duty), 'a');
  });

  test('an empty group has no caller', () {
    expect(resolveCaller(members: const [], nightDay: 0), '');
  });

  test('the night is today before qiyam and tomorrow after it', () {
    const four = 4 * 60;
    final lateEvening = DateTime(2026, 11, 27, 22);
    final beforeDawn = DateTime(2026, 11, 27, 2);
    expect(nightDayFor(now: lateEvening, qiyamMinutes: four), nightDayFor(now: beforeDawn, qiyamMinutes: four) + 1);
  });

  test('the call list puts people with numbers first and drops the caller', () {
    final list = callList([
      m('a', 'أحمد'),
      m('b', 'بدر', phone: '+213555111222'),
      m('c', 'خالد'),
    ], 'a');
    expect(list.map((e) => e.uid), ['b', 'c']);
  });
}
