import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_event.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';

abstract interface class ProjectPlanRepository {
  List<Phase> getPhases(String projectId);

  List<PlanTask> getTasks(String projectId);

  Phase addPhase({
    required String projectId,
    required String name,
    DateTime? startDate,
    DateTime? endDate,
  });

  Phase renamePhase({required String phaseId, required String name});

  /// Update a sprint phase's name and time-box. Used in the baseline planning
  /// stage to give sprints variable lengths and custom date ranges.
  Phase updatePhase({
    required String phaseId,
    required String name,
    required DateTime startDate,
    required DateTime endDate,
  });

  void movePhase({required String phaseId, required int direction});

  bool deletePhase(String phaseId);

  PlanTask saveTask(PlanTask task);

  void moveTask({required String taskId, required int direction});

  void deleteTask(String taskId);

  List<ScheduleChange> getScheduleChanges(String projectId);

  void addScheduleChange(ScheduleChange change);

  List<TaskAllocation> getAllocations(String projectId);

  TaskAllocation saveAllocation(TaskAllocation allocation);

  void deleteAllocation(String allocationId);

  List<ProjectEvent> getEvents(String projectId);

  void addEvent(ProjectEvent event);

  /// Purge all plan data (phases, tasks, changes, allocations, events) for a
  /// project. Used when a project is permanently deleted.
  void deleteProjectData(String projectId);
}
