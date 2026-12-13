import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/task.dart';
import 'package:pocketcrm/presentation/tasks/tasks_screen.dart';
import 'package:pocketcrm/presentation/shared/empty_state_widget.dart';
import 'package:pocketcrm/shared/widgets/task_card.dart';

import '../core/di/providers_test.mocks.dart';
import '../helpers/localized_app.dart';

// Mock task data class
class MockTasksProvider extends Tasks {
  final List<Task> mockTasks;
  
  MockTasksProvider(this.mockTasks);

  @override
  Future<List<Task>> build() async {
    return mockTasks;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TasksScreen Tests', () {
    late MockCRMRepository mockCRMRepository;

    setUp(() {
      mockCRMRepository = MockCRMRepository();
    });

    Widget createWidgetUnderTest(List<Task> mockTasks) {
      return ProviderScope(
        overrides: [
          crmRepositoryProvider.overrideWith((ref) => Future.value(mockCRMRepository)),
          tasksProvider.overrideWith(() => MockTasksProvider(mockTasks)),
        ],
        child: localizedTestApp(home: const TasksScreen()),
      );
    }

    testWidgets('Renders TODO tasks correctly', (WidgetTester tester) async {
      final tasks = [
        Task(
          id: '1',
          title: 'Review PR',
          completed: false,
        ),
        Task(
          id: '2',
          title: 'Update documentation',
          completed: false,
        ),
      ];

      await tester.pumpWidget(createWidgetUnderTest(tasks));
      await tester.pumpAndSettle();

      expect(find.text('Review PR'), findsOneWidget);
      expect(find.text('Update documentation'), findsOneWidget);
      expect(find.byType(TaskCard), findsNWidgets(2));
    });

    testWidgets('Shows a completion checkbox on each task', (WidgetTester tester) async {
      final tasks = [
        Task(
          id: '1',
          title: 'Review PR',
          completed: false,
        ),
      ];

      await tester.pumpWidget(createWidgetUnderTest(tasks));
      await tester.pumpAndSettle();

      // TaskCard should contain a Checkbox
      expect(find.byType(Checkbox), findsOneWidget);
    });

    testWidgets('Shows empty state when no tasks', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest([]));
      await tester.pumpAndSettle();

      expect(find.byType(EmptyStateWidget), findsOneWidget);
      expect(find.text('All clear!'), findsOneWidget);
    });

    testWidgets('Renders task due dates', (WidgetTester tester) async {
      final tasks = [
        Task(
          id: '1',
          title: 'Review PR',
          completed: false,
          dueAt: DateTime(2025, 1, 1),
        ),
      ];

      await tester.pumpWidget(createWidgetUnderTest(tasks));
      await tester.pumpAndSettle();

      // Check for an element containing the due date formatting.
      // Depending on formatting (e.g. "Jan 1" or "01/01/2025"), we just check it exists.
      // TaskCard usually renders a Row or Icon with date. 
      // We can search for the calendar_today icon or the formatted text.
      expect(find.byIcon(Icons.calendar_today), findsOneWidget);
    });

    testWidgets('Filters tasks by status (To Do / Completed / All)', (WidgetTester tester) async {
      final tasks = [
        Task(id: '1', title: 'Open task', completed: false),
        Task(id: '2', title: 'Finished task', completed: true),
      ];

      await tester.pumpWidget(createWidgetUnderTest(tasks));
      await tester.pumpAndSettle();

      // Default status is To Do
      expect(find.text('Open task'), findsOneWidget);
      expect(find.text('Finished task'), findsNothing);

      // Switch to Completed
      await tester.ensureVisible(find.text('Completed'));
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(find.text('Open task'), findsNothing);
      expect(find.text('Finished task'), findsOneWidget);

      // Switch to All
      await tester.ensureVisible(find.text('All'));
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Open task'), findsOneWidget);
      expect(find.text('Finished task'), findsOneWidget);
    });

    testWidgets('Filters tasks by due date and search query', (WidgetTester tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 12);
      final yesterday = today.subtract(const Duration(days: 1));
      final tomorrow = today.add(const Duration(days: 1));

      final tasks = [
        Task(id: '1', title: 'Overdue call', completed: false, dueAt: yesterday),
        Task(id: '2', title: 'Today email', completed: false, dueAt: today),
        Task(id: '3', title: 'Tomorrow demo', completed: false, dueAt: tomorrow),
        Task(id: '4', title: 'Backlog item', completed: false),
      ];

      await tester.pumpWidget(createWidgetUnderTest(tasks));
      await tester.pumpAndSettle();

      final filterScrollable = find.descendant(
        of: find.byKey(const Key('tasks_filter_bar')),
        matching: find.byType(Scrollable),
      );

      // Filter Overdue
      await tester.scrollUntilVisible(
        find.text('Overdue'),
        150,
        scrollable: filterScrollable,
      );
      await tester.tap(find.text('Overdue'));
      await tester.pumpAndSettle();
      expect(find.text('Overdue call'), findsOneWidget);
      expect(find.text('Today email'), findsNothing);

      // Filter Today
      await tester.scrollUntilVisible(
        find.text('Today'),
        150,
        scrollable: filterScrollable,
      );
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Today email'), findsOneWidget);
      expect(find.text('Overdue call'), findsNothing);

      // Clear due filter by tapping Today again, then search
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('tasks_search_field')), 'demo');
      await tester.pumpAndSettle();
      expect(find.text('Tomorrow demo'), findsOneWidget);
      expect(find.text('Today email'), findsNothing);
    });

    testWidgets('Switches between My Tasks and All Tasks scope', (WidgetTester tester) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            crmRepositoryProvider.overrideWith((ref) => Future.value(mockCRMRepository)),
            tasksProvider.overrideWith(() => MockTasksProvider(const [])),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return localizedTestApp(home: const TasksScreen());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(taskViewFilterProvider).scope, TaskScopeFilter.mine);

      await tester.ensureVisible(find.text('All Tasks'));
      await tester.tap(find.text('All Tasks'));
      await tester.pumpAndSettle();

      expect(container.read(taskViewFilterProvider).scope, TaskScopeFilter.all);
    });
  });
}
