import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../domain/habit.dart';
import '../domain/scoring.dart';

/// The app mark on a light tile, as it appears in the launcher.
///
/// The tile keeps its off-white field in dark mode on purpose: the emerald
/// glyph loses too much contrast on the dark background.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F5EF),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Image.asset(
        'assets/branding/mark_ui.png',
        width: size * 0.66,
        height: size * 0.66,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

class AvatarCircle extends StatelessWidget {
  const AvatarCircle({
    super.key,
    required this.name,
    required this.avatar,
    this.color = 0,
    this.size = 36,
    this.highlight = false,
  });

  final String name;
  final int avatar;

  /// A custom ARGB colour, or zero to use the preset indexed by [avatar].
  final int color;

  final double size;
  final bool highlight;

  Color get _color => color != 0 ? Color(color) : AppColors.avatarOf(avatar);

  @override
  Widget build(BuildContext context) {
    final ink = _color;
    final letter = name.trim().isEmpty ? '؟' : name.trim().characters.first;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: highlight ? Border.all(color: AppColors.gold, width: 2) : null,
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: size * 0.42,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyCard extends StatelessWidget {
  const EmptyCard({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: scheme.primary, size: 22),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 18),
              Wrap(spacing: 10, runSpacing: 10, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.centerTop,
    required this.centerBottom,
    this.size = 116,
  });

  final double value;
  final String centerTop;
  final String centerBottom;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, animated, _) => CircularProgressIndicator(
                value: animated,
                strokeWidth: 9,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.primary.withValues(alpha: 0.12),
                color: scheme.primary,
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerTop,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                  height: 1.1,
                ),
              ),
              Text(
                centerBottom,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 12,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class GroupChips extends StatelessWidget {
  const GroupChips({super.key, required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final label in labels)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: scheme.primary,
              ),
            ),
          ),
      ],
    );
  }
}

/// A habit row. The whole row is one 56+ px tap target, and the checked state
/// carries an icon and a filled shape so colour is never the only signal.
/// A small gold pill showing how much an item is worth.
class WeightChip extends StatelessWidget {
  const WeightChip({super.key, required this.weight, this.long = false});

  final int weight;

  /// `+N نقطة` instead of the compact `×N`.
  final bool long;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        long ? '+${S.weightPoints(weight)}' : '×$weight',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.goldDeep,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class HabitTile extends StatelessWidget {
  const HabitTile({
    super.key,
    required this.habit,
    required this.checked,
    required this.groupLabels,
    required this.onTap,
    this.onLongPress,
  });

  final HabitConfig habit;
  final bool checked;
  final List<String> groupLabels;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      checked: checked,
      button: true,
      label:
          '${habit.nameAr}، ${checked ? 'تم' : 'لم يتم بعد'}'
          '${groupLabels.isEmpty ? '' : '، ${groupLabels.join('، ')}'}',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: checked ? scheme.primary : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: checked
                          ? scheme.primary
                          : scheme.onSurface.withValues(alpha: 0.25),
                      width: 1.6,
                    ),
                  ),
                  child: checked
                      ? Icon(
                          Icons.check_rounded,
                          size: 19,
                          color: scheme.onPrimary,
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        habit.nameAr,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: checked
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: checked
                              ? scheme.onSurface
                              : scheme.onSurface.withValues(alpha: 0.9),
                        ),
                      ),
                      if (habit.note.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          habit.note,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                      if (habit.frequency == HabitFrequency.weekdays &&
                          habit.weekdays.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          habit.frequencyLabel,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                      if (groupLabels.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        GroupChips(labels: groupLabels),
                      ],
                    ],
                  ),
                ),
                if (habit.weight > 1) ...[
                  const SizedBox(width: 8),
                  WeightChip(weight: habit.weight),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AsyncErrorView extends StatelessWidget {
  const AsyncErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 40,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(S.errorGeneric, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              '$error',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text(S.retry)),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = S.ok,
  bool danger = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(S.cancel),
        ),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(backgroundColor: scheme.error)
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String weekLabel(int weekStart) => Dates.range(weekStart);

/// The whole week's worth of one habit — 7 for a daily habit, 2 for a
/// Mondays-and-Thursdays one. Not reduced by a join date: the denominator says
/// what the week was worth, the score says what the person did.
int habitMaxForWeek(HabitConfig habit, int weekStart) {
  final last = weekStart + 6;
  final weight = habit.weight < 1 ? 1 : habit.weight;
  if (habit.frequency == HabitFrequency.weekly) {
    for (var d = weekStart; d <= last; d++) {
      if (habit.activeOn(d)) return weight;
    }
    return 0;
  }
  var max = 0;
  for (var d = weekStart; d <= last; d++) {
    if (habit.activeOn(d)) max += weight;
  }
  return max;
}

int weekMaxFor(Iterable<HabitConfig> habits, int weekStart) {
  var max = 0;
  for (final habit in habits) {
    max += habitMaxForWeek(habit, weekStart);
  }
  return max;
}

int perHabitCount(WeekScore score, String key) => score.perHabit[key] ?? 0;
