import 'dart:async';

import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../domain/challenge.dart';
import 'widgets.dart';

/// The challenge banner at the top of اليوم.
///
/// It ticks once a second so the countdown feels alive, but only the label
/// rebuilds — the rest of the card is static until a count changes.
class ChallengeCard extends StatefulWidget {
  const ChallengeCard({
    super.key,
    required this.challenge,
    required this.groupName,
    required this.myCount,
    required this.completedMembers,
    required this.totalMembers,
    required this.onIncrement,
    required this.onReset,
  });

  final Challenge challenge;
  final String groupName;
  final int myCount;
  final int completedMembers;
  final int totalMembers;
  final ValueChanged<int> onIncrement;
  final VoidCallback onReset;

  @override
  State<ChallengeCard> createState() => _ChallengeCardState();
}

class _ChallengeCardState extends State<ChallengeCard> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final challenge = widget.challenge;
    final done = widget.myCount >= challenge.target;
    final seconds = challenge.secondsLeftAt(DateTime.now()) ?? 0;
    final ratio = challenge.target <= 0
        ? 0.0
        : (widget.myCount / challenge.target).clamp(0.0, 1.0);

    return Card(
      color: done ? AppColors.gold.withValues(alpha: 0.10) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: done
              ? AppColors.gold.withValues(alpha: 0.55)
              : scheme.outline.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (done ? AppColors.gold : scheme.primary).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    done ? Icons.verified_rounded : Icons.flag_rounded,
                    size: 17,
                    color: done ? AppColors.gold : scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    challenge.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _Countdown(seconds: seconds, done: done),
              ],
            ),
            if (challenge.details.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                challenge.details,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.groupName,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                if (challenge.weight > 1)
                  WeightChip(weight: challenge.weight, long: true),
              ],
            ),
            if (challenge.target > 1) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  backgroundColor: (done ? AppColors.gold : scheme.primary)
                      .withValues(alpha: 0.12),
                  color: done ? AppColors.gold : scheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '${widget.myCount} من ${challenge.target}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: done ? AppColors.gold : scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (!done) ...[
                    _StepButton(
                      label: '+١',
                      onTap: () => widget.onIncrement(1),
                    ),
                    const SizedBox(width: 8),
                    _StepButton(
                      label: '+١٠',
                      onTap: () => widget.onIncrement(10),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () =>
                          widget.onIncrement(challenge.target - widget.myCount),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(S.markAllDone),
                    ),
                  ] else
                    TextButton.icon(
                      onPressed: widget.onReset,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text(S.reset),
                    ),
                ],
              ),
            ] else
              const SizedBox(height: 12),
            Row(
              children: [
                if (challenge.target <= 1 && done) ...[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.gold,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      S.challengeDone,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.gold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onReset,
                    child: const Text(S.reset),
                  ),
                ] else if (challenge.target <= 1)
                  FilledButton(
                    onPressed: () => widget.onIncrement(1),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(S.challengeMarkDone),
                  ),
                if (challenge.target <= 1 && !done) ...[
                  const Spacer(),
                  Text(
                    '${S.challengeCompletedBy} ${widget.completedMembers}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ] else if (challenge.target > 1)
                  Expanded(
                    child: Text(
                      widget.completedMembers == 0
                          ? S.challengeNobodyYet
                          : '${S.challengeCompletedBy} ${widget.completedMembers}',
                      style: Theme.of(context).textTheme.labelSmall,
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

class _StepButton extends StatelessWidget {
  const _StepButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      // Forced LTR: a leading "+" in an RTL paragraph reorders the digits.
      child: Text(label, textDirection: TextDirection.ltr),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.seconds, required this.done});

  final int seconds;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final urgent = seconds < 2 * 3600;
    final color = done
        ? AppColors.gold
        : urgent
        ? scheme.error
        : scheme.onSurface.withValues(alpha: 0.55);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            done ? S.challengeFinished : 'باقٍ ${countdownLabel(seconds)}',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
