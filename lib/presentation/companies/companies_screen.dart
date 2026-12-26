import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/domain/models/company.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/linked_contacts_widget.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/swipe_action_wrapper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';

class CompaniesScreen extends ConsumerStatefulWidget {
  const CompaniesScreen({super.key});

  @override
  ConsumerState<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends ConsumerState<CompaniesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(companiesProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(companiesProvider.notifier).search(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final companiesAsync = ref.watch(companiesProvider);
    final count = companiesAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Text(l10n.companies),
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
                hintText: l10n.searchCompanies,
                onChanged: _onSearchChanged,
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addCompany,
        onPressed: () async {
          if (!await DemoUtils.checkDemoAction(context, ref)) return;
          if (context.mounted) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (context) => const AddCompanySheet(),
            );
          }
        },
        child: const Icon(Icons.add),
      ),
      body: ConstrainedContent(
        child: companiesAsync.when(
          data: (companies) {
            if (companies.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(companiesProvider.future),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: EmptyStateWidget(
                      icon: Icons.business_outlined,
                      title: l10n.noCompaniesFound,
                      message: l10n.noCompaniesInDatabase,
                    ),
                  ),
                ),
              );
            }
            final notifier = ref.read(companiesProvider.notifier);
            return RefreshIndicator(
              onRefresh: () async => ref.refresh(companiesProvider.future),
              child: ListView.separated(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(0, 6, 0, 88),
                itemCount: companies.length + 1,
                separatorBuilder: (context, index) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  if (index == companies.length) {
                    if (notifier.hasNextPage) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }
                  final company = companies[index];
                  return SwipeActionWrapper(
                    itemKey: ValueKey('company_${company.id}'),
                    confirmTitle: l10n.deleteCompany,
                    confirmMessage:
                        l10n.deleteCompanyConfirmMessage(company.name),
                    onDelete: () async {
                      if (!await DemoUtils.checkDemoAction(context, ref)) return;
                      try {
                        await ref
                            .read(companiesProvider.notifier)
                            .deleteCompany(company.id);
                      } catch (e) {
                        if (context.mounted) {
                          SnackbarHelper.showError(
                            context,
                            '${l10n.errorDuringDeletion}: ${e.toString().replaceAll('Exception: ', '')}',
                          );
                        }
                      }
                    },
                    onEdit: () async {
                      if (!await DemoUtils.checkDemoAction(context, ref)) return;
                      if (context.mounted) {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (context) =>
                              EditCompanySheet(company: company),
                        );
                      }
                    },
                    child: Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.push('/companies/${company.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Hero(
                                tag: 'company-logo-${company.id}',
                                child: TwentyAvatar(
                                  label: company.name,
                                  imageUrl: company.logoUrl,
                                  size: 42,
                                  isSquare: true,
                                  fallbackIcon: Icons.business,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      company.name,
                                      style: theme.textTheme.titleMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (company.domainName != null ||
                                        company.industry != null ||
                                        company.employeesCount != null) ...[
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          if (company.domainName != null)
                                            Text(
                                              company.domainName!,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: theme.colorScheme.primary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          if (company.industry != null)
                                            Text(
                                              company.industry!,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          if (company.employeesCount != null)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.people_outline,
                                                  size: 13,
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  '${company.employeesCount}',
                                                  style:
                                                      theme.textTheme.bodySmall,
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    LinkedContactsWidget(
                                      entityId: company.id,
                                      type: LinkedContactType.company,
                                      isCompact: true,
                                    ),
                                  ],
                                ),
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
                    ),
                  );
                },
              ),
            );
          },
          loading: () => const ListSkeleton(),
          error: (err, stack) => ErrorStateWidget(
            title: l10n.loadingError,
            message: err.toString().replaceAll('Exception: ', ''),
            onRetry: () => ref.invalidate(companiesProvider),
          ),
        ),
      ),
    );
  }
}

class AddCompanySheet extends ConsumerStatefulWidget {
  const AddCompanySheet({super.key});

  @override
  ConsumerState<AddCompanySheet> createState() => AddCompanySheetState();
}

class AddCompanySheetState extends ConsumerState<AddCompanySheet> {
  final _nameController = TextEditingController();
  final _domainController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _domainController.dispose();
    super.dispose();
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
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.newCompany,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: l10n.companyName),
                validator: (v) =>
                    v?.trim().isEmpty == true ? l10n.requiredField : null,
                enabled: !_isLoading,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _domainController,
                decoration: InputDecoration(
                  labelText: l10n.domainOrWebsite,
                  hintText: 'e.g. example.com',
                ),
                keyboardType: TextInputType.url,
                enabled: !_isLoading,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                TwentyErrorBanner(message: _errorMessage!),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isLoading
                    ? null
                    : () async {
                        setState(() => _errorMessage = null);
                        if (_formKey.currentState!.validate()) {
                          setState(() => _isLoading = true);
                          final navigator = Navigator.of(context);
                          try {
                            await ref
                                .read(companiesProvider.notifier)
                                .addCompany(
                                  name: _nameController.text.trim(),
                                  domainName:
                                      _domainController.text.trim().isNotEmpty
                                          ? _domainController.text.trim()
                                          : null,
                                );

                            if (context.mounted) {
                              navigator.pop();
                              SnackbarHelper.showSuccess(
                                context,
                                l10n.companyCreated,
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              String errorMsg = e.toString();
                              if (errorMsg.contains('Exception:')) {
                                errorMsg =
                                    errorMsg.replaceAll('Exception:', '').trim();
                              }
                              setState(() {
                                _isLoading = false;
                                _errorMessage = errorMsg;
                              });
                            }
                          }
                        }
                      },
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.saveCompany),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class EditCompanySheet extends ConsumerStatefulWidget {
  final Company company;

  const EditCompanySheet({super.key, required this.company});

  @override
  ConsumerState<EditCompanySheet> createState() => EditCompanySheetState();
}

class EditCompanySheetState extends ConsumerState<EditCompanySheet> {
  late TextEditingController _nameController;
  late TextEditingController _domainController;
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.company.name);
    _domainController =
        TextEditingController(text: widget.company.domainName ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _domainController.dispose();
    super.dispose();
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
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.editCompany,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: l10n.companyName),
                validator: (v) =>
                    v?.trim().isEmpty == true ? l10n.requiredField : null,
                enabled: !_isLoading,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _domainController,
                decoration: InputDecoration(
                  labelText: l10n.domainOrWebsite,
                  hintText: 'e.g. example.com',
                ),
                keyboardType: TextInputType.url,
                enabled: !_isLoading,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                TwentyErrorBanner(message: _errorMessage!),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isLoading
                    ? null
                    : () async {
                        setState(() => _errorMessage = null);
                        if (_formKey.currentState!.validate()) {
                          setState(() => _isLoading = true);
                          final navigator = Navigator.of(context);
                          try {
                            await ref
                                .read(companiesProvider.notifier)
                                .updateCompany(
                                  widget.company.id,
                                  name: _nameController.text.trim(),
                                  domainName: _domainController.text.trim(),
                                );

                            if (context.mounted) {
                              navigator.pop();
                              SnackbarHelper.showSuccess(
                                context,
                                l10n.companyUpdated,
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              String errorMsg = e.toString();
                              if (errorMsg.contains('Exception:')) {
                                errorMsg =
                                    errorMsg.replaceAll('Exception:', '').trim();
                              }
                              setState(() {
                                _isLoading = false;
                                _errorMessage = errorMsg;
                              });
                            }
                          }
                        }
                      },
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.saveChanges),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}
