import 'package:flutter_test/flutter_test.dart';
import 'package:project_planner/features/timeline/domain/allocation_csv.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

void main() {
  test('exports one row per allocation working day and skips weekends', () {
    final task = PlanTask(
      id: 'frontend',
      projectId: 'project-1',
      phaseId: 'delivery',
      name: 'Frontend, build',
      owner: 'Ezile',
      durationDays: 3,
      manualStartDate: DateTime(2026, 9, 18),
      percentComplete: 0,
    );
    final schedule = const ScheduleCalculator().calculate([
      ScheduleTaskInput(
        id: 'frontend',
        durationDays: 3,
        manualStart: DateTime(2026, 9, 18),
      ),
    ]);

    final csv = AllocationCsv.build(
      projectId: 'project-1',
      projectName: 'Website Relaunch',
      from: DateTime(2026, 9, 18),
      to: DateTime(2026, 9, 22),
      phases: const [
        Phase(
          id: 'delivery',
          projectId: 'project-1',
          name: 'Delivery',
          sortOrder: 0,
        ),
      ],
      tasks: [task],
      allocations: const [
        TaskAllocation(
          id: 'allocation-1',
          projectId: 'project-1',
          taskId: 'frontend',
          personId: 'person-ezile',
          person: 'Ezile',
          role: 'Developer',
          hoursPerDay: 8,
        ),
      ],
      schedule: schedule,
    );

    final lines = csv.split('\r\n');
    expect(lines, hasLength(4));
    expect(lines[1], startsWith('2026-09-18,person-ezile'));
    expect(lines[2], startsWith('2026-09-21,person-ezile'));
    expect(lines[3], startsWith('2026-09-22,person-ezile'));
    expect(csv, contains('"Frontend, build"'));
    expect(csv, isNot(contains('2026-09-19')));
    expect(csv, isNot(contains('2026-09-20')));
  });

  test('clips export rows to the selected period', () {
    final task = PlanTask(
      id: 'uat',
      projectId: 'project-1',
      phaseId: 'launch',
      name: 'UAT',
      owner: 'Client',
      durationDays: 5,
      manualStartDate: DateTime(2026, 9, 21),
      percentComplete: 0,
    );
    final schedule = const ScheduleCalculator().calculate([
      ScheduleTaskInput(
        id: 'uat',
        durationDays: 5,
        manualStart: DateTime(2026, 9, 21),
      ),
    ]);

    final csv = AllocationCsv.build(
      projectId: 'project-1',
      projectName: 'Project',
      from: DateTime(2026, 9, 23),
      to: DateTime(2026, 9, 24),
      phases: const [
        Phase(
          id: 'launch',
          projectId: 'project-1',
          name: 'Launch',
          sortOrder: 0,
        ),
      ],
      tasks: [task],
      allocations: const [
        TaskAllocation(
          id: 'allocation-1',
          projectId: 'project-1',
          taskId: 'uat',
          person: 'Client Team',
          hoursPerDay: 4,
        ),
      ],
      schedule: schedule,
    );

    expect(csv.split('\r\n'), hasLength(3));
    expect(csv, contains('2026-09-23,client-team'));
    expect(csv, contains('2026-09-24,client-team'));
  });
}
