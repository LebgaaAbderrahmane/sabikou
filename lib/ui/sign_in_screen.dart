import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_config.dart';
import '../core/strings.dart';
import '../services/google_link.dart';
import 'widgets.dart';

/// The app now starts here: one Google account, verified by Google, and either
/// an existing account or a brand new one.
///
/// Using Google as the only door removes the anonymous-identity problem that
/// caused lost histories and duplicate members — and it gives us a verified
/// email without running our own confirmation flow.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _busy = false;

  Future<void> _continue() async {
    setState(() => _busy = true);
    try {
      await GoogleLink.signIn();
      // The gate takes over: shell for a known account, onboarding for a new
      // one.
    } on GoogleLinkNotConfigured {
      if (mounted) showSnack(context, S.googleNotConfigured);
    } catch (error) {
      if (mounted) {
        showSnack(context, '${S.googleFailed} [${googleErrorCode(error)}]');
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
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const BrandMark(size: 76),
              const SizedBox(height: 24),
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
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      _busy || !AppConfig.googleLinkEnabled ? null : _continue,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.account_circle_outlined, size: 20),
                  label: const Text(S.continueWithGoogle),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                S.googleHint,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              if (!AppConfig.googleLinkEnabled)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    S.googleNotConfigured,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 12,
                      color: scheme.error,
                    ),
                  ),
                ),
              const Spacer(),
              Center(
                child: Text(
                  S.secureAccountNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
