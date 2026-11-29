import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/generated/app_localizations.dart';

/// Bottom navigation with three tabs: Home, Learn, Settings.
/// Kept to three so navigation stays simple.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        height: 72,
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          // Tapping the current tab again returns to its first screen.
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined, size: 30),
            selectedIcon: const Icon(Icons.home, size: 30),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.school_outlined, size: 30),
            selectedIcon: const Icon(Icons.school, size: 30),
            label: l10n.navLearn,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined, size: 30),
            selectedIcon: const Icon(Icons.settings, size: 30),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
