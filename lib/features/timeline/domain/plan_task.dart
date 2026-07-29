enum TaskExecutionStatus { notStarted, inProgress, done }

enum TaskHealth { onTrack, atRisk, blocked }

class PlanTask {
  const PlanTask({
    required this.id,
    required this.projectId,
    required this.phaseId,
    required this.name,
    required this.owner,
    required this.durationDays,
    required this.manualStartDate,
    required this.percentComplete,
    this.parentTaskId,
    this.dependencyTaskIds = const [],
    this.isMilestone = false,
    this.sortOrder = 0,
    this.baselineStartDate,
    this.baselineEndDate,
    this.actualEndDate,
    this.effectiveEndDate,
    this.executionStatus = TaskExecutionStatus.notStarted,
    this.health = TaskHealth.onTrack,
  });

  final String id;
  final String projectId;
  final String phaseId;
  final String name;
  final String owner;
  final int durationDays;
  final DateTime manualStartDate;
  final int percentComplete;
  final String? parentTaskId;
  final List<String> dependencyTaskIds;
  final bool isMilestone;
  final int sortOrder;
  final DateTime? baselineStartDate;
  final DateTime? baselineEndDate;
  final DateTime? actualEndDate;
  final DateTime? effectiveEndDate;
  final TaskExecutionStatus executionStatus;
  final TaskHealth health;

  PlanTask copyWith({
    String? phaseId,
    String? name,
    String? owner,
    int? durationDays,
    DateTime? manualStartDate,
    int? percentComplete,
    String? parentTaskId,
    List<String>? dependencyTaskIds,
    bool? isMilestone,
    int? sortOrder,
    DateTime? baselineStartDate,
    DateTime? baselineEndDate,
    DateTime? actualEndDate,
    DateTime? effectiveEndDate,
    TaskExecutionStatus? executionStatus,
    TaskHealth? health,
    bool clearParent = false,
    bool clearActualEnd = false,
    bool clearEffectiveEnd = false,
  }) {
    return PlanTask(
      id: id,
      projectId: projectId,
      phaseId: phaseId ?? this.phaseId,
      name: name ?? this.name,
      owner: owner ?? this.owner,
      durationDays: durationDays ?? this.durationDays,
      manualStartDate: manualStartDate ?? this.manualStartDate,
      percentComplete: percentComplete ?? this.percentComplete,
      parentTaskId: clearParent ? null : parentTaskId ?? this.parentTaskId,
      dependencyTaskIds: dependencyTaskIds ?? this.dependencyTaskIds,
      isMilestone: isMilestone ?? this.isMilestone,
      sortOrder: sortOrder ?? this.sortOrder,
      baselineStartDate: baselineStartDate ?? this.baselineStartDate,
      baselineEndDate: baselineEndDate ?? this.baselineEndDate,
      actualEndDate: clearActualEnd
          ? null
          : actualEndDate ?? this.actualEndDate,
      effectiveEndDate: clearEffectiveEnd
          ? null
          : effectiveEndDate ?? this.effectiveEndDate,
      executionStatus: executionStatus ?? this.executionStatus,
      health: health ?? this.health,
    );
  }
}
