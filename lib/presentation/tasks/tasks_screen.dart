import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/domain/models/task.dart';
import 'package:pocketcrm/presentation/shared/due_date_picker.dart';
import 'package:pocketcrm/presentation/shared/skeleton_loading.dart';
import 'package:pocketcrm/presentation/shared/snackbar_helper.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/core/notifications/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocketcrm/presentation/shared/swipe_action_wrapper.dart';
import 'package:pocketcrm/presentation/shared/dialog_helper.dart';
import 'package:pocketcrm/presentation/home/today_provider.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';
import 'package:pocketcrm/shared/widgets/constrained_content.dart';
import 'package:pocketcrm/shared/widgets/task_card.dart';
import 'package:pocketcrm/presentation/shared/error_state_widget.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Task> _applyLocalFilters(List<Task> tasks, TaskViewFilterState filter) {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = startOfToday.add(const Duration(days: 1));
    final query = filter.search.trim().toLowerCase();

    return tasks.where((task) {
      if (filter.status == TaskStatusFilter.todo && task.completed == true) {
        return false;
      }
      if (filter.status == TaskStatusFilter.done && task.completed != true) {
        return false;
      }

      final dueAt = task.dueAt?.toLocal();
      switch (filter.due) {
        case TaskDueFilter.all:
          break;
        case TaskDueFilter.overdue:
          if (dueAt == null || !dueAt.isBefore(startOfToday)) return false;
        case TaskDueFilter.today:
          if (dueAt == null ||
              dueAt.isBefore(startOfToday) ||
              !dueAt.isBefore(endOfToday)) {
            return false;
          }
        case TaskDueFilter.upcoming:
          if (dueAt == null || dueAt.isBefore(endOfToday)) return false;
        case TaskDueFilter.noDueDate:
          if (dueAt != null) return false;
      }

      if (query.isNotEmpty) {
        final inTitle = task.title.toLowerCase().contains(query);
        final inBody = task.body?.toLowerCase().contains(query) ?? false;
        final inContact =
            task.contactName?.toLowerCase().contains(query) ?? false;
        if (!inTitle && !inBody && !inContact) return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen(tasksProvider, (previous, next) {
      next.whenData((tasks) {
        NotificationService().syncTaskNotifications(tasks);

        final now = DateTime.now();
        int overdueCount = tasks
            .where((t) =>
                t.dueAt != null &&
                t.dueAt!.isBefore(now) &&
                t.completed != true)
            .length;
        if (overdueCount > 0) {
          NotificationService().scheduleOvernightSummary(overdueCount);
        }
      });
    });

    final tasksAsync = ref.watch(tasksProvider);
    final filter = ref.watch(taskViewFilterProvider);
    final filterNotifier = ref.read(taskViewFilterProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              filter.status == TaskStatusFilter.done
                  ? Icons.task_alt
                  : Icons.checklist,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              l10n.tasks,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          if (filter.hasActiveFilters)
            IconButton(
              icon: const Icon(Icons.filter_alt_off),
              tooltip: l10n.clearFilters,
              onPressed: () {
                _searchController.clear();
                filterNotifier.reset();
              },
            ),
        ],
      ),
      body: ConstrainedContent(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                key: const Key('tasks_search_field'),
                controller: _searchController,
                onChanged: filterNotifier.setSearch,
                decoration: InputDecoration(
                  hintText: l10n.searchTasks,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: filter.search.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            filterNotifier.setSearch('');
                          },
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                key: const Key('tasks_filter_bar'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: Text(l10n.myTasks),
                    selected: filter.scope == TaskScopeFilter.mine,
                    onSelected: (_) =>
                        filterNotifier.setScope(TaskScopeFilter.mine),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(l10n.allTasks),
                    selected: filter.scope == TaskScopeFilter.all,
                    onSelected: (_) =>
                        filterNotifier.setScope(TaskScopeFilter.all),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    child: VerticalDivider(width: 1),
                  ),
                  ChoiceChip(
                    label: Text(l10n.taskStatusTodo),
                    selected: filter.status == TaskStatusFilter.todo,
                    onSelected: (_) =>
                        filterNotifier.setStatus(TaskStatusFilter.todo),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(l10n.taskStatusDone),
                    selected: filter.status == TaskStatusFilter.done,
                    onSelected: (_) =>
                        filterNotifier.setStatus(TaskStatusFilter.done),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(l10n.taskStatusAll),
                    selected: filter.status == TaskStatusFilter.all,
                    onSelected: (_) =>
                        filterNotifier.setStatus(TaskStatusFilter.all),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    child: VerticalDivider(width: 1),
                  ),
                  FilterChip(
                    label: Text(l10n.taskDueOverdue),
                    selected: filter.due == TaskDueFilter.overdue,
                    onSelected: (selected) => filterNotifier.setDue(
                      selected ? TaskDueFilter.overdue : TaskDueFilter.all,
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    label: Text(l10n.taskDueToday),
                    selected: filter.due == TaskDueFilter.today,
                    onSelected: (selected) => filterNotifier.setDue(
                      selected ? TaskDueFilter.today : TaskDueFilter.all,
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    label: Text(l10n.taskDueUpcoming),
                    selected: filter.due == TaskDueFilter.upcoming,
                    onSelected: (selected) => filterNotifier.setDue(
                      selected ? TaskDueFilter.upcoming : TaskDueFilter.all,
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    label: Text(l10n.taskDueNone),
                    selected: filter.due == TaskDueFilter.noDueDate,
                    onSelected: (selected) => filterNotifier.setDue(
                      selected ? TaskDueFilter.noDueDate : TaskDueFilter.all,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: tasksAsync.when(
                data: (rawTasks) {
                  final tasks = _applyLocalFilters(rawTasks, filter);
                  if (tasks.isEmpty) {
                    final hasLocalFilter = filter.search.trim().isNotEmpty ||
                        filter.due != TaskDueFilter.all;
                    final isDoneOnly = filter.status == TaskStatusFilter.done;
                    return RefreshIndicator(
                      onRefresh: () async => ref.refresh(tasksProvider.future),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: MediaQuery.of(context).size.height * 0.6,
                          child: EmptyStateWidget(
                            icon: hasLocalFilter
                                ? Icons.search_off
                                : (isDoneOnly
                                    ? Icons.task_alt
                                    : Icons.checklist),
                            title: hasLocalFilter
                                ? l10n.noTasksFound
                                : (isDoneOnly
                                    ? l10n.noCompletedTasks
                                    : l10n.allClear),
                            message: hasLocalFilter
                                ? l10n.noResultsMatchSearch
                                : (isDoneOnly
                                    ? l10n.noCheckedTasksYet
                                    : l10n.noPendingTasksAtTheMoment),
                            actionLabel: filter.hasActiveFilters
                                ? l10n.clearFilters
                                : null,
                            onActionPressed: filter.hasActiveFilters
                                ? () {
                                    _searchController.clear();
                                    filterNotifier.reset();
                                  }
                                : null,
                          ),
                        ),
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => ref.refresh(tasksProvider.future),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: tasks.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        return SwipeActionWrapper(
                          itemKey: ValueKey('task_${task.id}'),
                          confirmTitle: l10n.deleteTask,
                          confirmMessage:
                              l10n.deleteTaskConfirmMessage(task.title),
                          onDelete: () async {
                            if (!await DemoUtils.checkDemoAction(context, ref)) {
                              return;
                            }
                            try {
                              await ref
                                  .read(tasksProvider.notifier)
                                  .deleteTask(task.id);
                              ref.invalidate(todayNotifierProvider);
                              if (context.mounted) {
                                SnackbarHelper.showSuccess(
                                  context,
                                  'Task deleted',
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                SnackbarHelper.showError(
                                  context,
                                  'Error during deletion',
                                );
                              }
                            }
                          },
                          onEdit: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(20),
                                ),
                              ),
                              builder: (context) => EditTaskSheet(task: task),
                            );
                          },
                          child: TaskCard(
                            task: task,
                            onTap: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(20),
                                  ),
                                ),
                                builder: (context) => EditTaskSheet(task: task),
                              );
                            },
                            onToggleCompletion: (val) async {
                              if (!await DemoUtils.checkDemoAction(
                                context,
                                ref,
                              )) {
                                return;
                              }
                              if (val != null) {
                                ref
                                    .read(tasksProvider.notifier)
                                    .updateTask(task.id, completed: val);

                                if (context.mounted) {
                                  SnackbarHelper.showSuccess(
                                    context,
                                    val ? 'Task completed' : 'Task restored',
                                  );
                                }
                              }
                            },
                          ),
                        );
                      },
                    ),
                  );
                },
                loading: () => const ListSkeleton(),
                error: (err, stack) => ErrorStateWidget(
                  title: 'Loading error',
                  message: err.toString().replaceAll('Exception: ', ''),
                  onRetry: () {
                    ref.invalidate(tasksProvider);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addTask,
        onPressed: () async {
          if (!await DemoUtils.checkDemoAction(context, ref)) return;
          if (context.mounted) _showAddTaskDialog(context);
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showAddTaskDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => const AddTaskSheet(),
    );
  }
}

