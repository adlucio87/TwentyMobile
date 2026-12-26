import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/core/utils/platform_utils.dart';
import 'package:pocketcrm/presentation/contacts/edit_contact_sheet.dart';
import 'package:pocketcrm/presentation/scan/scan_card_screen.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/swipe_action_wrapper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';
import 'package:pocketcrm/shared/widgets/phone_input_field.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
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
      ref.read(contactsProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(contactsProvider.notifier).search(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final contactsAsync = ref.watch(contactsProvider);
    final count = contactsAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Text(l10n.contacts),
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
          if (PlatformUtils.supportsScan)
            IconButton(
              icon: const Icon(Icons.document_scanner_outlined),
              tooltip: l10n.scanBusinessCard,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ScanCardScreen()),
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
                hintText: l10n.searchContacts,
                onChanged: _onSearchChanged,
              ),
            ),
          ),
        ),
      ),
      body: ConstrainedContent(
        child: contactsAsync.when(
          data: (contacts) {
            if (contacts.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(contactsProvider.future),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: EmptyStateWidget(
                      icon: Icons.people_outline,
                      title: l10n.noContactsFound,
                      message: l10n.noResultsMatchSearch,
                    ),
                  ),
                ),
              );
            }
            final notifier = ref.read(contactsProvider.notifier);
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(contactsProvider);
                await ref.read(contactsProvider.future);
              },
              child: ListView.separated(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: contacts.length + 1,
                separatorBuilder: (context, index) => const SizedBox(height: 6),
                padding: const EdgeInsets.fromLTRB(0, 6, 0, 88),
                itemBuilder: (context, index) {
                  if (index == contacts.length) {
                    if (notifier.hasNextPage) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      );
                    }
                    return const SizedBox.shrink();
                  }
                  final contact = contacts[index];
                  final fullName = '${contact.firstName} ${contact.lastName}'.trim();
                  return SwipeActionWrapper(
                    itemKey: ValueKey('contact_${contact.id}'),
                    confirmTitle: l10n.deleteContact,
                    confirmMessage: l10n.deleteContactConfirmMessage(fullName),
                    onDelete: () async {
                      if (!await DemoUtils.checkDemoAction(context, ref)) return;
                      try {
                        await ref
                            .read(contactsProvider.notifier)
                            .deleteContact(contact.id);
                        if (context.mounted) {
                          SnackbarHelper.showSuccess(context, l10n.contactDeleted);
                        }
                      } catch (e) {
                        if (context.mounted) {
                          SnackbarHelper.showError(context, l10n.errorDuringDeletion);
                        }
                      }
                    },
                    onEdit: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => EditContactSheet(contact: contact),
                      );
                    },
                    child: Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.push('/contacts/${contact.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              TwentyAvatar(
                                label: fullName,
                                imageUrl: contact.avatarUrl,
                                size: 42,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fullName.isNotEmpty ? fullName : '—',
                                      style: theme.textTheme.titleMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        if (contact.companyName != null &&
                                            contact.companyName!.isNotEmpty) ...[
                                          Icon(
                                            Icons.business_outlined,
                                            size: 13,
                                            color: theme.colorScheme.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              contact.companyName!,
                                              style: theme.textTheme.bodySmall?.copyWith(
                                                color: theme.colorScheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ] else
                                          Expanded(
                                            child: Text(
                                              contact.email ??
                                                  contact.phone ??
                                                  l10n.noDetailsAvailable,
                                              style: theme.textTheme.bodySmall,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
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
            onRetry: () => ref.invalidate(contactsProvider),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addContact,
        onPressed: () async {
          if (!await DemoUtils.checkDemoAction(context, ref)) return;
          if (context.mounted) _showAddContactDialog(context);
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showAddContactDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => const AddContactSheet(),
    );
  }
}

class AddContactSheet extends ConsumerStatefulWidget {
  const AddContactSheet({super.key});

  @override
  ConsumerState<AddContactSheet> createState() => AddContactSheetState();
}

class AddContactSheetState extends ConsumerState<AddContactSheet> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  String? _errorMessage;

  bool _isValidEmail(String email) {
    if (email.isEmpty) return true;
    return email.contains('@') && email.contains('.');
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.newContact,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  IconButton(
                    icon: const Icon(Icons.import_contacts_outlined),
                    tooltip: l10n.importFromContacts,
                    onPressed: _isLoading
                        ? null
                        : () async {
                            if (await fc.FlutterContacts.permissions.request(
                                  fc.PermissionType.read,
                                ) ==
                                fc.PermissionStatus.granted) {
                              final pickedContact =
                                  await fc.FlutterContacts.native.showPicker(
                                properties: {
                                  fc.ContactProperty.name,
                                  fc.ContactProperty.phone,
                                  fc.ContactProperty.email,
                                },
                              );
                              if (pickedContact != null) {
                                fc.Contact? contact = pickedContact;
                                if (contact.phones.isEmpty &&
                                    contact.emails.isEmpty &&
                                    pickedContact.id != null) {
                                  contact = await fc.FlutterContacts.get(
                                        pickedContact.id!,
                                        properties: {
                                          fc.ContactProperty.name,
                                          fc.ContactProperty.phone,
                                          fc.ContactProperty.email,
                                        },
                                        androidLookup: Platform.isAndroid,
                                      ) ??
                                      pickedContact;
                                }

                                setState(() {
                                  final dName = contact?.displayName ?? '';
                                  final fName = contact?.name?.first ?? '';
                                  final lName = contact?.name?.last ?? '';

                                  final String firstName = fName.isNotEmpty
                                      ? fName
                                      : (dName.isNotEmpty
                                          ? dName.split(' ').first
                                          : '');
                                  final String lastName = lName.isNotEmpty
                                      ? lName
                                      : (dName.contains(' ')
                                          ? dName.split(' ').sublist(1).join(' ')
                                          : '');

                                  _firstNameController.text = firstName;
                                  _lastNameController.text = lastName;

                                  final loadedContact = contact;
                                  if (loadedContact != null &&
                                      loadedContact.phones.isNotEmpty) {
                                    final phoneObj =
                                        loadedContact.phones.firstWhere(
                                      (p) =>
                                          p.number.trim().isNotEmpty ||
                                          (p.normalizedNumber?.trim().isNotEmpty ??
                                              false),
                                      orElse: () => loadedContact.phones.first,
                                    );
                                    final phone = phoneObj.number.trim().isNotEmpty
                                        ? phoneObj.number.trim()
                                        : (phoneObj.normalizedNumber?.trim() ?? '');
                                    _phoneController.text = phone;
                                  }
                                  if (loadedContact != null &&
                                      loadedContact.emails.isNotEmpty) {
                                    final email = loadedContact.emails
                                        .firstWhere(
                                          (e) => e.address.trim().isNotEmpty,
                                          orElse: () => loadedContact.emails.first,
                                        )
                                        .address
                                        .trim();
                                    _emailController.text = email;
                                  }
                                });
                              }
                            }
                          },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _firstNameController,
                decoration: InputDecoration(labelText: l10n.firstName),
                validator: (v) => v?.isEmpty == true ? l10n.requiredField : null,
                enabled: !_isLoading,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _lastNameController,
                decoration: InputDecoration(labelText: l10n.lastName),
                validator: (v) =>
                    v?.trim().isEmpty == true ? l10n.requiredField : null,
                enabled: !_isLoading,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(labelText: l10n.email),
                keyboardType: TextInputType.emailAddress,
                validator: (v) =>
                    !_isValidEmail(v ?? '') ? l10n.invalidEmailFormat : null,
                enabled: !_isLoading,
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.phoneMobile,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  AbsorbPointer(
                    absorbing: _isLoading,
                    child: PhoneInputField(
                      key: ValueKey('phone_${_phoneController.text}'),
                      initialValue: _phoneController.text,
                      onChanged: (val) {
                        _phoneController.text = val ?? '';
                      },
                    ),
                  ),
                ],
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
                            await ref.read(contactsProvider.notifier).addContact(
                                  firstName: _firstNameController.text.trim(),
                                  lastName: _lastNameController.text.trim(),
                                  email: _emailController.text.trim().isNotEmpty
                                      ? _emailController.text.trim()
                                      : null,
                                  phone: _phoneController.text.trim().isNotEmpty
                                      ? _phoneController.text.trim()
                                      : null,
                                );

                            if (context.mounted) {
                              navigator.pop();
                              SnackbarHelper.showSuccess(
                                context,
                                l10n.contactAdded,
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              String errorMsg = e.toString();
                              if (errorMsg.contains('INVALID_PHONE_NUMBER')) {
                                errorMsg =
                                    'The phone number (${_phoneController.text}) is invalid or the international prefix is incorrect.';
                              } else if (errorMsg.contains(
                                'Provided phone number is invalid',
                              )) {
                                errorMsg = 'Phone number rejected by server.';
                              } else if (errorMsg.contains('Exception:')) {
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
                    : Text(l10n.saveContact),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}
