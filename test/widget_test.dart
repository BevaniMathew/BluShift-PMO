import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/app.dart';

void main() {
  testWidgets('creates a guided project workspace', (tester) async {
    await tester.pumpWidget(const ProjectPlannerApp());

    expect(find.text('Delivery portfolio'), findsOneWidget);
    expect(find.text('Website Relaunch'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-project-button')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('project-name-field')),
      'Client Portal',
    );
    await tester.tap(find.byKey(const Key('submit-project-button')));
    await tester.pumpAndSettle();

    expect(find.text('Client Portal'), findsOneWidget);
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
    await tester.pumpWidget(const ProjectPlannerApp());

    await tester.tap(find.text('Website Relaunch'));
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
    await tester.pumpWidget(const ProjectPlannerApp());
    await tester.tap(find.text('Website Relaunch'));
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
    expect(find.textContaining('Rejected'), findsOneWidget);
    expect(find.text('Integration testing'), findsWidgets);
  });

  testWidgets('shows daily allocations and expandable task contributions', (
    tester,
  ) async {
    await tester.pumpWidget(const ProjectPlannerApp());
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
}
