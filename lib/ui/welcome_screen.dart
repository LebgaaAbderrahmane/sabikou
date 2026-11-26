import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import 'create_group_screen.dart';
import 'join_group_screen.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final TextEditingController _name = TextEditingController();
  int _avatar = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start({required bool create}) async {
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = S.nameTooShort);
      return;
    }
    if (name.length > 30) {
      setState(() => _error = S.nameTooLong);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final uid = ref.read(uidProvider);
      if (uid == null) throw StateError('no user');
      await ref
          .read(userRepositoryProvider)
          .saveIdentity(uid, displayName: name, avatar: _avatar);
      if (!mounted) return;
      final route = MaterialPageRoute<void>(
        builder: (_) =>
            create ? const CreateGroupScreen() : const JoinGroupScreen(),
      );
      await Navigator.of(context).push(route);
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
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
          children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.check_circle_outline_rounded,
                size: 34,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 22),
            Text(S.appName, style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 6),
            Text(
              S.tagline,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              S.welcomeSub,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: S.yourName,
                hintText: S.nameHint,
                counterText: '',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 24),
            Text(S.avatar, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < AppColors.avatars.length; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: GestureDetector(
                      onTap: () => setState(() => _avatar = i),
                      child: Semantics(
                        selected: _avatar == i,
                        button: true,
                        label: '${S.avatar} ${i + 1}',
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.avatarOf(i).withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _avatar == i
                                  ? AppColors.avatarOf(i)
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: _avatar == i
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 20,
                                  color: AppColors.avatarOf(i),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 40),
            FilledButton(
              onPressed: _busy ? null : () => _start(create: true),
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(S.createGroup),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : () => _start(create: false),
              child: const Text(S.joinGroup),
            ),
            const SizedBox(height: 28),
            Text(
              S.anonymousNote,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
