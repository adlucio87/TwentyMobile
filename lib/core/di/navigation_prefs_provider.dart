import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/l10n/app_localizations.dart';

/// Represents a navigation shortcut that can be pinned in the bottom bar
/// or accessed from the "More" workspace hub.
class NavTabItem {
  final String id; // e.g. 'contacts', 'companies', 'opportunities', 'tasks', 'custom:project'
  final String route;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool isCustomObject;

  const NavTabItem({
    required this.id,
    required this.route,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.isCustomObject = false,
  });
}

class NavigationPrefsNotifier extends StateNotifier<List<String>> {
  static const String prefsKey = 'pinned_nav_tabs_v1';
  static const int maxPinnedTabs = 3;
  static const List<String> defaultPinnedIds = [
    'contacts',
    'companies',
    'tasks',
  ];

  NavigationPrefsNotifier() : super(defaultPinnedIds) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final cleaned = decoded
            .whereType<String>()
            .where((s) => s.trim().isNotEmpty)
            .take(maxPinnedTabs)
            .toList();
        if (cleaned.isNotEmpty && mounted) {
          state = cleaned;
        }
      }
    } catch (_) {
      // Keep safe defaults on malformed storage
    }
  }

  Future<void> _persist(List<String> next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(next));
    } catch (_) {}
  }

  bool isPinned(String id) => state.contains(id);

  /// Toggles a shortcut in the bottom bar.
  /// Returns `false` if adding failed because [maxPinnedTabs] was reached
  /// or if removing failed because at least 1 shortcut must remain.
  Future<bool> togglePin(String id) async {
    if (state.contains(id)) {
      if (state.length <= 1) return false;
      final next = state.where((item) => item != id).toList();
      await _persist(next);
      return true;
    } else {
      if (state.length >= maxPinnedTabs) return false;
      final next = [...state, id];
      await _persist(next);
      return true;
    }
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= state.length) return;
    if (newIndex < 0 || newIndex >= state.length) return;

    final next = [...state];
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    await _persist(next);
  }

  Future<void> resetDefaults() async {
    await _persist(defaultPinnedIds);
  }
}

final navigationPrefsProvider =
    StateNotifierProvider<NavigationPrefsNotifier, List<String>>(
  (ref) => NavigationPrefsNotifier(),
);

/// Resolves a [NavTabItem] from its ID, localization and workspace metadata.
NavTabItem resolveNavTabItem(
  String id,
  AppLocalizations l10n,
  List<ObjectMetadata> metadata,
) {
  switch (id) {
    case 'contacts':
      return NavTabItem(
        id: 'contacts',
        route: '/contacts',
        label: l10n.navContacts,
        icon: Icons.people_outline,
        selectedIcon: Icons.people,
      );
    case 'companies':
      return NavTabItem(
        id: 'companies',
        route: '/companies',
        label: l10n.navCompanies,
        icon: Icons.business_outlined,
        selectedIcon: Icons.business,
      );
    case 'opportunities':
      return NavTabItem(
        id: 'opportunities',
        route: '/opportunities',
        label: l10n.navOpportunities,
        icon: Icons.monetization_on_outlined,
        selectedIcon: Icons.monetization_on,
      );
    case 'tasks':
      return NavTabItem(
        id: 'tasks',
        route: '/tasks',
        label: l10n.navTasks,
        icon: Icons.task_alt_outlined,
        selectedIcon: Icons.task_alt,
      );
    default:
      final objectName =
          id.startsWith('custom:') ? id.substring('custom:'.length) : id;
      final meta =
          metadata.where((m) => m.nameSingular == objectName).firstOrNull;
      final fallbackLabel = objectName.isNotEmpty
          ? '${objectName[0].toUpperCase()}${objectName.substring(1)}'
          : objectName;
      return NavTabItem(
        id: 'custom:$objectName',
        route: '/objects/$objectName',
        label: meta?.labelPlural ?? meta?.namePlural ?? fallbackLabel,
        icon: ColorUtils.iconFromTwentyName(meta?.icon, outlined: true),
        selectedIcon:
            ColorUtils.iconFromTwentyName(meta?.icon, outlined: false),
        isCustomObject: true,
      );
  }
}

/// All standard pinnable items in canonical order.
const List<String> allStandardNavIds = [
  'contacts',
  'companies',
  'opportunities',
  'tasks',
];
