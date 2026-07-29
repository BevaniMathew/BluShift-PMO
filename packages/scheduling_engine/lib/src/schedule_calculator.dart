import 'package:scheduling_engine/src/working_day_calendar.dart';

class ScheduleTaskInput {
  const ScheduleTaskInput({
    required this.id,
    required this.durationDays,
    required this.manualStart,
    this.dependencyIds = const [],
    this.parentId,
    this.isMilestone = false,
    this.effectiveEnd,
  });

  final String id;
  final int durationDays;
  final DateTime manualStart;
  final List<String> dependencyIds;
  final String? parentId;
  final bool isMilestone;
  final DateTime? effectiveEnd;
}

class ScheduledTask {
  const ScheduledTask({
    required this.id,
    required this.start,
    required this.end,
  });

  final String id;
  final DateTime start;
  final DateTime end;
}

class ScheduleResult {
  const ScheduleResult({required this.tasks, required this.projectEnd});

  final Map<String, ScheduledTask> tasks;
  final DateTime? projectEnd;
}

class ScheduleValidationException implements Exception {
  const ScheduleValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ScheduleCalculator {
  const ScheduleCalculator({this.calendar = const WorkingDayCalendar()});

  final WorkingDayCalendar calendar;

  ScheduleResult calculate(Iterable<ScheduleTaskInput> inputs) {
    final byId = <String, ScheduleTaskInput>{};
    for (final input in inputs) {
      if (byId.containsKey(input.id)) {
        throw ScheduleValidationException('Duplicate task id: ${input.id}');
      }
      byId[input.id] = input;
    }

    final scheduled = <String, ScheduledTask>{};
    final visiting = <String>{};
    final childrenByParent = <String, List<String>>{};
    for (final input in byId.values) {
      final parentId = input.parentId;
      if (parentId != null) {
        childrenByParent.putIfAbsent(parentId, () => []).add(input.id);
      }
    }

    ScheduledTask visit(String id) {
      final existing = scheduled[id];
      if (existing != null) return existing;
      if (!visiting.add(id)) {
        throw ScheduleValidationException(
          'Dependency cycle detected at task $id',
        );
      }

      final input = byId[id];
      if (input == null) {
        throw ScheduleValidationException('Missing dependency task: $id');
      }
      final childIds = childrenByParent[id] ?? const <String>[];
      if (input.parentId != null && childIds.isNotEmpty) {
        throw ScheduleValidationException(
          'Subtask $id cannot contain subtasks',
        );
      }
      if (childIds.isNotEmpty) {
        final children = childIds.map(visit).toList();
        final start = children
            .map((task) => task.start)
            .reduce((a, b) => a.isBefore(b) ? a : b);
        final end = children
            .map((task) => task.end)
            .reduce((a, b) => a.isAfter(b) ? a : b);
        final summary = ScheduledTask(id: id, start: start, end: end);
        visiting.remove(id);
        scheduled[id] = summary;
        return summary;
      }
      if (!input.isMilestone && input.durationDays < 1) {
        throw ScheduleValidationException(
          'Task $id must last at least one working day',
        );
      }

      var start = calendar.normalize(input.manualStart);
      if (input.dependencyIds.isNotEmpty) {
        DateTime? latestEnd;
        for (final dependencyId in input.dependencyIds) {
          if (dependencyId == id) {
            throw ScheduleValidationException(
              'Task $id cannot depend on itself',
            );
          }
          final dependency = visit(dependencyId);
          if (latestEnd == null || dependency.end.isAfter(latestEnd)) {
            latestEnd = dependency.end;
          }
        }
        start = calendar.nextWorkingDay(latestEnd!);
      }

      final calculatedEnd = input.isMilestone
          ? start
          : calendar.endDate(start: start, durationDays: input.durationDays);
      final effectiveEnd = input.effectiveEnd == null
          ? calculatedEnd
          : calendar.normalize(input.effectiveEnd!);
      if (effectiveEnd.isBefore(start)) {
        throw ScheduleValidationException(
          'Task $id cannot finish before it starts',
        );
      }
      final task = ScheduledTask(id: id, start: start, end: effectiveEnd);
      visiting.remove(id);
      scheduled[id] = task;
      return task;
    }

    for (final id in byId.keys) {
      visit(id);
    }

    DateTime? projectEnd;
    for (final task in scheduled.values) {
      if (projectEnd == null || task.end.isAfter(projectEnd)) {
        projectEnd = task.end;
      }
    }
    return ScheduleResult(
      tasks: Map.unmodifiable(scheduled),
      projectEnd: projectEnd,
    );
  }
}
