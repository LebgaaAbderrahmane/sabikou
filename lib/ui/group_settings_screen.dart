import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../core/theme.dart';

import '../data/providers.dart';
import '../domain/catalog.dart';
import '../domain/duty.dart';
import '../domain/entities.dart';
import '../domain/habit.dart';
import 'challenges_screen.dart';
import 'habit_editor_sheet.dart';
import 'widgets.dart';

class GroupSettingsScreen extends ConsumerStatefulWidget {
  const GroupSettingsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupSettingsScreen> createState() =>
      _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends ConsumerState<GroupSettingsScreen> {
  Group? _group(List<Group> groups) {
    for (final group in groups) {
      if (group.id == widget.groupId) return group;
    }
    return null;
  }

  Future<void> _rename(Group group) async {
    final controller = TextEditingController(text: group.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.groupName),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(counterText: ''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text(S.save),
          ),
        ],
      ),
    );
    if (name == null || name.length < 2) return;
    await ref
        .read(groupRepositoryProvider)
        .updateSettings(group.id, name: name);
  }

  Future<void> _pickWeekStart(Group group) async {
    final today = Dates.today();
    final current = group.startDayOn(today);
    final choice = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text(S.weekStart),
        children: [
          for (var day = 1; day <= 7; day++)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, day),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(Dates.weekdayName(day))),
                    if (day == current)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (choice == null) return;
    await ref.read(groupRepositoryProvider).changeWeekStart(group, choice);
    if (!mounted) return;
    final nextStart = Dates.weekStart(today, group.startDayOn(today)) + 7;
    showSnack(context, '${S.weekStartNote} ${Dates.short(nextStart)}');
  }

  Future<void> _editHabit(Group group, HabitConfig habit) async {
    final updated = await showHabitEditor(context, initial: habit);
    if (updated == null) return;
    await ref.read(groupRepositoryProvider).saveHabit(group.id, updated);
  }

  Future<void> _addHabit(Group group) async {
    final live = group.liveHabits;
    if (live.length >= Group.maxHabits) {
      showSnack(context, S.habitLimit);
      return;
    }
    final picked = await showModalBottomSheet<HabitConfig>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddHabitSheet(existing: live.map((h) => h.key).toSet()),
    );
    if (picked == null) return;
    if (!mounted) return;

    if (picked.key == _AddHabitSheet.customMarker) {
      if (group.customHabitCount >= Group.maxCustomHabits) {
        showSnack(context, S.customLimit);
        return;
      }
      final created = await showHabitEditor(
        context,
        customCount: group.customHabitCount,
      );
      if (created == null) return;
      await ref.read(groupRepositoryProvider).saveHabit(group.id, created);
      return;
    }

    await ref.read(groupRepositoryProvider).saveHabit(group.id, picked);
  }

  Future<void> _removeHabit(Group group, HabitConfig habit) async {
    final ok = await confirm(
      context,
      title: S.remove,
      body: S.removeHabitConfirm,
      confirmLabel: S.remove,
    );
    if (!ok) return;
    await ref.read(groupRepositoryProvider).retireHabit(group.id, habit.key);
  }

  Future<void> _leave(Group group) async {
    final ok = await confirm(
      context,
      title: S.leaveGroup,
      body: S.leaveConfirm,
      confirmLabel: S.leaveGroup,
      danger: true,
    );
    if (!ok) return;
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    await ref.read(groupRepositoryProvider).leave(uid: uid, groupId: group.id);
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _regenerate(Group group) async {
    final ok = await confirm(
      context,
      title: S.regenerateCode,
      body: S.regenerateWarn,
      confirmLabel: S.regenerateCode,
    );
    if (!ok) return;
    await ref.read(groupRepositoryProvider).regenerateCode(group);
  }

  Future<void> _pickCaller(
    String groupId,
    String date,
    List<Member> members,
  ) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text(S.dutyAdmin),
        children: [
          for (final member in members)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, member.uid),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    AvatarCircle(
                      name: member.displayName,
                      avatar: member.avatar,
                      color: member.avatarColor,
                      size: 32,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(member.displayName)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await ref.read(dutyRepositoryProvider).setOverride(groupId, date, chosen);
  }

  Future<void> _setRole(
    Group group,
    Member member,
    bool admin,
    List<Member> members,
  ) async {
    if (!admin) {
      final admins = members.where((m) => m.isAdmin).length;
      if (admins <= 1) {
        showSnack(context, S.lastAdmin);
        return;
      }
    }
    try {
      await ref
          .read(groupRepositoryProvider)
          .setRole(groupId: group.id, uid: member.uid, admin: admin);
      if (mounted) showSnack(context, admin ? S.promoted : S.demoted);
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    }
  }

  Future<void> _removeMember(Group group, Member member) async {
    final ok = await confirm(
      context,
      title: S.removeMember,
      body: S.removeMemberConfirm,
      confirmLabel: S.remove,
      danger: true,
    );
    if (!ok) return;
    await ref
        .read(groupRepositoryProvider)
        .removeMember(groupId: group.id, uid: member.uid);
  }

  void _copyCode(Group group) {
    Clipboard.setData(ClipboardData(text: group.code));
    showSnack(context, S.codeCopied);
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
    final group = _group(groups);
    if (group == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final members =
        ref.watch(membersProvider(group.id)).asData?.value ?? const <Member>[];
    final uid = ref.watch(uidProvider);
    var isAdmin = false;
    for (final member in members) {
      if (member.uid == uid && member.isAdmin) isAdmin = true;
    }
    final isFounder = group.createdBy == uid;
    final scheme = Theme.of(context).colorScheme;
    final today = Dates.today();

    return Scaffold(
      appBar: AppBar(title: const Text(S.groupSettings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          SectionLabel(S.groupName),
          Card(
            child: ListTile(
              title: Text(group.name),
              trailing: isAdmin
                  ? const Icon(Icons.edit_outlined, size: 18)
                  : null,
              onTap: isAdmin ? () => _rename(group) : null,
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              title: const Text(S.weekStart),
              subtitle: Text(
                group.hasPendingWeekStart
                    ? '${Dates.weekdayName(group.startDayOn(today))} · '
                          '${S.weekStartNote}'
                    : Dates.weekdayName(group.startDayOn(today)),
                style: Theme.of(context).textTheme.labelSmall,
              ),
              trailing: isAdmin
                  ? const Icon(Icons.edit_outlined, size: 18)
                  : null,
              onTap: isAdmin ? () => _pickWeekStart(group) : null,
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: SwitchListTile(
              title: const Text(S.showRankings),
              subtitle: Text(
                S.showRankingsSub,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              value: group.rankingsVisible,
              onChanged: isAdmin
                  ? (value) => ref
                        .read(groupRepositoryProvider)
                        .updateSettings(group.id, rankingsVisible: value)
                  : null,
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(S.challengesEnabled),
                  subtitle: Text(
                    S.challengesEnabledSub,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  value: group.challengesEnabled,
                  onChanged: isAdmin
                      ? (value) => ref
                            .read(groupRepositoryProvider)
                            .updateSettings(group.id, challengesEnabled: value)
                      : null,
                ),
                if (group.challengesEnabled)
                  ListTile(
                    leading: const Icon(Icons.flag_outlined, size: 20),
                    title: const Text(S.challenges),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: isAdmin
                        ? () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ChallengesScreen(groupId: group.id),
                            ),
                          )
                        : null,
                  ),
              ],
            ),
          ),
          Builder(
            builder: (context) {
              final qiyam = group.habits['qiyam'];
              if (!isAdmin ||
                  qiyam == null ||
                  !qiyam.qiyamCallEnabled ||
                  qiyam.isRetired) {
                return const SizedBox.shrink();
              }
              final nightDay = nightDayFor(
                now: DateTime.now(),
                qiyamMinutes: qiyam.qiyamMinutes,
              );
              final date = Dates.iso(nightDay);
              final duty =
                  ref
                      .watch(dutyProvider((groupId: group.id, date: date)))
                      .asData
                      ?.value ??
                  const Duty();
              final callerUid = resolveCaller(
                members: members,
                nightDay: nightDay,
                duty: duty,
              );
              var callerName = '';
              for (final member in members) {
                if (member.uid == callerUid) callerName = member.displayName;
              }
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Card(
                  child: ListTile(
                    leading: const Icon(Icons.phone_in_talk_outlined, size: 20),
                    title: const Text(S.dutyAdmin),
                    subtitle: Text(
                      callerName.isEmpty ? date : '$callerName · $date',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    trailing: TextButton(
                      onPressed: () => _pickCaller(group.id, date, members),
                      child: const Text(S.edit),
                    ),
                  ),
                ),
              );
            },
          ),
          SectionLabel(
            S.habitsTitle,
            trailing: isAdmin
                ? TextButton.icon(
                    onPressed: () => _addHabit(group),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text(S.add),
                  )
                : null,
          ),
          Card(
            child: Column(
              children: [
                for (final habit in group.liveHabits)
                  ListTile(
                    title: Text(habit.nameAr),
                    subtitle: Text(
                      '${habit.frequencyLabel} · ${habit.slotLabel}'
                      '${habit.weight > 1 ? ' · ${S.weightPoints(habit.weight)}' : ''}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    onTap: isAdmin ? () => _editHabit(group, habit) : null,
                    trailing: isAdmin
                        ? IconButton(
                            tooltip: S.remove,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => _removeHabit(group, habit),
                          )
                        : null,
                  ),
                if (group.habitList.isEmpty)
                  const ListTile(title: Text(S.noHabits)),
              ],
            ),
          ),
          SectionLabel(S.memberList),
          Card(
            child: Column(
              children: [
                for (final member in members)
                  ListTile(
                    leading: AvatarCircle(
                      name: member.displayName,
                      avatar: member.avatar,
                      color: member.avatarColor,
                      size: 34,
                    ),
                    title: Row(
                      children: [
                        Flexible(child: Text(member.displayName)),
                        if (member.isAdmin) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (member.uid == group.createdBy
                                          ? AppColors.gold
                                          : scheme.primary)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              member.uid == group.createdBy
                                  ? S.founder
                                  : S.admin,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: member.uid == group.createdBy
                                    ? AppColors.gold
                                    : scheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: member.uid == uid
                        ? null
                        : isFounder
                        ? PopupMenuButton<String>(
                            tooltip: S.manageMember,
                            icon: const Icon(Icons.more_vert_rounded, size: 18),
                            onSelected: (value) {
                              if (value == 'remove') {
                                _removeMember(group, member);
                              } else {
                                _setRole(
                                  group,
                                  member,
                                  value == 'promote',
                                  members,
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              if (!member.isAdmin)
                                const PopupMenuItem(
                                  value: 'promote',
                                  child: Text(S.promoteToAdmin),
                                ),
                              if (member.isAdmin &&
                                  member.uid != group.createdBy)
                                const PopupMenuItem(
                                  value: 'demote',
                                  child: Text(S.demoteAdmin),
                                ),
                              if (member.uid != group.createdBy)
                                const PopupMenuItem(
                                  value: 'remove',
                                  child: Text(S.removeMember),
                                ),
                            ],
                          )
                        : isAdmin && member.uid != group.createdBy
                        ? IconButton(
                            tooltip: S.removeMember,
                            icon: const Icon(
                              Icons.person_remove_outlined,
                              size: 18,
                            ),
                            onPressed: () => _removeMember(group, member),
                          )
                        : null,
                  ),
                if (members.any((m) => m.isAdmin))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Text(
                      S.promoteNote,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
          SectionLabel(S.copyCode),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Column(
                children: [
                  SelectableText(
                    group.code,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 30,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => _copyCode(group),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text(S.copyCode),
                      ),
                      TextButton.icon(
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(
                            text:
                                'انضم إلى مجموعتنا «${group.name}» على سابقوا.\n'
                                'الرمز: ${group.code}',
                          ),
                        ),
                        icon: const Icon(Icons.ios_share_rounded, size: 16),
                        label: const Text(S.shareCode),
                      ),
                      if (isAdmin)
                        TextButton.icon(
                          onPressed: () => _regenerate(group),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text(S.regenerateCode),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            onPressed: () => _leave(group),
            style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text(S.leaveGroup),
          ),
        ],
      ),
    );
  }
}

class _AddHabitSheet extends StatelessWidget {
  const _AddHabitSheet({required this.existing});

  /// Returned when the admin chooses to build a habit from scratch, instead of
  /// picking one from the catalog.
  static const customMarker = '__custom__';

  final Set<String> existing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final available = catalog
        .where((habit) => !existing.contains(habit.key))
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(S.add, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: Icon(Icons.edit_note_rounded, color: scheme.primary),
              title: const Text(S.newCustomHabit),
              subtitle: Text(
                S.newCustomHabitSub,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              onTap: () {
                Navigator.pop(
                  context,
                  const HabitConfig(key: customMarker, nameAr: ''),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          for (final habit in available)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(habit.nameAr),
              subtitle: Text(
                '${habit.frequencyLabel} \u00b7 ${S.slotLabels[habit.slot.name]}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              trailing: const Icon(Icons.add_rounded, size: 18),
              onTap: () => Navigator.pop(context, habit),
            ),
          if (available.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                S.noHabits,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
