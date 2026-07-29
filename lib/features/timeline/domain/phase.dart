class Phase {
  const Phase({
    required this.id,
    required this.projectId,
    required this.name,
    required this.sortOrder,
  });

  final String id;
  final String projectId;
  final String name;
  final int sortOrder;
}
