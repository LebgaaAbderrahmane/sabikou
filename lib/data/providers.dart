import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/repositories.dart';
import '../data/tracker.dart';
import '../domain/challenge.dart';
import '../domain/duty.dart';
import '../domain/entities.dart';
import '../domain/material.dart';
import '../domain/scoring.dart';
import '../services/push.dart';
import '../services/reminders.dart';

final dbProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);
final authProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

final userRepositoryProvider = Provider(
  (ref) => UserRepository(ref.watch(dbProvider)),
);
final groupRepositoryProvider = Provider(
  (ref) => GroupRepository(ref.watch(dbProvider)),
);
final checkinRepositoryProvider = Provider(
  (ref) => CheckinRepository(ref.watch(dbProvider)),
);
final trackerProvider = Provider((ref) => Tracker(ref.watch(dbProvider)));
final challengeRepositoryProvider = Provider(
  (ref) => ChallengeRepository(ref.watch(dbProvider)),
);
final dutyRepositoryProvider = Provider(
  (ref) => DutyRepository(ref.watch(dbProvider)),
);
final materialRepositoryProvider = Provider(
  (ref) => MaterialRepository(ref.watch(dbProvider)),
);

final dutyProvider =
    StreamProvider.family<Duty, ({String groupId, String date})>(
      (ref, arg) =>
          ref.watch(dutyRepositoryProvider).watch(arg.groupId, arg.date),
    );

final callsProvider =
    StreamProvider.family<Set<String>, ({String groupId, String date})>(
      (ref, arg) =>
          ref.watch(dutyRepositoryProvider).watchCalls(arg.groupId, arg.date),
    );

/// `userChanges` rather than `authStateChanges`: linking or unlinking a
/// provider does not change *who is signed in*, so the latter never fires and
/// the profile kept showing "link your account" after a successful link.
final authUserProvider = StreamProvider<User?>(
  (ref) => ref.watch(authProvider).userChanges(),
);

final uidProvider = Provider<String?>(
  (ref) => ref.watch(authUserProvider).asData?.value?.uid,
);

/// Set when a Google redirect comes back without a usable credential, so the
/// sign-in screen can say *why* instead of quietly staying put.
class LastAuthErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? value) => state = value;
}

final lastAuthErrorProvider = NotifierProvider<LastAuthErrorNotifier, String?>(
  LastAuthErrorNotifier.new,
);

/// Signs in anonymously on first launch and guarantees a profile document.
///
/// It watches the auth stream, so a newly created account (for example after
/// deleting the old one) gets its profile created without any manual wiring.
final bootstrapProvider = FutureProvider<void>((ref) async {
  final auth = ref.watch(authProvider);

  if (kIsWeb) {
    // A Google redirect lands back here with the credential still pending. It
    // must be completed before we decide "no user", or we would create an
    // anonymous account over the sign-in we just made.
    try {
      await auth.getRedirectResult();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'credential-already-in-use' &&
          error.credential != null) {
        // The Google account already owns an identity elsewhere. On the web the
        // current session is usually empty, and "link my account" means "use my
        // account", so finish it as a sign-in instead of failing silently.
        try {
          await auth.signOut();
          await auth.signInWithCredential(error.credential!);
        } catch (switchError) {
          debugPrint('google switch failed: $switchError');
        }
      } else {
        debugPrint('redirect result failed: ${error.code}');
        ref.read(lastAuthErrorProvider.notifier).set(error.code);
      }
    } catch (error) {
      debugPrint('redirect result failed: $error');
      ref.read(lastAuthErrorProvider.notifier).set('$error');
    }
  }

  final signedIn = ref.watch(authUserProvider);
  final user = signedIn.asData?.value ?? auth.currentUser;

  // No anonymous fallback: the app now starts at the Google screen, so a null
  // user simply means "signed out" and the gate renders SignInScreen.
  if (user == null) return;
  final repo = ref.watch(userRepositoryProvider);
  await repo.ensureProfile(user.uid);

  final profile = await repo.fetch(user.uid);

  // Ask for notification permission only once a real account is in place.
  if (!kIsWeb) unawaited(Push.init());

  // Lifetime totals and badges are derived from history. Once per day is
  // enough; run it in the background so the gate never waits on a history scan.
  // `totalPoints == 0` forces one rescan after shipping the badge rules: a
  // profile scanned before its first check-in looks "fresh" but has no badge.
  final neverCounted = profile.totalPoints == 0 && profile.daysTouched == 0;
  if (profile.rewardsDirty ||
      neverCounted ||
      profile.statsDay != Dates.iso(Dates.today())) {
    unawaited(() async {
      try {
        await repo.refreshRewards(user.uid);
      } catch (error) {
        debugPrint('reward refresh failed: $error');
      }
    }());
  }

  // Re-arm the daily reminder on every launch. Android drops scheduled alarms
  // when the phone reboots or the app is updated, and the setting lives in the
  // profile, so launch is the reliable moment to reconcile the two.
  if (kIsWeb) return;
  if (profile.remindersOn) {
    await Reminders.schedule(profile.reminderMinutes);
  } else {
    await Reminders.cancel();
  }
});

final profileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return Stream<UserProfile?>.value(null);
  return ref.watch(userRepositoryProvider).watch(uid);
});

final myGroupsProvider = StreamProvider<List<Group>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return Stream<List<Group>>.value(const []);
  return ref.watch(groupRepositoryProvider).watchMine(uid);
});

final challengesProvider = StreamProvider.family<List<Challenge>, String>(
  (ref, groupId) => ref.watch(challengeRepositoryProvider).watch(groupId),
);

final materialsProvider = StreamProvider.family<List<StudyMaterial>, String>(
  (ref, groupId) => ref.watch(materialRepositoryProvider).watch(groupId),
);

/// Every tick in the group. The set is small (one document per member and
/// material), so both the materials page and the weekly board read it once.
final materialEntriesProvider =
    StreamProvider.family<List<MaterialEntry>, String>(
      (ref, groupId) =>
          ref.watch(materialRepositoryProvider).watchEntries(groupId),
    );

/// Today's counts for one challenge, keyed by member uid.
final challengeDayProvider =
    StreamProvider.family<
      Map<String, int>,
      ({String groupId, String challengeId, String date})
    >(
      (ref, arg) => ref
          .watch(challengeRepositoryProvider)
          .watchDay(arg.groupId, arg.challengeId, arg.date),
    );

/// Every challenge entry inside one week, for the leaderboard bonus.
final challengeWeekProvider =
    StreamProvider.family<
      List<({String uid, String date, int count, int weight})>,
      ({String groupId, String challengeId, int weekStart})
    >(
      (ref, arg) => ref
          .watch(challengeRepositoryProvider)
          .watchWeek(arg.groupId, arg.challengeId, arg.weekStart),
    );

final membersProvider = StreamProvider.family<List<Member>, String>(
  (ref, groupId) => ref.watch(groupRepositoryProvider).watchMembers(groupId),
);

final scoresProvider =
    StreamProvider.family<
      Map<String, WeekScore>,
      ({String groupId, int weekStart})
    >(
      (ref, arg) => ref
          .watch(groupRepositoryProvider)
          .watchWeekScores(arg.groupId, arg.weekStart),
    );

/// The local calendar date, re-emitted at midnight so an app left open
/// overnight moves to the new day without a restart.
class TodayNotifier extends Notifier<int> {
  Timer? _timer;

  @override
  int build() {
    _schedule();
    ref.onDispose(() => _timer?.cancel());
    return Dates.today();
  }

  void _schedule() {
    _timer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        state = Dates.today();
        _schedule();
      },
    );
  }

  void refresh() => state = Dates.today();
}

final todayProvider = NotifierProvider<TodayNotifier, int>(TodayNotifier.new);

/// Re-emits every minute so time-windowed things (challenges) open and close
/// while the app is in the foreground.
class MinuteNotifier extends Notifier<int> {
  Timer? _timer;

  @override
  int build() {
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      state = state + 1;
    });
    ref.onDispose(() => _timer?.cancel());
    return 0;
  }
}

final minuteTickProvider = NotifierProvider<MinuteNotifier, int>(
  MinuteNotifier.new,
);

/// Which bottom tab is showing. Extracted so the challenge dock on اليوم can
/// switch to the challenges tab instead of pushing a second copy of the page.
class TabIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final tabIndexProvider = NotifierProvider<TabIndexNotifier, int>(
  TabIndexNotifier.new,
);

/// A challenge that is open right now, with the group that owns it.
class ActiveChallenge {
  const ActiveChallenge({required this.group, required this.challenge});

