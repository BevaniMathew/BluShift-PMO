import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/features/commercials/margin.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

void main() {
  // A one-task schedule: Fri 18 Sep + 3 working days (skips the weekend) →
  // Fri/Mon/Tue = 3 working days for the allocation.
  final schedule = const ScheduleCalculator().calculate([
    ScheduleTaskInput(
      id: 'frontend',
      durationDays: 3,
      manualStart: DateTime(2026, 9, 18),
    ),
  ]);
  final people = PeopleRepository([
    const Person(id: 'p-ezile', name: 'Ezile', costRate: 450),
  ]);

  TaskAllocation alloc({String? personId, required String person}) =>
      TaskAllocation(
        id: 'a1',
        projectId: 'proj',
        taskId: 'frontend',
        personId: personId,
        person: person,
        hoursPerDay: 8,
      );

  test('cost resolves by personId even when the display name has drifted', () {
    // Name deliberately mismatched — id must still find the rate.
    final cost = projectCost(
      allocations: [alloc(personId: 'p-ezile', person: 'ezile (old)')],
      schedule: schedule,
      people: people,
    );
    expect(cost, 3 * 8 * 450);
  });

  test('cost falls back to name for legacy allocations without an id', () {
    final cost = projectCost(
      allocations: [alloc(person: 'Ezile')],
      schedule: schedule,
      people: people,
    );
    expect(cost, 3 * 8 * 450);
  });

  test('an unresolvable person contributes zero cost (no crash)', () {
    final cost = projectCost(
      allocations: [alloc(personId: 'ghost', person: 'Nobody')],
      schedule: schedule,
      people: people,
    );
    expect(cost, 0);
  });
}
