import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/dates.dart';
import '../domain/challenge.dart';
import '../domain/duty.dart';
import '../domain/entities.dart';
import '../domain/habit.dart';
import '../domain/material.dart';
import '../domain/rewards.dart';
import '../domain/scoring.dart';

class Paths {
  Paths._();

  static const users = 'users';
  static const days = 'days';
  static const groups = 'groups';
  static const members = 'members';
  static const weeks = 'weeks';
  static const scores = 'scores';
  static const groupCodes = 'groupCodes';
  static const challenges = 'challenges';
  static const duty = 'duty';
  static const calls = 'calls';
  static const entries = 'entries';
  static const materials = 'materials';
  static const materialEntries = 'materialEntries';
}

/// 32 characters with every ambiguous glyph removed (no I, O, 0, 1).
const String _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

final Random _random = Random.secure();

String newJoinCode() => List.generate(
  6,
  (_) => _codeAlphabet[_random.nextInt(_codeAlphabet.length)],
).join();

/// Accepts what an Arabic keyboard actually produces.
String normalizeJoinCode(String input) {
  var value = input.trim().toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const easternDigits = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    value = value
        .replaceAll(arabicDigits[i], '$i')
        .replaceAll(easternDigits[i], '$i');
  }
  return value;
}

enum JoinFailure { invalidCode, alreadyMember, groupFull, tooManyGroups }

class JoinException implements Exception {
  const JoinException(this.failure);
  final JoinFailure failure;
}

class UserRepository {
  UserRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> doc(String uid) =>
      _db.collection(Paths.users).doc(uid);

  Stream<UserProfile?> watch(String uid) => doc(uid).snapshots().map((snap) {
    final data = snap.data();
    return data == null ? null : UserProfile.fromMap(uid, data);
  });

  Future<UserProfile> fetch(String uid) async {
    final snap = await doc(uid).get();
    return UserProfile.fromMap(uid, snap.data() ?? const {});
  }

  Future<void> ensureProfile(String uid) async {
    final snap = await doc(uid).get();
    if (snap.exists) return;
    await doc(uid).set(UserProfile(uid: uid).toMap());
  }

