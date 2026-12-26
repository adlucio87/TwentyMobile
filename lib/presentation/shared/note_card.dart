import 'package:flutter/material.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/domain/models/note.dart';
import 'package:pocketcrm/presentation/notes/edit_note_sheet.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/shared/widgets/block_note_renderer.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final String? contactId;
  final String? companyId;
  final String? opportunityId;

  const NoteCard({
    super.key,
    required this.note,
    this.contactId,
    this.companyId,
    this.opportunityId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final localeStr = Localizations.localeOf(context).toString();
    final timeStr = note.createdAt != null
        ? formatRelativeDate(note.createdAt!, l10n, locale: localeStr)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openFullNote(context),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.sticky_note_2_outlined,
                    size: 15,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      timeStr ?? l10n.notes,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.open_in_full_rounded,
                    size: 13,
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.45),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LimitedBox(
                maxHeight: 120,
                child: IgnorePointer(
                  child: BlockNoteRenderer(json: note.body, compact: true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullNote(BuildContext context) {
    final l10n = context.l10n;
    final localeStr = Localizations.localeOf(context).toString();
    final timeStr = note.createdAt != null
        ? formatRelativeDate(note.createdAt!, l10n, locale: localeStr)
        : l10n.notes;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.4,
        maxChildSize: 0.96,
        expand: false,
        builder: (ctx, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.sticky_note_2_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      timeStr,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  if (contactId != null ||
                      companyId != null ||
                      opportunityId != null)
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: l10n.editNote,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => EditNoteSheet(
                            note: note,
                            contactId: contactId,
                            companyId: companyId,
                            opportunityId: opportunityId,
                          ),
                        );
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(20),
                child: BlockNoteRenderer(json: note.body),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
