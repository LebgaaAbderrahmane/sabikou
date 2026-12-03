import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../domain/entities.dart';
import '../domain/material.dart';
import '../domain/weight.dart';

/// Create or edit a one-off material for [group].
Future<StudyMaterial?> showMaterialEditor(
  BuildContext context, {
  required Group group,
  StudyMaterial? initial,
}) {
  return showModalBottomSheet<StudyMaterial>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MaterialEditor(group: group, initial: initial),
  );
}

class _MaterialEditor extends StatefulWidget {
  const _MaterialEditor({required this.group, this.initial});

  final Group group;
  final StudyMaterial? initial;

  @override
  State<_MaterialEditor> createState() => _MaterialEditorState();
}

class _MaterialEditorState extends State<_MaterialEditor> {
  late final TextEditingController _title = TextEditingController(
    text: widget.initial?.title ?? '',
  );
  late final TextEditingController _details = TextEditingController(
    text: widget.initial?.details ?? '',
  );
  late final TextEditingController _url = TextEditingController(
    text: widget.initial?.url ?? '',
  );
  late MaterialPeriod _period = widget.initial?.period ?? MaterialPeriod.day;
  late int _day = widget.initial?.day ?? Dates.today();
  late int _weight = widget.initial?.weight ?? 1;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _url.dispose();
    super.dispose();
  }

  int get _weekStart => Dates.weekStart(_day, widget.group.startDayOn(_day));

  Future<void> _pickDate() async {
    final current = Dates.toDate(_day);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(current.year, current.month, current.day),
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() => _day = Dates.of(picked));
  }

  void _save() {
    final title = _title.text.trim();
    final url = _url.text.trim();
    final uri = Uri.tryParse(url);
    if (title.isEmpty) return;
    if (uri == null ||
        !uri.hasAuthority ||
        !(uri.scheme == 'http' || uri.scheme == 'https')) {
      setState(() => _error = S.materialInvalidLink);
      return;
    }
    final weekStart = _weekStart;
    Navigator.pop(
      context,
      StudyMaterial(
        id: widget.initial?.id ?? '',
        title: title,
        details: _details.text.trim(),
        url: url,
        period: _period,
        day: _period == MaterialPeriod.day ? _day : weekStart,
        weekStart: weekStart,
        createdBy: widget.initial?.createdBy ?? '',
        weight: _weight,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
            widget.initial == null ? S.materialNew : S.edit,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            autofocus: widget.initial == null,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: S.materialTitle,
              hintText: S.materialTitleHint,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _details,
            maxLines: 3,
            minLines: 1,
            maxLength: 240,
            decoration: const InputDecoration(
              labelText: S.materialDetails,
              hintText: S.materialDetailsHint,
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: S.materialLink,
              hintText: S.materialLinkHint,
              hintTextDirection: TextDirection.ltr,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 18),
          Text(
            S.materialPeriod,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<MaterialPeriod>(
            segments: const [
              ButtonSegment(
                value: MaterialPeriod.day,
                label: Text(S.materialDay),
                icon: Icon(Icons.today_rounded, size: 17),
              ),
              ButtonSegment(
                value: MaterialPeriod.week,
                label: Text(S.materialWeek),
                icon: Icon(Icons.date_range_rounded, size: 17),
              ),
            ],
            selected: {_period},
            onSelectionChanged: (value) =>
                setState(() => _period = value.first),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              _period == MaterialPeriod.day
                  ? Dates.full(_day)
                  : 'أسبوع ${Dates.range(_weekStart)}',
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  color: scheme.error,
                ),
              ),
            ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: _weight,
            decoration: const InputDecoration(
              labelText: S.weight,
              helperText: S.materialWeightHint,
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
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _title.text.trim().isEmpty ? null : _save,
            child: Text(widget.initial == null ? S.add : S.save),
          ),
        ],
      ),
    );
  }
}
