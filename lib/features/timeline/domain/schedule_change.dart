enum ScheduleDecision { confirmed, rejected }

class ScheduleChangeItem {
  const ScheduleChangeItem({
    required this.taskId,
    required this.taskName,
    required this.oldStart,
    required this.oldEnd,
    required this.proposedStart,
    required this.proposedEnd,
  });

  final String taskId;
  final String taskName;
  final DateTime oldStart;
  final DateTime oldEnd;
  final DateTime proposedStart;
  final DateTime proposedEnd;
}

class ScheduleChange {
  const ScheduleChange({
    required this.id,
    required this.projectId,
    required this.triggerTaskId,
    required this.triggerTaskName,
    required this.detectedAt,
    required this.plannedEnd,
    required this.actualEnd,
    required this.oldProjectEnd,
    required this.proposedProjectEnd,
    required this.appliedProjectEnd,
    required this.decision,
    required this.items,
    this.note,
    this.isRevision = false,
  });

  final String id;
  final String projectId;
  final String triggerTaskId;
  final String triggerTaskName;
  final DateTime detectedAt;
  final DateTime plannedEnd;
  final DateTime actualEnd;
  final DateTime? oldProjectEnd;
  final DateTime? proposedProjectEnd;
  final DateTime? appliedProjectEnd;
  final ScheduleDecision decision;
  final List<ScheduleChangeItem> items;
  final String? note;

  /// True when this entry records a PM plan revision (structure/dependency
  /// change) rather than an actual-completion shift/hold decision.
  final bool isRevision;
}
