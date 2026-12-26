import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/di/dynamic_object_provider.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/di/navigation_prefs_provider.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/shared/customize_nav_sheet.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';

/// Workspace Hub ("More" tab): surfaces unpinned standard Twenty objects
/// (such as Opportunities, or Contacts/Companies/Tasks when unpinned),
/// all Custom Objects, and quick access to Bottom Bar customization.
class CustomObjectsScreen extends ConsumerWidget {
  const CustomObjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final customObjectsAsync = ref.watch(availableCustomObjectsProvider);
    final allMeta = ref.watch(workspaceMetadataProvider).valueOrNull ?? const [];
    final pinnedIds = ref.watch(navigationPrefsProvider);
    final isFiltered = ref.watch(customObjectsFilterProvider);

    // Standard workspace items (always accessible here, highlighting unpinned ones first)
    final standardItems = allStandardNavIds
        .map((id) => resolveNavTabItem(id, l10n, allMeta))
        .toList()
      ..sort((a, b) {
        final aPinned = pinnedIds.contains(a.id);
        final bPinned = pinnedIds.contains(b.id);
        if (aPinned == bPinned) return 0;
        return aPinned ? 1 : -1;
      });

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Text(l10n.navMore),
        actions: [
          TextButton.icon(
            onPressed: () => CustomizeNavSheet.show(context),
            icon: const Icon(Icons.tune_rounded, size: 17),
            label: Text(l10n.customizeNav),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settings,
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ConstrainedContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // ── Standard Workspace Section ──
            Text(
              l10n.standardObjects,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.85,
              ),
              itemCount: standardItems.length,
              itemBuilder: (context, index) {
                final item = standardItems[index];
                final isPinned = pinnedIds.contains(item.id);
                final color = ColorUtils.avatarColor(item.id);
                return _HubTile(
                  label: item.label,
                  subtitle: isPinned ? l10n.pinnedTabs : null,
                  icon: item.icon,
                  accentColor: color,
                  isPinned: isPinned,
                  onTap: () => context.push(item.route),
                  onTogglePin: () async {
                    HapticFeedback.lightImpact();
                    final ok = await ref
                        .read(navigationPrefsProvider.notifier)
                        .togglePin(item.id);
                    if (!ok && context.mounted && !isPinned) {
                      SnackbarHelper.showInfo(context, l10n.maxTabsReached);
                    }
                  },
                );
              },
            ),

            const SizedBox(height: 24),

            // ── Custom Objects Section ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.customObjects,
                  style: theme.textTheme.labelLarge,
                ),
                FilterChip(
                  label: Text(l10n.myObjectsOnly),
                  selected: isFiltered,
                  visualDensity: VisualDensity.compact,
                  onSelected: (val) => ref
                      .read(customObjectsFilterProvider.notifier)
                      .setFilter(val),
                ),
              ],
            ),
            const SizedBox(height: 10),

            customObjectsAsync.when(
              data: (objects) {
                // Opportunity has a dedicated native module now; keep custom objects clean
                final filteredObjects = objects
                    .where((o) => o.nameSingular != 'opportunity')
                    .toList();

                if (filteredObjects.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: EmptyStateWidget(
                      icon: Icons.dataset_outlined,
                      title: l10n.customObjects,
                      message: l10n.noResultsMatchSearch,
                    ),
                  );
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.5,
                  ),
                  itemCount: filteredObjects.length,
                  itemBuilder: (context, index) {
                    final obj = filteredObjects[index];
                    final pinId = 'custom:${obj.nameSingular}';
                    final isPinned = pinnedIds.contains(pinId);
                    return _CustomObjectCard(
                      metadata: obj,
                      isPinned: isPinned,
                      onTogglePin: () async {
                        HapticFeedback.lightImpact();
                        final ok = await ref
                            .read(navigationPrefsProvider.notifier)
                            .togglePin(pinId);
                        if (!ok && context.mounted && !isPinned) {
                          SnackbarHelper.showInfo(context, l10n.maxTabsReached);
                        }
                      },
                    );
                  },
                );
              },
              loading: () => const ListSkeleton(shrinkWrap: true, itemCount: 4),
              error: (err, _) => ErrorStateWidget(
                title: l10n.loadingError,
                message: err.toString(),
                onRetry: () => ref.invalidate(availableCustomObjectsProvider),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData icon;
  final Color accentColor;
  final bool isPinned;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  const _HubTile({
    required this.label,
    this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.isPinned,
    required this.onTap,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: accentColor, size: 18),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onTogglePin,
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 16,
                        color: isPinned
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                label,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomObjectCard extends StatelessWidget {
  final ObjectMetadata metadata;
  final bool isPinned;
  final VoidCallback onTogglePin;

  const _CustomObjectCard({
    required this.metadata,
    required this.isPinned,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final label = metadata.labelPlural ?? metadata.namePlural;
    final icon = ColorUtils.iconFromTwentyName(metadata.icon, outlined: true);
    final color = ColorUtils.avatarColor(metadata.nameSingular);
    final fieldCount = metadata.fields.where((f) => f.isActive).length;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/objects/${metadata.nameSingular}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onTogglePin,
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 16,
                        color: isPinned
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.fieldsCount(fieldCount),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
