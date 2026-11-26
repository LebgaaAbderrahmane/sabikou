import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/theme.dart';

/// Cold-start splash: the mark holds still exactly where the native splash left
/// it, then the name and the verse rise in underneath.
///
/// Everything is deliberately slow and quiet — a launch beat, not a title
/// sequence. The mark never moves, so the hand-off from the Android splash is
/// invisible.
class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  late final Animation<double> _markFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.40, curve: Curves.easeOut),
  );

  late final Animation<double> _markScale = Tween<double>(
    begin: 0.94,
    end: 1,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
    ),
  );

  late final Animation<double> _textFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.32, 0.92, curve: Curves.easeOut),
  );

  late final Animation<Offset> _textRise = Tween<Offset>(
    begin: const Offset(0, 0.10),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.32, 0.98, curve: Curves.easeOutCubic),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "remove animations" switch.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final ink = scheme.onSurface;

    // Native splash renders the mark at 50% of a 256dp image; `mark_ui` has
    // 12% inner padding, so 145dp of image width matches its 128dp mark.
    const markSize = 145.0;
    const gapUnderMark = 22.0;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final centerY = constraints.maxHeight / 2;
          return Stack(
            children: [
              Positioned(
                top: centerY - markSize / 2,
                left: 0,
                right: 0,
                child: Center(
                  child: FadeTransition(
                    opacity: _markFade,
                    child: ScaleTransition(
                      scale: _markScale,
                      child: Image.asset(
                        isDark
                            ? 'assets/branding/mark_ui_dark.png'
                            : 'assets/branding/mark_ui.png',
                        width: markSize,
                        height: markSize,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: centerY + markSize / 2 + gapUnderMark,
                left: 32,
                right: 32,
                child: FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textRise,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          S.appName,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: ink,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          S.verse,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 19,
                            height: 1.9,
                            color: ink.withValues(alpha: 0.78),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          S.verseRef,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 11,
                            height: 1.5,
                            letterSpacing: 0.3,
                            color: ink.withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
