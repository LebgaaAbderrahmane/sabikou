import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../data/providers.dart';
import '../domain/catalog.dart';
import '../domain/entities.dart';
import '../domain/habit.dart';
import 'group_screen.dart';
import 'habit_editor_sheet.dart';
import 'widgets.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final TextEditingController _name = TextEditingController();
  final Set<String> _selected = {...catalog.map((h) => h.key)};
  final List<HabitConfig> _customHabits = [];

  /// Catalog habits edited before the group exists. Keyed by habit key so the
  /// checkbox and the editor stay in sync.
  final Map<String, HabitConfig> _overrides = {};
  int _weekStart = DateTime.saturday;
  bool _challenges = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  HabitConfig _effective(HabitConfig habit) => _overrides[habit.key] ?? habit;

  Future<void> _editCatalogHabit(HabitConfig habit) async {
    final edited = await showHabitEditor(context, initial: _effective(habit));
    if (edited == null || !mounted) return;
    setState(() => _overrides[habit.key] = edited);
  }

  Future<void> _addCustomHabit() async {
    if (_customHabits.length >= Group.maxCustomHabits) {
      showSnack(context, S.customLimit);
      return;
    }
    final habit = await showHabitEditor(
      context,
      customCount: _customHabits.length,
    );
    if (habit == null || !mounted) return;
    setState(() => _customHabits.add(habit));
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = S.nameTooShort);
      return;
    }
    if (name.length > 40) {
      setState(() => _error = S.nameTooLong);
      return;
    }
    final habits = [
      for (final habit in catalog)
        if (_selected.contains(habit.key)) _effective(habit),
      ..._customHabits,
    ];
    if (habits.isEmpty) {
      showSnack(context, S.noHabits);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final uid = ref.read(uidProvider);
      if (uid == null) throw StateError('no user');
      final me = await ref.read(userRepositoryProvider).fetch(uid);
      final groupId = await ref
          .read(groupRepositoryProvider)
          .create(
            uid: uid,
            displayName: me.displayName,
            avatar: me.avatar,
            avatarColor: me.avatarColor,
            name: name,
            weekStartDay: _weekStart,
            habits: habits,
            challengesEnabled: _challenges,
          );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => GroupScreen(groupId: groupId)),
      );
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(S.newGroup)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: S.groupName,
                    hintText: S.groupNameHint,
                    counterText: '',
                    errorText: _error,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  S.weekStart,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _weekStart,
                  items: [
                    for (var day = 1; day <= 7; day++)
                      DropdownMenuItem(
                        value: day,
                        child: Text(Dates.weekdayName(day)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _weekStart = value);
                  },
                ),
                const SizedBox(height: 14),
                Card(
                  child: SwitchListTile(
                    title: const Text(S.challengesEnabled),
                    subtitle: Text(
                      S.challengesEnabledSub,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    value: _challenges,
                    onChanged: (value) => setState(() => _challenges = value),
                  ),
                ),
                SectionLabel(S.habitsTitle),
                Text(S.habitsSub, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      for (final habit in catalog)
                        Builder(
                          builder: (context) {
                            final current = _effective(habit);
                            final checked = _selected.contains(habit.key);
                            return ListTile(
                              onTap: () => setState(() {
                                if (checked) {
                                  _selected.remove(habit.key);
                                } else {
                                  _selected.add(habit.key);
                                }
                              }),
                              leading: Checkbox(
                                value: checked,
                                onChanged: (value) => setState(() {
                                  if (value == true) {
                                    _selected.add(habit.key);
                                  } else {
                                    _selected.remove(habit.key);
                                  }
                                }),
                              ),
                              title: Text(current.nameAr),
                              subtitle: Text(
                                '${S.slotLabels[current.slot.name]} · '
                                '${current.frequencyLabel}'
                                '${current.note.isNotEmpty ? ' · ${current.note}' : ''}',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              trailing: IconButton(
                                tooltip: S.edit,
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                onPressed: () => _editCatalogHabit(habit),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.edit_note_rounded,
                      color: scheme.primary,
                    ),
                    title: const Text(S.newCustomHabit),
                    subtitle: Text(
                      S.customHabitHint,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    trailing: const Icon(Icons.add_rounded, size: 18),
                    onTap: _addCustomHabit,
                  ),
                ),
                for (final habit in _customHabits) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      title: Text(habit.nameAr),
                      subtitle: Text(
                        [
                          habit.frequencyLabel,
                          habit.slotLabel,
                          if (habit.note.isNotEmpty) habit.note,
                        ].join(' · '),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      leading: Icon(
                        Icons.person_outline_rounded,
                        color: scheme.primary,
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () =>
                            setState(() => _customHabits.remove(habit)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Sticky: creating a group is a long form, and the action should
          // never require scrolling past twelve checkboxes to find.
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(
                top: BorderSide(color: scheme.outline.withValues(alpha: 0.7)),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _create,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          '${S.create} · ${_selected.length + _customHabits.length}',
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