class AddTaskSheet extends ConsumerStatefulWidget {
  final String? initialContactId;
  final String? initialCompanyId;
  final String? initialOpportunityId;
  final String? initialTargetName;

  const AddTaskSheet({
    super.key,
    this.initialContactId,
    this.initialCompanyId,
    this.initialOpportunityId,
    this.initialTargetName,
  });

  @override
  ConsumerState<AddTaskSheet> createState() => AddTaskSheetState();
}

class AddTaskSheetState extends ConsumerState<AddTaskSheet> {
  final _titleController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _selectedContactId;
  String? _selectedAssigneeId;
  DateTime? _selectedDueDate;
  
  bool _notifyReminder = true;
  bool _isLoading = false;
  String? _errorMessage;

  bool get _hasPresetTarget =>
      widget.initialContactId != null ||
      widget.initialCompanyId != null ||
      widget.initialOpportunityId != null;

  @override
  void initState() {
    super.initState();
    _selectedContactId = widget.initialContactId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final contactsAsync = ref.watch(contactsProvider);
    final authMethodAsync = ref.watch(authMethodProvider);
    final workspaceMembersAsync = ref.watch(workspaceMembersProvider);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.addTask,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: l10n.taskTitle,
                  hintText: 'What needs to be done?',
                ),
                autofocus: true,
                enabled: !_isLoading,
                validator: (v) =>
                    v?.trim().isEmpty == true ? (l10n.requiredField) : null,
              ),
              const SizedBox(height: 16),
              if (_hasPresetTarget && widget.initialTargetName != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.initialOpportunityId != null
                            ? Icons.monetization_on_outlined
                            : (widget.initialCompanyId != null
                                ? Icons.business_outlined
                                : Icons.person_outline),
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${l10n.linkedTo}: ${widget.initialTargetName}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                contactsAsync.when(
                  data: (contacts) => Autocomplete<Contact>(
                    optionsBuilder: (TextEditingValue textEditingValue) {
                      if (textEditingValue.text.isEmpty) {
                        return const Iterable<Contact>.empty();
                      }
                      return contacts.where((Contact contact) {
                        final fullName = '${contact.firstName} ${contact.lastName}'.toLowerCase();
                        return fullName.contains(textEditingValue.text.toLowerCase());
                      });
                    },
                    displayStringForOption: (Contact option) => '${option.firstName} ${option.lastName}',
                    onSelected: (Contact selection) {
                      setState(() {
                        _selectedContactId = selection.id;
                      });
                    },
                    fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        onEditingComplete: onEditingComplete,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Search and link contact',
                          hintText: 'Start typing name...',
                        ),
                      );
                    },
                  ),
                  loading: () => const CircularProgressIndicator(),
                  error: (err, stack) => Text('Contacts error: $err'),
                ),
              authMethodAsync.when(
                data: (method) {
                  if (method == 'api_key') {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        workspaceMembersAsync.when(
                          data: (members) {
                            if (members.isEmpty) return const SizedBox.shrink();
                            return DropdownButtonFormField<String>(
                              decoration: InputDecoration(
                                labelText: l10n.assignee,
                                hintText: 'Select team member',
                              ),
                              initialValue: _selectedAssigneeId,
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(l10n.unassigned),
                                ),
                                ...members.map((m) => DropdownMenuItem(
                                  value: m.id,
                                  child: Text('${m.firstName} ${m.lastName}'.trim()),
                                )),
                              ],
                              onChanged: (val) {
                                setState(() {
                                  _selectedAssigneeId = val;
                                });
                              },
                            );
                          },
                          loading: () => const CircularProgressIndicator(),
                          error: (err, stack) => Text('Members error: $err'),
                        ),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                },
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 16),
              DueDatePicker(
                selectedDate: _selectedDueDate,
                onDateSelected: (date) => setState(() => _selectedDueDate = date),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: (_selectedDueDate != null && (_selectedDueDate!.hour != 0 || _selectedDueDate!.minute != 0))
                    ? SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.reminderNotification),
                        subtitle: Text(
                          _notifyReminder
                              ? '30 min before — ${_selectedDueDate!.hour.toString().padLeft(2, '0')}:${_selectedDueDate!.minute.toString().padLeft(2, '0')}'
                              : 'No notification'
                        ),
                        secondary: Icon(
                          _notifyReminder ? Icons.notifications_active : Icons.notifications_off,
                          color: _notifyReminder ? Theme.of(context).colorScheme.primary : null,
                        ),
                        value: _notifyReminder,
                        onChanged: (bool value) {
                          setState(() {
                            _notifyReminder = value;
                          });
                        },
                      )
                    : const SizedBox.shrink(),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                           _errorMessage!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isLoading
                    ? null
                    : () async {
                        setState(() { _errorMessage = null; });
                        if (_formKey.currentState!.validate()) {
                          setState(() { _isLoading = true; });
                          
                          final navigator = Navigator.of(context);
                          try {
                            final newTask = await ref
                                .read(tasksProvider.notifier)
                                .addTask(
                                  _titleController.text.trim(),
                                  contactId: _selectedContactId,
                                  companyId: widget.initialCompanyId,
                                  opportunityId: widget.initialOpportunityId,
                                  assigneeId: _selectedAssigneeId,
                                  dueAt: _selectedDueDate,
                                );
                                
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool('task_notif_${newTask.id}', _notifyReminder);
  
                            if (_selectedDueDate != null && (_selectedDueDate!.hour != 0 || _selectedDueDate!.minute != 0) && _notifyReminder) {
                              NotificationService().scheduleTaskReminder(newTask);
                            } else {
                              NotificationService().cancelTaskReminder(newTask.id);
                            }
  
                            if (context.mounted) {
                              navigator.pop(); // Chiudi solo in caso di successo
                              SnackbarHelper.showSuccess(context, 'Task created successfully');
                            }
                          } catch (e) {
                            if (mounted) {
                              String errorMsg = e.toString();
                              if (errorMsg.contains('Exception:')) {
                                errorMsg = errorMsg.replaceAll('Exception:', '').trim();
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
                        child: CircularProgressIndicator(strokeWidth: 2)
                      )
                    : Text(l10n.createTask),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class EditTaskSheet extends ConsumerStatefulWidget {
  final Task task;
  const EditTaskSheet({super.key, required this.task});

  @override
  ConsumerState<EditTaskSheet> createState() => EditTaskSheetState();
}

class EditTaskSheetState extends ConsumerState<EditTaskSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  final _formKey = GlobalKey<FormState>();
  DateTime? _selectedDueDate;
  String? _selectedAssigneeId;
  
  bool _notifyReminder = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task.title);
    _bodyController = TextEditingController(text: _extractPlainText(widget.task.body));
    _selectedDueDate = widget.task.dueAt?.toLocal();
    _selectedAssigneeId = widget.task.assigneeId;
    _loadNotificationPreference();
  }

  Future<void> _loadNotificationPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notifyReminder = prefs.getBool('task_notif_${widget.task.id}') ?? true;
      });
    }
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
          buffer.writeln(); // new line per paragraph
        }
        return buffer.toString().trim();
      }
    } catch (_) {
      // Not JSON, return as is
    }
    return body;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final authMethodAsync = ref.watch(authMethodProvider);
    final workspaceMembersAsync = ref.watch(workspaceMembersProvider);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.editTask,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () async {
                      if (!await DemoUtils.checkDemoAction(context, ref)) return;
                      if (!context.mounted) return;
                      final confirm = await DialogHelper.showDeleteConfirmDialog(
                        context: context,
                        title: l10n.deleteTask,
                        message: 'Do you want to delete \'${widget.task.title}\'?',
                      );

                      if (confirm && context.mounted) {
                        try {
                          await ref.read(tasksProvider.notifier).deleteTask(widget.task.id);
                          ref.invalidate(todayNotifierProvider);
                          if (context.mounted) {
                            Navigator.of(context).pop();
                            SnackbarHelper.showSuccess(context, l10n.taskDeleted);
                          }
                        } catch (e) {
                          if (context.mounted) {
                            SnackbarHelper.showError(context, l10n.errorDuringDeletion);
                          }
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: l10n.taskTitle,
                ),
                autofocus: true,
                enabled: !_isLoading,
                validator: (v) =>
                    v?.trim().isEmpty == true ? (l10n.requiredField) : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _bodyController,
                decoration: const InputDecoration(
                  labelText: 'Details (optional)',
                ),
                maxLines: 3,
                minLines: 1,
                enabled: !_isLoading,
              ),
              if (widget.task.contactName != null) ...[
                const SizedBox(height: 16),
                Text(l10n.linkedTo, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.task.targetType == 'opportunity' ? Icons.monetization_on_outlined : 
                        widget.task.targetType == 'company' ? Icons.business : Icons.person_outline,
                        size: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.task.contactName!,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              authMethodAsync.when(
                data: (method) {
                  if (method == 'api_key') {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        workspaceMembersAsync.when(
                          data: (members) {
                            if (members.isEmpty) return const SizedBox.shrink();
                            return DropdownButtonFormField<String>(
                              decoration: InputDecoration(
                                labelText: l10n.assignee,
                                hintText: 'Select team member',
                              ),
                              initialValue: _selectedAssigneeId,
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(l10n.unassigned),
                                ),
                                ...members.map((m) => DropdownMenuItem(
                                  value: m.id,
                                  child: Text('${m.firstName} ${m.lastName}'.trim()),
                                )),
                              ],
                              onChanged: (val) {
                                setState(() {
                                  _selectedAssigneeId = val;
                                });
                              },
                            );
                          },
                          loading: () => const CircularProgressIndicator(),
                          error: (err, stack) => Text('Members error: $err'),
                        ),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                },
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 16),
              DueDatePicker(
                selectedDate: _selectedDueDate,
                onDateSelected: (date) => setState(() => _selectedDueDate = date),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: (_selectedDueDate != null && (_selectedDueDate!.hour != 0 || _selectedDueDate!.minute != 0))
                    ? SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.reminderNotification),
                        subtitle: Text(
                          _notifyReminder
                              ? '30 min before — ${_selectedDueDate!.hour.toString().padLeft(2, '0')}:${_selectedDueDate!.minute.toString().padLeft(2, '0')}'
                              : 'No notification'
                        ),
                        secondary: Icon(
                          _notifyReminder ? Icons.notifications_active : Icons.notifications_off,
                          color: _notifyReminder ? Theme.of(context).colorScheme.primary : null,
                        ),
                        value: _notifyReminder,
                        onChanged: (bool value) {
                          setState(() {
                            _notifyReminder = value;
                          });
                        },
                      )
                    : const SizedBox.shrink(),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                           _errorMessage!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isLoading
                    ? null
                    : () async {
                        if (!await DemoUtils.checkDemoAction(context, ref)) return;
                        if (!context.mounted) return;
                        setState(() { _errorMessage = null; });
                        if (_formKey.currentState!.validate()) {
                          setState(() { _isLoading = true; });
                          
                          final navigator = Navigator.of(context);
                          try {
                            final updatedTask = await ref
                                .read(tasksProvider.notifier)
                                .updateTask(
                                  widget.task.id,
                                  title: _titleController.text.trim(),
                                  body: _bodyController.text.trim(),
                                  dueAt: _selectedDueDate,
                                  clearDueDate: _selectedDueDate == null,
                                  assigneeId: _selectedAssigneeId,
                                );

                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool('task_notif_${updatedTask.id}', _notifyReminder);
                                
                            if (_selectedDueDate != null && (_selectedDueDate!.hour != 0 || _selectedDueDate!.minute != 0) && _notifyReminder) {
                              NotificationService().scheduleTaskReminder(updatedTask);
                            } else {
                              NotificationService().cancelTaskReminder(updatedTask.id);
                            }

                            if (context.mounted) {
                              navigator.pop();
                              SnackbarHelper.showSuccess(
                                context,
                                l10n.taskUpdated,
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              String errorMsg = e.toString();
                              if (errorMsg.contains('Exception:')) {
                                errorMsg = errorMsg.replaceAll('Exception:', '').trim();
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
                        child: CircularProgressIndicator(strokeWidth: 2)
                      )
                    : Text(l10n.saveChanges),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
