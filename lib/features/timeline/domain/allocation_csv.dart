import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

class AllocationCsv {
  const AllocationCsv._();

  static String build({
    required String projectId,
    required String projectName,
    required DateTime from,
    required DateTime to,
    required List<Phase> phases,
    required List<PlanTask> tasks,
    required List<TaskAllocation> allocations,
    required ScheduleResult schedule,
  }) {
    final taskById = {for (final task in tasks) task.id: task};
    final phaseById = {for (final phase in phases) phase.id: phase};
    final rows = <List<Object?>>[
      [
        'Date',
        'Person ID',
        'Person name',
        'Project ID',
        'Project name',
        'Phase',
        'Task ID',
        'Task name',
        'Role',
        'Planned hours',
      ],
    ];
    for (final allocation in allocations) {
      final task = taskById[allocation.taskId];
      final scheduled = schedule.tasks[allocation.taskId];
      if (task == null || scheduled == null) continue;
      final allocationStart = allocation.inheritsTaskDates
          ? scheduled.start
          : allocation.startDate!;
      final allocationEnd = allocation.inheritsTaskDates
          ? scheduled.end
          : allocation.endDate!;
      var date = _later(from, allocationStart);
      final last = _earlier(to, allocationEnd);
      while (!date.isAfter(last)) {
        if (date.weekday <= DateTime.friday) {
          rows.add([
            _date(date),
            allocation.personId ?? _personId(allocation.person),
            allocation.person,
            projectId,
            projectName,
            phaseById[task.phaseId]?.name ?? '',
            task.id,
            task.name,
            allocation.role,
            allocation.hoursPerDay,
          ]);
        }
        date = date.add(const Duration(days: 1));
      }
    }
    return rows.map((row) => row.map(_escape).join(',')).join('\r\n');
  }

  static DateTime _later(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  static DateTime _earlier(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

  static String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static String _personId(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

  static String _escape(Object? value) {
    final text = value is double && value == value.roundToDouble()
        ? value.toInt().toString()
        : '$value';
    if (!text.contains(RegExp(r'[",\r\n]'))) return text;
    return '"${text.replaceAll('"', '""')}"';
  }
}
