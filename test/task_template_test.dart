import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/features/timeline/data/in_memory_task_template_repository.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_template.dart';
import 'package:project_planner/features/timeline/presentation/admin_task_templates_view.dart';
import 'package:project_planner/features/timeline/presentation/task_dialog.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

void _useDesktopSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(1440, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('InMemoryTaskTemplateRepository', () {
    test('seeds the built-in library', () {
      final repo = InMemoryTaskTemplateRepository.seeded();
      expect(repo.getTemplates(), isNotEmpty);
      expect(
        repo.getTemplates().any((t) => t.isDeliverableTemplate),
        isTrue,
        reason: 'seed should include at least one deliverable-linked template',
      );
    });

    test('save adds a new template and updates an existing one', () {
      final repo = InMemoryTaskTemplateRepository([]);
      repo.saveTemplate(const TaskTemplate(id: 'x', name: 'First'));
      expect(repo.getTemplates().single.name, 'First');
      repo.saveTemplate(const TaskTemplate(id: 'x', name: 'Renamed'));
      expect(repo.getTemplates().single.name, 'Renamed');
    });

    test('delete removes a template', () {
      final repo = InMemoryTaskTemplateRepository([
        const TaskTemplate(id: 'x', name: 'First'),
      ]);
      repo.deleteTemplate('x');
      expect(repo.getTemplates(), isEmpty);
    });
  });

  test('criteriaFor returns fresh, unticked criteria', () {
    const template = TaskTemplate(
      id: 't',
      name: 'T',
      acceptanceCriteria: [
        AcceptanceCriterion(id: 'seed', text: 'Do the thing', met: true),
      ],
    );
    final made = template.criteriaFor('abc');
    expect(made.single.text, 'Do the thing');
    expect(made.single.met, isFalse, reason: 'applied criteria start unticked');
    expect(made.single.id, isNot('seed'), reason: 'fresh id per application');
  });

  testWidgets('applying a template pre-fills the task dialog', (tester) async {
    _useDesktopSurface(tester);
    final phases = [
      const Phase(id: 'ph1', projectId: 'p1', name: 'Build', sortOrder: 0),
    ];
    final schedule = const ScheduleCalculator().calculate(const []);
    const template = TaskTemplate(
      id: 'tpl-api',
      name: 'API endpoint',
      description: 'Build a REST endpoint.',
      acceptanceCriteria: [
        AcceptanceCriterion(id: 's1', text: 'Happy path returns 200'),
        AcceptanceCriterion(id: 's2', text: 'Invalid input is validated'),
      ],
    );

    TaskDraft? draft;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                draft = await showTaskDialog(
                  context: context,
                  projectId: 'p1',
                  phases: phases,
                  tasks: const [],
                  schedule: schedule,
                  people: const [],
                  allocations: const [],
                  templates: const [template],
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Apply the template from the picker.
    await tester.tap(find.byKey(const Key('task-template-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('API endpoint').last);
    await tester.pumpAndSettle();

    // The criteria are now shown in the dialog.
    expect(find.text('Happy path returns 200'), findsOneWidget);
    expect(find.text('Invalid input is validated'), findsOneWidget);

    // Save and confirm the draft carries the template content.
    await tester.tap(find.byKey(const Key('submit-task-button')));
    await tester.pumpAndSettle();
    expect(draft, isNotNull);
    expect(draft!.task.name, 'API endpoint');
    expect(draft!.task.description, 'Build a REST endpoint.');
    expect(draft!.task.acceptanceCriteria.length, 2);
    expect(draft!.task.acceptanceCriteria.every((c) => !c.met), isTrue);
  });

  testWidgets('admin view can add and delete a template', (tester) async {
    _useDesktopSurface(tester);
    final repo = InMemoryTaskTemplateRepository([]);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AdminTaskTemplatesView(repository: repo))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('new-template-button')));
    await tester.pumpAndSettle();
    expect(repo.getTemplates().length, 1);

    await tester.tap(find.byKey(const Key('delete-template-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(repo.getTemplates(), isEmpty);
  });
}
