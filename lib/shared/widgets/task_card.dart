import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/core/theme/app_colors.dart';
import 'package:pocketcrm/domain/models/task.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final bool isOverdue;
  final VoidCallback? onTap;
  final ValueChanged<bool?>? onToggleCompletion;

  const TaskCard({
    super.key,
    required this.task,
    this.isOverdue = false,
    this.onTap,
    this.onToggleCompletion,
  });

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, 1).toUpperCase();
  }

  String _extractPlainText(String? body) {
    if (body == null || body.isEmpty) return '';
    try {
      final decoded = jsonDecode(body);
      if (decoded is List) {
        final buffer = StringBuffer();
        for (final block in decoded) {
          if (block is Map && block['content'] != null) {
            final content = block['content'];
            if (content is List) {
              for (final inline in content) {
                if (inline is Map && inline['text'] != null) {
                  buffer.write(inline['text']);
                }
              }
            } else if (content is String) {
              buffer.write(content);
            }
          }
          buffer.write(' ');
        }
        return buffer.toString().trim();
      }
    } catch (_) {}
    return body;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompleted = task.completed == true;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      decoration: BoxDecoration(
        color: isOverdue && !isCompleted
            ? theme.colorScheme.error.withValues(alpha: 0.06)
            : theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOverdue && !isCompleted
              ? theme.colorScheme.error.withValues(alpha: 0.30)
              : theme.dividerColor,
        ),
      ),
      child: Semantics(
        container: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.scale(
                  scale: 1.1,
                  child: Checkbox(
                    value: isCompleted,
                    semanticLabel: isCompleted
                        ? 'Mark "${task.title}" as incomplete'
                        : 'Mark "${task.title}" as complete',
                    onChanged: onToggleCompletion == null
                        ? null
                        : (val) {
                            HapticFeedback.lightImpact();
                            onToggleCompletion!(val);
                          },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    side: BorderSide(
                      color: isOverdue && !isCompleted
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        style: theme.textTheme.titleMedium!.copyWith(
                          decoration:
                              isCompleted ? TextDecoration.lineThrough : null,
                          color: isCompleted
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        child: Text(task.title),
                      ),
                      const SizedBox(height: 5),
                      _buildSubtitle(context, isCompleted),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitle(BuildContext context, bool isCompleted) {
    final theme = Theme.of(context);
    final secondaryColor = theme.colorScheme.onSurfaceVariant;

    final plainBody = _extractPlainText(task.body);
    final hasBody = plainBody.isNotEmpty;
    final hasContact = task.contactId != null &&
        task.contactName != null &&
        task.contactName!.isNotEmpty;
    final hasDate = task.dueAt != null;

    if (!hasBody && !hasContact && !hasDate) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasDate || hasContact)
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (hasDate) _buildDateRow(context, isCompleted, secondaryColor),
              if (hasContact) _buildContactRow(context, secondaryColor),
            ],
          ),
        if (hasBody) ...[
          if (hasDate || hasContact) const SizedBox(height: 6),
          Text(
            plainBody,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: secondaryColor,
              fontSize: 13,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDateRow(
    BuildContext context,
    bool isCompleted,
    Color secondaryColor,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final date = task.dueAt!.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(date.year, date.month, date.day);
    final hasTime = date.hour != 0 || date.minute != 0;

    Color dateColor = secondaryColor;
    FontWeight dateWeight = FontWeight.w500;

    if (!isCompleted) {
      final difference = dueDay.difference(today).inDays;
      if (difference < 0 || (difference == 0 && hasTime && date.isBefore(now))) {
        dateColor = theme.colorScheme.error;
        dateWeight = FontWeight.w600;
      } else if (difference == 0 && !hasTime) {
        dateColor = theme.colorScheme.error;
        dateWeight = FontWeight.w600;
      } else if (difference == 0) {
        dateColor = isDark ? AppColors.darkWarning : AppColors.lightWarning;
        dateWeight = FontWeight.w600;
      }
    }

    String dateStr;
    final diffDays = dueDay.difference(today).inDays;
    if (diffDays == 0) {
      dateStr = 'Today';
    } else if (diffDays == 1) {
      dateStr = 'Tomorrow';
    } else if (diffDays == -1) {
      dateStr = 'Yesterday';
    } else {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      dateStr = '${months[date.month - 1]} ${date.day}';
    }

    final timeStr = hasTime
        ? ' · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}'
        : '';

    return FutureBuilder<SharedPreferences>(
      future: SharedPreferences.getInstance(),
      builder: (context, snapshot) {
        bool hasNotification = false;
        if (snapshot.hasData) {
          hasNotification =
              snapshot.data!.getBool('task_notif_${task.id}') ?? true;
        }

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Icon(Icons.calendar_today, size: 13, color: dateColor),
            ),
            const SizedBox(width: 4),
            Text(
              '$dateStr$timeStr',
              style: theme.textTheme.bodySmall?.copyWith(
                color: dateColor,
                fontWeight: dateWeight,
              ),
            ),
            if (hasTime && hasNotification) ...[
              const SizedBox(width: 5),
              ExcludeSemantics(
                child: Icon(
                  Icons.notifications_active_outlined,
                  size: 13,
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildContactRow(BuildContext context, Color secondaryColor) {
    final theme = Theme.of(context);
    final targetLabel = task.targetType == 'company'
        ? 'Company'
        : (task.targetType == 'opportunity' ? 'Opportunity' : 'Contact');

    VoidCallback? onNavigate;
    if (task.targetType == 'person' || task.targetType == null) {
      onNavigate = () => context.push('/contacts/${task.contactId}');
    } else if (task.targetType == 'company') {
      onNavigate = () => context.push('/companies/${task.contactId}');
    } else if (task.targetType == 'opportunity') {
      onNavigate = () => context.push('/opportunities/${task.contactId}');
    }

    return Semantics(
      button: true,
      label: '$targetLabel: ${task.contactName}',
      child: InkWell(
        onTap: onNavigate,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: theme.dividerColor, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (task.targetType == 'opportunity')
                Icon(
                  Icons.monetization_on_outlined,
                  size: 13,
                  color: theme.colorScheme.primary,
                )
              else if (task.targetType == 'company')
                Icon(
                  Icons.business_outlined,
                  size: 13,
                  color: theme.colorScheme.primary,
                )
              else
                Text(
                  _getInitials(task.contactName!),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  task.contactName!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
