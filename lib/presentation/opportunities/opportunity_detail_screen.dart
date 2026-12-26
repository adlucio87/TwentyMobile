import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pocketcrm/core/di/opportunity_providers.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/core/utils/platform_utils.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/presentation/contact_detail/voice_note_sheet.dart';
import 'package:pocketcrm/presentation/opportunities/opportunities_screen.dart';
import 'package:pocketcrm/presentation/shared/dialog_helper.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/note_card.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/presentation/tasks/tasks_screen.dart';
import 'package:pocketcrm/presentation/workflows/workflow_action_button.dart';
import 'package:pocketcrm/presentation/workflows/workflow_bottom_sheet.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';
import 'package:pocketcrm/shared/widgets/task_card.dart';

class OpportunityDetailScreen extends ConsumerStatefulWidget {
  final String id;

  const OpportunityDetailScreen({super.key, required this.id});

  @override
  ConsumerState<OpportunityDetailScreen> createState() =>
      _OpportunityDetailScreenState();
}

class _OpportunityDetailScreenState
    extends ConsumerState<OpportunityDetailScreen> {
  int _selectedSection = 0; // 0 = Details, 1 = Notes, 2 = Tasks

  void _showStagePicker(Opportunity deal) {
    final l10n = context.l10n;
    final stages = ref.read(opportunityStagesProvider);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  l10n.moveStage,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 6),
              ...stages.map((st) {
                final selected = st == deal.stage;
                final color = ColorUtils.stageColor(st);
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  title: Text(Opportunity.formatStageLabel(st)),
                  trailing: selected
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (selected) return;
                    if (!await DemoUtils.checkDemoAction(context, ref)) return;
                    HapticFeedback.lightImpact();
                    try {
                      await ref
                          .read(opportunitiesProvider.notifier)
                          .updateOpportunity(deal.id, stage: st);
                      if (mounted) {
                        SnackbarHelper.showSuccess(
                          context,
                          l10n.opportunityUpdated,
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        SnackbarHelper.showError(context, '${l10n.error}: $e');
                      }
                    }
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Opportunity deal) async {
    final l10n = context.l10n;
    if (!await DemoUtils.checkDemoAction(context, ref)) return;
    if (!mounted) return;

    final confirm = await DialogHelper.showDeleteConfirmDialog(
      context: context,
      title: l10n.deleteOpportunity,
      message: l10n.deleteOpportunityConfirmMessage(deal.name),
    );

    if (confirm && mounted) {
      try {
        await ref
            .read(opportunitiesProvider.notifier)
            .deleteOpportunity(widget.id);
        if (mounted) {
          Navigator.of(context).pop();
          SnackbarHelper.showSuccess(context, l10n.opportunityDeleted);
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
    final detailAsync = ref.watch(opportunityDetailProvider(widget.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.opportunityDetails),
        actions: [
          if (detailAsync.hasValue)
            WorkflowActionButton(
              objectType: 'opportunity',
              recordId: widget.id,
            ),
          if (detailAsync.hasValue)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.editOpportunity,
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) =>
                      OpportunityFormSheet(existing: detailAsync.value!),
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
              itemBuilder: (_) => [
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
                        l10n.deleteOpportunity,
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
        data: (deal) {
          if (_selectedSection == 2) {
            return FloatingActionButton.extended(
              heroTag: 'opp_task_fab',
              onPressed: () async {
                if (!await DemoUtils.checkDemoAction(context, ref)) return;
                if (!context.mounted) return;
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AddTaskSheet(
                    initialOpportunityId: deal.id,
                    initialTargetName: deal.name,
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
                  heroTag: 'opp_mic_fab',
                  tooltip: l10n.voiceNote,
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VoiceNoteSheet(
                        opportunityId: deal.id,
                        onSaved: () =>
                            ref.invalidate(opportunityNotesProvider(deal.id)),
                      ),
                    );
                  },
                  child: const Icon(Icons.mic_none_rounded),
                ),
              if (PlatformUtils.isMobile) const SizedBox(width: 12),
              FloatingActionButton.extended(
                heroTag: 'opp_note_fab',
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) =>
                        _AddOpportunityNoteSheet(opportunityId: deal.id),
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
        data: (deal) => _buildDetail(context, deal),
        loading: () => const DetailSkeleton(),
        error: (err, _) => ErrorStateWidget(
          title: l10n.loadingError,
          message: err.toString().replaceAll('Exception: ', ''),
          onRetry: () => ref.invalidate(opportunityDetailProvider(widget.id)),
        ),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, Opportunity deal) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final stageColor = ColorUtils.stageColor(deal.stage);
    final closeStr = deal.closeDate != null
        ? DateFormat('d MMMM y').format(deal.closeDate!.toLocal())
        : '—';

    return ConstrainedContent(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Twenty Deal Header ──
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          deal.name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      TwentyPillBadge(
                        label: deal.stageLabel,
                        color: stageColor,
                        icon: Icons.swap_horiz_rounded,
                        onTap: () => _showStagePicker(deal),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    deal.formattedAmount,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  if (deal.companyName != null ||
                      deal.pointOfContactName != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (deal.companyName != null)
                          TwentyPillBadge(
                            label: deal.companyName!,
                            icon: Icons.business_outlined,
                            color: theme.colorScheme.primary,
                            onTap: deal.companyId != null
                                ? () => context.push(
                                      '/companies/${deal.companyId}',
                                    )
                                : null,
                          ),
                        if (deal.pointOfContactName != null)
                          TwentyPillBadge(
                            label: deal.pointOfContactName!,
                            icon: Icons.person_outline,
                            color: theme.colorScheme.onSurfaceVariant,
                            onTap: deal.pointOfContactId != null
                                ? () => context.push(
                                      '/contacts/${deal.pointOfContactId}',
                                    )
                                : null,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── Quick Action Bar ──
            TwentyQuickActionBar(
              actions: [
                TwentyQuickActionItem(
                  icon: Icons.swap_horiz_rounded,
                  label: l10n.stage,
                  accentColor: stageColor,
                  onTap: () => _showStagePicker(deal),
                ),
                TwentyQuickActionItem(
                  icon: Icons.note_add_outlined,
                  label: l10n.newNote,
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) =>
                        _AddOpportunityNoteSheet(opportunityId: deal.id),
                  ),
                ),
                if (PlatformUtils.isMobile)
                  TwentyQuickActionItem(
                    icon: Icons.mic_none_rounded,
                    label: l10n.voiceNote,
                    onTap: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VoiceNoteSheet(
                        opportunityId: deal.id,
                        onSaved: () =>
                            ref.invalidate(opportunityNotesProvider(deal.id)),
                      ),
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
                        initialOpportunityId: deal.id,
                        initialTargetName: deal.name,
                      ),
                    );
                  },
                ),
                TwentyQuickActionItem(
                  icon: Icons.bolt_rounded,
                  label: l10n.workflows,
                  onTap: () => WorkflowBottomSheet.show(
                    context,
                    objectType: 'opportunity',
                    recordId: deal.id,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Section Switcher ──
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                children: List.generate(3, (i) {
                  final labels = [l10n.overviewTab, l10n.notes, l10n.tasks];
                  final selected = i == _selectedSection;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedSection = i);
                      },
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected ? theme.cardColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: selected
                              ? Border.all(color: theme.dividerColor)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          labels[i],
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w500,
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
            ),
            const SizedBox(height: 14),

            if (_selectedSection == 0) ...[
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.payments_outlined, size: 20),
                      title: Text(deal.formattedAmount),
                      subtitle: Text(l10n.amount),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.flag_outlined, size: 20),
                      title: Align(
                        alignment: Alignment.centerLeft,
                        child: TwentyPillBadge(
                          label: deal.stageLabel,
                          color: stageColor,
                        ),
                      ),
                      subtitle: Text(l10n.stage),
                      trailing: const Icon(Icons.swap_horiz_rounded, size: 18),
                      onTap: () => _showStagePicker(deal),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.event_outlined, size: 20),
                      title: Text(closeStr),
                      subtitle: Text(l10n.closeDate),
                    ),
                    if (deal.companyName != null) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.business_outlined, size: 20),
                        title: Text(deal.companyName!),
                        subtitle: Text(l10n.company),
                        trailing: deal.companyId != null
                            ? const Icon(Icons.chevron_right_rounded, size: 20)
                            : null,
                        onTap: deal.companyId != null
                            ? () => context.push('/companies/${deal.companyId}')
                            : null,
                      ),
                    ],
                    if (deal.pointOfContactName != null) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.person_outline, size: 20),
                        title: Text(deal.pointOfContactName!),
                        subtitle: Text(l10n.pointOfContact),
                        trailing: deal.pointOfContactId != null
                            ? const Icon(Icons.chevron_right_rounded, size: 20)
                            : null,
                        onTap: deal.pointOfContactId != null
                            ? () => context.push(
                                  '/contacts/${deal.pointOfContactId}',
                                )
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(l10n.notes, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              _OpportunityNotesList(opportunityId: deal.id),
            ] else if (_selectedSection == 1) ...[
              _OpportunityNotesList(opportunityId: deal.id),
            ] else ...[
              _OpportunityTasksList(opportunityId: deal.id),
            ],
          ],
        ),
      ),
    );
  }
}

