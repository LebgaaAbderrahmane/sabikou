import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_config.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../data/repositories.dart';
import '../services/google_link.dart';
import 'create_group_screen.dart';
import 'group_screen.dart';
import 'widgets.dart';

/// First run: name, then the thing most people actually need — a group code.
///
/// The order is deliberate. Nine of ten people arrive with a code from a
/// friend, so joining is the primary action and creating a group is secondary.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _nameError;
  String? _codeError;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  /// A stable colour from the name, so a new group does not start with ten
  /// identical circles. Anyone can change it later in حسابي.
  int _avatarFor(String name) {
    var sum = 0;
    for (final unit in name.codeUnits) {
      sum = (sum * 31 + unit) & 0x7fffffff;
    }
    return sum % AppColors.avatars.length;
  }

  bool _validName(String name) {
    if (name.length < 2) {
      setState(() => _nameError = S.nameTooShort);
      return false;
    }
    if (name.length > 30) {
      setState(() => _nameError = S.nameTooLong);
      return false;
    }
    return true;
  }

  String _joinFailureMessage(JoinFailure failure) {
    return switch (failure) {
      JoinFailure.invalidCode => S.invalidCode,
      JoinFailure.alreadyMember => S.alreadyMember,
      JoinFailure.groupFull => S.groupFull,
      JoinFailure.tooManyGroups => S.groupLimit,
    };
  }

  /// Joining is attempted *before* saving the name, so a bad code leaves the
  /// person on this screen with a clear error instead of dropping them into an
  /// empty shell.
  Future<void> _join() async {
    final name = _name.text.trim();
    final code = normalizeJoinCode(_code.text);
    if (!_validName(name)) return;
    if (code.length != 6) {
      setState(() => _codeError = S.invalidCode);
      return;
    }

    setState(() {
      _busy = true;
      _nameError = null;
      _codeError = null;
    });
    final navigator = Navigator.of(context);

    try {
      final uid = ref.read(uidProvider);
      if (uid == null) throw StateError('no user');
      final avatar = _avatarFor(name);
      final groupId = await ref
          .read(groupRepositoryProvider)
          .join(uid: uid, displayName: name, avatar: avatar, code: code);
      await ref
          .read(userRepositoryProvider)
          .saveIdentity(uid, displayName: name, avatar: avatar);
      // The profile stream may already have swapped this screen for the shell;
      // the captured navigator is what keeps the user on the flow they chose.
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => GroupScreen(groupId: groupId)),
      );
    } on JoinException catch (exception) {
      if (mounted) {
        setState(() => _codeError = _joinFailureMessage(exception.failure));
      }
    } catch (_) {
      if (mounted) setState(() => _codeError = S.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Recovery on a new device: sign in with Google so the person lands back on
  /// their old account instead of the anonymous one created at launch.
  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _nameError = null;
      _codeError = null;
    });
    try {
      await GoogleLink.signIn();
      // bootstrap and the profile stream take over from here.
    } on GoogleLinkNotConfigured {
      if (mounted) showSnack(context, S.googleNotConfigured);
    } catch (error) {
      debugPrint('google restore failed: $error');
      if (mounted) {
        showSnack(context, '${S.googleFailed} [${googleErrorCode(error)}]');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (!_validName(name)) return;

    setState(() {
      _busy = true;
      _nameError = null;
      _codeError = null;
    });
    final navigator = Navigator.of(context);

    try {
      final uid = ref.read(uidProvider);
      if (uid == null) throw StateError('no user');
      await ref
          .read(userRepositoryProvider)
          .saveIdentity(uid, displayName: name, avatar: _avatarFor(name));
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const CreateGroupScreen()),
      );
    } catch (_) {
      if (mounted) setState(() => _nameError = S.errorGeneric);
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
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 32),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: const BrandMark(size: 72),
            ),
            const SizedBox(height: 20),
            Text(S.appName, style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 4),
            Text(
              S.tagline,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              S.welcomeSub,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 28),

            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: S.yourName,
                hintText: S.nameHint,
                counterText: '',
                errorText: _nameError,
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 18),

            TextField(
              controller: _code,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              maxLength: 6,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 24,
                letterSpacing: 8,
                fontWeight: FontWeight.w600,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
                LengthLimitingTextInputFormatter(6),
                TextInputFormatter.withFunction(
                  (oldValue, newValue) =>
                      newValue.copyWith(text: newValue.text.toUpperCase()),
                ),
              ],
              decoration: InputDecoration(
                labelText: S.codeLabel,
                hintText: S.codeHint,
                hintStyle: const TextStyle(letterSpacing: 1, fontSize: 14),
                counterText: '',
                errorText: _codeError,
              ),
              onChanged: (_) {
                if (_codeError != null) setState(() => _codeError = null);
              },
              onSubmitted: (_) => _busy ? null : _join(),
            ),
            const SizedBox(height: 16),

            FilledButton(
              onPressed: _busy ? null : _join,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(S.joinGroup),
            ),

            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Divider(color: scheme.outline)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    S.orLabel,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                Expanded(child: Divider(color: scheme.outline)),
              ],
            ),
            const SizedBox(height: 24),

            OutlinedButton(
              onPressed: _busy ? null : _create,
              child: const Text(S.createGroup),
            ),
            if (AppConfig.googleLinkEnabled) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : _restore,
                  icon: const Icon(Icons.account_circle_outlined, size: 20),
                  label: const Text(S.continueWithGoogle),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                S.googleHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
            const SizedBox(height: 20),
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
