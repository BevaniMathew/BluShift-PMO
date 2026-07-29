enum EventKind { completed, blocked, atRisk, assigned, unassigned, note, decision, revision }

/// A timestamped entry in a project's activity feed, shown in the Change Log.
class ProjectEvent {
  const ProjectEvent({
    required this.id,
    required this.projectId,
    required this.at,
    required this.kind,
    required this.summary,
    this.taskName,
    this.actor,
  });

  final String id;
  final String projectId;
  final DateTime at;
  final EventKind kind;
  final String summary;
  final String? taskName;
  final String? actor;
}
