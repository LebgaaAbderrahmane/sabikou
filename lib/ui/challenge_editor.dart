import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../domain/challenge.dart';
import '../domain/weight.dart';

/// Create or edit a challenge. Shared by the challenges screen so the two can
/// never drift apart.
Future<Challenge?> showChallengeEditor(
  BuildContext context, {
  Challenge? initial,
}) {
  return showModalBottomSheet<Challenge>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ChallengeEditor(initial: initial),
  );
}

class _ChallengeEditor extends StatefulWidget {
  const _ChallengeEditor({this.initial});

  final Challenge? initial;

  @override
  State<_ChallengeEditor> createState() => _ChallengeEditorState();
}

class _ChallengeEditorState extends State<_ChallengeEditor> {
  late final TextEditingController _title = TextEditingController(
    text: widget.initial?.title ?? '',
  );
  late final TextEditingController _details = TextEditingController(
    text: widget.initial?.details ?? '',
  );
  late final TextEditingController _target = TextEditingController(
    text: '${widget.initial?.target ?? 1}',
  );
  late Set<int> _days = {...?widget.initial?.weekdays};
  late int _start = widget.initial?.startMinutes ?? 0;
  late int _end = widget.initial?.endMinutes ?? (24 * 60);
  late bool _active = widget.initial?.active ?? true;
  late int _weight = widget.initial?.weight ?? 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_days.isEmpty) _days = {DateTime.friday};
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _target.dispose();
    super.dispose();
  }

  String _clock(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    final suffix = hour < 12 ? 'ص' : 'م';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    if (picked == null) return;
    setState(() {
      // Picking 11:59 PM means "until midnight", i.e. the whole rest of the day.
      final minutes = picked.hour == 23 && picked.minute == 59
          ? 24 * 60
          : picked.hour * 60 + picked.minute;
      if (isStart) {
        _start = minutes;
      } else {
        _end = minutes;
      }
    });
  }

  void _save() {
    final title = _title.text.trim();
    final target = int.tryParse(_target.text.trim()) ?? 0;
    if (title.isEmpty) return;
    if (target <= 0) {
      setState(() => _error = S.challengeTargetInvalid);
      return;
    }
    if (_days.isEmpty) {
      setState(() => _error = S.challengeAtLeastOneDay);
      return;
    }
    final span = challengeSpan(_days);
    if (span == null) {
      setState(() => _error = S.challengeDaysConsecutive);
      return;
    }
    if (span.start == span.end && _end <= _start) {
      setState(() => _error = S.challengeWindowInvalid);
      return;
    }

    final base = widget.initial ?? const Challenge(id: '', title: '');
    Navigator.pop(
      context,
      base.copyWith(
        title: title,
        details: _details.text.trim(),
        target: target,
        weekdays: _days,
        startMinutes: _start,
        endMinutes: _end,
        weight: _weight,
        startWeekday: span.start,
        endWeekday: span.end,
        active: _active,
      ),
    );
  }

  /// The sentence under the time pickers. It shows the real span, so a
  /// multi-day window can never be misread as a daily one.
  String _windowSummary() {
    final span = challengeSpan(_days);
    if (span == null) return S.challengeDaysConsecutive;
    if (span.start == span.end) {
      return '${Dates.weekdayName(span.start)} · ${_clock(_start)} – ${_clock(_end)}';
    }
    final startClock = _clock(_start);
    final endClock = _clock(_end);
    return '${S.fromDay} ${Dates.weekdayName(span.start)} $startClock '
        '${S.toDay} ${Dates.weekdayName(span.end)} $endClock';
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
          Text(
            widget.initial == null ? S.challengeNew : S.edit,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            autofocus: widget.initial == null,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: S.challengeTitle,
              hintText: S.challengeTitleHint,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _details,
            maxLines: 2,
            minLines: 1,
            maxLength: 160,
            decoration: const InputDecoration(
              labelText: S.challengeDetails,
              hintText: S.challengeDetailsHint,
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _target,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: S.challengeTarget),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _weight,
            decoration: const InputDecoration(
              labelText: S.weight,
              helperText: S.challengeWeightHint,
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
          const SizedBox(height: 18),
          Text(S.challengeDays, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  label: Text(Dates.weekdayName(day)),
                  selected: _days.contains(day),
                  onSelected: (value) => setState(() {
                    if (value) {
                      _days.add(day);
                    } else {
                      _days.remove(day);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            S.challengeWindow,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickTime(isStart: true),
                  child: Text(
                    challengeSpan(_days)?.start == challengeSpan(_days)?.end
                        ? _clock(_start)
                        : '${Dates.weekdayName(challengeSpan(_days)?.start ?? 1)} · ${_clock(_start)}',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickTime(isStart: false),
                  child: Text(
                    challengeSpan(_days)?.start == challengeSpan(_days)?.end
                        ? _clock(_end)
                        : '${Dates.weekdayName(challengeSpan(_days)?.end ?? 1)} · ${_clock(_end)}',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _windowSummary(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: challengeSpan(_days) == null
                  ? Theme.of(context).colorScheme.error
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(S.challengeActive),
            value: _active,
            onChanged: (value) => setState(() => _active = value),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                _error!,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _title.text.trim().isEmpty ? null : _save,
            child: Text(widget.initial == null ? S.add : S.save),
          ),
        ],
      ),
    );
  }
}
