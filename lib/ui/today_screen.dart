import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../domain/habit.dart';
import '../domain/quotes.dart';
import '../domain/reminder_plan.dart';
import '../domain/scoring.dart';
import '../services/reminders.dart';
import 'challenge_card.dart';
import 'create_group_screen.dart';
import 'join_group_screen.dart';
import 'widgets.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _yesterday = false;

  /// Scores are mirrored by the client, so a change in how they are computed
  /// (or the maximum being week-wide instead of join-clamped) leaves existing
  /// documents stale until the next tick. Rewriting them once per launch keeps
  /// the board correct without waiting for a tick.
  bool _reconciled = false;

  void _reconcileOnce(TodayView view) {
    if (_reconciled || view.groups.isEmpty) return;
    _reconciled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final uid = ref.read(uidProvider);
      if (uid == null) return;
      await ref
          .read(trackerProvider)
          .sync(
            uid: uid,
            groups: view.groups,
            window: view.window,
            profile: view.profile,
          );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _armReminders(view));
  }

  /// Notifications are scheduled on the phone, so each launch re-arms both the
  /// challenges and the group's habit reminders.
  Future<void> _armReminders(TodayView view) async {
    await _armChallenges(view);
    await _armHabitReminders(view);
  }

  Future<void> _armHabitReminders(TodayView view) async {
    final items =
        <
          ({
            int id,
            String title,
            String body,
            int minutes,
            bool daily,
            List<DateTime> times,
          })
        >[];
    var budget = 12;
    final now = DateTime.now();

    for (final group in view.groups) {
      for (final habit in group.habits.values) {
        if (budget <= 0) break;
        final minutes = habit.remindMinutes;
        if (minutes == null) continue;
        final daily = habit.frequency == HabitFrequency.daily;
        final times = daily
            ? const <DateTime>[]
            : nextHabitReminders(
                minutes: minutes,
                weekdays: habit.weekdays,
                daily: false,
                now: now,
              );
        if (!daily && times.isEmpty) continue;
        items.add((
          id: 20000 + ((group.id + habit.key).hashCode.abs() % 60000),
          title: habit.nameAr,
          body: reminderBody(
            habit: habit,
            quote: quoteById(habit.remindQuoteId),
          ),
          minutes: minutes,
          daily: daily,
          times: times,
        ));
        budget--;
      }
    }
    await Reminders.syncHabitReminders(items);
  }

  /// Challenges are notified from the phone, so each launch re-arms the next
  /// occurrence of every challenge in every group that has them.
  Future<void> _armChallenges(TodayView view) async {
    final items = <({int id, String title, String body, DateTime when})>[];
    for (final group in view.groups) {
      if (!group.challengesEnabled) continue;
      try {
        final list = await ref.read(challengesProvider(group.id).future);
        for (final challenge in list) {
          final when = challenge.nextStart(DateTime.now());
          if (when == null) continue;
          items.add((
            id: 5000 + (challenge.id.hashCode.abs() % 90000),
            title: group.name,
            body: 'تحدي اليوم: ${challenge.title}',
            when: when,
          ));
        }
      } catch (_) {
        // A missing group or offline read just means no reminder this launch.
      }
    }
    await Reminders.syncChallenges(items);
  }

  Future<void> _setChallengeCount(ActiveChallenge item, int count) async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    try {
      await ref
          .read(challengeRepositoryProvider)
          .setCount(
            groupId: item.group.id,
            challengeId: item.challenge.id,
            uid: uid,
            date: Dates.iso(Dates.today()),
            count: count.clamp(0, item.challenge.target),
          );
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    }
  }

  List<Widget> _challengeCards(TodayView view) {
    final active = ref.watch(activeChallengesProvider);
    if (active.isEmpty) return const [];
    final uid = ref.read(uidProvider);
    final date = Dates.iso(view.day);

    return [
      for (final item in active)
        Builder(
          builder: (context) {
            final entries =
                ref
                    .watch(
                      challengeDayProvider((
                        groupId: item.group.id,
                        challengeId: item.challenge.id,
                        date: date,
                      )),
                    )
                    .asData
                    ?.value ??
                const <String, int>{};
            final mine = uid == null ? 0 : (entries[uid] ?? 0);
            final completed = entries.values
                .where((count) => count >= item.challenge.target)
                .length;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChallengeCard(
                challenge: item.challenge,
                groupName: item.group.name,
                myCount: mine,
                completedMembers: completed,
                totalMembers: item.group.memberIds.length,
                onIncrement: (delta) => _setChallengeCount(item, mine + delta),
                onReset: () => _setChallengeCount(item, 0),
              ),
            );
          },
        ),
    ];
  }

  Future<void> _toggle(TodayView view, int day, String key, bool on) async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    try {
      await ref
          .read(trackerProvider)
          .toggle(
            uid: uid,
            day: day,
            habitKey: key,
            on: on,
            window: view.window,
            groups: view.groups,
            profile: view.profile,
          );
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(myGroupsProvider);
    ref.invalidate(windowProvider);
    ref.read(todayProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(todayViewProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) =>
              AsyncErrorView(error: error, onRetry: _refresh),
          data: (view) =>
              RefreshIndicator(onRefresh: _refresh, child: _buildBody(view)),
        ),
      ),
    );
  }

  Widget _buildBody(TodayView view) {
    _reconcileOnce(view);
    final day = view.day - (_yesterday ? 1 : 0);
    final merged = mergeHabits(
      habitsByGroup: {
        for (final group in view.groups) group.id: group.habitList,
      },
      day: day,
    );
    final checked = view.checkedOn(day);
    final completed = merged.where((m) => checked.contains(m.habit.key)).length;
    final groupNames = {for (final g in view.groups) g.id: g.name};
    final allDone = merged.isNotEmpty && completed == merged.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                S.appName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (view.canBackfill)
              _DaySwitch(
                yesterday: _yesterday,
                onChanged: (value) => setState(() => _yesterday = value),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ..._challengeCards(view),
        if (view.groups.isEmpty)
          EmptyCard(
            icon: Icons.groups_outlined,
            title: S.noGroupsTitle,
            body: S.noGroupsSub,
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CreateGroupScreen(),
                  ),
                ),
                child: const Text(S.createGroup),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const JoinGroupScreen(),
                  ),
                ),
                child: const Text(S.joinGroup),
              ),
            ],
          )
        else ...[
          _ProgressCard(
            day: day,
            completed: completed,
            total: merged.length,
            weekPoints: view.weekPoints,
            allDone: allDone,
          ),
          if (merged.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: EmptyCard(
                icon: Icons.self_improvement_rounded,
                title: S.nothingToday,
                body: S.offlineNote,
              ),
            )
          else
            for (final slot in DaySlot.values)
              if (merged.any((m) => m.habit.slot == slot)) ...[
                SectionLabel(S.slotLabels[slot.name] ?? ''),
                for (final item in merged.where((m) => m.habit.slot == slot))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: HabitTile(
                      habit: item.habit,
                      checked: checked.contains(item.habit.key),
                      groupLabels: [
                        for (final id in item.activeGroupIds)
                          if (groupNames[id] != null) groupNames[id]!,
                      ],
                      onTap: () => _toggle(
                        view,
                        day,
                        item.habit.key,
                        !checked.contains(item.habit.key),
                      ),
                    ),
                  ),
              ],
          if (!allDone && merged.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                S.offlineNote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
        ],
      ],
    );
  }
}

class _DaySwitch extends StatelessWidget {
  const _DaySwitch({required this.yesterday, required this.onChanged});

  final bool yesterday;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: false, label: Text(S.today)),
        ButtonSegment(value: true, label: Text(S.backfillTitle)),
      ],
      selected: {yesterday},
      onSelectionChanged: (value) => onChanged(value.first),
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(
          Theme.of(context).textTheme.labelMedium,
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.day,
    required this.completed,
    required this.total,
    required this.weekPoints,
    required this.allDone,
  });

  final int day;
  final int completed;
  final int total;
  final int weekPoints;
  final bool allDone;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : completed / total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            ProgressRing(
              value: ratio,
              centerTop: '$completed',
              centerBottom: '${S.ofMax} $total',
              size: 104,
            ),
            const SizedBox(width: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Dates.full(day),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${S.weekPointsLabel}: $weekPoints ${S.pointsUnit}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (allDone) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            S.allDone,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
