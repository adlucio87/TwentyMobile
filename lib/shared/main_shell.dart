import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/di/navigation_prefs_provider.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/core/utils/responsive.dart';
import 'package:pocketcrm/shared/customize_nav_sheet.dart';

class MainShell extends ConsumerWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isDemo = ref.watch(isDemoModeProvider).valueOrNull ?? false;
    final isTablet = Responsive.isTablet(context);

    final pinnedIds = ref.watch(navigationPrefsProvider);
    final metadata = ref.watch(workspaceMetadataProvider).valueOrNull ?? const [];

    final pinnedTabs = pinnedIds
        .map((id) => resolveNavTabItem(id, l10n, metadata))
        .toList();

    final allTabs = <NavTabItem>[
      NavTabItem(
        id: 'home',
        route: '/home',
        label: l10n.navHome,
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      ...pinnedTabs,
      NavTabItem(
        id: 'more',
        route: '/objects',
        label: l10n.navMore,
        icon: Icons.apps_outlined,
        selectedIcon: Icons.apps_rounded,
      ),
    ];

    final selectedIndex = _calculateSelectedIndex(context, allTabs);

    final demoBanner = isDemo
        ? Container(
            height: 28,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              border: Border(
                bottom: BorderSide(
                  color: Colors.amber.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
            ),
            child: Center(
              child: Text(
                l10n.demoBanner,
                style: TextStyle(
                  fontSize: 11,
                  color: theme.brightness == Brightness.dark
                      ? Colors.amber.shade300
                      : Colors.amber.shade900,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        : null;

    // ── Tablet layout: NavigationRail on the left ──
    if (isTablet) {
      return Scaffold(
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              ?demoBanner,
              Expanded(
                child: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: selectedIndex,
                      onDestinationSelected: (int index) =>
                          _onItemTapped(index, allTabs, context),
                      labelType: NavigationRailLabelType.all,
                      trailing: Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: IconButton(
                              icon: const Icon(Icons.tune_rounded, size: 20),
                              tooltip: l10n.customizeNav,
                              onPressed: () => CustomizeNavSheet.show(context),
                            ),
                          ),
                        ),
                      ),
                      destinations: allTabs
                          .map(
                            (t) => NavigationRailDestination(
                              icon: Icon(t.icon),
                              selectedIcon: Icon(t.selectedIcon),
                              label: Text(t.label),
                            ),
                          )
                          .toList(),
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(child: Scaffold(body: child)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ── Phone layout: Twenty-style crisp hairline Bottom NavigationBar ──
    return Scaffold(
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            ?demoBanner,
            Expanded(child: Scaffold(body: child)),
          ],
        ),
      ),
      bottomNavigationBar: GestureDetector(
        onLongPress: () {
          HapticFeedback.mediumImpact();
          CustomizeNavSheet.show(context);
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              top: BorderSide(color: theme.dividerColor, width: 1),
            ),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (int index) =>
                _onItemTapped(index, allTabs, context),
            destinations: allTabs
                .map(
                  (t) => NavigationDestination(
                    icon: Icon(t.icon),
                    selectedIcon: Icon(t.selectedIcon),
                    label: t.label,
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  int _calculateSelectedIndex(BuildContext context, List<NavTabItem> tabs) {
    final String location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/home')) return 0;

    // Match pinned shortcuts first (handles both standard routes like /contacts
    // and pinned custom object routes like /objects/project!)
    for (var i = 1; i < tabs.length - 1; i++) {
      final route = tabs[i].route;
      if (location == route || location.startsWith('$route/')) {
        return i;
      }
    }

    // Anything else inside /objects, /settings, or an unpinned standard route
    // highlights the final "More" hub tab.
    return tabs.length - 1;
  }

  void _onItemTapped(int index, List<NavTabItem> tabs, BuildContext context) {
    if (index < 0 || index >= tabs.length) return;
    HapticFeedback.selectionClick();
    context.go(tabs[index].route);
  }
}
