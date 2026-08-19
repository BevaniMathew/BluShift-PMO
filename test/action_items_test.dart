import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/features/projects/data/in_memory_project_repository.dart';
import 'package:project_planner/features/projects/presentation/action_items_view.dart';
import 'package:project_planner/features/timeline/data/in_memory_project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';

void main() {
  testWidgets(
    'dragging an Action Items card to Done records completion on-plan and logs it',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1600, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final projects = InMemoryProjectRepository.seeded();
      final plans = InMemoryProjectPlanRepository.seeded();

      // Pick a leaf task that starts in "To do" so the drag has to cross into
      // the Done column.
      final target = plans
          .getTasks('data-warehouse')
          .firstWhere(
            (t) =>
                t.parentTaskId == null &&
                t.executionStatus == TaskExecutionStatus.notStarted,
          );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActionItemsView(
              projectRepository: projects,
              planRepository: plans,
              onOpenProject: (_) {},
              onCreateProject: () {},
              currentPersonName: 'PM',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Narrow to one project so only its cards are on the board.
      await tester.tap(find.byKey(const Key('action-items-project-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Data Warehouse').last);
      await tester.pumpAndSettle();

      final card = find.text(target.name);
      expect(card, findsOneWidget);

      // Drag the card into the Done column, computing the exact offset from the
      // card to the Done column header so it lands in the right drop target.
      final cardCenter = tester.getCenter(card);
      final doneCenter = tester.getCenter(find.text('DONE'));
      await tester.drag(
        card,
        Offset(doneCenter.dx - cardCenter.dx, doneCenter.dy - cardCenter.dy + 80),
      );
      await tester.pumpAndSettle();

      final saved = plans
          .getTasks('data-warehouse')
          .firstWhere((t) => t.id == target.id);
      expect(saved.executionStatus, TaskExecutionStatus.done);
      expect(saved.percentComplete, 100);
      expect(
        saved.actualEndDate,
        isNotNull,
        reason: 'completion should be recorded on-plan, not left open',
      );
      expect(
        plans.getEvents('data-warehouse').any((e) => e.taskName == target.name),
        isTrue,
        reason: 'completing a card should log a change-log event',
      );
    },
  );
}
