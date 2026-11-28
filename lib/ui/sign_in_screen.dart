import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_config.dart';
import '../core/strings.dart';
import '../data/providers.dart';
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

class _SignInScreenState extends ConsumerState<SignInScreen>
    with SingleTickerProviderStateMixin {
  bool _busy = false;

  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  /// The mark starts where the splash left it — the middle of the screen — and
  /// rises to its resting place above the copy.
  late final Animation<double> _markRise = CurvedAnimation(
    parent: _entry,
    curve: const Interval(0, 0.62, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _copyFade = CurvedAnimation(
    parent: _entry,
    curve: const Interval(0.38, 1, curve: Curves.easeOut),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entry.value = 1;
    } else if (!_entry.isAnimating && _entry.value == 0) {
      _entry.forward();
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() => _busy = true);
    try {
      await GoogleLink.signIn();
      // The gate takes over: shell for a known account, onboarding for a new
      // one.
    } on GoogleLinkNotConfigured {
      if (mounted) showSnack(context, S.googleNotConfigured);
    } catch (error) {
      if (!mounted) return;
      final code = googleErrorCode(error);
      if (code == 'auth/popup-blocked') {
        showSnack(context, S.popupBlocked);
      } else if (code == 'auth/popup-closed-by-user' ||
          code == 'auth/cancelled-popup-request') {
        // A cancelled chooser is not a failure worth shouting about.
      } else {
        showSnack(context, '${S.googleFailed} [$code]');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final authError = ref.watch(lastAuthErrorProvider);
    final canAnimate = !MediaQuery.disableAnimationsOf(context);
    const logoSize = 96.0;
    const logoTop = 28.0;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final rise = canAnimate
                ? constraints.maxHeight / 2 - (logoTop + logoSize / 2)
                : 0.0;
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: logoTop),
                  AnimatedBuilder(
                    animation: _markRise,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, rise * (1 - _markRise.value)),
                      child: child,
                    ),
                    child: const Center(child: BrandMark(size: logoSize)),
                  ),
                  const SizedBox(height: 22),
                  FadeTransition(
                    opacity: _copyFade,
                    child: Column(
                      children: [
                        Text(
                          S.appName,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          S.tagline,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          S.welcomeSub,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: scheme.onSurface.withValues(alpha: 0.65),
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _copyFade,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.icon(
                          onPressed: _busy || !AppConfig.googleLinkEnabled
                              ? null
                              : _continue,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.account_circle_outlined,
                                  size: 20,
                                ),
                          label: const Text(S.continueWithGoogle),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          S.googleHint,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        if (authError != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              12,
                              6,
                              4,
                              6,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.error.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  size: 16,
                                  color: scheme.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${S.googleFailed} [$authError]',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: scheme.error),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => ref
                                      .read(lastAuthErrorProvider.notifier)
                                      .set(null),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: S.ok,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (!AppConfig.googleLinkEnabled)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              S.googleNotConfigured,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 12,
                                color: scheme.error,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),
                  FadeTransition(
                    opacity: _copyFade,
                    child: Text(
                      S.secureAccountNote,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
