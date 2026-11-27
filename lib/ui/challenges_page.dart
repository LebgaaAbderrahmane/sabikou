import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../data/providers.dart';
import '../domain/challenge.dart';
import '../domain/entities.dart';
import 'challenge_card.dart';
import 'widgets.dart';

/// Every challenge the person can take part in, grouped by group.
///
/// Today only carries a small entry point to this page; the counting, the
/// countdown and the list of who finished all live here.
class ChallengesPage extends ConsumerWidget {
  const ChallengesPage({super.key});

  Future<void> _setCount(WidgetRef ref, ActiveChallenge item, int count) async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    await ref
        .read(challengeRepositoryProvider)
        .setCount(
          groupId: item.group.id,
          challengeId: item.challenge.id,
          uid: uid,
          date: Dates.iso(Dates.today()),
          count: count.clamp(0, item.challenge.target),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
    final active = ref.watch(activeChallengesProvider);
    final today = ref.watch(todayProvider);
    final date = Dates.iso(today);
    final uid = ref.read(uidProvider);
    final activeIds = {
      for (final item in active) '${item.group.id}/${item.challenge.id}',
    };

    final sections = <Widget>[];
    for (final group in groups) {
      if (!group.challengesEnabled) continue;
      final list =
          ref.watch(challengesProvider(group.id)).asData?.value ??
          const <Challenge>[];
      if (list.isEmpty) continue;

      final rows = <Widget>[];
      for (final challenge in list) {
        final isActive = activeIds.contains('${group.id}/${challenge.id}');
        if (isActive) {
          ActiveChallenge item = active.firstWhere(
            (a) => a.group.id == group.id && a.challenge.id == challenge.id,
          );
          final entries =
              ref
                  .watch(
                    challengeDayProvider((
                      groupId: group.id,
                      challengeId: challenge.id,
                      date: date,
                    )),
                  )
                  .asData
                  ?.value ??
              const <String, int>{};
          final mine = uid == null ? 0 : (entries[uid] ?? 0);
          final completed = entries.values
              .where((count) => count >= challenge.target)
              .length;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChallengeCard(
                challenge: challenge,
                groupName: group.name,
                myCount: mine,
                completedMembers: completed,
                totalMembers: group.memberIds.length,
                onIncrement: (delta) => _setCount(ref, item, mine + delta),
                onReset: () => _setCount(ref, item, 0),
              ),
            ),
          );
          continue;
        }

        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                leading: Icon(
                  challenge.active
                      ? Icons.schedule_rounded
                      : Icons.pause_circle_outline_rounded,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.45),
                ),
                title: Text(challenge.title),
                subtitle: Text(
                  '${challenge.weekdaysLabel} · ${challenge.windowLabel}'
                  '${challenge.target > 1 ? ' · ${challenge.target} مرة' : ''}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ),
        );
      }

      sections.addAll([SectionLabel(group.name), ...rows]);
    }

    return Scaffold(
      appBar: AppBar(title: const Text(S.challenges)),
      body: sections.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                EmptyCard(icon: Icons.flag_outlined, title: S.challengeNone),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: sections,
            ),
    );
  }
}
