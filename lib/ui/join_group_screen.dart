import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/strings.dart';
import '../data/providers.dart';
import '../data/repositories.dart';
import 'group_screen.dart';

class JoinGroupScreen extends ConsumerStatefulWidget {
  const JoinGroupScreen({super.key});

  @override
  ConsumerState<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends ConsumerState<JoinGroupScreen> {
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = normalizeJoinCode(_code.text);
    if (code.length != 6) {
      setState(() => _error = S.invalidCode);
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
          .join(
            uid: uid,
            displayName: me.displayName,
            avatar: me.avatar,
            code: code,
          );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => GroupScreen(groupId: groupId),
        ),
      );
    } on JoinException catch (exception) {
      if (!mounted) return;
      setState(() {
        _error = switch (exception.failure) {
          JoinFailure.invalidCode => S.invalidCode,
          JoinFailure.alreadyMember => S.alreadyMember,
          JoinFailure.groupFull => S.groupFull,
          JoinFailure.tooManyGroups => S.groupLimit,
        };
      });
    } catch (_) {
      if (mounted) setState(() => _error = S.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.joinByCode)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        children: [
          Text(
            S.codeLabel,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _code,
            autofocus: true,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            maxLength: 6,
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 30,
              letterSpacing: 10,
              fontWeight: FontWeight.w600,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.deny(RegExp(r'\s')),
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(
              hintText: S.codeHint,
              hintStyle: const TextStyle(letterSpacing: 2, fontSize: 15),
              counterText: '',
              errorText: _error,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _join(),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _busy ? null : _join,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(S.join),
          ),
        ],
      ),
    );
  }
}