  /// Saving a name or appearance must be visible in every group immediately, so
  /// we fan the change out to the member documents the leaderboard reads.
  Future<void> saveIdentity(
    String uid, {
    required String displayName,
    required int avatar,
    int avatarColor = 0,
  }) async {
    final batch = _db.batch();
    batch.set(doc(uid), {
      'displayName': displayName,
      'avatar': avatar,
      'avatarColor': avatarColor,
    }, SetOptions(merge: true));

    final groups = await _db
        .collection(Paths.groups)
        .where('memberIds', arrayContains: uid)
        .get();
    for (final group in groups.docs) {
      batch.set(
        group.reference.collection(Paths.members).doc(uid),
        {
          'displayName': displayName,
          'avatar': avatar,
          'avatarColor': avatarColor,
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  /// Recomputes lifetime totals and badges from the person's own day documents.
  ///
  /// Reading the whole collection once a day is cheap at this scale and keeps a
  /// single source of truth: the totals are written absolutely, never
  /// incremented, so a replayed or duplicated run cannot drift.
  Future<RewardStats> refreshRewards(String uid, {int? today}) async {
    final snap = await doc(uid).collection(Paths.days).get();
    final days = <int, Set<String>>{};
    for (final dayDoc in snap.docs) {
      final data = dayDoc.data();
      final day =
          (data['day'] as num?)?.toInt() ?? Dates.parseIso(dayDoc.id) ?? 0;
      if (day == 0) continue;
      final raw = data['habits'];
      if (raw is! Map) continue;
      days[day] = {
        for (final entry in raw.entries)
          if (entry.value == true) entry.key.toString(),
      };
    }

    final stats = computeRewardStats(days, today: today ?? Dates.today());
    await doc(uid).set({
      'totalPoints': stats.totalPoints,
      'daysTouched': stats.daysTouched,
      'currentStreak': stats.currentStreak,
      'bestStreak': stats.bestStreak,
      'statsDay': Dates.iso(today ?? Dates.today()),
      'badges': earnedBadges(stats),
      'rewardsDirty': false,
    }, SetOptions(merge: true));
    return stats;
  }

  /// The number is optional, but once set every group the person belongs to can
  /// see it, so the fan-out is the same one names use.
  Future<void> savePhone(String uid, String phone) async {
    final batch = _db.batch();
    batch.set(doc(uid), {'phone': phone}, SetOptions(merge: true));
    final groups = await _db
        .collection(Paths.groups)
        .where('memberIds', arrayContains: uid)
        .get();
    for (final group in groups.docs) {
      batch.set(
        group.reference.collection(Paths.members).doc(uid),
        {'phone': phone},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> saveReminder(
    String uid, {
    required bool enabled,
    required int minutes,
  }) {
    return doc(uid).set({
      'remindersOn': enabled,
      'reminderMinutes': minutes,
    }, SetOptions(merge: true));
  }

  /// Leaves every group, deletes every check-in, then the profile itself.
  ///
  /// Past weeks in other people's groups change as a result, which the PRD
  /// accepts as long as the deletion screen says so before confirming.
  Future<void> deleteEverything(String uid) async {
    final groups = await _db
        .collection(Paths.groups)
        .where('memberIds', arrayContains: uid)
        .get();

    final groupsRepo = GroupRepository(_db);
    for (final group in groups.docs) {
      final memberIds =
          (group.data()['memberIds'] as List?)?.whereType<String>().toList() ??
          const <String>[];
      final membersSnap = await group.reference.collection(Paths.members).get();
      final others = membersSnap.docs.where((doc) => doc.id != uid).toList();
      var wasAdmin = false;
      for (final doc in membersSnap.docs) {
        if (doc.id == uid && doc.data()['role'] == 'admin') wasAdmin = true;
      }

      final batch = _db.batch();
      if (memberIds.length <= 1) {
        final code = group.data()['code'] as String? ?? '';
        if (code.isNotEmpty) {
          batch.delete(_db.collection(Paths.groupCodes).doc(code));
        }
        batch.delete(group.reference);
      } else {
        final promote = groupsRepo.nextAdminFor(others, wasAdmin);
        if (promote != null) batch.update(promote, {'role': 'admin'});
        batch.update(group.reference, {
          'memberIds': FieldValue.arrayRemove([uid]),
        });
      }
      batch.delete(group.reference.collection(Paths.members).doc(uid));
      await batch.commit();
    }

    while (true) {
      final days = await doc(uid).collection(Paths.days).limit(400).get();
      if (days.docs.isEmpty) break;
      final batch = _db.batch();
      for (final day in days.docs) {
        batch.delete(day.reference);
      }
      await batch.commit();
    }

    await doc(uid).delete();
  }
}

class CheckinRepository {
  CheckinRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _days(String uid) =>
      _db.collection(Paths.users).doc(uid).collection(Paths.days);

  Set<String> _keys(Map<String, dynamic> data) {
    final raw = data['habits'];
    if (raw is! Map) return <String>{};
    return {
      for (final entry in raw.entries)
        if (entry.value == true) entry.key.toString(),
    };
  }

  /// Every checked habit for [day].
  Stream<Set<String>> watchDay(String uid, int day) => _days(uid)
      .doc(Dates.iso(day))
      .snapshots()
      .map((snap) => snap.data() == null ? <String>{} : _keys(snap.data()!));

  /// Check-ins for a date window, keyed by day number.
  ///
  /// The Today screen asks for the last 14 days so it can serve groups that
  /// start their week on different days from a single query.
  Stream<Map<int, Set<String>>> watchWindow(
    String uid, {
    required int from,
    required int to,
  }) {
    return _days(uid)
        .where('day', isGreaterThanOrEqualTo: from)
        .where('day', isLessThanOrEqualTo: to)
        .snapshots()
        .map(
          (snap) => {
            for (final doc in snap.docs)
              if (doc.data()['day'] is num)
                (doc.data()['day'] as num).toInt(): _keys(doc.data()),
          },
        );
  }
}

class GroupRepository {
  GroupRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _groups =>
      _db.collection(Paths.groups);

  Stream<List<Group>> watchMine(String uid) => _groups
      .where('memberIds', arrayContains: uid)
      .snapshots()
      .map(
        (snap) =>
            snap.docs.map((doc) => Group.fromMap(doc.id, doc.data())).toList()
              ..sort((a, b) => a.name.compareTo(b.name)),
      );

  Stream<List<Member>> watchMembers(String groupId) =>
      _groups.doc(groupId).collection(Paths.members).snapshots().map((snap) {
        final members = snap.docs
            .map((doc) => Member.fromMap(doc.id, doc.data()))
            .toList();
        members.sort((a, b) {
          if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
          final joined = a.joinedDay.compareTo(b.joinedDay);
          if (joined != 0) return joined;
          return a.displayName.compareTo(b.displayName);
        });
        return members;
      });

  Stream<Map<String, WeekScore>> watchWeekScores(
    String groupId,
    int weekStart,
  ) {
    return _groups
        .doc(groupId)
        .collection(Paths.weeks)
        .doc(Dates.iso(weekStart))
        .collection(Paths.scores)
        .snapshots()
        .map(
          (snap) => {
            for (final doc in snap.docs) doc.id: WeekScore.fromMap(doc.data()),
          },
        );
  }

  /// One snapshot of the week's board, used when checking whether a tick just
  /// made this member the third person to complete a habit.
  Future<Map<String, WeekScore>> fetchWeekScores(
    String groupId,
    int weekStart,
  ) async {
    final snap = await _groups
        .doc(groupId)
        .collection(Paths.weeks)
        .doc(Dates.iso(weekStart))
        .collection(Paths.scores)
        .get();
    return {for (final doc in snap.docs) doc.id: WeekScore.fromMap(doc.data())};
  }

  Future<String> create({
    required String uid,
    required String displayName,
    required int avatar,
    int avatarColor = 0,
    required String name,
    required int weekStartDay,
    required List<HabitConfig> habits,
    bool challengesEnabled = true,
  }) async {
    final groupRef = _groups.doc();
    var code = newJoinCode();
    for (var attempt = 0; attempt < 5; attempt++) {
      final exists = await _db.collection(Paths.groupCodes).doc(code).get();
      if (!exists.exists) break;
      code = newJoinCode();
    }

    final today = Dates.today();
    final batch = _db.batch();
    batch.set(groupRef, {
      'name': name,
      'code': code,
      'weekStartDay': weekStartDay,
      'rankingsVisible': true,
      'challengesEnabled': challengesEnabled,
      'memberIds': [uid],
      'createdBy': uid,
      'habits': {for (final habit in habits) habit.key: habit.toMap()},
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(groupRef.collection(Paths.members).doc(uid), {
      'role': 'admin',
      'joinedDate': Dates.iso(today),
      'displayName': displayName,
      'avatar': avatar,
      'avatarColor': avatarColor,
    });

    batch.set(_db.collection(Paths.groupCodes).doc(code), {'gid': groupRef.id});

    batch.set(_db.collection(Paths.users).doc(uid), {
      'joinedAt.${groupRef.id}': Dates.iso(today),
    }, SetOptions(merge: true));

    await batch.commit();
    return groupRef.id;
  }

  Future<String> join({
    required String uid,
    required String displayName,
    required int avatar,
    int avatarColor = 0,
    required String code,
  }) async {
    final normalized = normalizeJoinCode(code);
    final codeSnap = await _db
        .collection(Paths.groupCodes)
        .doc(normalized)
        .get();
    if (!codeSnap.exists) throw const JoinException(JoinFailure.invalidCode);

    final groupId = codeSnap.data()!['gid'] as String;
    final groupRef = _groups.doc(groupId);

    // A non-member cannot read the group document, so the preflight must only
    // touch what the rules allow: the join code and this person's own member
    // row. The 30-member cap is enforced by a rule on the group write itself.
    final memberRef = groupRef.collection(Paths.members).doc(uid);
    final existing = await memberRef.get();
    if (existing.exists) {
      throw const JoinException(JoinFailure.alreadyMember);
    }

    final mine = await _groups.where('memberIds', arrayContains: uid).get();
    if (mine.docs.length >= Group.maxGroups) {
      throw const JoinException(JoinFailure.tooManyGroups);
    }

    final batch = _db.batch();
    batch.set(groupRef.collection(Paths.members).doc(uid), {
      'role': 'member',
      'joinedDate': Dates.iso(Dates.today()),
      'displayName': displayName,
      'avatar': avatar,
      'avatarColor': avatarColor,
    });
    batch.update(groupRef, {
      'memberIds': FieldValue.arrayUnion([uid]),
    });
    batch.set(_db.collection(Paths.users).doc(uid), {
      'joinedAt.$groupId': Dates.iso(Dates.today()),
    }, SetOptions(merge: true));
    try {
      await batch.commit();
    } on FirebaseException catch (error) {
      // The only write the rules can legitimately refuse here is the 30-member
      // cap, since the client cannot read the group to count first.
      if (error.code == 'permission-denied') {
        throw const JoinException(JoinFailure.groupFull);
      }
      rethrow;
    }
    return groupId;
  }

  /// The founder promotes a helper. Demoting is refused when it would leave
  /// the group with no admin at all.
  Future<void> setRole({
    required String groupId,
    required String uid,
    required bool admin,
  }) async {
    final groupRef = _groups.doc(groupId);
    if (!admin) {
      final snap = await groupRef.collection(Paths.members).get();
      final admins = snap.docs
          .where((doc) => doc.data()['role'] == 'admin')
          .length;
      if (admins <= 1) throw StateError('last_admin');
    }
    await groupRef.collection(Paths.members).doc(uid).update({
      'role': admin ? 'admin' : 'member',
    });
  }

  /// Leaving has to promote the next admin *before* the departing member is
  /// removed: rules evaluate the whole batch against the previous state, so
  /// this is the only moment the leaver is still allowed to do it.
  Future<void> leave({required String uid, required String groupId}) async {
    final groupRef = _groups.doc(groupId);
    final groupSnap = await groupRef.get();
    final data = groupSnap.data() ?? const <String, dynamic>{};
    final memberIds =
        (data['memberIds'] as List?)?.whereType<String>().toList() ??
        const <String>[];
    final code = data['code'] as String? ?? '';

    final membersSnap = await groupRef.collection(Paths.members).get();
    final others = membersSnap.docs.where((doc) => doc.id != uid).toList();
    var wasAdmin = false;
    for (final doc in membersSnap.docs) {
      if (doc.id == uid && doc.data()['role'] == 'admin') wasAdmin = true;
    }
    final remaining = memberIds.where((id) => id != uid).toList();

    final batch = _db.batch();
    if (remaining.isEmpty) {
      // Nobody left: do not leave an orphaned group nobody can manage again.
      if (code.isNotEmpty) {
        batch.delete(_db.collection(Paths.groupCodes).doc(code));
      }
      batch.delete(groupRef);
    } else {
      final promote = nextAdminFor(others, wasAdmin);
      if (promote != null) batch.update(promote, {'role': 'admin'});
      final update = <String, dynamic>{
        'memberIds': FieldValue.arrayRemove([uid]),
      };
      if (data['createdBy'] == uid) {
        // The founder is leaving: hand ownership to the successor so someone
        // can still promote helpers later.
        final successor =
            promote?.id ??
            others
                .firstWhere(
                  (doc) => doc.data()['role'] == 'admin',
                  orElse: () => others.first,
                )
                .id;
        update['createdBy'] = successor;
      }
      batch.update(groupRef, update);
    }
    batch.delete(groupRef.collection(Paths.members).doc(uid));
    batch.set(_db.collection(Paths.users).doc(uid), {
      'joinedAt.$groupId': FieldValue.delete(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  Future<void> removeMember({
    required String groupId,
    required String uid,
  }) async {
    final groupRef = _groups.doc(groupId);
    final membersSnap = await groupRef.collection(Paths.members).get();
    final others = membersSnap.docs.where((doc) => doc.id != uid).toList();

    var targetWasAdmin = false;
    for (final doc in membersSnap.docs) {
      if (doc.id == uid && doc.data()['role'] == 'admin') targetWasAdmin = true;
    }

    final batch = _db.batch();
    final promote = nextAdminFor(others, targetWasAdmin);
    if (promote != null) batch.update(promote, {'role': 'admin'});
    batch.delete(groupRef.collection(Paths.members).doc(uid));
    batch.update(groupRef, {
      'memberIds': FieldValue.arrayRemove([uid]),
    });
    await batch.commit();
  }

  /// The longest-standing remaining member, or null when a group still has an
  /// admin and nothing needs to change.
  DocumentReference<Map<String, dynamic>>? nextAdminFor(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> others,
    bool departingWasAdmin,
  ) {
    if (!departingWasAdmin || others.isEmpty) return null;
    if (others.any((doc) => doc.data()['role'] == 'admin')) return null;
    final sorted = [...others]
      ..sort((a, b) {
        final left = a.data()['joinedDate'] as String? ?? '';
        final right = b.data()['joinedDate'] as String? ?? '';
        return left.compareTo(right);
      });
    return sorted.first.reference;
  }

  Future<void> updateSettings(
    String groupId, {
    String? name,
    bool? rankingsVisible,
    bool? challengesEnabled,
  }) async {
    final patch = <String, dynamic>{};
    if (name != null) patch['name'] = name;
    if (rankingsVisible != null) patch['rankingsVisible'] = rankingsVisible;
    if (challengesEnabled != null) {
      patch['challengesEnabled'] = challengesEnabled;
    }
    if (patch.isEmpty) return;
    await _groups.doc(groupId).update(patch);
  }

  /// A new start day is parked at the next week boundary, so the week in
  /// progress is never recomputed and no finished week changes.
  Future<void> changeWeekStart(Group group, int newDay) async {
    final today = Dates.today();
    final effective = group.startDayOn(today);
    if (newDay == effective) return;
    final nextStart = Dates.weekStart(today, effective) + 7;
    await _groups.doc(group.id).update({
      'weekStartPrev': effective,
      'weekStartDay': newDay,
      'weekStartFrom': Dates.iso(nextStart),
    });
  }

  Future<void> saveHabit(String groupId, HabitConfig habit) {
    return _groups.doc(groupId).update({'habits.${habit.key}': habit.toMap()});
  }

  /// Removal is a retirement, not a delete: `activeTo` is today, so today's
  /// points survive and past weeks are untouched. It stops counting tomorrow.
  Future<void> retireHabit(String groupId, String habitKey) {
    return _groups.doc(groupId).update({
      'habits.$habitKey.activeTo': Dates.iso(Dates.today()),
    });
  }

  Future<void> regenerateCode(Group group) async {
    var code = newJoinCode();
    for (var attempt = 0; attempt < 5; attempt++) {
      final exists = await _db.collection(Paths.groupCodes).doc(code).get();
      if (!exists.exists) break;
      code = newJoinCode();
    }
    final batch = _db.batch();
    if (group.code.isNotEmpty) {
      batch.delete(_db.collection(Paths.groupCodes).doc(group.code));
    }
    batch.set(_db.collection(Paths.groupCodes).doc(code), {'gid': group.id});
    batch.update(_groups.doc(group.id), {'code': code});
    await batch.commit();
  }
}

/// Challenges live under the group so the same rules that protect a group
/// protect them. Completion is per person per day, so a weekly challenge resets
/// on its own without any scheduled job.
class ChallengeRepository {
  ChallengeRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String groupId) =>
      _db.collection(Paths.groups).doc(groupId).collection(Paths.challenges);

  Stream<List<Challenge>> watch(String groupId) =>
      _col(groupId).snapshots().map((snap) {
        final list = snap.docs
            .map((doc) => Challenge.fromMap(doc.id, doc.data()))
            .toList();
        list.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
        return list;
      });

  Future<String> create(String groupId, Challenge challenge) async {
    final ref = _col(groupId).doc();
    await ref.set({
      ...challenge.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> save(String groupId, Challenge challenge) =>
      _col(groupId).doc(challenge.id).update(challenge.toMap());

  Future<void> delete(String groupId, String challengeId) =>
      _col(groupId).doc(challengeId).delete();

  /// Today's counts, keyed by member uid.
  Stream<Map<String, int>> watchDay(
    String groupId,
    String challengeId,
    String date,
  ) {
    return _col(groupId)
        .doc(challengeId)
        .collection(Paths.entries)
        .where('date', isEqualTo: date)
        .snapshots()
        .map(
          (snap) => {
            for (final doc in snap.docs)
              doc.data()['uid'] as String? ?? '':
                  (doc.data()['count'] as num?)?.toInt() ?? 0,
          }..remove(''),
        );
  }

  /// Every entry inside one calendar week, for the leaderboard bonus. A range
  /// on the ISO date string needs no composite index.
  Stream<List<({String uid, String date, int count, int weight})>> watchWeek(
    String groupId,
    String challengeId,
    int weekStart,
  ) {
    return _col(groupId)
        .doc(challengeId)
        .collection(Paths.entries)
        .where('date', isGreaterThanOrEqualTo: Dates.iso(weekStart))
        .where('date', isLessThanOrEqualTo: Dates.iso(weekStart + 6))
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs)
              (
                uid: doc.data()['uid'] as String? ?? '',
                date: doc.data()['date'] as String? ?? '',
                count: (doc.data()['count'] as num?)?.toInt() ?? 0,
                weight: (doc.data()['weight'] as num?)?.toInt() ?? 0,
              ),
          ],
        );
  }

  /// Writes an absolute count, never an increment, so a retried offline write
  /// cannot double-count.
  Future<void> setCount({
    required String groupId,
    required String challengeId,
    required String uid,
    required String date,
    required int count,
    required int weight,
  }) {
    final ref = _col(
      groupId,
    ).doc(challengeId).collection(Paths.entries).doc('${uid}_$date');
    if (count <= 0) return ref.delete().catchError((_) {});
    return ref.set({
      'uid': uid,
      'date': date,
      'count': count,
      'weight': weight,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

/// The nightly qiyam call roster: who calls, who stepped back, and who has been
/// reached. The assignment itself is computed, so only the exceptions and the
/// call log are stored.
class DutyRepository {
  DutyRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ref(String groupId, String date) =>
      _db
          .collection(Paths.groups)
          .doc(groupId)
          .collection(Paths.duty)
          .doc(date);

  Stream<Duty> watch(String groupId, String date) => _ref(groupId, date)
      .snapshots()
      .map((snap) => snap.exists ? Duty.fromMap(snap.data()!) : const Duty());

  Stream<Set<String>> watchCalls(String groupId, String date) =>
      _ref(groupId, date).collection(Paths.calls).snapshots().map((snap) {
        return {for (final doc in snap.docs) doc.id};
      });

  Future<void> decline(String groupId, String date, String uid) =>
      _ref(groupId, date).set({
        'declined': FieldValue.arrayUnion([uid]),
      }, SetOptions(merge: true));

  /// Admin takes over a night.
  Future<void> setOverride(String groupId, String date, String uid) =>
      _ref(groupId, date).set({'overrideUid': uid}, SetOptions(merge: true));

  Future<void> markCalled(
    String groupId,
    String date,
    String uid, {
    required bool called,
  }) {
    final ref = _ref(groupId, date).collection(Paths.calls).doc(uid);
    if (!called) return ref.delete();
    return ref.set({'at': FieldValue.serverTimestamp()});
  }
}

/// The group's one-off study materials and the per-member ticks.
class MaterialRepository {
  MaterialRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String groupId) =>
      _db.collection(Paths.groups).doc(groupId).collection(Paths.materials);

  CollectionReference<Map<String, dynamic>> _entries(String groupId) => _db
      .collection(Paths.groups)
      .doc(groupId)
      .collection(Paths.materialEntries);

  Stream<List<StudyMaterial>> watch(String groupId) =>
      _col(groupId).snapshots().map((snap) {
        final list = snap.docs
            .map((doc) => StudyMaterial.fromMap(doc.id, doc.data()))
            .toList();
        list.sort((a, b) => b.sortKey.compareTo(a.sortKey));
        return list;
      });

  Stream<List<MaterialEntry>> watchEntries(String groupId) =>
      _entries(groupId).snapshots().map(
        (snap) =>
            snap.docs.map((doc) => MaterialEntry.fromMap(doc.data())).toList(),
      );

  Future<String> create(String groupId, StudyMaterial material) async {
    final ref = _col(groupId).doc();
    await ref.set({
      ...material.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> save(String groupId, StudyMaterial material) =>
      _col(groupId).doc(material.id).update(material.toMap());

  Future<void> delete(String groupId, String materialId) async {
    final entries = await _entries(
      groupId,
    ).where('materialId', isEqualTo: materialId).get();
    final batch = _db.batch();
    for (final entry in entries.docs) {
      batch.delete(entry.reference);
    }
    batch.delete(_col(groupId).doc(materialId));
    await batch.commit();
  }

  /// Writes or removes this member's tick. The document id makes a retry
  /// idempotent.
  Future<void> setDone({
    required String groupId,
    required StudyMaterial material,
    required String uid,
    required bool done,
  }) {
    final ref = _entries(groupId).doc('${uid}_${material.id}');
    if (!done) return ref.delete();
    return ref.set({
      'uid': uid,
      'materialId': material.id,
      'day': material.day,
      'weekStart': material.weekStart,
      'weight': material.weight,
      'doneAt': FieldValue.serverTimestamp(),
    });
  }
}
