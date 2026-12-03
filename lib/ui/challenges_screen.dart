import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/strings.dart';
import '../data/providers.dart';
import '../domain/challenge.dart';
import '../domain/entities.dart';
import '../services/push_outbox.dart';
import 'challenge_editor.dart';
import 'widgets.dart';

/// Admin space for a group's challenges. Members never see this screen — they
/// only see the challenge banner on اليوم.
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key, required this.groupId});

  final String groupId;

  Future<void> _add(BuildContext context, WidgetRef ref, Group group) async {
    final draft = await showChallengeEditor(context);
    if (draft == null) return;
    await ref.read(challengeRepositoryProvider).create(group.id, draft);
    await PushOutbox.groupEvent(
      group: group,
      type: 'challenge',
      title: group.name,
      body: '${S.challengeNew}: ${draft.title}',
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Challenge challenge,
  ) async {
    final edited = await showChallengeEditor(context, initial: challenge);
    if (edited == null) return;
    await ref.read(challengeRepositoryProvider).save(groupId, edited);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Challenge challenge,
  ) async {
    final ok = await confirm(
      context,
      title: S.delete,
      body: S.challengeDeleteConfirm,
      confirmLabel: S.delete,
      danger: true,
    );
    if (!ok) return;
    await ref.read(challengeRepositoryProvider).delete(groupId, challenge.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
    Group? group;
    for (final candidate in groups) {
      if (candidate.id == groupId) group = candidate;
    }
    final challenges =
        ref.watch(challengesProvider(groupId)).asData?.value ??
        const <Challenge>[];
    final members =
        ref.watch(membersProvider(groupId)).asData?.value ?? const <Member>[];
    final uid = ref.watch(uidProvider);
    var isAdmin = false;
    for (final member in members) {
      if (member.uid == uid && member.isAdmin) isAdmin = true;
    }
    final scheme = Theme.of(context).colorScheme;
    final currentGroup = group;

    return Scaffold(
      appBar: AppBar(title: const Text(S.challenges)),
      floatingActionButton: isAdmin && currentGroup != null
          ? FloatingActionButton.extended(
              onPressed: () => _add(context, ref, currentGroup),
              icon: const Icon(Icons.add_rounded),
              label: const Text(S.challengeNew),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (group != null && !group.challengesEnabled)
            Card(
              child: ListTile(
                leading: Icon(Icons.info_outline_rounded, color: scheme.error),
                title: const Text(S.challengesEnabled),
                subtitle: const Text(S.challengesEnabledSub),
              ),
            ),
          if (challenges.isEmpty)
            EmptyCard(
              icon: Icons.flag_outlined,
              title: S.challengeNone,
              body: isAdmin ? S.challengesEnabledSub : null,
            ),
          for (final challenge in challenges) ...[
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                title: Text(challenge.title),
                subtitle: Text(
                  '${challenge.weekdaysLabel} · ${challenge.windowLabel}'
                  '${challenge.target > 1 ? ' · ${challenge.target} مرة' : ''}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                isThreeLine: challenge.details.isNotEmpty,
                leading: Icon(
                  challenge.active ? Icons.flag_rounded : Icons.flag_outlined,
                  color: challenge.active
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: 0.35),
                ),
                trailing: isAdmin
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: S.delete,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                            ),
                            onPressed: () => _delete(context, ref, challenge),
                          ),
                        ],
                      )
                    : null,
                onTap: isAdmin ? () => _edit(context, ref, challenge) : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
