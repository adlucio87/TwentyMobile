import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/di/dynamic_object_provider.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/domain/models/dynamic_record.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/presentation/dynamic_objects/dynamic_form_screen.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';

/// Generic list screen for any dynamic object type
class DynamicListScreen extends ConsumerStatefulWidget {
  final String objectType;

  const DynamicListScreen({super.key, required this.objectType});

  @override
  ConsumerState<DynamicListScreen> createState() => _DynamicListScreenState();
}

class _DynamicListScreenState extends ConsumerState<DynamicListScreen> {
  Timer? _debounce;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(dynamicObjectListProvider(widget.objectType).notifier).loadMore();
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(dynamicObjectListProvider(widget.objectType).notifier).search(query);
    });
  }

  String _getSubtitle(DynamicRecord record, ObjectMetadata? metadata) {
    if (metadata == null) return '';
    final textFields = metadata.fields
        .where((f) => f.isActive && f.type.toUpperCase() == 'TEXT' && f.name != 'name')
        .toList();
    for (final field in textFields) {
      final value = record.data[field.name];
      if (value is String && value.isNotEmpty) return value;
    }
    if (record.createdAt != null) {
      return '${record.createdAt!.day}/${record.createdAt!.month}/${record.createdAt!.year}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final recordsAsync = ref.watch(dynamicObjectListProvider(widget.objectType));
    final metadataAsync = ref.watch(workspaceMetadataProvider);

    final objectMetadata = metadataAsync.valueOrNull
        ?.where((m) => m.nameSingular == widget.objectType)
        .firstOrNull;
    final title = objectMetadata?.labelPlural ?? widget.objectType;
    final count = recordsAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 8),
              TwentyPillBadge(
                label: '$count',
                color: theme.colorScheme.primary,
              ),
            ],
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: ConstrainedContent(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TwentySearchField(
                controller: _searchController,
                hintText: '$title...',
                onChanged: _onSearchChanged,
              ),
            ),
          ),
        ),
      ),
      body: ConstrainedContent(
        child: recordsAsync.when(
          data: (records) {
            if (records.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async {
                  await ref
                      .read(dynamicObjectListProvider(widget.objectType).notifier)
                      .refresh();
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: EmptyStateWidget(
                      icon: Icons.dataset_outlined,
                      title: l10n.records,
                      message: l10n.noResultsMatchSearch,
                    ),
                  ),
                ),
              );
            }

            final notifier =
                ref.read(dynamicObjectListProvider(widget.objectType).notifier);

            return RefreshIndicator(
              onRefresh: () async => notifier.refresh(),
              child: ListView.separated(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: records.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                padding: const EdgeInsets.fromLTRB(0, 6, 0, 88),
                itemBuilder: (context, index) {
                  if (index == records.length) {
                    if (notifier.hasMore) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }

                  final record = records[index];
                  final subtitle = _getSubtitle(record, objectMetadata);

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => context.push(
                        '/objects/${widget.objectType}/${record.id}',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            TwentyAvatar(
                              label: record.displayName,
                              size: 42,
                              isSquare: true,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    record.displayName,
                                    style: theme.textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (subtitle.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      subtitle,
                                      style: theme.textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                if (objectMetadata != null) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => DynamicFormScreen(
                                        metadata: objectMetadata,
                                        existingRecord: record,
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.45),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
          loading: () => const ListSkeleton(),
          error: (err, _) => ErrorStateWidget(
            title: l10n.loadingError,
            message: err.toString(),
            onRetry: () => ref
                .read(dynamicObjectListProvider(widget.objectType).notifier)
                .refresh(),
          ),
        ),
      ),
      floatingActionButton: objectMetadata != null
          ? FloatingActionButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => DynamicFormScreen(
                      metadata: objectMetadata,
                    ),
                  ),
                );
              },
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
