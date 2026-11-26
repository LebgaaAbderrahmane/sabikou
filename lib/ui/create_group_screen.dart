import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../data/providers.dart';
import '../domain/catalog.dart';
import '../domain/habit.dart';
import 'group_screen.dart';
import 'widgets.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _custom = TextEditingController();
  final Set<String> _selected = {...catalog.map((h) => h.key)};
  final List<HabitConfig> _customHabits = [];
  int _weekStart = DateTime.saturday;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _custom.dispose();
    super.dispose();
  }

  void _addCustom() {
    final text = _custom.text.trim();
    if (text.isEmpty) return;
    if (_customHabits.length >= 8) {
      showSnack(context, S.customLimit);
      return;
    }
    setState(() {
      _customHabits.add(
        HabitConfig(
          key: 'c_${DateTime.now().microsecondsSinceEpoch}',
          nameAr: text,
          slot: DaySlot.anytime,
          order: 100 + _customHabits.length,
          isCustom: true,
        ),
      );
      _custom.clear();
    });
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
        if (_selected.contains(habit.key)) habit,
      ..._customHabits,
    ];
    if (habits.isEmpty) {
      setState(() => _error = S.noHabits);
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
            name: name,
            weekStartDay: _weekStart,
            habits: habits,
          );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => GroupScreen(groupId: groupId),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _error = S.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(S.newGroup)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
          Text(S.weekStart, style: Theme.of(context).textTheme.labelMedium),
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
          SectionLabel(S.habitsTitle),
          Text(
            S.habitsSub,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                for (final habit in catalog)
                  CheckboxListTile(
                    value: _selected.contains(habit.key),
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        _selected.add(habit.key);
                      } else {
                        _selected.remove(habit.key);
                      }
                    }),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(habit.nameAr),
                    subtitle: Text(
                      '${S.slotLabels[habit.slot.name]} · ${habit.frequencyLabel}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _custom,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: S.customHabitHint,
                  ),
                  onSubmitted: (_) => _addCustom(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: _addCustom,
                icon: const Icon(Icons.add_rounded),
                tooltip: S.addCustomHabit,
              ),
            ],
          ),
          if (_customHabits.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final habit in _customHabits)
              Card(
                child: ListTile(
                  title: Text(habit.nameAr),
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
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _busy ? null : _create,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(S.create),
          ),
        ],
      ),
    );
  }
}
