enum ProjectStatus { planning, active, complete }

class Project {
  const Project({
    required this.id,
    required this.name,
    required this.startDate,
    required this.status,
    required this.progress,
    this.targetEndDate,
    this.plannedEndDate,
    this.baselineEndDate,
    this.unresolvedChanges = 0,
  });

  final String id;
  final String name;
  final DateTime startDate;
  final DateTime? targetEndDate;
  final DateTime? plannedEndDate;
  final DateTime? baselineEndDate;
  final ProjectStatus status;
  final int progress;
  final int unresolvedChanges;

  bool get isLate {
    final target = targetEndDate;
    final planned = plannedEndDate;
    return target != null && planned != null && planned.isAfter(target);
  }

  Project copyWith({
    String? name,
    DateTime? targetEndDate,
    DateTime? plannedEndDate,
    DateTime? baselineEndDate,
    ProjectStatus? status,
    int? progress,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      startDate: startDate,
      targetEndDate: targetEndDate ?? this.targetEndDate,
      plannedEndDate: plannedEndDate ?? this.plannedEndDate,
      baselineEndDate: baselineEndDate ?? this.baselineEndDate,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      unresolvedChanges: unresolvedChanges,
    );
  }
}
