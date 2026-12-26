import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';

class RecentContactsRow extends StatelessWidget {
  final List<Contact> contacts;

  const RecentContactsRow({super.key, required this.contacts});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 98,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: contacts.length,
        itemBuilder: (context, index) {
          final contact = contacts[index];
          final fullName = '${contact.firstName} ${contact.lastName}'.trim();
          final displayName = fullName.isNotEmpty
              ? fullName
              : (contact.firstName.isNotEmpty ? contact.firstName : 'Contact');
          return Semantics(
            button: true,
            label: displayName,
            hint: 'Double tap to open contact details',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push('/contacts/${contact.id}'),
                child: Container(
                  width: 82,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor, width: 1),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TwentyAvatar(
                        label: displayName,
                        imageUrl: contact.avatarUrl,
                        size: 44,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        contact.firstName.isNotEmpty ? contact.firstName : displayName,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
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
  }
}
