import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/features/developer/developer_card_dialog.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';

/// Exercises the developer card's ticket-enrichment behaviour: it surfaces the
/// PM-authored details and acceptance criteria read-only, lets the developer
/// tick criteria, and soft-warns (but does not block) when completing with
/// criteria still unmet.
void main() {
  PlanTask taskWithCriteria() => PlanTask(
    id: 't1',
    projectId: 'p1',
    phaseId: 'ph1',
    name: 'ETL pipeline build',
    durationDays: 3,
    manualStartDate: DateTime(2026, 8, 3),
    baselineEndDate: DateTime(2026, 8, 6),
    description: 'Build the nightly ETL into staging.',
    acceptanceCriteria: const [
      AcceptanceCriterion(id: 'c1', text: 'Sources reconcile', met: true),
      AcceptanceCriterion(id: 'c2', text: 'Reruns are idempotent'),
    ],
  );

  Future<PlanTask?> openCard(WidgetTester tester, PlanTask task) async {
    // The card plus a Material date picker needs room; the default 800x600
    // surface is too small for the picker to lay out its action buttons.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1440, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    PlanTask? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showDeveloperCard(
                  context: context,
                  task: task,
                  scheduled: null,
                  projectName: 'Data Warehouse',
                  phaseName: 'Build',
                  dependencyNames: const [],
                  authorName: 'Daniel',
                  assignees: const [],
                  people: const [],
                  onNotesChanged: (_) {},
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
    return result;
  }

  testWidgets('developer card shows PM details and acceptance criteria', (
    tester,
  ) async {
    await openCard(tester, taskWithCriteria());

    expect(find.text('DETAILS'), findsOneWidget);
    expect(find.text('Build the nightly ETL into staging.'), findsOneWidget);
    expect(find.text('ACCEPTANCE CRITERIA'), findsOneWidget);
    expect(find.text('Sources reconcile'), findsOneWidget);
    expect(find.text('Reruns are idempotent'), findsOneWidget);
    expect(find.text('1 / 2 met'), findsOneWidget);
  });

  testWidgets('completing with unmet criteria soft-warns but still allows it', (
    tester,
  ) async {
    await openCard(tester, taskWithCriteria());

    // Mark complete: open the actual-end picker and accept the default date.
    await tester.tap(find.byKey(const Key('dev-actual-end-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // Saving triggers the soft warning because one criterion is unmet.
    await tester.tap(find.byKey(const Key('dev-save-button')));
    await tester.pumpAndSettle();
    expect(find.text('Acceptance criteria not all met'), findsOneWidget);

    // The gate is soft: the developer can complete anyway.
    await tester.tap(find.byKey(const Key('confirm-incomplete-criteria')));
    await tester.pumpAndSettle();
    expect(find.text('Acceptance criteria not all met'), findsNothing);
  });

  testWidgets('ticking the remaining criterion clears the warning path', (
    tester,
  ) async {
    await openCard(tester, taskWithCriteria());

    // Tick the outstanding criterion, then complete — no warning this time.
    await tester.tap(find.byKey(const Key('criterion-check-c2')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2 met'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dev-actual-end-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dev-save-button')));
    await tester.pumpAndSettle();
    expect(find.text('Acceptance criteria not all met'), findsNothing);
  });
}
