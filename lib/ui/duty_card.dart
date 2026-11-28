import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../domain/entities.dart';
import 'widgets.dart';

/// Tonight's qiyam caller: the list for the person on duty, a quiet line for
/// everyone else.
///
/// Marking is deliberately forgiving — the member is marked when the app comes
/// back to the foreground, and the snackbar offers an undo, because a cancelled
/// dialer looks the same as a finished call from here.
class DutyCard extends StatefulWidget {
  const DutyCard({
    super.key,
    required this.members,
    required this.callerUid,
    required this.called,
    required this.meUid,
    required this.qiyamMinutes,
    required this.groupName,
    required this.onMarkCalled,
    required this.onDecline,
    this.embedded = false,
  });

  final List<Member> members;
  final String callerUid;
  final Set<String> called;
  final String meUid;
  final int qiyamMinutes;
  final String groupName;
  final void Function(String uid, bool called) onMarkCalled;
  final VoidCallback onDecline;

  /// Draws without its own card surface so several groups can share one.
  final bool embedded;

  @override
  State<DutyCard> createState() => _DutyCardState();
}

class _DutyCardState extends State<DutyCard> with WidgetsBindingObserver {
  String? _pending;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final uid = _pending;
    if (uid == null) return;
    _pending = null;
    widget.onMarkCalled(uid, true);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(S.dutyCalled),
          action: SnackBarAction(
            label: S.undo,
            onPressed: () => widget.onMarkCalled(uid, false),
          ),
        ),
      );
  }

  Future<void> _call(Member member) async {
    if (member.phone.isEmpty) return;
    _pending = member.uid;
    final opened = await launchUrl(Uri(scheme: 'tel', path: member.phone));
    if (!opened) {
      _pending = null;
      if (mounted) showSnack(context, S.errorGeneric);
    }
  }

  String _clock(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    final suffix = hour < 12 ? 'ص' : 'م';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
  }

  /// The single next person to call — the only thing that matters at 4am.
  Widget _nextCall(BuildContext context, List<Member> list) {
    Member? next;
    for (final member in list) {
      if (member.phone.isEmpty) continue;
      if (widget.called.contains(member.uid)) continue;
      next = member;
      break;
    }
    if (next == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 18,
              color: AppColors.gold,
            ),
            const SizedBox(width: 6),
            Text(
              S.dutyAllCalled,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.gold),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          AvatarCircle(
            name: next.displayName,
            avatar: next.avatar,
            color: next.avatarColor,
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${S.dutyNext}: ${next.displayName}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  next.phone,
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: () => _call(next!),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text(S.dutyCall),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = widget.callerUid == widget.meUid;

    Member? caller;
    for (final member in widget.members) {
      if (member.uid == widget.callerUid) caller = member;
    }
    if (caller == null) return const SizedBox.shrink();

    final list = mine
        ? (widget.members.where((m) => m.uid != widget.meUid).toList())
        : const <Member>[];

    final body = Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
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
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.phone_in_talk_outlined,
                  size: 17,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  mine ? S.dutyMine : '${S.dutyOther} ${caller.displayName}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                _clock(widget.qiyamMinutes),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  widget.groupName,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  mine
                      ? '${widget.called.length} ${S.dutyOf} '
                            '${list.where((m) => m.phone.isNotEmpty).length}'
                      : (caller.phone.isEmpty ? S.dutyNoPhone : caller.phone),
                  textDirection: mine || caller.phone.isEmpty
                      ? null
                      : TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
          if (mine && !_expanded) ...[
            _nextCall(context, list),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _expanded = true),
                icon: const Icon(Icons.list_rounded, size: 16),
                label: const Text(S.dutyShowAll),
              ),
            ),
          ],
          if (mine && _expanded) ...[
            const SizedBox(height: 8),
            for (final member in list)
              Builder(
                builder: (context) {
                  final called = widget.called.contains(member.uid);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        AvatarCircle(
                          name: member.displayName,
                          avatar: member.avatar,
                          color: member.avatarColor,
                          size: 32,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member.displayName,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              if (member.phone.isNotEmpty)
                                Text(
                                  member.phone,
                                  textDirection: TextDirection.ltr,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                            ],
                          ),
                        ),
                        if (member.phone.isEmpty)
                          Text(
                            S.dutyNoPhone,
                            style: Theme.of(context).textTheme.labelSmall,
                          )
                        else if (called)
                          TextButton.icon(
                            onPressed: () =>
                                widget.onMarkCalled(member.uid, false),
                            icon: const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: AppColors.gold,
                            ),
                            label: const Text(S.dutyCalled),
                          )
                        else
                          IconButton.filledTonal(
                            onPressed: () => _call(member),
                            icon: const Icon(Icons.call_rounded, size: 18),
                            tooltip: S.dutyCall,
                          ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _expanded = false),
                  child: const Text(S.dutyCollapse),
                ),
                const Spacer(),
                TextButton(
                  onPressed: widget.onDecline,
                  child: const Text(S.dutyDecline),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return widget.embedded ? body : Card(child: body);
  }
}
