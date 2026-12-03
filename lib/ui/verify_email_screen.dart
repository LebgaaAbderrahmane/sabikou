import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/strings.dart';
import '../data/providers.dart';
import '../services/push.dart';
import 'widgets.dart';

/// Only reachable when an account exists with an unverified address.
///
/// Google sign-ins arrive already verified, so this is the safety net for any
/// other path — it never blocks a normal Google account.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      if (mounted) showSnack(context, S.verifySent);
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      ref.invalidate(authUserProvider);
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && !user.emailVerified && mounted) {
        showSnack(context, S.verifyNotYet);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Icon(
                Icons.mark_email_unread_outlined,
                size: 44,
                color: scheme.primary,
              ),
              const SizedBox(height: 18),
              Text(
                S.verifyTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(S.verifyBody, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 8),
              Text(
                widget.email,
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _send,
                child: const Text(S.verifySend),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _busy ? null : _check,
                child: const Text(S.verifyCheck),
              ),
              const Spacer(),
              Center(
                child: TextButton(
                  onPressed: () async {
                    await Push.unregister();
                    await FirebaseAuth.instance.signOut();
                  },
                  child: const Text(S.logout),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
