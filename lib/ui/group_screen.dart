import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../domain/challenge.dart';
import '../domain/entities.dart';
import '../domain/material.dart';
import '../domain/scoring.dart';
import 'group_settings_screen.dart';
import 'widgets.dart';

class GroupScreen extends ConsumerStatefulWidget {
  const GroupScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends ConsumerState<GroupScreen> {
  int _weekOffset = 0;
  String? _expanded;

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(myGroupsProvider);
    final groups = groupsAsync.asData?.value ?? const <Group>[];

    Group? group;
    for (final candidate in groups) {
      if (candidate.id == widget.groupId) group = candidate;
    }

    if (group == null) {
      if (groupsAsync.isLoading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(S.noGroupsTitle, textAlign: TextAlign.center),
          ),
        ),
      );
    }

    final today = ref.watch(todayProvider);
    final currentWeek = Dates.weekStart(today, group.startDayOn(today));
    final weekStart = currentWeek - _weekOffset * 7;

    final members =
        ref.watch(membersProvider(group.id)).asData?.value ?? const <Member>[];
    final storedScores =
        ref
            .watch(scoresProvider((groupId: group.id, weekStart: weekStart)))
            .asData
            ?.value ??
        const <String, WeekScore>{};
    final uid = ref.watch(uidProvider);
    final materials =
        ref.watch(materialsProvider(group.id)).asData?.value ??
        const <StudyMaterial>[];
    final materialEntries =
        ref.watch(materialEntriesProvider(group.id)).asData?.value ??
        const <MaterialEntry>[];
    final weekMaterials = {
      for (final material in materials)
        if (material.weekStart == weekStart) material.id: material.weight,
    };
    final bonusByUid = <String, int>{};
    for (final entry in materialEntries) {
      final weight = weekMaterials[entry.materialId];
      if (entry.weekStart != weekStart || weight == null) continue;
      // Old ticks predate the weight field; they were worth one point.
      final points = entry.weight > 0 ? entry.weight : weight;
      bonusByUid[entry.uid] = (bonusByUid[entry.uid] ?? 0) + points;
    }

    // A challenge adds its weight once, when a member reaches the target in an
    // occurrence that starts inside this week. Multi-day windows count on
    // their first day only, so one occurrence cannot score twice.
    final challenges =
        ref.watch(challengesProvider(group.id)).asData?.value ??
        const <Challenge>[];
    for (final challenge in challenges) {
      final entries =
          ref
              .watch(
                challengeWeekProvider((
                  groupId: group.id,
                  challengeId: challenge.id,
                  weekStart: weekStart,
                )),
              )
              .asData
              ?.value ??
          const <({String uid, String date, int count, int weight})>[];
      for (final entry in entries) {
        if (entry.count < challenge.target) continue;
        final day = Dates.parseIso(entry.date);
        if (day == null || !challenge.startsOccurrenceOn(day)) continue;
        if (day < weekStart || day > weekStart + 6) continue;
        final weight = entry.weight > 0 ? entry.weight : challenge.weight;
        bonusByUid[entry.uid] = (bonusByUid[entry.uid] ?? 0) + weight;
      }
    }

    final effective = <String, WeekScore>{};
    for (final member in members) {
      final stored = storedScores[member.uid];
      final fallbackMax = weekMaxFor(group.habits.values, weekStart);
      effective[member.uid] = stored == null
          ? WeekScore(total: 0, max: fallbackMax, perHabit: const {})
          : WeekScore(
              total: stored.total,
              max: stored.max > 0 ? stored.max : fallbackMax,
              perHabit: stored.perHabit,
            );
    }

    for (final member in members) {
      final bonus = bonusByUid[member.uid] ?? 0;
      if (bonus == 0) continue;
      final base = effective[member.uid]!;
      effective[member.uid] = WeekScore(
        total: base.total + bonus,
        max: base.max,
        perHabit: base.perHabit,
      );
    }

    final List<RankedMember> ranked;
    if (group.rankingsVisible) {
      ranked = rankMembers(members, effective);
    } else {
      final ordered = [...members]
        ..sort((a, b) => a.displayName.compareTo(b.displayName));
      ranked = [
        for (final member in ordered)
          RankedMember(
            member: member,
            score: effective[member.uid] ?? WeekScore.empty,
            rank: 0,
          ),
      ];
    }

    var isAdmin = false;
    for (final member in members) {
      if (member.uid == uid && member.isAdmin) isAdmin = true;
    }

    final nobodyScored = ranked.every((item) => item.score.total == 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(group.name),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: S.settings,
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GroupSettingsScreen(groupId: group!.id),
                ),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _WeekBar(
            weekStart: weekStart,
            offset: _weekOffset,
            onOlder: () => setState(() => _weekOffset += 1),
            onNewer: () => setState(() => _weekOffset -= 1),
          ),
          SectionLabel(
            S.leaderboard,
            trailing: Text(
              memberCountLabel(ranked.length),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          if (nobodyScored && _weekOffset == 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                S.noCheckins,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          if (members.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(minHeight: 2),
            )
          else
            for (final entry in ranked) ...[
              _MemberRow(
                entry: entry,
                group: group,
                weekStart: weekStart,
                bonus: bonusByUid[entry.member.uid] ?? 0,
                isMe: entry.member.uid == uid,
                showRank: group.rankingsVisible,
                expanded: _expanded == entry.member.uid,
                onTap: () => setState(
                  () => _expanded = _expanded == entry.member.uid
                      ? null
                      : entry.member.uid,
                ),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.refresh_rounded,
                size: 15,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${S.weekStart}: ${Dates.weekdayName(group.startDayOn(today))}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String memberCountLabel(int count) => S.membersLabel(count);
}

class _WeekBar extends StatelessWidget {
  const _WeekBar({
    required this.weekStart,
    required this.offset,
    required this.onOlder,
    required this.onNewer,
  });

  final int weekStart;
  final int offset;
  final VoidCallback onOlder;
  final VoidCallback onNewer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            IconButton(
              onPressed: onOlder,
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: S.lastWeek,
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    offset == 0 ? S.thisWeek : S.weekOf,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    weekLabel(weekStart),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: offset == 0 ? null : onNewer,
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: S.thisWeek,
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.entry,
    required this.group,
    required this.weekStart,
    required this.bonus,
    required this.isMe,
    required this.showRank,
    required this.expanded,
    required this.onTap,
  });

  final RankedMember entry;
  final Group group;
  final int weekStart;
  final int bonus;
  final bool isMe;
  final bool showRank;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final member = entry.member;
    final score = entry.score;
    final badgeColor = entry.rank == 1 && showRank && score.total > 0
        ? AppColors.gold
        : scheme.onSurface.withValues(alpha: 0.45);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: showRank
                        ? Text(
                            '${entry.rank}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: badgeColor,
                            ),
                          )
                        : const SizedBox(),
                  ),
                  AvatarCircle(
                    name: member.displayName,
                    avatar: member.avatar,
                    color: member.avatarColor,
                    size: 38,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                member.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      fontWeight: isMe
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                              ),
                            ),
                            if (isMe) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  S.you,
                                  style: TextStyle(
                                    fontFamily: 'IBMPlexSansArabic',
                                    fontSize: 10,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: score.ratio,
                            minHeight: 5,
                            backgroundColor: scheme.primary.withValues(
                              alpha: 0.09,
                            ),
                            color: isMe
                                ? scheme.primary
                                : scheme.primary.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${score.total}',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        '${S.ofMax} ${score.max}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      if (bonus > 0)
                        Text(
                          '+${S.weightPoints(bonus)}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: AppColors.gold,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                    ],
                  ),
                ],
              ),
              if (expanded) ...[
                const Divider(height: 24),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.habitBreakdown,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    Text(
                      S.breakdownHint,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (score.perHabit.isEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      S.noHabitCounts,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  for (final habit in group.liveHabits)
                    Builder(
                      builder: (context) {
                        final max = habitMaxForWeek(habit, weekStart);
                        if (max == 0) return const SizedBox.shrink();
                        final count = perHabitCount(score, habit.key);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  habit.nameAr,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                              Text(
                                '$count ${S.ofMax} $max',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: count > 0
                                          ? scheme.primary
                                          : scheme.onSurface.withValues(
                                              alpha: 0.4,
                                            ),
                                    ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
