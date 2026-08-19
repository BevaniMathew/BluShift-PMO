enum TaskExecutionStatus { notStarted, inProgress, done }

enum TaskHealth { onTrack, atRisk, blocked }

/// A timestamped entry in a task's activity thread — the two-way feedback
/// channel between the PM and the assigned developer.
class TaskNote {
  const TaskNote({
    required this.id,
    required this.author,
    required this.createdAt,
    required this.text,
  });

  final String id;
  final String author;
  final DateTime createdAt;
  final String text;
}

/// A single, tickable acceptance-criterion on a task — the testable "definition
/// of done". The PM authors the [text]; a developer can flag it [met] as they
/// complete the work (see the developer card).
class AcceptanceCriterion {
  const AcceptanceCriterion({
    required this.id,
    required this.text,
    this.met = false,
  });

  final String id;
  final String text;
  final bool met;

  AcceptanceCriterion copyWith({String? text, bool? met}) => AcceptanceCriterion(
    id: id,
    text: text ?? this.text,
    met: met ?? this.met,
  );
}

class PlanTask {
  const PlanTask({
    required this.id,
    required this.projectId,
    required this.phaseId,
    required this.name,
    this.owner = '',
    required this.durationDays,
    required this.manualStartDate,
    this.percentComplete = 0,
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
    this.notes = const [],
    this.awaitingDecision = false,
    this.description = '',
    this.acceptanceCriteria = const [],
  });

  final String id;
  final String projectId;
  final String phaseId;
  final String name;

  /// Free-form context for the developer: what the work is, why, links, and any
  /// detail they need to execute it. Authored by the PM.
  final String description;

  /// The task's acceptance criteria / definition of done. PM-authored; the
  /// developer ticks each one [met]. Completion warns (soft) if any are unmet.
  final List<AcceptanceCriterion> acceptanceCriteria;

  /// Legacy single-owner label. Assignment is now driven by [TaskAllocation]s
  /// (see the allocation multi-select in the task dialog); kept only so seed
  /// data and historical records still resolve.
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
  final List<TaskNote> notes;

  /// A developer has submitted an off-plan completion that the PM must resolve
  /// (shift or hold) before downstream dates move.
  final bool awaitingDecision;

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
    List<TaskNote>? notes,
    bool? awaitingDecision,
    String? description,
    List<AcceptanceCriterion>? acceptanceCriteria,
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
      notes: notes ?? this.notes,
      awaitingDecision: awaitingDecision ?? this.awaitingDecision,
      description: description ?? this.description,
      acceptanceCriteria: acceptanceCriteria ?? this.acceptanceCriteria,
    );
  }
}
