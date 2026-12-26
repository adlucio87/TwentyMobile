import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pocketcrm/core/di/opportunity_providers.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/domain/models/company.dart';
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/presentation/shared/company_picker_bottom_sheet.dart';
import 'package:pocketcrm/presentation/shared/contact_picker_bottom_sheet.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/swipe_action_wrapper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';

class OpportunitiesScreen extends ConsumerStatefulWidget {
  const OpportunitiesScreen({super.key});

  @override
  ConsumerState<OpportunitiesScreen> createState() =>
      _OpportunitiesScreenState();
}

class _OpportunitiesScreenState extends ConsumerState<OpportunitiesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _listScrollController = ScrollController();
  late final PageController _stagePageController;
  Timer? _debounce;
  bool _isPipelineView = true;
  int _selectedStageIndex = 0;

  @override
  void initState() {
    super.initState();
    _stagePageController = PageController(viewportFraction: 0.93);
    _listScrollController.addListener(_onListScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _listScrollController.removeListener(_onListScroll);
    _listScrollController.dispose();
    _stagePageController.dispose();
    super.dispose();
  }

  void _onListScroll() {
    final pos = _listScrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(opportunitiesProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(opportunitiesProvider.notifier).search(query);
    });
  }

  void _showStagePicker(BuildContext context, Opportunity deal) {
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
                  title: Text(
                    Opportunity.formatStageLabel(st),
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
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
                      if (context.mounted) {
                        SnackbarHelper.showSuccess(
                          context,
                          l10n.opportunityUpdated,
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dealsAsync = ref.watch(opportunitiesProvider);
    final stages = ref.watch(opportunityStagesProvider);
    final count = dealsAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Flexible(
              child: Text(
                l10n.opportunities,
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
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ViewModeToggleButton(
                    icon: Icons.view_kanban_outlined,
                    tooltip: l10n.pipelineView,
                    selected: _isPipelineView,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _isPipelineView = true);
                    },
                  ),
                  _ViewModeToggleButton(
                    icon: Icons.view_agenda_outlined,
                    tooltip: l10n.listView,
                    selected: !_isPipelineView,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _isPipelineView = false);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: ConstrainedContent(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TwentySearchField(
                controller: _searchController,
                hintText: l10n.searchOpportunities,
                onChanged: _onSearchChanged,
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addOpportunity,
        onPressed: () async {
          if (!await DemoUtils.checkDemoAction(context, ref)) return;
          if (!context.mounted) return;
          final initialStage = _isPipelineView &&
                  _selectedStageIndex >= 0 &&
                  _selectedStageIndex < stages.length
              ? stages[_selectedStageIndex]
              : 'NEW';
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            builder: (_) => OpportunityFormSheet(initialStage: initialStage),
          );
        },
        child: const Icon(Icons.add),
      ),
      body: ConstrainedContent(
        child: dealsAsync.when(
          data: (deals) {
            if (deals.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(opportunitiesProvider.future),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: EmptyStateWidget(
                      icon: Icons.monetization_on_outlined,
                      title: l10n.noOpportunitiesFound,
                      message: l10n.noResultsMatchSearch,
                    ),
                  ),
                ),
              );
            }

            if (_isPipelineView) {
              return _buildPipelineView(context, deals, stages);
            }
            return _buildListView(context, deals);
          },
          loading: () => const ListSkeleton(),
          error: (err, _) => ErrorStateWidget(
            title: l10n.loadingError,
            message: err.toString().replaceAll('Exception: ', ''),
            onRetry: () => ref.invalidate(opportunitiesProvider),
          ),
        ),
      ),
    );
  }

  Widget _buildPipelineView(
    BuildContext context,
    List<Opportunity> deals,
    List<String> stages,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final safeSelected = _selectedStageIndex.clamp(0, stages.length - 1);

    return Column(
      children: [
        // ── Horizontal Stage Selector Strip ──
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: stages.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final stage = stages[i];
              final stageDeals = deals.where((d) => d.stage == stage).toList();
              final isSelected = i == safeSelected;
              final color = ColorUtils.stageColor(stage);

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedStageIndex = i);
                  _stagePageController.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? color.withValues(alpha: 0.14)
                        : theme.cardColor,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isSelected
                          ? color.withValues(alpha: 0.55)
                          : theme.dividerColor,
                      width: 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        Opportunity.formatStageLabel(stage),
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? color
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${stageDeals.length}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isSelected
                              ? color
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // ── Swipeable Kanban Stage Columns ──
        Expanded(
          child: PageView.builder(
            controller: _stagePageController,
            itemCount: stages.length,
            onPageChanged: (index) {
              setState(() => _selectedStageIndex = index);
            },
            itemBuilder: (context, stageIdx) {
              final stage = stages[stageIdx];
              final stageDeals = deals.where((d) => d.stage == stage).toList();
              final stageColor = ColorUtils.stageColor(stage);

              double totalAmount = 0;
              String currency = 'EUR';
              for (final d in stageDeals) {
                if (d.amountValue != null) {
                  totalAmount += d.amountValue!;
                  currency = d.currencyCode;
                }
              }
              final totalFormatted = totalAmount > 0
                  ? Opportunity(
                      id: '_sum',
                      name: '',
                      amountMicros: (totalAmount * 1000000).round(),
                      currencyCode: currency,
                    ).formattedAmount
                  : null;

              return Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.dividerColor, width: 1),
                  ),
                  child: Column(
                    children: [
                      // Column Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                        child: Row(
                          children: [
                            TwentyPillBadge(
                              label: Opportunity.formatStageLabel(stage),
                              color: stageColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${stageDeals.length}',
                              style: theme.textTheme.labelMedium,
                            ),
                            const Spacer(),
                            if (totalFormatted != null)
                              Text(
                                '${l10n.totalValue}: $totalFormatted',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),

                      // Column Cards
                      Expanded(
                        child: stageDeals.isEmpty
                            ? Center(
                                child: Text(
                                  l10n.noOpportunitiesFound,
                                  style: theme.textTheme.bodySmall,
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: () async =>
                                    ref.refresh(opportunitiesProvider.future),
                                child: ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    10,
                                    10,
                                    80,
                                  ),
                                  itemCount: stageDeals.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, idx) {
                                    final deal = stageDeals[idx];
                                    return _OpportunityCard(
                                      deal: deal,
                                      compact: true,
                                      onMoveStage: () =>
                                          _showStagePicker(context, deal),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildListView(BuildContext context, List<Opportunity> deals) {
    final l10n = context.l10n;
    final notifier = ref.read(opportunitiesProvider.notifier);

    return RefreshIndicator(
      onRefresh: () async => ref.refresh(opportunitiesProvider.future),
      child: ListView.separated(
        controller: _listScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 88),
        itemCount: deals.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          if (index == deals.length) {
            if (notifier.hasNextPage) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            return const SizedBox.shrink();
          }

          final deal = deals[index];
          return SwipeActionWrapper(
            itemKey: ValueKey('opp_${deal.id}'),
            confirmTitle: l10n.deleteOpportunity,
            confirmMessage: l10n.deleteOpportunityConfirmMessage(deal.name),
            onDelete: () async {
              if (!await DemoUtils.checkDemoAction(context, ref)) return;
              try {
                await notifier.deleteOpportunity(deal.id);
                if (context.mounted) {
                  SnackbarHelper.showSuccess(context, l10n.opportunityDeleted);
                }
              } catch (e) {
                if (context.mounted) {
                  SnackbarHelper.showError(context, l10n.errorDuringDeletion);
                }
              }
            },
            onEdit: () async {
              if (!await DemoUtils.checkDemoAction(context, ref)) return;
              if (!context.mounted) return;
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => OpportunityFormSheet(existing: deal),
              );
            },
            child: _OpportunityCard(
              deal: deal,
              onMoveStage: () => _showStagePicker(context, deal),
            ),
          );
        },
      ),
    );
  }
}

class _ViewModeToggleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _ViewModeToggleButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? theme.cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(
            icon,
            size: 18,
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  final Opportunity deal;
  final bool compact;
  final VoidCallback onMoveStage;

  const _OpportunityCard({
    required this.deal,
    this.compact = false,
    required this.onMoveStage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stageColor = ColorUtils.stageColor(deal.stage);
    final closeStr = deal.closeDate != null
        ? DateFormat('d MMM y').format(deal.closeDate!.toLocal())
        : null;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/opportunities/${deal.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      deal.name.isNotEmpty ? deal.name : '—',
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (deal.amountValue != null)
                    Text(
                      deal.formattedAmount,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TwentyPillBadge(
                    label: deal.stageLabel,
                    color: stageColor,
                    icon: Icons.swap_horiz_rounded,
                    onTap: onMoveStage,
                  ),
                  if (deal.companyName != null && deal.companyName!.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.business_outlined,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          deal.companyName!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  if (deal.pointOfContactName != null &&
                      deal.pointOfContactName!.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          deal.pointOfContactName!,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  if (closeStr != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.event_outlined,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 3),
                        Text(closeStr, style: theme.textTheme.bodySmall),
                      ],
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

/// Create / Edit bottom sheet for an [Opportunity].
class OpportunityFormSheet extends ConsumerStatefulWidget {
  final Opportunity? existing;
  final String initialStage;
  final String? presetCompanyId;
  final String? presetCompanyName;
  final String? presetContactId;
  final String? presetContactName;

  const OpportunityFormSheet({
    super.key,
    this.existing,
    this.initialStage = 'NEW',
    this.presetCompanyId,
    this.presetCompanyName,
    this.presetContactId,
    this.presetContactName,
  });

  @override
  ConsumerState<OpportunityFormSheet> createState() =>
      _OpportunityFormSheetState();
}

class _OpportunityFormSheetState extends ConsumerState<OpportunityFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late String _currency;
  late String _stage;
  DateTime? _closeDate;
  String? _companyId;
  String? _companyName;
  String? _contactId;
  String? _contactName;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _amountCtrl = TextEditingController(
      text: e?.amountValue != null ? e!.amountValue!.toStringAsFixed(0) : '',
    );
    _currency = e?.currencyCode ?? 'EUR';
    _stage = e?.stage ?? widget.initialStage;
    _closeDate = e?.closeDate;
    _companyId = e?.companyId ?? widget.presetCompanyId;
    _companyName = e?.companyName ?? widget.presetCompanyName;
    _contactId = e?.pointOfContactId ?? widget.presetContactId;
    _contactName = e?.pointOfContactName ?? widget.presetContactName;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final stages = ref.watch(opportunityStagesProvider);
    final activeStages =
        stages.contains(_stage) ? stages : [...stages, _stage];

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 12,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null
                    ? l10n.addOpportunity
                    : l10n.editOpportunity,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameCtrl,
                autofocus: widget.existing == null,
                enabled: !_isLoading,
                decoration: InputDecoration(labelText: l10n.opportunityName),
                validator: (v) =>
                    v?.trim().isEmpty == true ? l10n.requiredField : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _amountCtrl,
                      enabled: !_isLoading,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: l10n.amount),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _currency,
                      decoration: InputDecoration(labelText: l10n.currency),
                      items: const ['EUR', 'USD', 'GBP', 'CHF']
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: _isLoading
                          ? null
                          : (val) {
                              if (val != null) setState(() => _currency = val);
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _stage,
                decoration: InputDecoration(labelText: l10n.stage),
                items: activeStages
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(Opportunity.formatStageLabel(s)),
                      ),
                    )
                    .toList(),
                onChanged: _isLoading
                    ? null
                    : (val) {
                        if (val != null) setState(() => _stage = val);
                      },
              ),
              const SizedBox(height: 14),

              // Company Picker
              _PickerTile(
                label: l10n.company,
                value: _companyName,
                icon: Icons.business_outlined,
                onClear: _companyId == null
                    ? null
                    : () => setState(() {
                          _companyId = null;
                          _companyName = null;
                        }),
                onTap: _isLoading
                    ? null
                    : () async {
                        final picked = await showModalBottomSheet<Company>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const CompanyPickerBottomSheet(),
                        );
                        if (picked != null) {
                          setState(() {
                            _companyId = picked.id;
                            _companyName = picked.name;
                          });
                        }
                      },
              ),
              const SizedBox(height: 12),

              // Point of Contact Picker
              _PickerTile(
                label: l10n.pointOfContact,
                value: _contactName,
                icon: Icons.person_outline,
                onClear: _contactId == null
                    ? null
                    : () => setState(() {
                          _contactId = null;
                          _contactName = null;
                        }),
                onTap: _isLoading
                    ? null
                    : () async {
                        final picked = await showModalBottomSheet<Contact>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const ContactPickerBottomSheet(),
                        );
                        if (picked != null) {
                          setState(() {
                            _contactId = picked.id;
                            _contactName =
                                '${picked.firstName} ${picked.lastName}'.trim();
                          });
                        }
                      },
              ),
              const SizedBox(height: 12),

              // Close Date Picker
              _PickerTile(
                label: l10n.closeDate,
                value: _closeDate != null
                    ? DateFormat('d MMM y').format(_closeDate!.toLocal())
                    : null,
                icon: Icons.event_outlined,
                onClear: _closeDate == null
                    ? null
                    : () => setState(() => _closeDate = null),
                onTap: _isLoading
                    ? null
                    : () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _closeDate ?? now,
                          firstDate: DateTime(now.year - 2),
                          lastDate: DateTime(now.year + 5),
                        );
                        if (picked != null) {
                          setState(() => _closeDate = picked);
                        }
                      },
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                TwentyErrorBanner(message: _errorMessage!),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isLoading ? null : _save,
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        widget.existing == null ? l10n.create : l10n.saveChanges,
                      ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    int? micros;
    final rawAmt = _amountCtrl.text.trim().replaceAll(',', '.');
    if (rawAmt.isNotEmpty) {
      final parsed = double.tryParse(rawAmt);
      if (parsed != null) {
        micros = (parsed * 1000000).round();
      }
    }

    final navigator = Navigator.of(context);
    try {
      final notifier = ref.read(opportunitiesProvider.notifier);
      if (widget.existing == null) {
        await notifier.addOpportunity(
          name: _nameCtrl.text.trim(),
          amountMicros: micros,
          currencyCode: _currency,
          stage: _stage,
          closeDate: _closeDate,
          companyId: _companyId,
          pointOfContactId: _contactId,
        );
        if (mounted) {
          navigator.pop();
          SnackbarHelper.showSuccess(context, l10n.opportunityCreated);
        }
      } else {
        await notifier.updateOpportunity(
          widget.existing!.id,
          name: _nameCtrl.text.trim(),
          amountMicros: micros,
          currencyCode: _currency,
          stage: _stage,
          closeDate: _closeDate,
          clearCloseDate: _closeDate == null,
          companyId: _companyId,
          clearCompany: _companyId == null,
          pointOfContactId: _contactId,
          clearPointOfContact: _contactId == null,
        );
        if (mounted) {
          navigator.pop();
          SnackbarHelper.showSuccess(context, l10n.opportunityUpdated);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }
}

class _PickerTile extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasValue = value != null && value!.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                hasValue ? value! : label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: hasValue
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (hasValue && onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Icon(Icons.close_rounded, size: 18),
              ),
          ],
        ),
      ),
    );
  }
}
