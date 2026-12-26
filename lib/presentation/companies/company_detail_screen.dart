import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pocketcrm/core/di/dynamic_preferences_provider.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/di/opportunity_providers.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/core/utils/platform_utils.dart';
import 'package:pocketcrm/domain/models/company.dart';
import 'package:pocketcrm/domain/models/metadata/field_metadata.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/presentation/companies/companies_screen.dart';
import 'package:pocketcrm/presentation/contact_detail/voice_note_sheet.dart';
import 'package:pocketcrm/presentation/opportunities/opportunities_screen.dart';
import 'package:pocketcrm/presentation/shared/dialog_helper.dart';
import 'package:pocketcrm/presentation/shared/edit_fields_sheet.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/linked_contacts_widget.dart';
import 'package:pocketcrm/presentation/shared/note_card.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/presentation/tasks/tasks_screen.dart';
import 'package:pocketcrm/presentation/workflows/workflow_action_button.dart';
import 'package:pocketcrm/presentation/workflows/workflow_bottom_sheet.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';
import 'package:pocketcrm/shared/widgets/custom_field_edit_dialog.dart';
import 'package:pocketcrm/shared/widgets/task_card.dart';

class CompanyDetailScreen extends ConsumerStatefulWidget {
  final String id;
  const CompanyDetailScreen({super.key, required this.id});

  @override
  ConsumerState<CompanyDetailScreen> createState() =>
      _CompanyDetailScreenState();
}

class _CompanyDetailScreenState extends ConsumerState<CompanyDetailScreen> {
  int _selectedSection = 0; // 0 = Details, 1 = Notes, 2 = Tasks

  IconData _getIconForFieldType(String type) {
    switch (type.toUpperCase()) {
      case 'TEXT':
        return Icons.notes_rounded;
      case 'NUMBER':
        return Icons.tag_rounded;
      case 'BOOLEAN':
        return Icons.check_box_outlined;
      case 'DATE':
      case 'DATE_TIME':
        return Icons.calendar_today_outlined;
      case 'CURRENCY':
        return Icons.payments_outlined;
      case 'SELECT':
      case 'MULTI_SELECT':
        return Icons.label_outline;
      case 'EMAIL':
        return Icons.email_outlined;
      case 'PHONE':
        return Icons.phone_outlined;
      case 'URL':
      case 'LINKS':
        return Icons.link_rounded;
      default:
        return Icons.tune_rounded;
    }
  }

