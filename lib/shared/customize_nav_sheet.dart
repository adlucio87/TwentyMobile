import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketcrm/core/di/dynamic_object_provider.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/di/navigation_prefs_provider.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';

/// Interactive Twenty-style bottom sheet to pin, unpin and reorder
/// bottom navigation shortcuts (standard objects + custom objects).
class CustomizeNavSheet extends ConsumerWidget {
  const CustomizeNavSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const CustomizeNavSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final pinnedIds = ref.watch(navigationPrefsProvider);
    final notifier = ref.read(navigationPrefsProvider.notifier);
    final allMeta = ref.watch(workspaceMetadataProvider).valueOrNull ?? const [];
    final customObjects =
        ref.watch(availableCustomObjectsProvider).valueOrNull ?? const [];

    final pinnedItems = pinnedIds
        .map((id) => resolveNavTabItem(id, l10n, allMeta))
        .toList();

    // Candidate items not currently pinned: standard objects + custom objects
    // (excluding 'opportunity' from customObjects since it is a native standard tab!)
    final candidateIds = <String>[
      ...allStandardNavIds.where((id) => !pinnedIds.contains(id)),
      ...customObjects
          .where((o) => o.nameSingular != 'opportunity')
          .map((o) => 'custom:${o.nameSingular}')
          .where((id) => !pinnedIds.contains(id)),
    ];

    final availableItems = candidateIds
        .map((id) => resolveNavTabItem(id, l10n, allMeta))
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.customizeNav,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.customizeNavSubtitle,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    notifier.resetDefaults();
                  },
                  child: Text(l10n.resetDefault),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Live Mini Bottom Bar Preview ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MiniBarSlot(
                    icon: Icons.home_rounded,
                    label: l10n.navHome,
                    isFixed: true,
                  ),
                  ...pinnedItems.map(
                    (item) => _MiniBarSlot(
                      icon: item.selectedIcon,
                      label: item.label,
                      isActive: true,
                    ),
                  ),
                  _MiniBarSlot(
                    icon: Icons.apps_rounded,
                    label: l10n.navMore,
                    isFixed: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Pinned Section (Drag & Drop) ──
            Row(
              children: [
                Text(
                  l10n.pinnedTabs,
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(width: 8),
                Text(
                  '${pinnedItems.length}/${NavigationPrefsNotifier.maxPinnedTabs}',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: pinnedItems.length,
                onReorderItem: (oldIndex, newIndex) {
                  HapticFeedback.selectionClick();
                  notifier.reorder(oldIndex, newIndex);
                },
                itemBuilder: (context, index) {
                  final item = pinnedItems[index];
                  final canRemove = pinnedItems.length > 1;
                  return ListTile(
                    key: ValueKey('pinned_${item.id}'),
                    dense: true,
                    leading: Icon(
                      item.icon,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(item.label),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.remove_circle_outline_rounded,
                            size: 20,
                            color: canRemove
                                ? theme.colorScheme.error
                                : theme.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.3),
                          ),
                          onPressed: canRemove
                              ? () {
                                  HapticFeedback.lightImpact();
                                  notifier.togglePin(item.id);
                                }
                              : null,
                        ),
                        ReorderableDragStartListener(
                          index: index,
                          child: Padding(
                            padding: const EdgeInsets.all(6.0),
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              size: 20,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            if (availableItems.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                l10n.availableTabs,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.dividerColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < availableItems.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        dense: true,
                        leading: Icon(
                          availableItems[i].icon,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        title: Text(availableItems[i].label),
                        trailing: IconButton(
                          icon: Icon(
                            Icons.add_circle_outline_rounded,
                            size: 20,
                            color: pinnedItems.length <
                                    NavigationPrefsNotifier.maxPinnedTabs
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.35),
                          ),
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            final ok = await notifier.togglePin(
                              availableItems[i].id,
                            );
                            if (!ok && context.mounted) {
                              SnackbarHelper.showInfo(
                                context,
                                l10n.maxTabsReached,
                              );
                            }
                          },
                        ),
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          final ok = await notifier.togglePin(
                            availableItems[i].id,
                          );
                          if (!ok && context.mounted) {
                            SnackbarHelper.showInfo(
                              context,
                              l10n.maxTabsReached,
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _MiniBarSlot extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isFixed;
  final bool isActive;

  const _MiniBarSlot({
    required this.icon,
    required this.label,
    this.isFixed = false,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isActive
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