class _OpportunityNotesList extends ConsumerWidget {
  final String opportunityId;

  const _OpportunityNotesList({required this.opportunityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notesAsync = ref.watch(opportunityNotesProvider(opportunityId));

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
          itemBuilder: (context, index) => NoteCard(
            note: notes[index],
            opportunityId: opportunityId,
          ),
        );
      },
      loading: () => const ListSkeleton(shrinkWrap: true, itemCount: 2),
      error: (err, _) => Center(child: Text('${l10n.error}: $err')),
    );
  }
}

class _OpportunityTasksList extends ConsumerWidget {
  final String opportunityId;

  const _OpportunityTasksList({required this.opportunityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(tasksProvider);

    return tasksAsync.when(
      data: (tasks) {
        final linked = tasks
            .where(
              (t) =>
                  t.contactId == opportunityId && t.targetType == 'opportunity',
            )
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

class _AddOpportunityNoteSheet extends ConsumerStatefulWidget {
  final String opportunityId;

  const _AddOpportunityNoteSheet({required this.opportunityId});

  @override
  ConsumerState<_AddOpportunityNoteSheet> createState() =>
      _AddOpportunityNoteSheetState();
}

class _AddOpportunityNoteSheetState
    extends ConsumerState<_AddOpportunityNoteSheet> {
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
          .read(opportunityNotesProvider(widget.opportunityId).notifier)
          .addNote(text);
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
