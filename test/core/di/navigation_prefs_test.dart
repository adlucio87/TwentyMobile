import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocketcrm/core/di/navigation_prefs_provider.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/l10n/app_localizations_en.dart';

void main() {
  group('NavigationPrefsNotifier & resolveNavTabItem', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('starts with default pinned shortcuts (contacts, companies, tasks)', () {
      final notifier = NavigationPrefsNotifier();
      expect(
        notifier.state,
        ['contacts', 'companies', 'tasks'],
      );
    });

    test('enforces max 3 pinned shortcuts and min 1 shortcut', () async {
      final notifier = NavigationPrefsNotifier();

      // Cannot add a 4th item when already at 3
      final addedFourth = await notifier.togglePin('opportunities');
      expect(addedFourth, isFalse);
      expect(notifier.state.length, 3);

      // Unpin 'companies', then pin 'opportunities' and a custom object after unpinning 'tasks'
      expect(await notifier.togglePin('companies'), isTrue);
      expect(notifier.state, ['contacts', 'tasks']);

      expect(await notifier.togglePin('custom:project'), isTrue);
      expect(notifier.state, ['contacts', 'tasks', 'custom:project']);

      // Unpin down to 1 item
      expect(await notifier.togglePin('tasks'), isTrue);
      expect(await notifier.togglePin('custom:project'), isTrue);
      expect(notifier.state, ['contacts']);

      // Cannot unpin the very last shortcut
      expect(await notifier.togglePin('contacts'), isFalse);
      expect(notifier.state, ['contacts']);
    });

    test('reorders pinned shortcuts and resets defaults', () async {
      final notifier = NavigationPrefsNotifier();

      // Move index 0 ('contacts') to index 2 (the end)
      await notifier.reorder(0, 2);
      expect(notifier.state, ['companies', 'tasks', 'contacts']);

      await notifier.resetDefaults();
      expect(notifier.state, ['contacts', 'companies', 'tasks']);
    });

    test('resolves custom object metadata label and icon', () {
      final l10n = AppLocalizationsEn();
      final meta = [
        ObjectMetadata(
          id: 'obj-1',
          nameSingular: 'project',
          namePlural: 'projects',
          labelPlural: 'Client Projects',
          icon: 'IconRocket',
        ),
      ];

      final item = resolveNavTabItem('custom:project', l10n, meta);
      expect(item.route, '/objects/project');
      expect(item.label, 'Client Projects');
      expect(item.icon, Icons.rocket_launch_outlined);
      expect(item.selectedIcon, Icons.rocket_launch);
      expect(item.isCustomObject, isTrue);
    });
  });
}
