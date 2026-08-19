import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/features/dashboard/dashboard_view.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/people/people_view.dart';
import 'package:project_planner/features/projects/data/in_memory_project_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/timeline/data/in_memory_project_plan_repository.dart';

void _desktop(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(1440, 1200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('project deletion (F16)', () {
    test('deleteProject removes the project record', () {
      final repo = InMemoryProjectRepository.seeded();
      final id = repo.getProjects().first.id;
      repo.deleteProject(id);
      expect(repo.getProjects().any((p) => p.id == id), isFalse);
    });

    test('deleteProjectData purges all plan data for a project', () {
      final plans = InMemoryProjectPlanRepository.seeded();
      const id = 'data-warehouse';
      expect(plans.getTasks(id), isNotEmpty);
      plans.deleteProjectData(id);
      expect(plans.getTasks(id), isEmpty);
      expect(plans.getPhases(id), isEmpty);
      expect(plans.getAllocations(id), isEmpty);
      expect(plans.getEvents(id), isEmpty);
    });

    test('archived is carried through copyWith', () {
      final repo = InMemoryProjectRepository.seeded();
      final p = repo.getProjects().first;
      expect(p.archived, isFalse);
      expect(p.copyWith(archived: true).archived, isTrue);
    });
  });

  testWidgets('dashboard shows an archived section with restore (F16)', (
    tester,
  ) async {
    _desktop(tester);
    final repo = InMemoryProjectRepository.seeded();
    final plans = InMemoryProjectPlanRepository.seeded();
    final people = PeopleRepository.seeded();
    final archived = repo.getProjects().first;
    repo.saveProject(archived.copyWith(archived: true));

    Project? restored;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // Mirror the production layout (constrained, padded column) so the
          // stat-tile grid lays out the same way it does inside ProjectsPage.
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: DashboardView(
                  repository: repo,
                  planRepository: plans,
                  peopleRepository: people,
                  onOpenProject: (_) {},
                  onArchiveProject: (_) {},
                  onRestoreProject: (p) => restored = p,
                  onDeleteProject: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The archived section sits at the bottom of a lazy ListView; scroll to it.
    final list = find.byKey(const Key('dashboard-scroll'));
    final restoreBtn = find.byKey(Key('restore-project-${archived.id}'));
    await tester.dragUntilVisible(restoreBtn, list, const Offset(0, -250));
    await tester.pumpAndSettle();

    expect(find.text('ARCHIVED'), findsOneWidget);
    await tester.tap(restoreBtn);
    await tester.pumpAndSettle();
    expect(restored?.id, archived.id);
  });

  testWidgets('a PM can edit rates but not roles (F14)', (tester) async {
    _desktop(tester);
    final people = PeopleRepository.seeded();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PeopleView(
            peopleRepository: people,
            canEdit: false,
            canEditRates: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Rate cells are editable text fields...
    expect(find.byType(TextFormField), findsWidgets);
    // ...but roles are not (no role dropdown, shown as pills instead).
    expect(find.byType(DropdownButton<PersonRole>), findsNothing);
    expect(
      find.textContaining('Edit the cost / sale rates'),
      findsOneWidget,
    );
  });
}