  final Group group;
  final Challenge challenge;
}

final activeChallengesProvider = Provider<List<ActiveChallenge>>((ref) {
  ref.watch(minuteTickProvider);
  final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
  final now = DateTime.now();
  final day = Dates.of(now);
  final minutes = now.hour * 60 + now.minute;

  final active = <ActiveChallenge>[];
  for (final group in groups) {
    if (!group.challengesEnabled) continue;
    final list =
        ref.watch(challengesProvider(group.id)).asData?.value ??
        const <Challenge>[];
    for (final challenge in list) {
      if (challenge.isOpenAt(day, minutes)) {
        active.add(ActiveChallenge(group: group, challenge: challenge));
      }
    }
  }
  active.sort((a, b) {
    final left = a.challenge.secondsLeftAt(now) ?? 1 << 30;
    final right = b.challenge.secondsLeftAt(now) ?? 1 << 30;
    return left.compareTo(right);
  });
  return active;
});

/// Check-ins for a rolling window wide enough to contain every group's current
/// week, whatever day each group starts on.
final windowProvider = StreamProvider<Map<int, Set<String>>>((ref) {
  final uid = ref.watch(uidProvider);
  final today = ref.watch(todayProvider);
  if (uid == null) return Stream<Map<int, Set<String>>>.value(const {});
  return ref
      .watch(checkinRepositoryProvider)
      .watchWindow(uid, from: today - 13, to: today);
});

/// Today's habits from every group, deduplicated by habit key.
final mergedHabitsProvider = Provider<List<MergedHabit>>((ref) {
  final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
  final today = ref.watch(todayProvider);
  return mergeHabits(
    habitsByGroup: {for (final group in groups) group.id: group.habitList},
    day: today,
  );
});

/// Everything the Today screen needs, already consistent with each other.
class TodayView {
  const TodayView({
    required this.day,
    required this.groups,
    required this.habits,
    required this.window,
    required this.profile,
    required this.canBackfill,
  });

  final int day;
  final List<Group> groups;
  final List<MergedHabit> habits;
  final Map<int, Set<String>> window;
  final UserProfile profile;
  final bool canBackfill;

  Set<String> checkedOn(int day) => window[day] ?? const <String>{};

  /// Points earned this week, summed across groups exactly as the leaderboard
  /// would show them.
  int get weekPoints {
    var total = 0;
    for (final group in groups) {
      final weekStart = Dates.weekStart(day, group.startDayOn(day));
      total += computeWeekScore(
        habits: group.habits.values,
        checkinsByDay: {
          for (var d = weekStart; d <= weekStart + 6; d++)
            if (window[d]?.isNotEmpty ?? false) d: window[d]!,
        },
        weekStart: weekStart,
        joinedDay: profile.joinedDay(group.id),
      ).total;
    }
    return total;
  }

  int get checkedToday => checkedOn(day).length;
}

final todayViewProvider = Provider<AsyncValue<TodayView>>((ref) {
  final groupsAsync = ref.watch(myGroupsProvider);
  final windowAsync = ref.watch(windowProvider);
  final profileAsync = ref.watch(profileProvider);
  final today = ref.watch(todayProvider);

  if (groupsAsync.isLoading ||
      windowAsync.isLoading ||
      profileAsync.isLoading) {
    return const AsyncValue.loading();
  }
  if (groupsAsync.hasError) {
    return AsyncValue.error(
      groupsAsync.error!,
      groupsAsync.stackTrace ?? StackTrace.empty,
    );
  }
  if (windowAsync.hasError) {
    return AsyncValue.error(
      windowAsync.error!,
      windowAsync.stackTrace ?? StackTrace.empty,
    );
  }
  final profile = profileAsync.asData?.value;

  final groups = groupsAsync.asData?.value ?? const <Group>[];
  final yesterday = today - 1;
  final canBackfill =
      groups.isNotEmpty &&
      groups.every(
        (group) =>
            Dates.weekStart(yesterday, group.startDayOn(yesterday)) ==
            Dates.weekStart(today, group.startDayOn(today)),
      );

  return AsyncValue.data(
    TodayView(
      day: today,
      groups: groups,
      habits: ref.watch(mergedHabitsProvider),
      window: windowAsync.asData?.value ?? const {},
      profile: profile ?? const UserProfile(uid: ''),
      canBackfill: canBackfill,
    ),
  );
});
