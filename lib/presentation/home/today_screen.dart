import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/core/theme/app_colors.dart';
import 'package:pocketcrm/presentation/home/today_provider.dart';
import 'package:pocketcrm/presentation/home/widgets/task_today_card.dart';
import 'package:pocketcrm/presentation/home/widgets/recent_contacts_row.dart';
import 'package:pocketcrm/presentation/home/widgets/section_header.dart';
import 'package:pocketcrm/core/utils/platform_utils.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/presentation/scan/scan_card_screen.dart';
import 'package:pocketcrm/presentation/contacts/contacts_screen.dart';
import 'package:pocketcrm/presentation/tasks/tasks_screen.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';
import 'package:pocketcrm/presentation/shared/twenty_ui.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final todayState = ref.watch(todayNotifierProvider);
    final userName = ref.watch(currentUserNameProvider).valueOrNull ?? '';
    final theme = Theme.of(context);

    final now = DateTime.now();
    final hour = now.hour;
    String greeting = l10n.greetingMorning;
    if (hour >= 12 && hour < 18) {
      greeting = l10n.greetingAfternoon;
    } else if (hour >= 18 && hour < 24) {
      greeting = l10n.greetingEvening;
    } else if (hour >= 0 && hour < 5) {
      greeting = l10n.greetingNight;
    }

    final localeStr = Localizations.localeOf(context).toString();
    final dateString = DateFormat('EEEE, d MMMM', localeStr).format(now);
    final formattedDate = dateString.isNotEmpty
        ? dateString.replaceFirst(dateString[0], dateString[0].toUpperCase())
        : dateString;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formattedDate,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              userName.isNotEmpty ? '$greeting, ${userName.split(' ').first}' : greeting,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: l10n.settings,
              onPressed: () => context.push('/settings'),
              icon: userName.isNotEmpty
                  ? TwentyAvatar(label: userName, size: 32)
                  : Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.dividerColor),
                      ),
                      child: const Icon(Icons.tune_rounded, size: 18),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: SpeedDial(
        icon: Icons.add,
        activeIcon: Icons.close,
        spacing: 6,
        childPadding: const EdgeInsets.all(4),
        spaceBetweenChildren: 6,
        tooltip: l10n.add,
        heroTag: 'speed-dial-hero-tag',
        elevation: 2.0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        animationCurve: Curves.easeOutCubic,
        isOpenOnStart: false,
        onOpen: () => HapticFeedback.selectionClick(),
        children: [
          SpeedDialChild(
            child: const Icon(Icons.document_scanner_outlined, size: 20),
            backgroundColor: theme.cardColor,
            foregroundColor: theme.colorScheme.onSurface,
            labelBackgroundColor: theme.cardColor,
            labelStyle: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.dividerColor),
            ),
            elevation: 1,
            label: l10n.scanBusinessCard,
            onTap: () {
              if (!PlatformUtils.supportsScan) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.onlyMobileScan)),
                );
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ScanCardScreen()),
              );
            },
          ),
          SpeedDialChild(
            child: const Icon(Icons.person_add_outlined, size: 20),
            backgroundColor: theme.cardColor,
            foregroundColor: theme.colorScheme.onSurface,
            labelBackgroundColor: theme.cardColor,
            labelStyle: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.dividerColor),
            ),
            elevation: 1,
            label: l10n.newContact,
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (context) => const AddContactSheet(),
            ),
          ),
          SpeedDialChild(
            child: const Icon(Icons.add_task_rounded, size: 20),
            backgroundColor: theme.cardColor,
            foregroundColor: theme.colorScheme.primary,
            labelBackgroundColor: theme.cardColor,
            labelStyle: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.dividerColor),
            ),
            elevation: 1,
            label: l10n.newQuickTask,
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (context) => const AddTaskSheet(),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(todayNotifierProvider.notifier).refresh(),
        child: ConstrainedContent(
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              todayState.when(
                data: (data) {
                  final hasOverdue = data.overdueTasks.isNotEmpty;
                  final hasToday = data.todayTasks.isNotEmpty;
                  final hasTomorrow = data.tomorrowTasks.isNotEmpty;
                  final hasRecent = data.recentContacts.isNotEmpty;

                  if (!hasOverdue && !hasToday && !hasTomorrow) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (hasRecent) ...[
                            SectionHeader(title: l10n.recentContacts),
                            RecentContactsRow(contacts: data.recentContacts),
                            const Spacer(),
                          ],
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: (theme.brightness == Brightness.dark
                                      ? AppColors.darkSuccess
                                      : AppColors.lightSuccess)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: (theme.brightness == Brightness.dark
                                        ? AppColors.darkSuccess
                                        : AppColors.lightSuccess)
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                            child: Icon(
                              Icons.task_alt_rounded,
                              size: 32,
                              color: theme.brightness == Brightness.dark
                                  ? AppColors.darkSuccess
                                  : AppColors.lightSuccess,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            l10n.allInOrder,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.noTasksDueToday,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: 170,
                            child: FilledButton(
                              onPressed: () => showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                builder: (context) => const AddTaskSheet(),
                              ),
                              child: Text(l10n.addTask),
                            ),
                          ),
                          if (hasRecent) const Spacer(flex: 2),
                        ],
                      ),
                    );
                  }

                  return SliverList(
                    delegate: SliverChildListDelegate([
                      _TodayKpiStrip(
                        overdueCount: data.overdueTasks.length,
                        todayCount: data.todayTasks.length,
                        tomorrowCount: data.tomorrowTasks.length,
                      ),
                      if (hasOverdue) ...[
                        SectionHeader(
                          title: l10n.overdueTasks,
                          count: data.overdueTasks.length,
                          countColor: theme.colorScheme.error,
                        ),
                        ...data.overdueTasks.map(
                          (t) => TaskTodayCard(task: t, isOverdue: true),
                        ),
                      ],
                      SectionHeader(
                        title: l10n.todayTasks,
                        count: data.todayTasks.length,
                      ),
                      if (hasToday)
                        ...data.todayTasks.map((t) => TaskTodayCard(task: t))
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Text(
                            l10n.noTasksToday,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      if (hasTomorrow) ...[
                        SectionHeader(
                          title: l10n.tomorrowTasks,
                          count: data.tomorrowTasks.length,
                          countColor: theme.colorScheme.onSurfaceVariant,
                        ),
                        ...data.tomorrowTasks
                            .take(3)
                            .map((t) => TaskTodayCard(task: t)),
                        if (data.tomorrowTasks.length > 3)
                          Padding(
                            padding: const EdgeInsets.only(left: 16, top: 8),
                            child: Text(
                              l10n.andMoreTasks(data.tomorrowTasks.length - 3),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                      ],
                      if (hasRecent) ...[
                        SectionHeader(title: l10n.recentContacts),
                        RecentContactsRow(contacts: data.recentContacts),
                      ],
                      const SizedBox(height: 88),
                    ]),
                  );
                },
                loading: () => SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Shimmer.fromColors(
                      baseColor: theme.colorScheme.surfaceContainerHighest,
                      highlightColor: theme.colorScheme.surface,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: List.generate(
                              3,
                              (index) => Expanded(
                                child: Container(
                                  height: 66,
                                  margin: EdgeInsets.only(right: index < 2 ? 8 : 0),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: 110,
                            height: 16,
                            color: Colors.white,
                            margin: const EdgeInsets.only(top: 24, bottom: 10),
                          ),
                          Container(
                            height: 68,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                          ),
                          Container(
                            height: 68,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                error: (err, stack) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorStateWidget(
                    title: l10n.loadingError,
                    message: err.toString().replaceAll('Exception: ', ''),
                    onRetry: () => ref.read(todayNotifierProvider.notifier).refresh(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayKpiStrip extends StatelessWidget {
  final int overdueCount;
  final int todayCount;
  final int tomorrowCount;

  const _TodayKpiStrip({
    required this.overdueCount,
    required this.todayCount,
    required this.tomorrowCount,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    Widget kpiCard({
      required String label,
      required int value,
      required Color accent,
      required bool highlight,
    }) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: highlight ? accent.withValues(alpha: 0.08) : theme.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: highlight ? accent.withValues(alpha: 0.30) : theme.dividerColor,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$value',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: value > 0 ? accent : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: Row(
        children: [
          kpiCard(
            label: l10n.kpiOverdue,
            value: overdueCount,
            accent: theme.colorScheme.error,
            highlight: overdueCount > 0,
          ),
          const SizedBox(width: 8),
          kpiCard(
            label: l10n.kpiToday,
            value: todayCount,
            accent: theme.colorScheme.primary,
            highlight: false,
          ),
          const SizedBox(width: 8),
          kpiCard(
            label: l10n.kpiTomorrow,
            value: tomorrowCount,
            accent: theme.colorScheme.onSurface,
            highlight: false,
          ),
        ],
      ),
    );
  }
}
