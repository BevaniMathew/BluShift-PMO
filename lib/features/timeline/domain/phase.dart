class Phase {
  const Phase({
    required this.id,
    required this.projectId,
    required this.name,
    required this.sortOrder,
    this.startDate,
    this.endDate,
  });

  final String id;
  final String projectId;
  final String name;
  final int sortOrder;

  /// Fixed time-box for sprint-based projects. Null for staged phases, whose
  /// dates are derived from their tasks.
  final DateTime? startDate;
  final DateTime? endDate;

  bool get isTimeboxed => startDate != null && endDate != null;

  Phase copyWith({
    String? name,
    int? sortOrder,
    DateTime? startDate,
    DateTime? endDate,
  }) => Phase(
    id: id,
    projectId: projectId,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
  );
}
