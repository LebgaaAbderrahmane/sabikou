import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../domain/entities.dart';
import '../domain/material.dart';
import '../services/push_outbox.dart';
import 'group_picker_sheet.dart';
import 'material_editor.dart';
import 'widgets.dart';

/// The group's one-off materials: a link, a short note, and a tick when done.
class MaterialsPage extends ConsumerWidget {
  const MaterialsPage({super.key});

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    List<Group> adminGroups,
  ) async {
    if (adminGroups.isEmpty) return;
    final group = adminGroups.length == 1
        ? adminGroups.first
        : await pickGroup(context, groups: adminGroups, title: S.materialNew);
    if (group == null || !context.mounted) return;
    final draft = await showMaterialEditor(context, group: group);
    if (draft == null || !context.mounted) return;
    try {
      final createdBy = ref.read(uidProvider) ?? '';
      await ref
          .read(materialRepositoryProvider)
          .create(
            group.id,
            StudyMaterial(
              id: draft.id,
              title: draft.title,
              details: draft.details,
              url: draft.url,
              period: draft.period,
              day: draft.day,
              weekStart: draft.weekStart,
              createdBy: createdBy,
              weight: draft.weight,
            ),
          );
      if (context.mounted) {
        showSnack(context, S.materialCreated);
        await PushOutbox.groupEvent(
          group: group,
          type: 'material',
          title: group.name,
          body: '${S.materialNew}: ${draft.title}',
        );
      }
    } catch (_) {
      if (context.mounted) showSnack(context, S.errorGeneric);
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Group group,
    StudyMaterial material,
  ) async {
    final edited = await showMaterialEditor(
      context,
      group: group,
      initial: material,
    );
    if (edited == null || !context.mounted) return;
    try {
      await ref.read(materialRepositoryProvider).save(group.id, edited);
    } catch (_) {
      if (context.mounted) showSnack(context, S.errorGeneric);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Group group,
    StudyMaterial material,
  ) async {
    final ok = await confirm(
      context,
      title: S.delete,
      body: S.confirmDeleteMaterial,
      confirmLabel: S.delete,
      danger: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(materialRepositoryProvider).delete(group.id, material.id);
      if (context.mounted) showSnack(context, S.materialRemoved);
    } catch (_) {
      if (context.mounted) showSnack(context, S.errorGeneric);
    }
  }

  Future<void> _open(BuildContext context, StudyMaterial material) async {
    final uri = Uri.tryParse(material.url);
    if (uri == null) {
      showSnack(context, S.materialLinkFailed);
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) showSnack(context, S.materialLinkFailed);
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    Group group,
    StudyMaterial material,
    String uid,
    bool done,
  ) async {
    try {
      await ref
          .read(materialRepositoryProvider)
          .setDone(groupId: group.id, material: material, uid: uid, done: done);
      if (context.mounted) {
        showSnack(context, done ? S.materialDone : S.materialUndone);
      }
    } catch (_) {
      if (context.mounted) showSnack(context, S.errorGeneric);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
    final uid = ref.watch(uidProvider);
    final today = Dates.today();
    final scheme = Theme.of(context).colorScheme;

    final adminGroups = <Group>[];
    final sections = <Widget>[];

    for (final group in groups) {
      final members =
          ref.watch(membersProvider(group.id)).asData?.value ??
          const <Member>[];
      final amAdmin = members.any(
        (member) => member.uid == uid && member.isAdmin,
      );
      if (amAdmin) adminGroups.add(group);

      final materials =
          ref.watch(materialsProvider(group.id)).asData?.value ??
          const <StudyMaterial>[];
      if (materials.isEmpty) continue;
      final entries =
          ref.watch(materialEntriesProvider(group.id)).asData?.value ??
          const <MaterialEntry>[];
      final currentWeek = Dates.weekStart(today, group.startDayOn(today));

      bool isCurrent(StudyMaterial material) => material.isDaily
          ? material.day >= today
          : material.weekStart >= currentWeek;

      final current = materials.where(isCurrent).toList()
        ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
      final past = materials.where((m) => !isCurrent(m)).toList()
        ..sort((a, b) => b.sortKey.compareTo(a.sortKey));

      sections.add(SectionLabel(group.name));
      for (final material in current) {
        sections.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MaterialCard(
              material: material,
              group: group,
              members: members,
              entries: entries,
              uid: uid ?? '',
              isAdmin: amAdmin,
              today: today,
              currentWeek: currentWeek,
              onToggle: (done) =>
                  _toggle(context, ref, group, material, uid ?? '', done),
              onOpen: () => _open(context, material),
              onEdit: () => _edit(context, ref, group, material),
              onDelete: () => _delete(context, ref, group, material),
            ),
          ),
        );
      }
      if (past.isNotEmpty) {
        sections.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(
              S.materialPast,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        );
        for (final material in past.take(8)) {
          sections.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _MaterialCard(
                material: material,
                group: group,
                members: members,
                entries: entries,
                uid: uid ?? '',
                isAdmin: amAdmin,
                today: today,
                currentWeek: currentWeek,
                onToggle: (done) =>
                    _toggle(context, ref, group, material, uid ?? '', done),
                onOpen: () => _open(context, material),
                onEdit: () => _edit(context, ref, group, material),
                onDelete: () => _delete(context, ref, group, material),
              ),
            ),
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text(S.materials)),
      floatingActionButton: adminGroups.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _add(context, ref, adminGroups),
              icon: const Icon(Icons.add_rounded),
              label: const Text(S.materialNew),
            ),
      body: sections.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                EmptyCard(
                  icon: Icons.menu_book_outlined,
                  title: S.materialEmpty,
                  body: S.materialEmptySub,
                ),
                if (adminGroups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      S.materialAdminOnly,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: sections,
            ),
    );
  }
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({
    required this.material,
    required this.group,
    required this.members,
    required this.entries,
    required this.uid,
    required this.isAdmin,
    required this.today,
    required this.currentWeek,
    required this.onToggle,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final StudyMaterial material;
  final Group group;
  final List<Member> members;
  final List<MaterialEntry> entries;
  final String uid;
  final bool isAdmin;
  final int today;
  final int currentWeek;
  final ValueChanged<bool> onToggle;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final videoId = youTubeVideoId(material.url);
    final doneUids = {
      for (final entry in entries)
        if (entry.materialId == material.id) entry.uid,
    };
    final done = doneUids.contains(uid);
    final total = members.length;
    final progress = total == 0
        ? 0.0
        : (doneUids.length / total).clamp(0.0, 1.0);
    final upcoming = material.isDaily
        ? material.day > today
        : material.weekStart > currentWeek;
    final past = material.isDaily
        ? material.day < today
        : material.weekStart < currentWeek;
    // A finished week is never rewritten, so old materials stay readable but
    // cannot add points after the fact.
    final canTick = !past;

    return Card(
      color: done ? AppColors.gold.withValues(alpha: 0.08) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: done
              ? AppColors.gold.withValues(alpha: 0.55)
              : scheme.outline.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (videoId != null) ...[
              _MaterialThumbnail(videoId: videoId, onTap: onOpen),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    material.periodLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (upcoming)
                  Text(
                    S.materialUpcoming,
                    style: Theme.of(context).textTheme.labelSmall,
                  )
                else if (past)
                  Text(
                    S.materialPast,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                const Spacer(),
                if (isAdmin)
                  PopupMenuButton<String>(
                    tooltip: S.manageMember,
                    icon: const Icon(Icons.more_vert_rounded, size: 18),
                    onSelected: (value) =>
                        value == 'edit' ? onEdit() : onDelete(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text(S.edit)),
                      PopupMenuItem(value: 'delete', child: Text(S.delete)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              material.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (material.details.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                material.details,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: scheme.primary.withValues(alpha: 0.10),
                      color: AppColors.gold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${doneUids.length} ${S.ofMax} $total',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text(S.materialOpen),
                ),
                const Spacer(),
                WeightChip(weight: material.weight, long: true),
                const SizedBox(width: 8),
                if (!canTick)
                  done
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              S.materialDone,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: AppColors.gold),
                            ),
                          ],
                        )
                      : const SizedBox.shrink()
                else if (done)
                  OutlinedButton.icon(
                    onPressed: () => onToggle(false),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text(S.materialDone),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      foregroundColor: AppColors.goldDeep,
                      side: BorderSide(
                        color: AppColors.gold.withValues(alpha: 0.5),
                      ),
                    ),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: () => onToggle(true),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text(S.materialDone),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A YouTube frame that makes the material recognisable before opening it.
/// The image host is the same one YouTube itself serves; anything that fails
/// falls back to a plain play card instead of a broken image.
class _MaterialThumbnail extends StatelessWidget {
  const _MaterialThumbnail({required this.videoId, required this.onTap});

  final String videoId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => Container(
                color: scheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: Icon(
                  Icons.smart_display_outlined,
                  size: 34,
                  color: scheme.onSurface.withValues(alpha: 0.35),
                ),
              ),
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return Container(
                  color: scheme.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              },
            ),
            Center(
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}