  Future<void> _openDomain(String domain) async {
    final url = Uri.parse(
      domain.startsWith('http') ? domain : 'https://$domain',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _confirmDelete(Company company) async {
    final l10n = context.l10n;
    if (!await DemoUtils.checkDemoAction(context, ref)) return;
    if (!mounted) return;

    final confirm = await DialogHelper.showDeleteConfirmDialog(
      context: context,
      title: l10n.deleteCompany,
      message: l10n.deleteCompanyConfirmMessage(company.name),
    );

    if (confirm && mounted) {
      try {
        await ref.read(companiesProvider.notifier).deleteCompany(widget.id);
        if (mounted) {
          Navigator.of(context).pop();
          SnackbarHelper.showSuccess(context, l10n.companyDeleted);
        }
      } catch (e) {
        if (mounted) {
          SnackbarHelper.showError(context, l10n.errorDuringDeletion);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detailAsync = ref.watch(companyDetailProvider(widget.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.companyDetails),
        actions: [
          if (detailAsync.hasValue)
            WorkflowActionButton(
              objectType: 'company',
              recordId: widget.id,
            ),
          if (detailAsync.hasValue)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.editCompany,
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => EditCompanySheet(company: detailAsync.value!),
                );
              },
            ),
          if (detailAsync.hasValue)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded),
              tooltip: l10n.moreActions,
              onSelected: (action) {
                if (action == 'delete') {
                  _confirmDelete(detailAsync.value!);
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 19,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l10n.deleteCompany,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: detailAsync.whenOrNull(
        data: (company) {
          if (_selectedSection == 3) {
            return FloatingActionButton.extended(
              heroTag: 'company_deal_fab',
              onPressed: () async {
                if (!await DemoUtils.checkDemoAction(context, ref)) return;
                if (!context.mounted) return;
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => OpportunityFormSheet(
                    presetCompanyId: company.id,
                    presetCompanyName: company.name,
                  ),
                );
              },
              icon: const Icon(Icons.add, size: 20),
              label: Text(l10n.addOpportunity),
            );
          }
          if (_selectedSection == 2) {
            return FloatingActionButton.extended(
              heroTag: 'company_task_fab',
              onPressed: () async {
                if (!await DemoUtils.checkDemoAction(context, ref)) return;
                if (!context.mounted) return;
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AddTaskSheet(
                    initialCompanyId: company.id,
                    initialTargetName: company.name,
                  ),
                );
              },
              icon: const Icon(Icons.add_task_rounded, size: 20),
              label: Text(l10n.addTask),
            );
          }
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (PlatformUtils.isMobile)
                FloatingActionButton(
                  heroTag: 'company_mic_fab',
                  tooltip: l10n.voiceNote,
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VoiceNoteSheet(companyId: company.id),
                    );
                  },
                  child: const Icon(Icons.mic_none_rounded),
                ),
              if (PlatformUtils.isMobile) const SizedBox(width: 12),
              FloatingActionButton.extended(
                heroTag: 'company_note_fab',
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _AddCompanyNoteSheet(companyId: company.id),
                  );
                },
                icon: const Icon(Icons.add, size: 20),
                label: Text(l10n.newNote),
              ),
            ],
          );
        },
      ),
      body: detailAsync.when(
        data: (company) => _buildDetail(context, company),
        loading: () => const DetailSkeleton(),
        error: (err, stack) => ErrorStateWidget(
          title: l10n.loadingError,
          message: err.toString().replaceAll('Exception: ', ''),
          onRetry: () => ref.invalidate(companyDetailProvider(widget.id)),
        ),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, Company company) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final metadataAsync = ref.watch(workspaceMetadataProvider);
    List<FieldMetadata> companyFields = [];
    ObjectMetadata? companyMetadata;
    if (metadataAsync.hasValue) {
      companyMetadata = metadataAsync.value!
          .where((e) => e.nameSingular.toLowerCase() == 'company')
          .firstOrNull;
      if (companyMetadata != null) {
        const standardCompanyFields = {
          'id', 'name', 'domainName', 'createdAt', 'updatedAt', 'deletedAt',
          'createdBy', 'updatedBy', 'employees', 'revenue', 'industry',
          'linkedinLink', 'xLink', 'annualRecurringRevenue', 'address',
          'accountOwner', 'idealCustomerProfile', 'logoUrl', 'position',
          'searchVector',
        };
        const excludedFieldTypes = {
          'RELATION', 'RICH_TEXT', 'LINKS', 'PHONES', 'EMAILS', 'ADDRESS',
        };
        final stdLower =
            standardCompanyFields.map((s) => s.toLowerCase()).toSet();
        companyFields = companyMetadata.fields
            .where((f) =>
                f.isActive &&
                !stdLower.contains(f.name.toLowerCase()) &&
                !f.name.toLowerCase().contains('search') &&
                !f.name.toLowerCase().contains('position') &&
                !excludedFieldTypes.contains(f.type))
            .toList();
      }
    }
    final companyFieldNames = companyFields.map((f) => f.name).toList();
    companyFields = applyFieldPrefs(
      companyFields,
      ref.watch(dynamicFieldPrefsProvider('company')),
    );

    final hasDomain =
        company.domainName != null && company.domainName!.trim().isNotEmpty;

    return ConstrainedContent(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Compact Twenty Header Card ──
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.dividerColor, width: 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Hero(
                    tag: 'company-logo-${company.id}',
                    child: TwentyAvatar(
                      label: company.name,
                      imageUrl: company.logoUrl,
                      size: 56,
                      isSquare: true,
                      fallbackIcon: Icons.business,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          company.name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (hasDomain) ...[
                          const SizedBox(height: 6),
                          TwentyPillBadge(
                            label: company.domainName!,
                            icon: Icons.language_rounded,
                            color: theme.colorScheme.primary,
                            onTap: () => _openDomain(company.domainName!),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── Mobile Quick Action Bar ──
            TwentyQuickActionBar(
              actions: [
                TwentyQuickActionItem(
                  icon: Icons.language_rounded,
                  label: l10n.openWebsite,
                  onTap: hasDomain
                      ? () => _openDomain(company.domainName!)
                      : null,
                ),
                TwentyQuickActionItem(
                  icon: Icons.note_add_outlined,
                  label: l10n.newNote,
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _AddCompanyNoteSheet(companyId: company.id),
                  ),
                ),
                if (PlatformUtils.isMobile)
                  TwentyQuickActionItem(
                    icon: Icons.mic_none_rounded,
                    label: l10n.voiceNote,
                    onTap: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VoiceNoteSheet(companyId: company.id),
                    ),
                  ),
                TwentyQuickActionItem(
                  icon: Icons.add_task_rounded,
                  label: l10n.addTask,
                  onTap: () async {
                    if (!await DemoUtils.checkDemoAction(context, ref)) return;
                    if (!context.mounted) return;
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => AddTaskSheet(
                        initialCompanyId: company.id,
                        initialTargetName: company.name,
                      ),
                    );
                  },
                ),
                TwentyQuickActionItem(
                  icon: Icons.bolt_rounded,
                  label: l10n.workflows,
                  onTap: () => WorkflowBottomSheet.show(
                    context,
                    objectType: 'company',
                    recordId: company.id,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Contextual Tabs ──
            _CompanySectionTabs(
              selectedIndex: _selectedSection,
              tabs: [l10n.overviewTab, l10n.notes, l10n.tasks, l10n.dealsTab],
              onSelected: (idx) {
                HapticFeedback.selectionClick();
                setState(() => _selectedSection = idx);
              },
            ),
            const SizedBox(height: 14),

            if (_selectedSection == 0) ...[
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (company.industry != null)
                      ListTile(
                        leading: const Icon(Icons.category_outlined, size: 20),
                        title: Text(company.industry!),
                        subtitle: Text(l10n.industry),
                      ),
                    if (company.industry != null &&
                        company.employeesCount != null)
                      const Divider(height: 1),
                    if (company.employeesCount != null)
                      ListTile(
                        leading: const Icon(Icons.people_outline, size: 20),
                        title: Text('${company.employeesCount}'),
                        subtitle: Text(l10n.employees),
                      ),
                    if (company.industry == null &&
                        company.employeesCount == null)
                      ListTile(
                        leading: const Icon(Icons.info_outline, size: 20),
                        title: Text(l10n.noDetailsAvailable),
                      ),
                    if (companyFieldNames.isNotEmpty) ...[
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('company_edit_fields'),
                        dense: true,
                        title: Text(
                          l10n.customFields,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          tooltip: l10n.editFields,
                          onPressed: () => showEditFieldsSheet(
                            context,
                            objectType: 'company',
                            metadata: companyMetadata!,
                            candidateFieldNames: companyFieldNames,
                          ),
                        ),
                      ),
                      ...companyFields.map((field) {
                        final value = company.customFields[field.name];
                        final isSelect =
                            field.type.toUpperCase() == 'SELECT' ||
                                field.type.toUpperCase() == 'MULTI_SELECT';
                        return ListTile(
                          leading: Icon(
                            _getIconForFieldType(field.type),
                            color: theme.colorScheme.onSurfaceVariant,
                            size: 19,
                          ),
                          title: isSelect && value != null && '$value'.isNotEmpty
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: TwentyPillBadge(
                                    label: value is List
                                        ? value.join(', ')
                                        : value.toString(),
                                  ),
                                )
                              : Text(value?.toString() ?? '—'),
                          subtitle: Text(field.label ?? field.name),
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (context) => CustomFieldEditDialog(
                                entityId: company.id,
                                entityType: 'company',
                                fieldName: field.name,
                                initialValue: value,
                                metadata: field,
                                onSave: (updatedFields) async {
                                  await ref
                                      .read(companiesProvider.notifier)
                                      .updateCompany(
                                        company.id,
                                        customFields: updatedFields,
                                      );
                                },
                              ),
                            );
                          },
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              LinkedContactsWidget(
                entityId: company.id,
                type: LinkedContactType.company,
              ),
              const SizedBox(height: 22),
              Text(l10n.notes, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              _CompanyNotesList(companyId: company.id),
            ] else if (_selectedSection == 1) ...[
              _CompanyNotesList(companyId: company.id),
            ] else if (_selectedSection == 2) ...[
              _CompanyTasksList(
                companyId: company.id,
                companyName: company.name,
              ),
            ] else ...[
              _CompanyDealsList(companyId: company.id),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompanySectionTabs extends StatelessWidget {
  final int selectedIndex;
  final List<String> tabs;
  final ValueChanged<int> onSelected;

  const _CompanySectionTabs({
    required this.selectedIndex,
    required this.tabs,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerColor, width: 1),
      ),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final selected = i == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onSelected(i),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? theme.cardColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: selected
                      ? Border.all(color: theme.dividerColor, width: 1)
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  tabs[i],
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _CompanyTasksList extends ConsumerWidget {
  final String companyId;
  final String companyName;

  const _CompanyTasksList({
    required this.companyId,
    required this.companyName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(tasksProvider);

    return tasksAsync.when(
      data: (tasks) {
        final linked = tasks
            .where((t) => t.contactId == companyId && t.targetType == 'company')
            .toList();
        if (linked.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.task_alt_outlined,
            title: l10n.noTasksFound,
            message: l10n.noPendingTasksAtTheMoment,
          );
        }
        return Column(
          children: linked
              .map(
                (task) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: TaskCard(
                    task: task,
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => EditTaskSheet(task: task),
                      );
                    },
                    onToggleCompletion: (val) async {
                      if (!await DemoUtils.checkDemoAction(context, ref)) return;
                      if (val != null) {
                        await ref
                            .read(tasksProvider.notifier)
                            .updateTask(task.id, completed: val);
                      }
                    },
                  ),
                ),
              )
              .toList(),
        );
      },
      loading: () => const ListSkeleton(shrinkWrap: true, itemCount: 3),
      error: (err, _) => Center(child: Text('${l10n.error}: $err')),
    );
  }
}

class _CompanyDealsList extends ConsumerWidget {
  final String companyId;

  const _CompanyDealsList({required this.companyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dealsAsync = ref.watch(companyOpportunitiesProvider(companyId));

    return dealsAsync.when(
      data: (deals) {
        if (deals.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.monetization_on_outlined,
            title: l10n.noOpportunitiesFound,
            message: l10n.noResultsMatchSearch,
          );
        }
        return Column(
          children: deals
              .map(
                (deal) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      onTap: () => context.push('/opportunities/${deal.id}'),
                      title: Text(deal.name, style: theme.textTheme.titleMedium),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TwentyPillBadge(
                            label: deal.stageLabel,
                            color: ColorUtils.stageColor(deal.stage),
                          ),
                        ),
                      ),
                      trailing: Text(
                        deal.formattedAmount,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
      loading: () => const ListSkeleton(shrinkWrap: true, itemCount: 2),
      error: (err, _) => Center(child: Text('${l10n.error}: $err')),
    );
  }
}

class _CompanyNotesList extends ConsumerWidget {
  final String companyId;
  const _CompanyNotesList({required this.companyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notesAsync = ref.watch(companyNotesProvider(companyId));

    return notesAsync.when(
      data: (notes) {
        if (notes.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            alignment: Alignment.center,
            child: Text(
              l10n.noNotesPresent,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          );
        }
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: notes.length,
          itemBuilder: (context, index) =>
              NoteCard(note: notes[index], companyId: companyId),
        );
      },
      loading: () => const ListSkeleton(shrinkWrap: true, itemCount: 2),
      error: (err, stack) => Center(child: Text('${l10n.error}: $err')),
    );
  }
}

class _AddCompanyNoteSheet extends ConsumerStatefulWidget {
  final String companyId;
  const _AddCompanyNoteSheet({required this.companyId});

  @override
  ConsumerState<_AddCompanyNoteSheet> createState() =>
      _AddCompanyNoteSheetState();
}

class _AddCompanyNoteSheetState extends ConsumerState<_AddCompanyNoteSheet> {
  final _bodyController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (!await DemoUtils.checkDemoAction(context, ref)) return;

    final text = _bodyController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await ref
          .read(companyNotesProvider(widget.companyId).notifier)
          .addNote(widget.companyId, text);
      if (mounted) {
        Navigator.of(context).pop();
        SnackbarHelper.showSuccess(context, l10n.noteSaved);
      }
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(context, '${l10n.error}: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 12,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.newNote, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 20),
            TextField(
              controller: _bodyController,
              enabled: !_isLoading,
              maxLines: 6,
              minLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.noteText,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _isLoading ? null : _save,
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.saveNote),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}
