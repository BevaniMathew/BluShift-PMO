import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// Projected economics for a project, derived from its allocations and the
/// people's cost rates against the current committed schedule.
class Margin {
  const Margin({
    required this.sale,
    required this.cost,
    required this.hours,
  });

  final double sale;
  final double cost;
  final double hours;

  double get margin => sale - cost;

  /// Margin as a fraction of sale (0..1); null when there's no sale price.
  double? get marginPct => sale <= 0 ? null : margin / sale;
}

const _calendar = WorkingDayCalendar();

/// Working-day hours an allocation consumes over its effective range.
double allocationHours(TaskAllocation allocation, ScheduleResult schedule) {
  final DateTime? start = allocation.inheritsTaskDates
      ? schedule.tasks[allocation.taskId]?.start
      : allocation.startDate;
  final DateTime? end = allocation.inheritsTaskDates
      ? schedule.tasks[allocation.taskId]?.end
      : allocation.endDate;
  if (start == null || end == null || end.isBefore(start)) return 0;
  return _calendar.workingDaysInclusive(start, end) * allocation.hoursPerDay;
}

/// Total projected cost = Σ allocation hours × that person's cost rate.
double projectCost({
  required List<TaskAllocation> allocations,
  required ScheduleResult schedule,
  required PeopleRepository people,
}) {
  var total = 0.0;
  for (final a in allocations) {
    final rate = people.byIdOrName(a.personId, a.person)?.costRate ?? 0;
    total += allocationHours(a, schedule) * rate;
  }
  return total;
}

double projectHours({
  required List<TaskAllocation> allocations,
  required ScheduleResult schedule,
}) {
  var total = 0.0;
  for (final a in allocations) {
    total += allocationHours(a, schedule);
  }
  return total;
}

Margin marginFor({
  required Project project,
  required List<TaskAllocation> allocations,
  required ScheduleResult schedule,
  required PeopleRepository people,
}) {
  return Margin(
    sale: project.salePrice ?? 0,
    cost: projectCost(
      allocations: allocations,
      schedule: schedule,
      people: people,
    ),
    hours: projectHours(allocations: allocations, schedule: schedule),
  );
}

/// Compact ZAR formatting, e.g. R 750,000 or R 1.2m for large values.
String formatMoney(double value) {
  final abs = value.abs();
  final sign = value < 0 ? '-' : '';
  if (abs >= 1000000) {
    return '${sign}R ${(abs / 1000000).toStringAsFixed(abs >= 10000000 ? 0 : 1)}m';
  }
  final rounded = abs.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < rounded.length; i++) {
    if (i > 0 && (rounded.length - i) % 3 == 0) buffer.write(',');
    buffer.write(rounded[i]);
  }
  return '${sign}R $buffer';
}
