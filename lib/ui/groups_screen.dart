import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../data/providers.dart';
import '../domain/entities.dart';
import '../domain/scoring.dart';
import 'create_group_screen.dart';
import 'group_screen.dart';
import 'join_group_screen.dart';
import 'widgets.dart';

class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(myGroupsProvider);
    ref.invalidate(windowProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsAsync = ref.watch(myGroupsProvider);
    final window = ref.watch(windowProvider).asData?.value ?? const {};
    final profile = ref.watch(profileProvider).asData?.value;
    final today = ref.watch(todayProvider);

    return Scaffold(
      appBar: AppBar(title: const Text(S.groups)),
      body: groupsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            AsyncErrorView(error: error, onRetry: () => _refresh(ref)),
        data: (groups) {
          if (groups.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                EmptyCard(
                  icon: Icons.groups_outlined,
                  title: S.noGroupsTitle,
                  body: S.noGroupsSub,
                  actions: [
                    FilledButton(
                      onPressed: () => _open(
                        context,
                        const CreateGroupScreen(),
                      ),
                      child: const Text(S.createGroup),
                    ),
                    OutlinedButton(
                      onPressed: () =>
                          _open(context, const JoinGroupScreen()),
                      child: const Text(S.joinGroup),
                    ),
                  ],
                ),
              ],
            );
          }

          return RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () =>
                            _open(context, const JoinGroupScreen()),
                        icon: const Icon(Icons.group_add_rounded, size: 18),
                        label: const Text(S.joinGroup),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _open(context, const CreateGroupScreen()),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(S.create),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final group in groups) ...[
                  const SizedBox(height: 12),
                  _GroupCard(
                    group: group,
                    window: window,
                    profile: profile,
                    today: today,
                    onTap: () => _open(
                      context,
                      GroupScreen(groupId: group.id),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.window,
    required this.profile,
    required this.today,
    required this.onTap,
  });

  final Group group;
  final Map<int, Set<String>> window;
  final UserProfile? profile;
  final int today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weekStart = Dates.weekStart(today, group.startDayOn(today));
    final joinedDay = profile?.joinedDay(group.id);

    final score = computeWeekScore(
      habits: group.habits.values,
      checkinsByDay: {
        for (var d = weekStart; d <= weekStart + 6; d++)
          if (window[d]?.isNotEmpty ?? false) d: window[d]!,
      },
      weekStart: weekStart,
      joinedDay: joinedDay,
    );
    final max = score.max > 0
        ? score.max
        : weekMaxFor(group.habits.values, weekStart, joinedDay);
    final ratio = max == 0 ? 0.0 : score.total / max;

    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label:
          '${group.name}، ${S.membersLabel(group.memberIds.length)}، '
          '${score.total} ${S.ofMax} $max ${S.pointsUnit}',
      child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      group.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    S.membersLabel(group.memberIds.length),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: scheme.onSurface.withValues(alpha: 0.35),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${score.total}',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                      height: 1,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      '${S.ofMax} $max ${S.pointsUnit}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${S.weekOf} ${Dates.short(weekStart)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: scheme.primary.withValues(alpha: 0.1),
                  color: scheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
