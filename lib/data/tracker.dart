import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/dates.dart';
import '../domain/entities.dart';
import '../domain/scoring.dart';
import 'repositories.dart';

/// Writes check-ins and the score mirrors that make the leaderboard a cheap read.
///
/// Invariants this class exists to protect:
/// - a tick never double counts, because the score is recomputed from the
///   check-in map rather than incremented;
/// - the check-in and every affected score land in one atomic batch, so an
///   offline replay cannot leave them out of sync;
/// - a finished week is never rewritten.
class Tracker {
  Tracker(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _scoreRef(
    String groupId,
    int weekStart,
    String uid,
  ) {
    return _db
        .collection(Paths.groups)
        .doc(groupId)
        .collection(Paths.weeks)
        .doc(Dates.iso(weekStart))
        .collection(Paths.scores)
        .doc(uid);
  }

  Map<int, Set<String>> _weekSlice(
    Map<int, Set<String>> window,
    int weekStart,
  ) {
    final slice = <int, Set<String>>{};
    for (var day = weekStart; day <= weekStart + 6; day++) {
      final keys = window[day];
      if (keys != null && keys.isNotEmpty) slice[day] = keys;
    }
    return slice;
  }

  /// The score each of my groups would show for the week containing [referenceDay].
  Map<String, ({int weekStart, WeekScore score})> computeFor({
    required List<Group> groups,
    required Map<int, Set<String>> window,
    required UserProfile profile,
    required int referenceDay,
  }) {
    final result = <String, ({int weekStart, WeekScore score})>{};
    for (final group in groups) {
      final weekStart = Dates.weekStart(
        referenceDay,
        group.startDayOn(referenceDay),
      );
      result[group.id] = (
        weekStart: weekStart,
        score: computeWeekScore(
          habits: group.habits.values,
          checkinsByDay: _weekSlice(window, weekStart),
          weekStart: weekStart,
          joinedDay: profile.joinedDay(group.id),
        ),
      );
    }
    return result;
  }

  Future<void> toggle({
    required String uid,
    required int day,
    required String habitKey,
    required bool on,
    required Map<int, Set<String>> window,
    required List<Group> groups,
    required UserProfile profile,
  }) async {
    final updated = <int, Set<String>>{
      for (final entry in window.entries) entry.key: {...entry.value},
    };
    final keys = updated.putIfAbsent(day, () => <String>{});
    if (on) {
      keys.add(habitKey);
    } else {
      keys.remove(habitKey);
    }

    final dayRef = _db
        .collection(Paths.users)
        .doc(uid)
        .collection(Paths.days)
        .doc(Dates.iso(day));

    final batch = _db.batch();
    final timestamp = FieldValue.serverTimestamp();

    if (keys.isEmpty) {
      batch.delete(dayRef);
    } else {
      batch.set(dayRef, {
        'day': day,
        'updatedAt': timestamp,
        'habits': {habitKey: on ? true : FieldValue.delete()},
      }, SetOptions(merge: true));
    }

    // Lifetime totals and badges are derived from the day documents. Mark the
    // profile instead of rescanning the whole history on every tick: the scan
    // runs when the badge view is opened (or on the next launch).
    batch.set(_db.collection(Paths.users).doc(uid), {
      'rewardsDirty': true,
    }, SetOptions(merge: true));

    final today = Dates.today();
    final scores = computeFor(
      groups: groups,
      window: updated,
      profile: profile,
      referenceDay: day,
    );

    for (final entry in scores.entries) {
      // Rule 13: backfilling into a week that has already ended must not
      // rewrite its results.
      if (entry.value.weekStart + 6 < today) continue;
      batch.set(
        _scoreRef(entry.key, entry.value.weekStart, uid),
        entry.value.score.toMap(uid),
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  /// Re-derives and rewrites every current-week score. Used after joining a
  /// group, so the new member appears at zero instead of missing.
  Future<void> sync({
    required String uid,
    required List<Group> groups,
    required Map<int, Set<String>> window,
    required UserProfile profile,
    int? referenceDay,
  }) async {
    if (groups.isEmpty) return;
    final scores = computeFor(
      groups: groups,
      window: window,
      profile: profile,
      referenceDay: referenceDay ?? Dates.today(),
    );
    final batch = _db.batch();
    for (final entry in scores.entries) {
      batch.set(
        _scoreRef(entry.key, entry.value.weekStart, uid),
        entry.value.score.toMap(uid),
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }
}
