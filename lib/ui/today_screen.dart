import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../domain/challenge.dart';
import '../domain/duty.dart';
import '../domain/entities.dart';
import '../domain/habit.dart';
import '../domain/quotes.dart';
import '../domain/reminder_plan.dart';
import '../domain/scoring.dart';
import '../services/push_outbox.dart';
import '../services/reminders.dart';
import 'duty_card.dart';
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
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _remainingOnly = false;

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
      return;
    }
    if (on) {
      unawaited(_maybeHabitMilestone(view, day, key));
    }
  }

  /// The third member to finish a habit this week invites the rest. This only
  /// fires when the ticker is new to the habit this week (`perHabit` equals the
  /// habit's weight) and the group's board now shows at least three completers.
  /// The Worker checks
  /// the same numbers before sending and dedupes the whole week.
  Future<void> _maybeHabitMilestone(TodayView view, int day, String key) async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    final repo = ref.read(groupRepositoryProvider);
    for (final group in view.groups) {
      if (group.memberIds.length < 3) continue;
      final habit = group.habits[key];
      if (habit == null || !habit.activeOn(day)) continue;
      final weekStart = Dates.weekStart(day, group.startDayOn(day));
      try {
        final scores = await repo.fetchWeekScores(group.id, weekStart);
        final mine = scores[uid]?.perHabit[key] ?? 0;
        // perHabit is weighted: one completion this week is exactly the
        // habit's weight. Anything larger means they already contributed.
        if (mine != habit.weight) continue;
        final done = <String>{
          for (final entry in scores.entries)
            if ((entry.value.perHabit[key] ?? 0) > 0) entry.key,
        };
        if (done.length < 3) continue;
        final targets = group.memberIds
            .where((id) => !done.contains(id))
            .toList();
        if (targets.isEmpty) continue;
        await PushOutbox.habitMilestone(
          group: group,
          habitKey: key,
          weekStart: weekStart,
          targetUids: targets,
        );
      } catch (error) {
        debugPrint('habit milestone check failed: $error');
      }
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(myGroupsProvider);
    ref.invalidate(windowProvider);
    ref.read(todayProvider.notifier).refresh();
  }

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

    // Qiyam duty reminders.
    final uid = ref.read(uidProvider);
    final dutyItems = <({int id, String title, String body, DateTime when})>[];
    if (uid != null) {
      for (final group in view.groups) {
        final qiyam = group.habits['qiyam'];
        if (qiyam == null || !qiyam.qiyamCallEnabled) continue;
        final nightDay = nightDayFor(
          now: now,
          qiyamMinutes: qiyam.qiyamMinutes,
        );
        final date = Dates.iso(nightDay);
        try {
          final members = await ref.read(membersProvider(group.id).future);
          final duty = await ref.read(
            dutyProvider((groupId: group.id, date: date)).future,
          );
          final caller = resolveCaller(
            members: members,
            nightDay: nightDay,
            duty: duty,
          );
          if (caller.isEmpty) continue;
          final d = Dates.toDate(nightDay);
          final at = DateTime(
            d.year,
            d.month,
            d.day,
            (qiyam.qiyamMinutes - 30) ~/ 60,
            (qiyam.qiyamMinutes - 30) % 60,
          );
          if (!at.isAfter(now)) continue;
          var name = '';
          for (final member in members) {
            if (member.uid == caller) name = member.displayName;
          }
          dutyItems.add((
            id: 30000 + (group.id.hashCode.abs() % 20000),
            title: S.appName,
            body: caller == uid ? S.dutyMine : '${S.dutyOther} $name',
            when: at,
          ));
        } catch (_) {
          // No roster this launch; the card still shows in the app.
        }
      }
    }
    await Reminders.syncDuty(dutyItems);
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

  Future<void> _declineDuty(String groupId, String date, String uid) async {
    final ok = await confirm(
      context,
      title: S.dutyDecline,
      body: S.dutyDeclineConfirm,
      confirmLabel: S.dutyDecline,
    );
    if (!ok) return;
    try {
      await ref.read(dutyRepositoryProvider).decline(groupId, date, uid);
    } catch (error) {
      debugPrint('duty decline failed: $error');
      if (mounted) {
        final text = error.toString();
        showSnack(
          context,
          '${S.errorGeneric} [${text.length > 70 ? text.substring(0, 70) : text}]',
        );
      }
    }
  }

  /// One card per group that runs the qiyam rotation. The night the duty
  /// belongs to is the upcoming qiyam, so the card is up for the whole day.
  List<Widget> _dutyCards(TodayView view) {
    final uid = ref.read(uidProvider);
    if (uid == null) return const [];
    final now = DateTime.now();
    final cardsWidgets = <Widget>[];
    for (final group in view.groups) {
      final qiyam = group.habits['qiyam'];
      if (qiyam == null || !qiyam.qiyamCallEnabled || qiyam.isRetired) continue;
      final nightDay = nightDayFor(now: now, qiyamMinutes: qiyam.qiyamMinutes);
      final date = Dates.iso(nightDay);
      final members =
          ref.watch(membersProvider(group.id)).asData?.value ??
          const <Member>[];
      if (members.isEmpty) continue;

      final duty =
          ref
              .watch(dutyProvider((groupId: group.id, date: date)))
              .asData
              ?.value ??
          const Duty();
      final calls =
          ref
              .watch(callsProvider((groupId: group.id, date: date)))
              .asData
              ?.value ??
          const <String>{};
      final callerUid = resolveCaller(
        members: members,
        nightDay: nightDay,
        duty: duty,
      );
      if (callerUid.isEmpty) continue;

      cardsWidgets.add(
        DutyCard(
          members: members,
          callerUid: callerUid,
          called: calls,
          meUid: uid,
          qiyamMinutes: qiyam.qiyamMinutes,
          groupName: group.name,
          onMarkCalled: (target, called) => ref
              .read(dutyRepositoryProvider)
              .markCalled(group.id, date, target, called: called),
          onDecline: () => _declineDuty(group.id, date, uid),
          embedded: true,
        ),
      );
    }

    if (cardsWidgets.isEmpty) return const [];
    if (cardsWidgets.length == 1) {
      return [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(child: cardsWidgets.first),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _DutyCarousel(children: cardsWidgets),
      ),
    ];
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
          data: (view) {
            final active = ref.watch(activeChallengesProvider);
            return Stack(
              children: [
                RefreshIndicator(
                  onRefresh: _refresh,
                  child: _buildBody(
                    view,
                    bottomPadding: active.isEmpty ? 28 : 108,
                  ),
                ),
                if (active.isNotEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 12,
                    child: _ChallengeDock(
                      active: active,
                      onTap: _openChallenges,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openChallenges() {
    ref.read(tabIndexProvider.notifier).select(1);
  }

  Widget _buildBody(TodayView view, {double bottomPadding = 28}) {
    _reconcileOnce(view);
    final day = view.day - (_yesterday ? 1 : 0);
    final merged = mergeHabits(
      habitsByGroup: {
        for (final group in view.groups) group.id: group.habitList,
      },
      day: day,
    );
    final checked = view.checkedOn(day);
    final visible = merged.where((item) {
      final matches =
          _query.trim().isEmpty || item.habit.nameAr.contains(_query.trim());
      final remaining = !checked.contains(item.habit.key);
      return matches && (!_remainingOnly || remaining);
    }).toList();
    final completed = merged.where((m) => checked.contains(m.habit.key)).length;
    final groupNames = {for (final g in view.groups) g.id: g.name};
    final allDone = merged.isNotEmpty && completed == merged.length;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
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
        ..._dutyCards(view),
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
          else ...[
            const SizedBox(height: 10),
            _SearchBar(
              controller: _search,
              remainingOnly: _remainingOnly,
              onQuery: (value) => setState(() => _query = value),
              onRemaining: (value) => setState(() => _remainingOnly = value),
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: EmptyCard(
                  icon: Icons.search_off_rounded,
                  title: _remainingOnly ? S.noRemaining : S.noResults,
                ),
              )
            else
              for (final slot in DaySlot.values)
                if (visible.any((m) => m.habit.slot == slot)) ...[
                  SectionLabel(S.slotLabels[slot.name] ?? ''),
                  for (final item in visible.where((m) => m.habit.slot == slot))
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

/// Several groups' qiyam cards share one surface, paged sideways, with dots
/// showing how many there are and which one is in view.
class _DutyCarousel extends StatefulWidget {
  const _DutyCarousel({required this.children});

  final List<Widget> children;

  @override
  State<_DutyCarousel> createState() => _DutyCarouselState();
}

class _DutyCarouselState extends State<_DutyCarousel> {
  final ScrollController _scroll = ScrollController();
  int _page = 0;
  double _step = 1;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final page = (_scroll.offset / _step).round().clamp(
      0,
      widget.children.length - 1,
    );
    if (page != _page) setState(() => _page = page);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          _step = width;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 2),
              SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                physics: const PageScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < widget.children.length; i++)
                      SizedBox(width: width, child: widget.children[i]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.children.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 7 : 5,
                        height: i == _page ? 7 : 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _page
                              ? scheme.primary
                              : scheme.onSurface.withValues(alpha: 0.18),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The only trace of challenges on Today: a small floating entry point that
/// carries the nearest deadline and the person's own progress.
class _ChallengeDock extends ConsumerWidget {
  const _ChallengeDock({required this.active, required this.onTap});

  final List<ActiveChallenge> active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final first = active.first;
    final uid = ref.read(uidProvider);
    final today = Dates.today();
    final date = Dates.iso(first.challenge.occurrenceStart(today));
    final entries =
        ref
            .watch(
              challengeDayProvider((
                groupId: first.group.id,
                challengeId: first.challenge.id,
                date: date,
              )),
            )
            .asData
            ?.value ??
        const <String, int>{};
    final mine = uid == null ? 0 : (entries[uid] ?? 0);
    final seconds = first.challenge.secondsLeftAt(DateTime.now()) ?? 0;
    final done = mine >= first.challenge.target;

    final onDock = scheme.onPrimary;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: done
              ? [AppColors.gold, AppColors.gold.withValues(alpha: 0.82)]
              : [scheme.primary, scheme.primary.withValues(alpha: 0.82)],
        ),
        boxShadow: [
          BoxShadow(
            color: (done ? AppColors.gold : scheme.primary).withValues(
              alpha: 0.38,
            ),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: onDock.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    done ? Icons.verified_rounded : Icons.flag_rounded,
                    size: 18,
                    color: onDock,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        active.length == 1
                            ? first.challenge.title
                            : '${S.challenges} · ${active.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: onDock,
                        ),
                      ),
                      Text(
                        first.challenge.target > 1
                            ? '$mine ${S.ofMax} ${first.challenge.target}'
                            : done
                            ? S.challengeDone
                            : S.challengeMarkDone,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: onDock.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: onDock.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    done ? S.challengeFinished : countdownLabel(seconds),
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: done ? const Color(0xFF8A6D2F) : scheme.primary,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: onDock.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Search and one filter, sitting between the week card and the habits so the
/// list stays close to the top on a long day.
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.remainingOnly,
    required this.onQuery,
    required this.onRemaining,
  });

  final TextEditingController controller;
  final bool remainingOnly;
  final ValueChanged<String> onQuery;
  final ValueChanged<bool> onRemaining;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          onChanged: onQuery,
          textInputAction: TextInputAction.search,
          style: Theme.of(context).textTheme.bodyMedium,
          decoration: InputDecoration(
            hintText: S.searchHints,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 13,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 21,
              color: scheme.primary,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 0,
            ),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      controller.clear();
                      onQuery('');
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              label: const Text(S.filterAll),
              selected: !remainingOnly,
              onSelected: (_) => onRemaining(false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text(S.filterRemaining),
              selected: remainingOnly,
              onSelected: (_) => onRemaining(true),
            ),
          ],
        ),
      ],
    );
  }
}
