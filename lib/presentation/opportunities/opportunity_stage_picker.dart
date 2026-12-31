import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketcrm/core/di/opportunity_providers.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/domain/models/opportunity_stage.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';

extension OpportunityStageColor on OpportunityStage {
  /// The color configured in Twenty, else one guessed from the stage name.
  Color get displayColor =>
      ColorUtils.tagColor(color) ?? ColorUtils.stageColor(value);
}

/// Pill showing a deal stage with the label and color configured in Twenty.
class OpportunityStageBadge extends ConsumerWidget {
  final String stage;
  final IconData? icon;
  final VoidCallback? onTap;

  const OpportunityStageBadge({
    super.key,
    required this.stage,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolved = ref.watch(opportunityStageCatalogProvider).resolve(stage);
    return TwentyPillBadge(
      label: resolved.label,
      color: resolved.displayColor,
      icon: icon,
      onTap: onTap,
    );
  }
}

/// Bottom sheet that moves [deal] to another stage.
void showOpportunityStagePicker(
  BuildContext context,
  WidgetRef ref,
  Opportunity deal,
) {
  final l10n = context.l10n;
  final deals = ref.read(opportunitiesProvider).valueOrNull ?? const [];
  final stages = ref
      .read(opportunityStageCatalogProvider)
      .choices(deals.map((d) => d.stage), current: deal.stage);

  Future<void> moveTo(OpportunityStage stage) async {
    if (!await DemoUtils.checkDemoAction(context, ref)) return;
    HapticFeedback.lightImpact();
    try {
      await ref
          .read(opportunitiesProvider.notifier)
          .updateOpportunity(deal.id, stage: stage.value);
      if (context.mounted) {
        SnackbarHelper.showSuccess(context, l10n.opportunityUpdated);
      }
    } catch (e) {
      if (context.mounted) {
        SnackbarHelper.showError(context, '${l10n.error}: $e');
      }
    }
  }

  showModalBottomSheet(
    context: context,
    // Custom pipelines can have more stages than fit in half a screen.
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                l10n.moveStage,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 6),
            for (final stage in stages)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                leading: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: stage.displayColor,
                    shape: BoxShape.circle,
                  ),
                ),
                title: Text(
                  stage.label,
                  style: TextStyle(
                    fontWeight: stage.value == deal.stage
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                trailing: stage.value == deal.stage
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (stage.value != deal.stage) moveTo(stage);
                },
              ),
          ],
        ),
      ),
    ),
  );
}
