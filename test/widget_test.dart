import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/app.dart';

/// The app is a desktop web tool with a persistent sidebar, so exercise the
/// widget tests at a representative desktop viewport rather than the default
/// 800x600 surface.
void _useDesktopSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(1440, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('creates a guided project workspace', (tester) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());

    // PM lands on the Dashboard; go to Projects to create.
    expect(find.text('Dashboard'), findsWidgets);
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Website Relaunch'), findsWidgets);

    await tester.tap(find.byKey(const Key('create-project-button')));
    await tester.pumpAndSettle();

    // Step 1 — project & client
    await tester.enterText(
      find.byKey(const Key('project-name-field')),
      'Client Portal',
    );
    await tester.enterText(
      find.byKey(const Key('project-client-field')),
      'Acme Co',
    );
    await tester.tap(find.byKey(const Key('wizard-next-button')));
    await tester.pumpAndSettle();

    // Step 2 — schedule (defaults are valid)
    await tester.tap(find.byKey(const Key('wizard-next-button')));
    await tester.pumpAndSettle();

    // Step 3 — commercial (all optional)
    await tester.tap(find.byKey(const Key('wizard-next-button')));
    await tester.pumpAndSettle();

    // Step 4 — team: select a project manager
    await tester.tap(find.byKey(const Key('pm-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bevani').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wizard-next-button')));
    await tester.pumpAndSettle();

    // Step 5 — framework (stages pre-selected for full delivery)
    await tester.tap(find.byKey(const Key('wizard-next-button')));
    await tester.pumpAndSettle();

    // Step 6 — review, then create
    await tester.tap(find.byKey(const Key('wizard-next-button')));
    await tester.pumpAndSettle();

    expect(find.text('Client Portal'), findsWidgets);
    expect(find.text('Set up the project'), findsOneWidget);
    await tester.tap(find.text('Build baseline plan'));
    await tester.pumpAndSettle();
    expect(find.text('1. Initiation & Discovery'), findsOneWidget);
    expect(find.byKey(const Key('add-task-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-task-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('task-name-field')),
      'Requirements',
    );
    await tester.enterText(find.byKey(const Key('task-owner-field')), 'Bevani');
    await tester.tap(find.byKey(const Key('submit-task-button')));
    await tester.pumpAndSettle();

    expect(find.text('Requirements'), findsWidgets);

    await tester.tap(find.byKey(const Key('fix-plan-button')));
    await tester.pumpAndSettle();
    expect(find.text('Fix this plan?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-fix-plan-button')));
    await tester.pumpAndSettle();

    expect(find.text('Active project'), findsOneWidget);
    expect(find.byKey(const Key('fix-plan-button')), findsNothing);
  });

  testWidgets('shows weekend columns and protected active schedule dates', (
    tester,
  ) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());

    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website Relaunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gantt-date-2026-09-19')), findsOneWidget);
    expect(find.byKey(const Key('gantt-date-2026-09-20')), findsOneWidget);

    final integrationTask = find.byKey(const Key('task-name-integration'));
    await tester.ensureVisible(integrationTask);
    await tester.tap(integrationTask);
    await tester.pumpAndSettle();
    expect(find.textContaining('Start'), findsWidgets);
    expect(find.textContaining('Planned end'), findsOneWidget);
    expect(find.text('Protected'), findsOneWidget);
    expect(find.byKey(const Key('active-parent-field')), findsOneWidget);

    await tester.tap(find.byKey(const Key('edit-dependencies-field')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dependency-search-field')), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsWidgets);
  });

  testWidgets('rejects a late shift and records it in the change log', (
    tester,
  ) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website Relaunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();

    final integrationTask = find.byKey(const Key('task-name-integration'));
    await tester.ensureVisible(integrationTask);
    await tester.tap(integrationTask);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('active-actual-end-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-active-task-button')));
    await tester.pumpAndSettle();

    expect(find.text('Completed later than planned'), findsOneWidget);
    await tester.tap(find.byKey(const Key('keep-dependent-dates-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Change Log'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Held'), findsWidgets);
    expect(find.text('Integration testing'), findsWidgets);
  });

  testWidgets('shows daily allocations and expandable task contributions', (
    tester,
  ) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website Relaunch'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Allocation'));
    await tester.pumpAndSettle();

    expect(find.text('People allocation'), findsOneWidget);
    expect(find.byKey(const Key('allocation-person-Ezile')), findsOneWidget);
    expect(find.text('8h'), findsWidgets);

    await tester.tap(find.byKey(const Key('export-allocation-button')));
    await tester.pumpAndSettle();
    expect(find.text('Export visible period'), findsOneWidget);
    expect(find.text('Export entire project'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    final ezileToggle = find.byKey(const Key('allocation-person-toggle-Ezile'));
    await tester.ensureVisible(ezileToggle);
    await tester.tap(ezileToggle);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -220));
    await tester.pumpAndSettle();
    expect(find.text('Frontend build'), findsOneWidget);
    expect(find.text('Developer · 8h/day'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-allocation-button')));
    await tester.pumpAndSettle();
    expect(find.text('Follow task dates'), findsOneWidget);
    expect(find.byKey(const Key('allocation-hours-field')), findsOneWidget);
  });

  testWidgets('Delivery Kanban board opens from the workspace', (tester) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website Relaunch'));
    await tester.pumpAndSettle();

    // The sidebar nav item is first in the tree (a seeded phase is also
    // named "Delivery" in the Gantt).
    await tester.tap(find.text('Delivery').first);
    await tester.pumpAndSettle();

    expect(find.text('Delivery board'), findsOneWidget);
    expect(find.text('IN PROGRESS'), findsOneWidget);
  });

  testWidgets('developer view shows a personal work board', (tester) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());

    // Switch identity from the PM to a developer via the sidebar switcher.
    await tester.tap(find.text('Viewing as · Project manager'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ezile').last);
    await tester.pumpAndSettle();

    expect(find.text('Hi, Ezile'), findsOneWidget);
    expect(find.text('MY WORK'), findsWidgets);
  });

  testWidgets('manager can open the People tab', (tester) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());

    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();

    expect(find.text('MEMBER'), findsOneWidget);
    expect(find.text('Ezile'), findsWidgets);
  });

  testWidgets('project Commercials tab shows margin', (tester) async {
    _useDesktopSurface(tester);
    await tester.pumpWidget(const ProjectPlannerApp());

    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website Relaunch'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Commercials'));
    await tester.pumpAndSettle();

    expect(find.text('Margin & burn-down'), findsOneWidget);
    expect(find.text('SALE PRICE'), findsOneWidget);
  });
}
