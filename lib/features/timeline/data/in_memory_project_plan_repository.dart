import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';

class InMemoryProjectPlanRepository implements ProjectPlanRepository {
  InMemoryProjectPlanRepository({
    List<Phase>? phases,
    List<PlanTask>? tasks,
    List<ScheduleChange>? changes,
    List<TaskAllocation>? allocations,
  }) : _phases = phases ?? [],
       _tasks = tasks ?? [],
       _changes = changes ?? [],
       _allocations = allocations ?? [];

  factory InMemoryProjectPlanRepository.seeded() {
    return InMemoryProjectPlanRepository(
      phases: [
        const Phase(
          id: 'discovery',
          projectId: 'website-relaunch',
          name: 'Discovery',
          sortOrder: 0,
        ),
        const Phase(
          id: 'delivery',
          projectId: 'website-relaunch',
          name: 'Delivery',
          sortOrder: 1,
        ),
        const Phase(
          id: 'launch',
          projectId: 'website-relaunch',
          name: 'Launch',
          sortOrder: 2,
        ),
      ],
      tasks: [
        PlanTask(
          id: 'requirements',
          projectId: 'website-relaunch',
          phaseId: 'discovery',
          name: 'Requirements',
          owner: 'Bevani',
          durationDays: 2,
          manualStartDate: DateTime(2026, 9, 14),
          percentComplete: 100,
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 14),
          baselineEndDate: DateTime(2026, 9, 15),
        ),
        PlanTask(
          id: 'build',
          projectId: 'website-relaunch',
          phaseId: 'delivery',
          name: 'Build',
          owner: 'Ezile',
          durationDays: 1,
          manualStartDate: DateTime(2026, 9, 16),
          percentComplete: 38,
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 16),
          baselineEndDate: DateTime(2026, 9, 24),
        ),
        PlanTask(
          id: 'frontend',
          projectId: 'website-relaunch',
          phaseId: 'delivery',
          name: 'Frontend build',
          owner: 'Ezile',
          durationDays: 5,
          manualStartDate: DateTime(2026, 9, 16),
          percentComplete: 75,
          parentTaskId: 'build',
          dependencyTaskIds: const ['requirements'],
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 16),
          baselineEndDate: DateTime(2026, 9, 22),
        ),
        PlanTask(
          id: 'integration',
          projectId: 'website-relaunch',
          phaseId: 'delivery',
          name: 'Integration testing',
          owner: 'Bevani',
          durationDays: 2,
          manualStartDate: DateTime(2026, 9, 23),
          percentComplete: 0,
          parentTaskId: 'build',
          dependencyTaskIds: const ['frontend'],
          sortOrder: 1,
          baselineStartDate: DateTime(2026, 9, 23),
          baselineEndDate: DateTime(2026, 9, 24),
        ),
        PlanTask(
          id: 'uat',
          projectId: 'website-relaunch',
          phaseId: 'launch',
          name: 'UAT',
          owner: 'Client',
          durationDays: 3,
          manualStartDate: DateTime(2026, 9, 25),
          percentComplete: 0,
          dependencyTaskIds: const ['build'],
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 25),
          baselineEndDate: DateTime(2026, 9, 29),
        ),
        PlanTask(
          id: 'go-live',
          projectId: 'website-relaunch',
          phaseId: 'launch',
          name: 'Go-live',
          owner: 'Bevani',
          durationDays: 1,
          manualStartDate: DateTime(2026, 10, 1),
          percentComplete: 0,
          dependencyTaskIds: const ['uat'],
          isMilestone: true,
          sortOrder: 1,
          baselineStartDate: DateTime(2026, 9, 30),
          baselineEndDate: DateTime(2026, 9, 30),
        ),
      ],
      changes: [],
      allocations: [
        const TaskAllocation(
          id: 'allocation-1',
          projectId: 'website-relaunch',
          taskId: 'frontend',
          person: 'Ezile',
          role: 'Developer',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'allocation-2',
          projectId: 'website-relaunch',
          taskId: 'frontend',
          person: 'Bevani',
          role: 'Project lead',
          hoursPerDay: 2,
        ),
        const TaskAllocation(
          id: 'allocation-3',
          projectId: 'website-relaunch',
          taskId: 'integration',
          person: 'Bevani',
          role: 'QA lead',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'allocation-4',
          projectId: 'website-relaunch',
          taskId: 'uat',
          person: 'Client',
          role: 'UAT',
          hoursPerDay: 4,
        ),
      ],
    );
  }

  final List<Phase> _phases;
  final List<PlanTask> _tasks;
  final List<ScheduleChange> _changes;
  final List<TaskAllocation> _allocations;

  @override
  List<TaskAllocation> getAllocations(String projectId) => List.unmodifiable(
    _allocations.where((item) => item.projectId == projectId),
  );

  @override
  TaskAllocation saveAllocation(TaskAllocation allocation) {
    final index = _allocations.indexWhere((item) => item.id == allocation.id);
    if (index == -1) {
      _allocations.add(allocation);
    } else {
      _allocations[index] = allocation;
    }
    return allocation;
  }

  @override
  void deleteAllocation(String allocationId) {
    _allocations.removeWhere((item) => item.id == allocationId);
  }

  @override
  List<Phase> getPhases(String projectId) {
    final phases = _phases
        .where((phase) => phase.projectId == projectId)
        .toList();
    phases.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List.unmodifiable(phases);
  }

  @override
  List<PlanTask> getTasks(String projectId) {
    final tasks = _tasks.where((task) => task.projectId == projectId).toList();
    tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List.unmodifiable(tasks);
  }

  @override
  Phase addPhase({required String projectId, required String name}) {
    final phase = Phase(
      id: 'phase-${_phases.length + 1}',
      projectId: projectId,
      name: name.trim(),
      sortOrder: getPhases(projectId).length,
    );
    _phases.add(phase);
    return phase;
  }

  @override
  Phase renamePhase({required String phaseId, required String name}) {
    final index = _phases.indexWhere((phase) => phase.id == phaseId);
    final current = _phases[index];
    final renamed = Phase(
      id: current.id,
      projectId: current.projectId,
      name: name.trim(),
      sortOrder: current.sortOrder,
    );
    _phases[index] = renamed;
    return renamed;
  }

  @override
  void movePhase({required String phaseId, required int direction}) {
    final phase = _phases.firstWhere((candidate) => candidate.id == phaseId);
    final projectPhases = getPhases(phase.projectId);
    final currentIndex = projectPhases.indexWhere(
      (candidate) => candidate.id == phaseId,
    );
    final targetIndex = currentIndex + direction;
    if (targetIndex < 0 || targetIndex >= projectPhases.length) return;
    final target = projectPhases[targetIndex];
    _replacePhaseOrder(phase, target.sortOrder);
    _replacePhaseOrder(target, phase.sortOrder);
  }

  void _replacePhaseOrder(Phase phase, int sortOrder) {
    final index = _phases.indexWhere((candidate) => candidate.id == phase.id);
    _phases[index] = Phase(
      id: phase.id,
      projectId: phase.projectId,
      name: phase.name,
      sortOrder: sortOrder,
    );
  }

  @override
  bool deletePhase(String phaseId) {
    if (_tasks.any((task) => task.phaseId == phaseId)) return false;
    _phases.removeWhere((phase) => phase.id == phaseId);
    return true;
  }

  @override
  PlanTask saveTask(PlanTask task) {
    final index = _tasks.indexWhere((candidate) => candidate.id == task.id);
    if (index == -1) {
      _tasks.add(task);
    } else {
      _tasks[index] = task;
    }
    return task;
  }

  @override
  void moveTask({required String taskId, required int direction}) {
    final task = _tasks.firstWhere((candidate) => candidate.id == taskId);
    final siblings =
        _tasks
            .where(
              (candidate) =>
                  candidate.projectId == task.projectId &&
                  candidate.phaseId == task.phaseId &&
                  candidate.parentTaskId == task.parentTaskId,
            )
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final currentIndex = siblings.indexWhere(
      (candidate) => candidate.id == taskId,
    );
    final targetIndex = currentIndex + direction;
    if (targetIndex < 0 || targetIndex >= siblings.length) return;
    final target = siblings[targetIndex];
    _replaceTaskOrder(task, target.sortOrder);
    _replaceTaskOrder(target, task.sortOrder);
  }

  void _replaceTaskOrder(PlanTask task, int sortOrder) {
    final index = _tasks.indexWhere((candidate) => candidate.id == task.id);
    _tasks[index] = task.copyWith(sortOrder: sortOrder);
  }

  @override
  void deleteTask(String taskId) {
    final descendantIds = _tasks
        .where((task) => task.parentTaskId == taskId)
        .map((task) => task.id)
        .toSet();
    _tasks.removeWhere(
      (task) => task.id == taskId || descendantIds.contains(task.id),
    );
    for (var index = 0; index < _tasks.length; index++) {
      final task = _tasks[index];
      if (task.dependencyTaskIds.contains(taskId) ||
          task.dependencyTaskIds.any(descendantIds.contains)) {
        _tasks[index] = task.copyWith(
          dependencyTaskIds: task.dependencyTaskIds
              .where(
                (dependencyId) =>
                    dependencyId != taskId &&
                    !descendantIds.contains(dependencyId),
              )
              .toList(),
        );
      }
    }
  }

  @override
  List<ScheduleChange> getScheduleChanges(String projectId) {
    final changes =
        _changes.where((change) => change.projectId == projectId).toList()
          ..sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
    return List.unmodifiable(changes);
  }

  @override
  void addScheduleChange(ScheduleChange change) {
    _changes.add(change);
  }
}
