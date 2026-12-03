import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/strings.dart';
import '../data/providers.dart';
import 'challenges_page.dart';
import 'groups_screen.dart';
import 'materials_page.dart';
import 'profile_screen.dart';
import 'today_screen.dart';
import 'update_prompt.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  static const _challengesTab = 1;

  /// Checking on resume matters: the app usually comes back from the background
  /// without a cold start, and an update published in between would otherwise
  /// stay invisible for days.
  static const _recheckAfter = Duration(hours: 6);
  DateTime? _lastCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (kIsWeb) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkForUpdate();
  }

  void _checkForUpdate() {
    if (kIsWeb || !mounted) return;
    final now = DateTime.now();
    final last = _lastCheck;
    if (last != null && now.difference(last) < _recheckAfter) return;
    _lastCheck = now;
    maybePromptForUpdate(context);
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(tabIndexProvider);
    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: const [
          TodayScreen(),
          ChallengesPage(),
          MaterialsPage(),
          GroupsScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) {
          if (index == _challengesTab) {
            // Reaching the tab is also the signal to stop showing the dock.
          }
          ref.read(tabIndexProvider.notifier).select(index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline_rounded),
            selectedIcon: Icon(Icons.check_circle_rounded),
            label: S.today,
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag_rounded),
            label: S.challenges,
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: S.materials,
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups_rounded),
            label: S.groups,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: S.profile,
          ),
        ],
      ),
    );
  }
}
