import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/strings.dart';
import 'core/theme.dart';
import 'data/providers.dart';
import 'ui/shell.dart';
import 'ui/sign_in_screen.dart';
import 'ui/verify_email_screen.dart';
import 'ui/splash_view.dart';
import 'ui/welcome_screen.dart';

class SabikouApp extends ConsumerWidget {
  const SabikouApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const _RootGate(),
    );
  }
}

class _RootGate extends ConsumerStatefulWidget {
  const _RootGate();

  @override
  ConsumerState<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends ConsumerState<_RootGate> {
  /// The splash is a launch beat, not a loading spinner: hold it long enough for
  /// the mark and the verse to settle, even when the profile loads instantly.
  static const _minimumSplash = Duration(milliseconds: 2100);

  bool _splashDone = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_minimumSplash, () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _content() {
    if (!_splashDone) return const SplashView(key: ValueKey('splash'));

    final boot = ref.watch(bootstrapProvider);
    if (boot.isLoading) return const SplashView(key: ValueKey('splash'));
    if (boot.hasError) {
      return _StartupError(key: const ValueKey('error'), error: boot.error!);
    }

    final auth = ref.watch(authUserProvider);
    if (auth.isLoading) return const SplashView(key: ValueKey('splash'));
    final user = auth.asData?.value;
    if (user == null) {
      return const SignInScreen(key: ValueKey('signin'));
    }

    // Google accounts arrive verified; this guards any other path. Anonymous
    // sessions have no email and are left alone so legacy users keep working.
    if (user.email != null && !user.emailVerified) {
      return VerifyEmailScreen(
        key: const ValueKey('verify'),
        email: user.email!,
      );
    }

    final profile = ref.watch(profileProvider);
    if (profile.isLoading) return const SplashView(key: ValueKey('splash'));
    if (profile.hasError) {
      return _StartupError(key: const ValueKey('error'), error: profile.error!);
    }

    final value = profile.asData?.value;
    if (value == null) return const SplashView(key: ValueKey('splash'));
    if (!value.hasName) {
      return const WelcomeScreen(key: ValueKey('onboarding'));
    }
    return const AppShell(key: ValueKey('shell'));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _content(),
    );
  }
}

class _StartupError extends ConsumerWidget {
  const _StartupError({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined, size: 44, color: scheme.error),
              const SizedBox(height: 16),
              Text(
                S.errorGeneric,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => ref.invalidate(bootstrapProvider),
                child: const Text(S.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
