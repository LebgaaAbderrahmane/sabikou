import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/dates.dart';
import '../core/strings.dart';

import '../data/providers.dart';
import '../domain/catalog.dart';
import '../domain/entities.dart';
import '../domain/habit.dart';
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
    final updated = await showModalBottomSheet<HabitConfig>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HabitEditor(habit: habit),
    );
    if (updated == null) return;
    await ref.read(groupRepositoryProvider).saveHabit(group.id, updated);
  }

  Future<void> _addHabit(Group group) async {
    final live = group.liveHabits;
    if (live.length >= Group.maxHabits) {
      showSnack(context, S.habitLimit);
      return;
    }
    final added = await showModalBottomSheet<HabitConfig>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddHabitSheet(
        existing: group.liveHabits.map((h) => h.key).toSet(),
        customCount: group.customHabitCount,
      ),
    );
    if (added == null) return;
    await ref.read(groupRepositoryProvider).saveHabit(group.id, added);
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
    await ref
        .read(groupRepositoryProvider)
        .leave(uid: uid, groupId: group.id);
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
        ref.watch(membersProvider(group.id)).asData?.value ??
        const <Member>[];
    final uid = ref.watch(uidProvider);
    var isAdmin = false;
    for (final member in members) {
      if (member.uid == uid && member.isAdmin) isAdmin = true;
    }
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
              trailing: isAdmin ? const Icon(Icons.edit_outlined, size: 18) : null,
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
              trailing: isAdmin ? const Icon(Icons.edit_outlined, size: 18) : null,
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
                      '${habit.frequencyLabel} · ${habit.slotLabel}',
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
                              color: scheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              S.admin,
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
                    trailing: isAdmin && member.uid != uid
                        ? IconButton(
                            tooltip: S.removeMember,
                            icon: const Icon(Icons.person_remove_outlined, size: 18),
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

class _HabitEditor extends StatefulWidget {
  const _HabitEditor({required this.habit});

  final HabitConfig habit;

  @override
  State<_HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<_HabitEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.habit.nameAr,
  );
  late HabitFrequency _frequency = widget.habit.frequency;
  late final Set<int> _weekdays = {...widget.habit.weekdays};
  late DaySlot _slot = widget.habit.slot;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(S.edit, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: S.habitName),
          ),
          const SizedBox(height: 18),
          Text(S.frequency, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 8),
          SegmentedButton<HabitFrequency>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: HabitFrequency.daily, label: Text(S.daily)),
              ButtonSegment(
                value: HabitFrequency.weekdays,
                label: Text(S.onDays),
              ),
              ButtonSegment(
                value: HabitFrequency.weekly,
                label: Text(S.weekly),
              ),
            ],
            selected: {_frequency},
            onSelectionChanged: (value) =>
                setState(() => _frequency = value.first),
          ),
          if (_frequency == HabitFrequency.weekdays) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(Dates.weekdayName(day)),
                    selected: _weekdays.contains(day),
                    onSelected: (value) => setState(() {
                      if (value) {
                        _weekdays.add(day);
                      } else {
                        _weekdays.remove(day);
                      }
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          DropdownButtonFormField<DaySlot>(
            initialValue: _slot,
            decoration: const InputDecoration(labelText: S.timeOfDay),
            items: [
              for (final slot in DaySlot.values)
                DropdownMenuItem(
                  value: slot,
                  child: Text(S.slotLabels[slot.name] ?? ''),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _slot = value);
            },
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(
                context,
                widget.habit.copyWith(
                  nameAr: name,
                  frequency: _frequency,
                  weekdays: _weekdays,
                  slot: _slot,
                ),
              );
            },
            child: const Text(S.save),
          ),
        ],
      ),
    );
  }
}

class _AddHabitSheet extends StatefulWidget {
  const _AddHabitSheet({required this.existing, required this.customCount});

  final Set<String> existing;
  final int customCount;

  @override
  State<_AddHabitSheet> createState() => _AddHabitSheetState();
}

class _AddHabitSheetState extends State<_AddHabitSheet> {
  final TextEditingController _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _addCustom() {
    final text = _custom.text.trim();
    if (text.isEmpty) return;
    if (widget.customCount >= Group.maxCustomHabits) return;
    Navigator.pop(
      context,
      HabitConfig(
        key: 'c_${DateTime.now().microsecondsSinceEpoch}',
        nameAr: text,
        isCustom: true,
        order: 100 + widget.customCount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = catalog
        .where((habit) => !widget.existing.contains(habit.key))
        .toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(S.add, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _custom,
                  decoration: const InputDecoration(hintText: S.customHabitHint),
                  onSubmitted: (_) => _addCustom(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: _addCustom,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final habit in available)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(habit.nameAr),
              subtitle: Text(
                '${habit.frequencyLabel} · ${S.slotLabels[habit.slot.name]}',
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
