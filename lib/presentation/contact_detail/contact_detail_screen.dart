import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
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
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/domain/models/metadata/field_metadata.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/domain/services/contact_share_service.dart';
import 'package:pocketcrm/presentation/contact_detail/voice_note_sheet.dart';
import 'package:pocketcrm/presentation/contacts/edit_contact_sheet.dart';
import 'package:pocketcrm/presentation/opportunities/opportunities_screen.dart';
import 'package:pocketcrm/presentation/shared/dialog_helper.dart';
import 'package:pocketcrm/presentation/shared/edit_fields_sheet.dart';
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
import 'package:pocketcrm/shared/widgets/custom_field_edit_dialog.dart';
import 'package:pocketcrm/shared/widgets/task_card.dart';

class ContactDetailScreen extends ConsumerStatefulWidget {
  final String id;
  const ContactDetailScreen({super.key, required this.id});

  @override
  ConsumerState<ContactDetailScreen> createState() =>
      _ContactDetailScreenState();
}

class _ContactDetailScreenState extends ConsumerState<ContactDetailScreen> {
  bool _isSharing = false;
  int _selectedSection = 0; // 0 = Details & Notes, 1 = Notes only, 2 = Tasks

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

  Future<void> _launchCall(Contact contact) async {
    final l10n = context.l10n;
    if (contact.phone == null || contact.phone!.isEmpty) return;
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Calls are only supported on mobile devices')),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: contact.phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.unableStartCall)),
      );
    }
  }

  Future<void> _launchWhatsApp(Contact contact) async {
    if (contact.phone == null || contact.phone!.isEmpty) return;
    final digits = contact.phone!.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$digits');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _launchEmail(Contact contact) async {
    final l10n = context.l10n;
    if (contact.email == null || contact.email!.isEmpty) return;
    final uri = Uri(scheme: 'mailto', path: contact.email);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.unableOpenEmail)),
      );
    }
  }

  Future<void> _shareVCard(Contact contact, BuildContext btnContext) async {
    setState(() => _isSharing = true);
    try {
      final box = btnContext.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await ContactShareService().shareContact(
        contact,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(context, 'Unable to share contact: $e');
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _saveToDeviceContacts(Contact contact) async {
    if (await fc.FlutterContacts.permissions.request(fc.PermissionType.write) ==
        fc.PermissionStatus.granted) {
      final emails = contact.email != null
          ? [fc.Email(address: contact.email!)]
          : <fc.Email>[];
      final phones = contact.phone != null
          ? [fc.Phone(number: contact.phone!)]
          : <fc.Phone>[];
      final newContact = fc.Contact(
        name: fc.Name(first: contact.firstName, last: contact.lastName),
        emails: emails,
        phones: phones,
      );
      await fc.FlutterContacts.native.showCreator(contact: newContact);
    }
  }

  Future<void> _confirmDelete(Contact contact) async {
    final l10n = context.l10n;
    if (!await DemoUtils.checkDemoAction(context, ref)) return;
    if (!mounted) return;

    final confirm = await DialogHelper.showDeleteConfirmDialog(
      context: context,
      title: l10n.deleteContact,
      message: l10n.deleteContactConfirmMessage(
        '${contact.firstName} ${contact.lastName}',
      ),
    );

    if (confirm && mounted) {
      try {
        await ref.read(contactsProvider.notifier).deleteContact(widget.id);
        if (mounted) {
          Navigator.of(context).pop();
          SnackbarHelper.showSuccess(context, l10n.contactDeleted);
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
    final detailAsync = ref.watch(contactDetailProvider(widget.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.contactDetails),
        actions: [
          if (detailAsync.hasValue)
            WorkflowActionButton(
              objectType: 'person',
              recordId: widget.id,
            ),
          if (detailAsync.hasValue)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.editContact,
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => EditContactSheet(contact: detailAsync.value!),
                );
              },
            ),
          if (detailAsync.hasValue)
            Builder(
              builder: (btnContext) => PopupMenuButton<String>(
                icon: _isSharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.more_horiz_rounded),
                tooltip: l10n.moreActions,
                onSelected: (action) {
                  final contact = detailAsync.value!;
                  switch (action) {
                    case 'share':
                      _shareVCard(contact, btnContext);
                      break;
                    case 'save_phone':
                      _saveToDeviceContacts(contact);
                      break;
                    case 'delete':
                      _confirmDelete(contact);
                      break;
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'share',
                    child: Row(
                      children: [
                        Icon(
                          !kIsWeb && Platform.isIOS
                              ? Icons.ios_share
                              : Icons.share_outlined,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Text(l10n.shareContact),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'save_phone',
                    child: Row(
                      children: [
                        const Icon(Icons.person_add_alt_1_outlined, size: 19),
                        const SizedBox(width: 10),
                        Text(l10n.saveToDeviceContacts),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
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
                          l10n.deleteContact,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      floatingActionButton: detailAsync.whenOrNull(
        data: (contact) {
          final fullName = '${contact.firstName} ${contact.lastName}'.trim();
          if (_selectedSection == 3) {
            return FloatingActionButton.extended(
              heroTag: 'contact_deal_fab',
              onPressed: () async {
                if (!await DemoUtils.checkDemoAction(context, ref)) return;
                if (!context.mounted) return;
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => OpportunityFormSheet(
                    presetContactId: contact.id,
                    presetContactName: fullName,
                    presetCompanyId: contact.companyId,
                    presetCompanyName: contact.companyName,
                  ),
                );
              },
              icon: const Icon(Icons.add, size: 20),
              label: Text(l10n.addOpportunity),
            );
          }
          if (_selectedSection == 2) {
            return FloatingActionButton.extended(
              heroTag: 'contact_task_fab',
              onPressed: () async {
                if (!await DemoUtils.checkDemoAction(context, ref)) return;
                if (!context.mounted) return;
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AddTaskSheet(
                    initialContactId: contact.id,
                    initialTargetName: fullName,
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
                  heroTag: 'mic_fab',
                  tooltip: l10n.voiceNote,
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VoiceNoteSheet(contactId: contact.id),
                    );
                  },
                  child: const Icon(Icons.mic_none_rounded),
                ),
              if (PlatformUtils.isMobile) const SizedBox(width: 12),
              FloatingActionButton.extended(
                heroTag: 'note_fab',
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _AddNoteSheet(contactId: contact.id),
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
        data: (contact) => _buildDetail(context, contact),
        loading: () => const DetailSkeleton(),
        error: (err, stack) => ErrorStateWidget(
          title: l10n.loadingError,
          message: err.toString().replaceAll('Exception: ', ''),
          onRetry: () => ref.invalidate(contactDetailProvider(widget.id)),
        ),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, Contact contact) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final fullName = '${contact.firstName} ${contact.lastName}'.trim();

    final metadataAsync = ref.watch(workspaceMetadataProvider);
    List<FieldMetadata> personFields = [];
    ObjectMetadata? personMetadata;
    if (metadataAsync.hasValue) {
      personMetadata = metadataAsync.value!
          .where((e) => e.nameSingular.toLowerCase() == 'person')
          .firstOrNull;
      if (personMetadata != null) {
        const standardPersonFields = {
          'id', 'name', 'emails', 'phones', 'avatarUrl', 'company',
          'createdAt', 'updatedAt', 'deletedAt', 'createdBy', 'updatedBy',
          'intro', 'jobTitle', 'linkedinLink', 'xLink', 'position',
          'workLocation', 'performanceRating', 'searchVector', 'city',
        };
        const excludedFieldTypes = {
          'RELATION', 'RICH_TEXT', 'LINKS', 'PHONES', 'EMAILS', 'ADDRESS',
        };
        final stdLower =
            standardPersonFields.map((s) => s.toLowerCase()).toSet();
        personFields = personMetadata.fields
            .where((f) =>
                f.isActive &&
                !stdLower.contains(f.name.toLowerCase()) &&
                !f.name.toLowerCase().contains('search') &&
                !f.name.toLowerCase().contains('position') &&
                !excludedFieldTypes.contains(f.type))
            .toList();
      }
    }
    final personFieldNames = personFields.map((f) => f.name).toList();
    personFields = applyFieldPrefs(
      personFields,
      ref.watch(dynamicFieldPrefsProvider('person')),
    );

    final hasPhone = contact.phone != null && contact.phone!.trim().isNotEmpty;
    final hasEmail = contact.email != null && contact.email!.trim().isNotEmpty;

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
                  TwentyAvatar(
                    label: fullName,
                    imageUrl: contact.avatarUrl,
                    size: 56,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName.isNotEmpty ? fullName : '—',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (contact.jobTitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            contact.jobTitle!,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                        if (contact.companyName != null ||
                            contact.city != null) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (contact.companyName != null)
                                TwentyPillBadge(
                                  label: contact.companyName!,
                                  icon: Icons.business_outlined,
                                  color: theme.colorScheme.primary,
                                  onTap: contact.companyId != null
                                      ? () => context.push(
                                            '/companies/${contact.companyId}',
                                          )
                                      : null,
                                ),
                              if (contact.city != null)
                                TwentyPillBadge(
                                  label: contact.city!,
                                  icon: Icons.location_on_outlined,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                            ],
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
                  icon: Icons.call_outlined,
                  label: l10n.call,
                  onTap: hasPhone ? () => _launchCall(contact) : null,
                ),
                TwentyQuickActionItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: l10n.whatsapp,
                  accentColor: const Color(0xFF16A34A),
                  onTap: hasPhone ? () => _launchWhatsApp(contact) : null,
                ),
                TwentyQuickActionItem(
                  icon: Icons.mail_outline_rounded,
                  label: l10n.email,
                  onTap: hasEmail ? () => _launchEmail(contact) : null,
                ),
                if (PlatformUtils.isMobile)
                  TwentyQuickActionItem(
                    icon: Icons.mic_none_rounded,
                    label: l10n.voiceNote,
                    onTap: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VoiceNoteSheet(contactId: contact.id),
                    ),
                  ),
                TwentyQuickActionItem(
                  icon: Icons.bolt_rounded,
                  label: l10n.workflows,
                  onTap: () => WorkflowBottomSheet.show(
                    context,
                    objectType: 'person',
                    recordId: contact.id,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Contextual Twenty Section Switcher ──
            _DetailSectionTabs(
              selectedIndex: _selectedSection,
              tabs: [l10n.overviewTab, l10n.notes, l10n.tasks, l10n.dealsTab],
              onSelected: (idx) {
                HapticFeedback.selectionClick();
                setState(() => _selectedSection = idx);
              },
            ),
            const SizedBox(height: 14),

            if (_selectedSection == 0) ...[
              // ── Contact Info & Custom Fields ──
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.mail_outline_rounded,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        contact.email ?? '—',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: hasEmail
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      subtitle: Text(l10n.email),
                      trailing: hasEmail
                          ? Icon(
                              Icons.north_east_rounded,
                              size: 16,
                              color: theme.colorScheme.primary,
                            )
                          : null,
                      onTap: hasEmail ? () => _launchEmail(contact) : null,
                      onLongPress: hasEmail
                          ? () {
                              Clipboard.setData(
                                ClipboardData(text: contact.email!),
                              );
                              SnackbarHelper.showInfo(
                                context,
                                l10n.copiedToClipboard,
                              );
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.phone_outlined,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        contact.phone ?? '—',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: hasPhone
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      subtitle: Text(l10n.phone),
                      trailing: hasPhone
                          ? Icon(
                              Icons.call_made_rounded,
                              size: 16,
                              color: theme.colorScheme.primary,
                            )
                          : null,
                      onTap: hasPhone ? () => _launchCall(contact) : null,
                      onLongPress: hasPhone
                          ? () {
                              Clipboard.setData(
                                ClipboardData(text: contact.phone!),
                              );
                              SnackbarHelper.showInfo(
                                context,
                                l10n.copiedToClipboard,
                              );
                            }
                          : null,
                    ),
                    if (personFieldNames.isNotEmpty) ...[
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('person_edit_fields'),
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
                            objectType: 'person',
                            metadata: personMetadata!,
                            candidateFieldNames: personFieldNames,
                          ),
                        ),
                      ),
                      ...personFields.map((field) {
                        final value = contact.customFields[field.name];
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
                                entityId: contact.id,
                                entityType: 'person',
                                fieldName: field.name,
                                initialValue: value,
                                metadata: field,
                                onSave: (updatedFields) async {
                                  await ref
                                      .read(contactsProvider.notifier)
                                      .updateContact(
                                        contact.id,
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
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.notes, style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 10),
              _NotesList(contactId: contact.id),
            ] else if (_selectedSection == 1) ...[
              _NotesList(contactId: contact.id),
            ] else if (_selectedSection == 2) ...[
              _LinkedTasksSection(
                targetId: contact.id,
                targetType: 'person',
                targetName: fullName,
              ),
            ] else ...[
              _ContactDealsList(contactId: contact.id),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailSectionTabs extends StatelessWidget {
  final int selectedIndex;
  final List<String> tabs;
  final ValueChanged<int> onSelected;

  const _DetailSectionTabs({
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

class _LinkedTasksSection extends ConsumerWidget {
  final String targetId;
  final String targetType;
  final String targetName;

  const _LinkedTasksSection({
    required this.targetId,
    required this.targetType,
    required this.targetName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(tasksProvider);

    return tasksAsync.when(
      data: (tasks) {
        final linked = tasks
            .where((t) =>
                t.contactId == targetId &&
                (t.targetType == null || t.targetType == targetType))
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

class _ContactDealsList extends ConsumerWidget {
  final String contactId;

  const _ContactDealsList({required this.contactId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dealsAsync = ref.watch(contactOpportunitiesProvider(contactId));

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

class _NotesList extends ConsumerWidget {
  final String contactId;
  const _NotesList({required this.contactId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notesAsync = ref.watch(contactNotesProvider(contactId));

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
              NoteCard(note: notes[index], contactId: contactId),
        );
      },
      loading: () => const ListSkeleton(shrinkWrap: true, itemCount: 2),
      error: (err, stack) => Center(child: Text('Error loading notes: $err')),
    );
  }
}

class _AddNoteSheet extends ConsumerStatefulWidget {
  final String contactId;
  const _AddNoteSheet({required this.contactId});

  @override
  ConsumerState<_AddNoteSheet> createState() => _AddNoteSheetState();
}

class _AddNoteSheetState extends ConsumerState<_AddNoteSheet> {
  final _bodyController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!await DemoUtils.checkDemoAction(context, ref)) return;

    final text = _bodyController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await ref
          .read(contactNotesProvider(widget.contactId).notifier)
          .addNote(widget.contactId, text);
      if (mounted) {
        Navigator.of(context).pop();
        SnackbarHelper.showSuccess(context, context.l10n.noteSaved);
      }
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(context, 'Error: $e');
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
