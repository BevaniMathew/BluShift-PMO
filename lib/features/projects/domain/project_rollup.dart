import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/recipe/domain/delivery_recipe.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';

/// A project's derived health, as rolled up from its task state. Distinct from
/// per-task [TaskHealth]: it also folds in status, pending decisions and held
/// (rejected) schedule changes.
enum ProjectHealthLevel { planning, onTrack, atRisk, blocked, complete }

extension ProjectHealthLevelX on ProjectHealthLevel {
  String get label => switch (this) {
    ProjectHealthLevel.planning => 'Planning',
    ProjectHealthLevel.onTrack => 'On track',
    ProjectHealthLevel.atRisk => 'At risk',
    ProjectHealthLevel.blocked => 'Blocked',
    ProjectHealthLevel.complete => 'Complete',
  };
}

/// Everything the portfolio and overview surfaces need about a project that must
/// be *derived from its tasks* rather than stored — progress, health, and the
/// counts that drive "needs attention". Computed once and shared so the
/// Dashboard, Overview and any drill-down all agree.
class ProjectRollup {
  const ProjectRollup({
    required this.progress,
    required this.health,
    required this.blockedCount,
    required this.atRiskCount,
    required this.pendingDecisionCount,
    required this.overdueCount,
    required this.unresolvedChangeCount,
  });

  /// Duration-weighted percent complete across non-milestone leaf tasks (0–100).
  final int progress;
  final ProjectHealthLevel health;
  final int blockedCount;
  final int atRiskCount;

  /// Tasks a developer completed off-plan that a PM has not yet resolved.
  final int pendingDecisionCount;
  final int overdueCount;

  /// Held (rejected) schedule changes plus pending decisions — the things a PM
  /// still has to act on.
  final int unresolvedChangeCount;

  bool get needsAttention =>
      blockedCount > 0 ||
      atRiskCount > 0 ||
      pendingDecisionCount > 0 ||
      overdueCount > 0;
}

/// Leaf tasks: those that are not the parent of any other task. Progress and
/// health roll up from leaves so a parent is never double-counted.
List<PlanTask> leafTasks(List<PlanTask> tasks) {
  final parentIds = <String>{
    for (final t in tasks)
      if (t.parentTaskId != null) t.parentTaskId!,
  };
  return tasks.where((t) => !parentIds.contains(t.id)).toList();
}

int _weightedProgress(List<PlanTask> costedLeaves) {
  var weight = 0;
  var acc = 0.0;
  for (final t in costedLeaves) {
    final w = t.durationDays <= 0 ? 1 : t.durationDays;
    weight += w;
    acc += t.percentComplete * w;
  }
  if (weight == 0) return 0;
  return (acc / weight).round();
}

ProjectRollup rollupFor({
  required Project project,
  required List<PlanTask> tasks,
  DateTime? today,
  List<ScheduleChange> changes = const [],
}) {
  final leaves = leafTasks(tasks);
  final costed = leaves.where((t) => !t.isMilestone).toList();
  final progress = _weightedProgress(costed);

  final blocked = leaves.where((t) => t.health == TaskHealth.blocked).length;
  final atRisk = leaves.where((t) => t.health == TaskHealth.atRisk).length;
  final pending = tasks.where((t) => t.awaitingDecision).length;
  final rejected = changes
      .where((c) => c.decision == ScheduleDecision.rejected)
      .length;

  var overdue = 0;
  if (today != null) {
    for (final t in leaves) {
      if (t.executionStatus == TaskExecutionStatus.done) continue;
      final due = t.effectiveEndDate ?? t.baselineEndDate;
      if (due != null && due.isBefore(today)) overdue++;
    }
  }

  final ProjectHealthLevel health;
  if (project.status == ProjectStatus.complete) {
    health = ProjectHealthLevel.complete;
  } else if (project.status == ProjectStatus.planning) {
    health = ProjectHealthLevel.planning;
  } else if (blocked > 0) {
    health = ProjectHealthLevel.blocked;
  } else if (atRisk > 0 || pending > 0 || rejected > 0 || overdue > 0) {
    health = ProjectHealthLevel.atRisk;
  } else {
    health = ProjectHealthLevel.onTrack;
  }

  return ProjectRollup(
    progress: progress,
    health: health,
    blockedCount: blocked,
    atRiskCount: atRisk,
    pendingDecisionCount: pending,
    overdueCount: overdue,
    unresolvedChangeCount: pending + rejected,
  );
}

/// The current stage gate for a *staged* project: the lowest selected stage
/// whose tracked items are not all complete. Null for sprint-based projects, or
/// when every selected gate has been cleared.
int? currentGateStage(Project project) {
  if (project.isSprintBased) return null;
  final stages = project.selectedStageNumbers.toList()..sort();
  if (stages.isEmpty) return null;
  final selected = project.selectedItemIds.toSet();
  final done = project.completedItemIds.toSet();
  for (final stage in stages) {
    final stageItems = itemIdsForStages([stage]).intersection(selected);
    // No tracked items yet → the gate is still open.
    if (stageItems.isEmpty) return stage;
    if (!stageItems.every(done.contains)) return stage;
  }
  return null;
}

/// Short label for the "Current gate" tile. Sprint projects show their sprint
/// count; staged projects show the open gate or that all gates are cleared.
String gateLabel(Project project) {
  if (project.isSprintBased) {
    final n = project.sprintCount;
    return n == null ? 'Sprints' : '$n sprints';
  }
  if (project.selectedStageNumbers.isEmpty) return '—';
  final stage = currentGateStage(project);
  return stage == null ? 'Cleared' : 'Gate $stage';
}
