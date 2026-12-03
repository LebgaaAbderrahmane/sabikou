import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../domain/habit.dart';
import '../domain/quotes.dart';
import '../domain/weight.dart';

/// Full editor for a habit: name, an optional detail line, how often it counts
/// and when in the day it belongs.
///
/// Used both when creating a custom habit and when editing any habit of a
/// group, so the two can never drift apart.
Future<HabitConfig?> showHabitEditor(
  BuildContext context, {
  HabitConfig? initial,
  int customCount = 0,
}) {
  return showModalBottomSheet<HabitConfig>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        _HabitEditorSheet(initial: initial, customCount: customCount),
  );
}

class _HabitEditorSheet extends StatefulWidget {
  const _HabitEditorSheet({this.initial, this.customCount = 0});

  final HabitConfig? initial;
  final int customCount;

  @override
  State<_HabitEditorSheet> createState() => _HabitEditorSheetState();
}

class _HabitEditorSheetState extends State<_HabitEditorSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial?.nameAr ?? '',
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.initial?.note ?? '',
  );
  late HabitFrequency _frequency =
      widget.initial?.frequency ?? HabitFrequency.daily;
  late final Set<int> _weekdays = {...?widget.initial?.weekdays};
  late DaySlot _slot = widget.initial?.slot ?? DaySlot.anytime;
  late int _weight = widget.initial?.weight ?? 1;
  late int? _remindMinutes = widget.initial?.remindMinutes;
  late final TextEditingController _message = TextEditingController(
    text: widget.initial?.remindMessage ?? '',
  );
  late final TextEditingController _quote = TextEditingController(
    text: widget.initial?.remindQuoteText.isNotEmpty == true
        ? widget.initial!.remindQuoteText
        : (quoteById(widget.initial?.remindQuoteId)?.text ?? ''),
  );
  late bool _qiyamEnabled = widget.initial?.qiyamCallEnabled ?? false;
  late int _qiyamMinutes = widget.initial?.qiyamMinutes ?? 4 * 60;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _message.dispose();
    _quote.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;

    final base =
        widget.initial ??
        HabitConfig(
          key: 'c_${DateTime.now().microsecondsSinceEpoch}',
          nameAr: name,
          isCustom: true,
          order: 100 + widget.customCount,
        );

    Navigator.pop(
      context,
      base.copyWith(
        nameAr: name,
        note: _note.text.trim(),
        frequency: _frequency,
        weekdays: _weekdays,
        slot: _slot,
        weight: _weight,
        remindMinutes: _remindMinutes,
        clearReminder: _remindMinutes == null,
        remindMessage: _message.text.trim(),
        remindQuoteId: '',
        remindQuoteText: _quote.text.trim(),
        qiyamCallEnabled: _qiyamEnabled,
        qiyamMinutes: _qiyamMinutes,
      ),
    );
  }

  String _clock(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    final suffix = hour < 12 ? 'ص' : 'م';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
  }

  Future<void> _pickReminderTime() async {
    final current = _remindMinutes ?? 8 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    setState(() => _remindMinutes = picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.initial == null;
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
          Text(
            isNew ? S.newHabit : S.edit,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autofocus: isNew,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: S.habitName,
              hintText: S.customHabitHint,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 120,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: S.habitNote,
              hintText: S.habitNoteHint,
              counterText: '',
            ),
          ),
          const SizedBox(height: 20),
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
            if (_weekdays.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  S.pickOneDay,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
          ],
          if (_frequency == HabitFrequency.weekly)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                S.weeklyHint,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          const SizedBox(height: 20),
          DropdownButtonFormField<int>(
            initialValue: _weight,
            decoration: const InputDecoration(
              labelText: S.weight,
              helperText: S.weightHint,
            ),
            items: [
              for (var weight = minWeight; weight <= maxWeight; weight++)
                DropdownMenuItem(
                  value: weight,
                  child: Text(S.weightPoints(weight)),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _weight = value);
            },
          ),
          const SizedBox(height: 20),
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
          if (widget.initial?.key == 'qiyam') ...[
            const Divider(height: 32),
            Text(
              S.qiyamSection,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(S.qiyamEnable),
              subtitle: Text(
                S.qiyamEnableSub,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              value: _qiyamEnabled,
              onChanged: (value) => setState(() => _qiyamEnabled = value),
            ),
            if (_qiyamEnabled)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(S.qiyamTime),
                trailing: Text(
                  _clock(_qiyamMinutes),
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: _qiyamMinutes ~/ 60,
                      minute: _qiyamMinutes % 60,
                    ),
                  );
                  if (picked == null) return;
                  setState(() {
                    _qiyamMinutes = picked.hour * 60 + picked.minute;
                  });
                },
              ),
          ],
          const Divider(height: 32),
          Text(
            S.reminderSection,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(S.reminderEnable),
            subtitle: Text(
              S.reminderGroupNote,
              style: Theme.of(context).textTheme.labelSmall,
            ),
            value: _remindMinutes != null,
            onChanged: (value) => setState(
              () => _remindMinutes = value ? (_remindMinutes ?? 8 * 60) : null,
            ),
          ),
          if (_remindMinutes != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(S.reminderTime),
              trailing: Text(
                _clock(_remindMinutes!),
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              onTap: _pickReminderTime,
            ),
            TextField(
              controller: _message,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: S.reminderMessage,
                hintText: S.reminderMessageHint,
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _quote,
              maxLines: 3,
              minLines: 1,
              maxLength: 200,
              textAlign: TextAlign.right,
              decoration: const InputDecoration(
                labelText: S.reminderQuote,
                hintText: S.reminderQuoteHint,
                counterText: '',
                alignLabelWithHint: true,
              ),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _name.text.trim().isEmpty ? null : _save,
              child: Text(isNew ? S.add : S.save),
            ),
          ),
        ],
      ),
    );
  }
}
