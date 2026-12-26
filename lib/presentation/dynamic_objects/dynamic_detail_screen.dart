import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/di/dynamic_object_provider.dart';
import 'package:pocketcrm/core/di/dynamic_preferences_provider.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/theme/app_colors.dart';
import 'package:pocketcrm/domain/models/dynamic_field_prefs.dart';
import 'package:pocketcrm/domain/models/dynamic_record.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/presentation/dynamic_objects/dynamic_form_screen.dart';
import 'package:pocketcrm/presentation/shared/edit_fields_sheet.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/presentation/workflows/workflow_action_button.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';

/// Generic detail screen for any dynamic object record
class DynamicDetailScreen extends ConsumerWidget {
  final String objectType;
  final String id;

  const DynamicDetailScreen({
    super.key,
    required this.objectType,
    required this.id,
  });

  IconData _getIconForFieldType(String type) {
    switch (type.toUpperCase()) {
      case 'TEXT':
      case 'FULL_NAME':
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
      case 'EMAILS':
        return Icons.email_outlined;
      case 'PHONE':
      case 'PHONES':
        return Icons.phone_outlined;
      case 'URL':
      case 'LINKS':
        return Icons.link_rounded;
      case 'RELATION':
        return Icons.link_rounded;
      case 'RATING':
        return Icons.star_outline_rounded;
      case 'ADDRESS':
        return Icons.location_on_outlined;
      case 'UUID':
        return Icons.fingerprint;
      default:
        return Icons.tune_rounded;
    }
  }

