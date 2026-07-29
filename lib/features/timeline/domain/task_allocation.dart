class TaskAllocation {
  const TaskAllocation({
    required this.id,
    required this.projectId,
    required this.taskId,
    required this.person,
    required this.hoursPerDay,
    this.personId,
    this.role = '',
    this.startDate,
    this.endDate,
    this.inheritsTaskDates = true,
  });

  final String id;
  final String projectId;
  final String taskId;
  final String person;
  final String? personId;
  final String role;
  final double hoursPerDay;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool inheritsTaskDates;
}