  String _formatValue(dynamic value, String type) {
    if (value == null) return '—';

    switch (type.toUpperCase()) {
      case 'BOOLEAN':
        return value == true ? 'Yes' : 'No';
      case 'DATE':
      case 'DATE_TIME':
        final dt = DateTime.tryParse(value.toString());
        if (dt != null) {
          return type.toUpperCase() == 'DATE'
              ? '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}'
              : '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        }
        return value.toString();
      case 'CURRENCY':
        if (value is Map) {
          final amount = value['amountMicros'];
          final currency = value['currencyCode'] ?? '';
          if (amount != null) {
            final formatted = (amount / 1000000).toStringAsFixed(2);
            return '$currency $formatted'.trim();
          }
        }
        return value.toString();
      case 'FULL_NAME':
        if (value is Map) {
          final first = value['firstName'] ?? '';
          final last = value['lastName'] ?? '';
          return '$first $last'.trim();
        }
        return value.toString();
      case 'LINKS':
        if (value is Map) {
          return value['primaryLinkUrl'] ??
              value['primaryLinkLabel'] ??
              value.toString();
        }
        return value.toString();
      case 'EMAILS':
        if (value is Map) {
          return value['primaryEmail'] ?? value.toString();
        }
        return value.toString();
      case 'PHONES':
        if (value is Map) {
          final code = value['primaryPhoneCallingCode'] ?? '';
          final number = value['primaryPhoneNumber'] ?? '';
          return '$code$number'.trim();
        }
        return value.toString();
      case 'ADDRESS':
        if (value is Map) {
          final parts = <String>[
            value['addressStreet1'],
            value['addressCity'],
            value['addressState'],
            value['addressPostcode'],
            value['addressCountry'],
          ].whereType<String>().where((s) => s.isNotEmpty).toList();
          return parts.isNotEmpty ? parts.join(', ') : '—';
        }
        return value.toString();
      case 'RATING':
        return value.toString();
      case 'RELATION':
      case 'ACTOR':
        if (value is Map) {
          final nameObj = value['name'];
          final titleObj = value['title'];
          final subjectObj = value['subject'];

          if (nameObj is Map) {
            final first = nameObj['firstName'] ?? '';
            final last = nameObj['lastName'] ?? '';
            return '$first $last'.trim();
          } else if (nameObj != null) {
            return nameObj.toString();
          } else if (titleObj != null) {
            return titleObj.toString();
          } else if (subjectObj != null) {
            return subjectObj.toString();
          }

          if (value.containsKey('id')) {
            return 'ID: ${value['id']}';
          }
        }
        return value.toString();
      case 'RICH_TEXT_V2':
        if (value is Map) {
          return value['blocknote']?.toString() ?? value.toString();
        }
        return value.toString();
      default:
        if (value is List) return value.join(', ');
        if (value is Map) return value.values.where((v) => v != null).join(', ');
        return value.toString();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final recordAsync = ref.watch(
      dynamicRecordDetailProvider(objectType: objectType, id: id),
    );
    final metadataAsync = ref.watch(workspaceMetadataProvider);
    final prefs = ref.watch(dynamicFieldPrefsProvider(objectType));

    final objectMetadata = metadataAsync.valueOrNull
        ?.where((m) => m.nameSingular == objectType)
        .firstOrNull;
    final singularLabel = objectMetadata?.labelSingular ?? objectType;

    return Scaffold(
      appBar: AppBar(
        title: Text(singularLabel),
        actions: [
          if (recordAsync.hasValue)
            WorkflowActionButton(
              objectType: objectType,
              recordId: id,
            ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              if (objectMetadata != null && recordAsync.valueOrNull != null) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => DynamicFormScreen(
                      metadata: objectMetadata,
                      existingRecord: recordAsync.value,
                    ),
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: l10n.editFields,
            onPressed: () {
              if (objectMetadata != null) {
                showEditFieldsSheet(
                  context,
                  objectType: objectMetadata.nameSingular,
                  metadata: objectMetadata,
                );
              }
            },
          ),
        ],
      ),
      body: ConstrainedContent(
        child: recordAsync.when(
          data: (record) => _buildDetail(context, record, objectMetadata, prefs),
          loading: () => const DetailSkeleton(),
          error: (err, _) => ErrorStateWidget(
            title: l10n.loadingError,
            message: err.toString(),
            onRetry: () => ref.invalidate(
              dynamicRecordDetailProvider(objectType: objectType, id: id),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetail(
    BuildContext context,
    DynamicRecord record,
    ObjectMetadata? metadata,
    DynamicFieldPrefs prefs,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final localeStr = Localizations.localeOf(context).toString();

    const hiddenInternalFields = {
      'id', 'name', 'createdAt', 'updatedAt', 'deletedAt', '__typename',
    };
    final displayFields = metadata?.fields
            .where((f) =>
                f.isActive &&
                !hiddenInternalFields.contains(f.name) &&
                !f.name.toLowerCase().contains('search') &&
                !f.name.toLowerCase().contains('position') &&
                !prefs.hiddenFields.contains(f.name))
            .toList() ??
        [];

    displayFields.sort((a, b) {
      final indexA = prefs.orderedFields.indexOf(a.name);
      final indexB = prefs.orderedFields.indexOf(b.name);

      if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
      if (indexA != -1) return -1;
      if (indexB != -1) return 1;

      final valA = record.data[a.name];
      final valB = record.data[b.name];

      bool isEmpty(dynamic v) {
        if (v == null) return true;
        if (v is String) return v.trim().isEmpty;
        if (v is List) return v.isEmpty;
        if (v is Map) return v.isEmpty || v.values.every((val) => val == null);
        return false;
      }

      final aEmpty = isEmpty(valA);
      final bEmpty = isEmpty(valB);

      if (aEmpty && !bEmpty) return 1;
      if (!aEmpty && bEmpty) return -1;

      return (a.label ?? a.name).compareTo(b.label ?? b.name);
    });

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor, width: 1),
            ),
            child: Row(
              children: [
                TwentyAvatar(
                  label: record.displayName,
                  size: 52,
                  isSquare: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.displayName,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (record.createdAt != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          formatRelativeDate(
                            record.createdAt!,
                            l10n,
                            locale: localeStr,
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (displayFields.isNotEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: Text(
                      l10n.overviewTab,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ...displayFields.map((field) {
                    final value = record.data[field.name];
                    final formattedValue = _formatValue(value, field.type);
                    final label = field.label ?? field.name;
                    final icon = _getIconForFieldType(field.type);

                    return _FieldTile(
                      icon: icon,
                      label: label,
                      value: formattedValue,
                      fieldType: field.type,
                      fieldName: field.name,
                      rawValue: value,
                    );
                  }),
                  const SizedBox(height: 8),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FieldTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String fieldType;
  final String fieldName;
  final dynamic rawValue;

  const _FieldTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.fieldType,
    required this.fieldName,
    this.rawValue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final upperType = fieldType.toUpperCase();
    final isRating = upperType == 'RATING';
    final isBoolean = upperType == 'BOOLEAN';
    final isSelect = upperType == 'SELECT' || upperType == 'MULTI_SELECT';
    final isRelation = upperType == 'RELATION' || upperType == 'ACTOR';

    String? relationId;
    String? routePrefix;
    if (isRelation && rawValue is Map) {
      if (upperType == 'ACTOR') {
        relationId = rawValue['workspaceMemberId'];
        routePrefix = '/contacts';
      } else {
        relationId = rawValue['id'];
        final nameLower = fieldName.toLowerCase();
        if (nameLower.contains('company')) {
          routePrefix = '/companies';
        } else if (nameLower.contains('opportunity') ||
            nameLower.contains('deal')) {
          routePrefix = '/opportunities';
        } else if (nameLower.contains('person') ||
            nameLower.contains('contact') ||
            nameLower.contains('user') ||
            nameLower.contains('owner') ||
            nameLower.contains('by') ||
            nameLower == 'assignee') {
          routePrefix = '/contacts';
        }
      }
    }

    final isClickableRelation =
        isRelation && relationId != null && routePrefix != null;

    Widget titleWidget;
    if (isRating) {
      titleWidget = _buildRating(context, value);
    } else if (isBoolean) {
      titleWidget = _buildBoolean(context, value);
    } else if (isSelect && value.isNotEmpty && value != '—') {
      titleWidget = Align(
        alignment: Alignment.centerLeft,
        child: TwentyPillBadge(label: value),
      );
    } else {
      titleWidget = Text(value, style: theme.textTheme.bodyLarge);
    }

    return ListTile(
      leading: Icon(
        icon,
        color: theme.colorScheme.onSurfaceVariant,
        size: 19,
      ),
      title: titleWidget,
      subtitle: Text(label),
      trailing: isClickableRelation
          ? const Icon(Icons.chevron_right_rounded, size: 20)
          : null,
      onTap: isClickableRelation
          ? () => context.push('$routePrefix/$relationId')
          : null,
      onLongPress: () {
        if (value.isNotEmpty && value != '—') {
          Clipboard.setData(ClipboardData(text: value));
          SnackbarHelper.showInfo(context, context.l10n.copiedToClipboard);
        }
      },
    );
  }

  Widget _buildRating(BuildContext context, String value) {
    final rating = int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        return Icon(
          i < rating ? Icons.star_rounded : Icons.star_border_rounded,
          color: AppColors.lightWarning,
          size: 19,
        );
      }),
    );
  }

  Widget _buildBoolean(BuildContext context, String value) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTrue = value == 'Yes';
    final color = isTrue
        ? (isDark ? AppColors.darkSuccess : AppColors.lightSuccess)
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isTrue ? Icons.check_circle_outline_rounded : Icons.remove_circle_outline,
          color: color,
          size: 18,
        ),
        const SizedBox(width: 6),
        Text(value),
      ],
    );
  }
}
