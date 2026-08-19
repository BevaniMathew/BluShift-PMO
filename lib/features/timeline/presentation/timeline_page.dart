import 'package:flutter/material.dart';
import 'package:project_planner/core/shell/app_sidebar.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/recipe/domain/delivery_recipe.dart';
import 'package:project_planner/features/recipe/presentation/recipe_view.dart';
import 'package:project_planner/features/commercials/commercials_view.dart';
import 'package:project_planner/features/commercials/margin.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_rollup.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/features/projects/presentation/project_overview_view.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_event.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';
import 'package:project_planner/features/timeline/presentation/active_task_dialog.dart';
import 'package:project_planner/features/timeline/presentation/allocation_view.dart';
import 'package:project_planner/features/timeline/presentation/delivery_kanban_view.dart';
import 'package:project_planner/features/timeline/presentation/gantt_board.dart';
import 'package:project_planner/features/timeline/presentation/phase_dialog.dart';
import 'package:project_planner/features/timeline/presentation/plan_revision_dialog.dart';
import 'package:project_planner/features/timeline/presentation/schedule_impact_dialog.dart';
import 'package:project_planner/features/timeline/presentation/task_dialog.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

class TimelinePage extends StatefulWidget {
  const TimelinePage({
    super.key,
    required this.project,
    required this.projectRepository,
    required this.repository,
    required this.peopleRepository,
    this.taskTemplateRepository,
    this.currentPersonName = 'Bevani',
  });

  final Project project;
  final ProjectRepository projectRepository;
  final ProjectPlanRepository repository;
  final PeopleRepository peopleRepository;

  /// Optional so existing tests can construct the page without a template
  /// store; when present it feeds the task dialog's "Start from template".
  final TaskTemplateRepository? taskTemplateRepository;
  final String currentPersonName;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  static const _calculator = ScheduleCalculator();
  static const _calendar = WorkingDayCalendar();

  final Set<String> _collapsedPhaseIds = {};
  final Set<String> _collapsedTaskIds = {};
  bool _showDetails = true;
  late String _selectedView;
  late Project _project;

  @override
  void initState() {
    super.initState();
    _project = widget.project;
    // Always land on Overview first, whatever the project status.
    _selectedView = 'overview';
  }

  List<Phase> get _phases => widget.repository.getPhases(_project.id);

  List<PlanTask> get _tasks => widget.repository.getTasks(_project.id);

  ScheduleResult _calculate([List<PlanTask>? tasks]) {
    return _calculator.calculate(
      (tasks ?? _tasks).map(
        (task) => ScheduleTaskInput(
          id: task.id,
          durationDays: task.durationDays,
          manualStart: task.manualStartDate,
          dependencyIds: task.dependencyTaskIds,
          parentId: task.parentTaskId,
          isMilestone: task.isMilestone,
          effectiveEnd: task.effectiveEndDate,
        ),
      ),
    );
  }

  Future<void> _addPhase() async {
    if (_project.isSprintBased) {
      await _addSprint();
      return;
    }
    final name = await showPhaseDialog(context);
    if (name == null || !mounted) return;
    widget.repository.addPhase(projectId: _project.id, name: name);
    setState(() {});
  }

  /// A fresh sprint window starting the working day after the last sprint ends
  /// (or at the project start), defaulting to two working weeks.
  (DateTime, DateTime) _nextSprintWindow() {
    final ends = _phases
        .where((p) => p.endDate != null)
        .map((p) => p.endDate!)
        .toList();
    var start = ends.isEmpty
        ? _calendar.normalize(_project.startDate)
        : _calendar.nextWorkingDay(
            ends.reduce((a, b) => a.isAfter(b) ? a : b),
          );
    if (!_calendar.isWorkingDay(start)) start = _calendar.nextWorkingDay(start);
    return (start, _calendar.endDate(start: start, durationDays: 10));
  }

  Future<void> _addSprint() async {
    final (start, end) = _nextSprintWindow();
    final draft = await showSprintDialog(
      context,
      initialName: 'Sprint ${_phases.length + 1}',
      initialStart: start,
      initialEnd: end,
    );
    if (draft == null || !mounted) return;
    widget.repository.addPhase(
      projectId: _project.id,
      name: draft.name,
      startDate: draft.start,
      endDate: draft.end,
    );
    setState(() {});
  }

  Future<void> _editSprint(Phase phase) async {
    final fallbackStart = phase.startDate ?? _calendar.normalize(_project.startDate);
    final draft = await showSprintDialog(
      context,
      initialName: phase.name,
      initialStart: fallbackStart,
      initialEnd:
          phase.endDate ??
          _calendar.endDate(start: fallbackStart, durationDays: 10),
    );
    if (draft == null || !mounted) return;
    widget.repository.updatePhase(
      phaseId: phase.id,
      name: draft.name,
      startDate: draft.start,
      endDate: draft.end,
    );
    setState(() {});
  }

  /// The target end date is editable during planning and frozen once the
  /// baseline plan is fixed.
  Future<void> _editTarget() async {
    if (_project.isTargetLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Target date is locked by the baseline plan.'),
        ),
      );
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: _project.targetEndDate ?? _project.startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked == null || !mounted) return;
    _project = _project.copyWith(targetEndDate: picked);
    widget.projectRepository.saveProject(_project);
    setState(() {});
  }

  Future<void> _openTask([
    PlanTask? task,
    String? initialPhaseId,
    DateTime? initialStart,
    DateTime? initialEnd,
  ]) async {
    final phases = _phases;
    if (phases.isEmpty) {
      await _addPhase();
      if (_phases.isEmpty || !mounted) return;
    }
    if (_project.status == ProjectStatus.active && task != null) {
      await _updateActiveTask(task);
      return;
    }
    final draft = await showTaskDialog(
      context: context,
      projectId: _project.id,
      phases: _phases,
      tasks: _tasks,
      schedule: _calculate(),
      people: widget.peopleRepository.getPeople(),
      allocations: _assigneesFor(task?.id ?? ''),
      templates:
          widget.taskTemplateRepository?.getTemplates() ?? const [],
      task: task,
      initialPhaseId: initialPhaseId,
      initialStart: initialStart,
      initialEnd: initialEnd,
      onDelete: task == null
          ? null
          : () {
              widget.repository.deleteTask(task.id);
              _logEvent(
                EventKind.revision,
                _project.status == ProjectStatus.planning
                    ? 'Removed task from plan'
                    : 'Removed task from committed plan',
                taskName: task.name,
                actor: widget.currentPersonName,
              );
              setState(() {});
            },
    );
    if (draft == null || !mounted) return;
    final saved = draft.task;

    final proposedTasks = [..._tasks];
    final index = proposedTasks.indexWhere(
      (candidate) => candidate.id == saved.id,
    );
    if (index == -1) {
      proposedTasks.add(saved);
    } else {
      proposedTasks[index] = saved;
    }
    try {
      _calculate(proposedTasks);
    } on ScheduleValidationException catch (error) {
      if (!mounted) return;
      // Surface as a warning popup and keep the task's prior state — the edit
      // is not silently dropped.
      await _showConflictDialog(error.message);
      return;
    }
    widget.repository.saveTask(saved);
    _reconcileAllocations(saved.id, draft.allocations);
    setState(() {});
  }

  /// Replace the persisted allocations for [taskId] with [next], so the task
  /// dialog's allocation multi-select flows straight to the allocation board
  /// and commercials.
  void _reconcileAllocations(String taskId, List<TaskAllocation> next) {
    final nextIds = next.map((a) => a.id).toSet();
    for (final existing in _assigneesFor(taskId)) {
      if (!nextIds.contains(existing.id)) {
        widget.repository.deleteAllocation(existing.id);
      }
    }
    for (final allocation in next) {
      widget.repository.saveAllocation(allocation);
    }
  }

  Future<void> _showConflictDialog(String message) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.error_outline, color: BluShift.red),
        title: const Text('Schedule conflict'),
        content: SizedBox(
          width: 420,
          child: Text(
            '$message\n\nNo changes were applied — the task is unchanged.',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _logEvent(
    EventKind kind,
    String summary, {
    String? taskName,
    String? actor,
  }) {
    widget.repository.addEvent(
      ProjectEvent(
        id: 'evt-${DateTime.now().microsecondsSinceEpoch}',
        projectId: _project.id,
        at: DateTime.now(),
        kind: kind,
        summary: summary,
        taskName: taskName,
        actor: actor,
      ),
    );
  }

  List<TaskAllocation> _assigneesFor(String taskId) => widget.repository
      .getAllocations(_project.id)
      .where((a) => a.taskId == taskId)
      .toList();

  /// A comma-separated list of allocated people per task for the Gantt's team
  /// column, falling back to the legacy owner label for un-allocated seed data.
  Map<String, String> _assigneesByTaskId() {
    final byTask = <String, List<String>>{};
    for (final a in widget.repository.getAllocations(_project.id)) {
      byTask.putIfAbsent(a.taskId, () => []).add(a.person);
    }
    return {
      for (final task in _tasks)
        task.id: byTask[task.id]?.join(', ') ?? task.owner,
    };
  }

  void _assign(TaskAllocation allocation, String taskName) {
    widget.repository.saveAllocation(allocation);
    _logEvent(
      EventKind.assigned,
      '${allocation.person} assigned · ${allocation.hoursPerDay.round()}h/day',
      taskName: taskName,
      actor: widget.currentPersonName,
    );
    setState(() {});
  }

  void _unassign(String allocationId, String taskName) {
    final match = widget.repository
        .getAllocations(_project.id)
        .where((a) => a.id == allocationId)
        .firstOrNull;
    widget.repository.deleteAllocation(allocationId);
    if (match != null) {
      _logEvent(
        EventKind.unassigned,
        '${match.person} unassigned',
        taskName: taskName,
        actor: widget.currentPersonName,
      );
    }
    setState(() {});
  }

  void _persistNotes(PlanTask task, List<TaskNote> notes) {
    final fresh = widget.repository
        .getTasks(_project.id)
        .firstWhere((t) => t.id == task.id, orElse: () => task);
    widget.repository.saveTask(fresh.copyWith(notes: notes));
    if (notes.isNotEmpty) {
      _logEvent(
        EventKind.note,
        notes.last.text,
        taskName: task.name,
        actor: notes.last.author,
      );
    }
    setState(() {});
  }

  void _logTaskChanges(PlanTask before, PlanTask after) {
    if (after.executionStatus == TaskExecutionStatus.done &&
        before.executionStatus != TaskExecutionStatus.done) {
      _logEvent(
        EventKind.completed,
        'Completed',
        taskName: after.name,
        actor: widget.currentPersonName,
      );
    }
    if (after.health == TaskHealth.blocked &&
        before.health != TaskHealth.blocked) {
      _logEvent(EventKind.blocked, 'Flagged blocked', taskName: after.name);
    } else if (after.health == TaskHealth.atRisk &&
        before.health != TaskHealth.atRisk) {
      _logEvent(EventKind.atRisk, 'Flagged at risk', taskName: after.name);
    }
  }

  List<MarginSnapshot> _snapshotAfter(ScheduleResult schedule) {
    final m = marginFor(
      project: _project,
      allocations: widget.repository.getAllocations(_project.id),
      schedule: schedule,
      people: widget.peopleRepository,
    );
    return [
      ..._project.marginTrend,
      MarginSnapshot(at: DateTime.now(), cost: m.cost, margin: m.margin),
    ];
  }

  Widget _buildDelivery(ScheduleResult schedule) {
    return DeliveryKanbanView(
      project: _project,
      phases: _phases,
      tasks: _tasks,
      allocations: widget.repository.getAllocations(_project.id),
      schedule: schedule,
      people: widget.peopleRepository.getPeople(),
      onOpenTask: _openTask,
      onResolvePending: _resolvePending,
      onCardMoved: _changeStatus,
    );
  }

  /// Move a task between Kanban columns. Dragging to Done records completion
  /// **on plan** (actual end = committed end), keeping the board and timeline
  /// in sync without triggering a schedule decision — an on-plan finish moves
  /// nothing downstream. Finishing off-plan is done from the task card, which
  /// opens the shift/hold resolution. Dragging back out of Done clears the
  /// recorded completion. Health carries the Blocked-column flag.
  void _changeStatus(
    PlanTask task,
    TaskExecutionStatus status,
    TaskHealth health,
  ) {
    final fresh = widget.repository
        .getTasks(_project.id)
        .firstWhere((t) => t.id == task.id, orElse: () => task);
    var updated = fresh.copyWith(executionStatus: status, health: health);
    if (status == TaskExecutionStatus.done) {
      final committedEnd =
          _calculate().tasks[fresh.id]?.end ?? fresh.baselineEndDate;
      updated = updated.copyWith(
        percentComplete: 100,
        actualEndDate: committedEnd,
      );
    } else if (fresh.executionStatus == TaskExecutionStatus.done) {
      // Leaving Done clears the recorded completion.
      updated = updated.copyWith(
        percentComplete: status == TaskExecutionStatus.notStarted ? 0 : 90,
        clearActualEnd: true,
        clearEffectiveEnd: true,
        awaitingDecision: false,
      );
    } else if (status == TaskExecutionStatus.notStarted) {
      updated = updated.copyWith(percentComplete: 0);
    }
    widget.repository.saveTask(updated);
    _logTaskChanges(fresh, updated);
    setState(() {});
  }

  /// Resolve a developer-submitted off-plan completion: run the shift-or-hold
  /// decision the developer deferred to the PM.
  Future<void> _resolvePending(PlanTask task) async {
    final currentSchedule = _calculate();
    final currentTask = currentSchedule.tasks[task.id];
    final actualEnd = task.actualEndDate;
    if (currentTask == null || actualEnd == null) return;

    final proposedTrigger = task.copyWith(effectiveEndDate: actualEnd);
    final proposedTasks = [
      for (final candidate in _tasks)
        candidate.id == task.id ? proposedTrigger : candidate,
    ];
    ScheduleResult proposedSchedule;
    try {
      proposedSchedule = _calculate(proposedTasks);
    } on ScheduleValidationException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    final items = _scheduleItems(
      before: currentSchedule,
      after: proposedSchedule,
      tasks: proposedTasks,
      excludedTaskId: task.id,
    );
    final decision = await showScheduleImpactDialog(
      context: context,
      trigger: task,
      plannedEnd: currentTask.end,
      actualEnd: actualEnd,
      oldProjectEnd: currentSchedule.projectEnd,
      proposedProjectEnd: proposedSchedule.projectEnd,
      items: items,
    );
    if (decision == null || !mounted) return;

    final appliedTask = decision.confirmed
        ? proposedTrigger.copyWith(awaitingDecision: false)
        : task.copyWith(
            clearEffectiveEnd: true,
            health: TaskHealth.atRisk,
            awaitingDecision: false,
          );
    widget.repository.saveTask(appliedTask);
    final appliedProjectEnd = decision.confirmed
        ? proposedSchedule.projectEnd
        : currentSchedule.projectEnd;
    _project = _project.copyWith(
      plannedEndDate: appliedProjectEnd,
      marginTrend: _snapshotAfter(
        decision.confirmed ? proposedSchedule : currentSchedule,
      ),
    );
    widget.projectRepository.saveProject(_project);
    widget.repository.addScheduleChange(
      ScheduleChange(
        id: 'change-${DateTime.now().microsecondsSinceEpoch}',
        projectId: _project.id,
        triggerTaskId: task.id,
        triggerTaskName: task.name,
        detectedAt: DateTime.now(),
        plannedEnd: currentTask.end,
        actualEnd: actualEnd,
        oldProjectEnd: currentSchedule.projectEnd,
        proposedProjectEnd: proposedSchedule.projectEnd,
        appliedProjectEnd: appliedProjectEnd,
        decision: decision.confirmed
            ? ScheduleDecision.confirmed
            : ScheduleDecision.rejected,
        items: items,
        note: decision.note,
      ),
    );
    _logEvent(
      EventKind.decision,
      decision.confirmed
          ? 'Shifted dependent dates'
          : 'Held dependent dates (at risk)',
      taskName: task.name,
      actor: widget.currentPersonName,
    );
    setState(() {});
  }

  Future<void> _updateActiveTask(PlanTask task) async {
    var currentSchedule = _calculate();
    var currentTask = currentSchedule.tasks[task.id]!;
    final updated = await showActiveTaskDialog(
      context: context,
      task: task,
      scheduled: currentTask,
      phases: _phases,
      tasks: _tasks,
      authorName: widget.currentPersonName,
      assignees: _assigneesFor(task.id),
      people: widget.peopleRepository.getPeople(),
      onAssign: (a) => _assign(a, task.name),
      onUnassign: (id) => _unassign(id, task.name),
      onNotesChanged: (notes) => _persistNotes(task, notes),
    );
    if (updated == null || !mounted) return;
    final structureChanged =
        updated.phaseId != task.phaseId ||
        updated.parentTaskId != task.parentTaskId ||
        !_sameIds(updated.dependencyTaskIds, task.dependencyTaskIds);
    if (structureChanged) {
      final structuralTasks = [
        for (final candidate in _tasks)
          candidate.id == task.id ? updated : candidate,
      ];
      ScheduleResult structuralSchedule;
      try {
        structuralSchedule = _calculate(structuralTasks);
      } on ScheduleValidationException catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
        return;
      }
      final revisionItems = _scheduleItems(
        before: currentSchedule,
        after: structuralSchedule,
        tasks: structuralTasks,
      );
      if (revisionItems.isNotEmpty) {
        final confirmed = await showPlanRevisionDialog(
          context: context,
          items: revisionItems,
          oldProjectEnd: currentSchedule.projectEnd,
          proposedProjectEnd: structuralSchedule.projectEnd,
        );
        if (!confirmed || !mounted) return;
        // Persist the structural revision now so it survives even if the
        // following completion step is cancelled, and record it (expandable)
        // in the Change Log.
        widget.repository.saveTask(updated.copyWith(clearActualEnd: true));
        widget.repository.addScheduleChange(
          ScheduleChange(
            id: 'revision-${DateTime.now().microsecondsSinceEpoch}',
            projectId: _project.id,
            triggerTaskId: task.id,
            triggerTaskName: task.name,
            detectedAt: DateTime.now(),
            plannedEnd: currentTask.end,
            actualEnd: currentTask.end,
            oldProjectEnd: currentSchedule.projectEnd,
            proposedProjectEnd: structuralSchedule.projectEnd,
            appliedProjectEnd: structuralSchedule.projectEnd,
            decision: ScheduleDecision.confirmed,
            items: revisionItems,
            isRevision: true,
          ),
        );
        _project = _project.copyWith(
          plannedEndDate: structuralSchedule.projectEnd,
        );
        widget.projectRepository.saveProject(_project);
      }
      currentSchedule = structuralSchedule;
      currentTask = structuralSchedule.tasks[task.id]!;
    }
    final actualEnd = updated.actualEndDate;
    if (actualEnd == null || _sameDate(actualEnd, currentTask.end)) {
      widget.repository.saveTask(updated);
      _logTaskChanges(task, updated);
      setState(() {});
      return;
    }

    final proposedTrigger = updated.copyWith(effectiveEndDate: actualEnd);
    final proposedTasks = [
      for (final candidate in _tasks)
        candidate.id == task.id ? proposedTrigger : candidate,
    ];
    ScheduleResult proposedSchedule;
    try {
      proposedSchedule = _calculate(proposedTasks);
    } on ScheduleValidationException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    final items = _scheduleItems(
      before: currentSchedule,
      after: proposedSchedule,
      tasks: proposedTasks,
      excludedTaskId: task.id,
    );
    final decision = await showScheduleImpactDialog(
      context: context,
      trigger: task,
      plannedEnd: currentTask.end,
      actualEnd: actualEnd,
      oldProjectEnd: currentSchedule.projectEnd,
      proposedProjectEnd: proposedSchedule.projectEnd,
      items: items,
    );
    if (decision == null || !mounted) return;

    final appliedTask = decision.confirmed
        ? proposedTrigger
        : updated.copyWith(clearEffectiveEnd: true, health: TaskHealth.atRisk);
    widget.repository.saveTask(appliedTask);
    _logTaskChanges(task, appliedTask);
    _logEvent(
      EventKind.decision,
      decision.confirmed
          ? 'Shifted dependent dates'
          : 'Held dependent dates (at risk)',
      taskName: task.name,
      actor: widget.currentPersonName,
    );
    final appliedProjectEnd = decision.confirmed
        ? proposedSchedule.projectEnd
        : currentSchedule.projectEnd;
    _project = _project.copyWith(
      plannedEndDate: appliedProjectEnd,
      marginTrend: _snapshotAfter(
        decision.confirmed ? proposedSchedule : currentSchedule,
      ),
    );
    widget.projectRepository.saveProject(_project);
    widget.repository.addScheduleChange(
      ScheduleChange(
        id: 'change-${DateTime.now().microsecondsSinceEpoch}',
        projectId: _project.id,
        triggerTaskId: task.id,
        triggerTaskName: task.name,
        detectedAt: DateTime.now(),
        plannedEnd: currentTask.end,
        actualEnd: actualEnd,
        oldProjectEnd: currentSchedule.projectEnd,
        proposedProjectEnd: proposedSchedule.projectEnd,
        appliedProjectEnd: appliedProjectEnd,
        decision: decision.confirmed
            ? ScheduleDecision.confirmed
            : ScheduleDecision.rejected,
        items: items,
        note: decision.note,
      ),
    );
    setState(() {});
  }

  List<ScheduleChangeItem> _scheduleItems({
    required ScheduleResult before,
    required ScheduleResult after,
    required List<PlanTask> tasks,
    String? excludedTaskId,
  }) {
    final taskById = {for (final candidate in tasks) candidate.id: candidate};
    final items = <ScheduleChangeItem>[];
    for (final entry in before.tasks.entries) {
      if (entry.key == excludedTaskId) continue;
      final proposed = after.tasks[entry.key]!;
      if (!_sameDate(entry.value.start, proposed.start) ||
          !_sameDate(entry.value.end, proposed.end)) {
        items.add(
          ScheduleChangeItem(
            taskId: entry.key,
            taskName: taskById[entry.key]!.name,
            oldStart: entry.value.start,
            oldEnd: entry.value.end,
            proposedStart: proposed.start,
            proposedEnd: proposed.end,
          ),
        );
      }
    }
    return items;
  }

  bool _sameIds(List<String> left, List<String> right) =>
      left.length == right.length && left.toSet().containsAll(right);

  void _dragCreate(Phase phase, DateTime start, DateTime end) {
    _openTask(null, phase.id, start, end);
  }

  Future<void> _phaseAction(Phase phase, String action) async {
    switch (action) {
      case 'rename':
        if (_project.isSprintBased) {
          await _editSprint(phase);
          return;
        }
        final name = await showPhaseDialog(context, initialName: phase.name);
        if (name != null && mounted) {
          widget.repository.renamePhase(phaseId: phase.id, name: name);
          setState(() {});
        }
      case 'up':
        widget.repository.movePhase(phaseId: phase.id, direction: -1);
        setState(() {});
      case 'down':
        widget.repository.movePhase(phaseId: phase.id, direction: 1);
        setState(() {});
      case 'delete':
        // A phase only deletes when empty, so warn before we even try —
        // then surface why if it can't.
        final ok = await _confirmDelete(
          title: 'Delete phase?',
          body: 'This permanently removes “${phase.name}”. '
              'It only deletes once its tasks have been moved or removed.',
        );
        if (!ok || !mounted) return;
        final deleted = widget.repository.deletePhase(phase.id);
        if (!deleted && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Move or delete the phase tasks first.'),
            ),
          );
        }
        setState(() {});
    }
  }

  Future<void> _taskAction(PlanTask task, String action) async {
    switch (action) {
      case 'edit':
        _openTask(task);
      case 'up':
        widget.repository.moveTask(taskId: task.id, direction: -1);
        setState(() {});
      case 'down':
        widget.repository.moveTask(taskId: task.id, direction: 1);
        setState(() {});
      case 'delete':
        final baselined = _project.status != ProjectStatus.planning;
        final ok = await _confirmDelete(
          title: 'Delete task?',
          body: baselined
              ? 'This permanently removes “${task.name}” from the committed '
                    'plan and strips it from any dependencies. It is not '
                    'recorded as a plan revision.'
              : 'This permanently removes “${task.name}” and strips it from '
                    'any dependencies.',
        );
        if (!ok || !mounted) return;
        widget.repository.deleteTask(task.id);
        _logEvent(
          EventKind.revision,
          baselined ? 'Removed task from committed plan' : 'Removed task from plan',
          taskName: task.name,
          actor: widget.currentPersonName,
        );
        setState(() {});
    }
  }

  Future<bool> _confirmDelete({
    required String title,
    required String body,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 440, child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BluShift.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _togglePhase(String phaseId) {
    setState(() {
      if (!_collapsedPhaseIds.add(phaseId)) {
        _collapsedPhaseIds.remove(phaseId);
      }
    });
  }

  void _toggleTask(String taskId) {
    setState(() {
      if (!_collapsedTaskIds.add(taskId)) {
        _collapsedTaskIds.remove(taskId);
      }
    });
  }

  Future<void> _fixPlan() async {
    final tasks = _tasks;
    if (tasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one task first.')),
      );
      return;
    }
    final schedule = _calculate(tasks);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fix this plan?'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This saves an immutable baseline. Future structural edits will require a schedule-impact review.',
              ),
              const SizedBox(height: 18),
              _SummaryLine(label: 'Phases', value: '${_phases.length}'),
              _SummaryLine(label: 'Tasks', value: '${tasks.length}'),
              _SummaryLine(
                label: 'Calculated end',
                value: schedule.projectEnd == null
                    ? 'Not set'
                    : formatDate(schedule.projectEnd!),
              ),
              _SummaryLine(
                label: 'Target end',
                value: _project.targetEndDate == null
                    ? 'Not set'
                    : formatDate(_project.targetEndDate!),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep planning'),
          ),
          FilledButton(
            key: const Key('confirm-fix-plan-button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Fix and activate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    for (final task in tasks) {
      final scheduled = schedule.tasks[task.id]!;
      widget.repository.saveTask(
        task.copyWith(
          baselineStartDate: scheduled.start,
          baselineEndDate: scheduled.end,
        ),
      );
    }
    final baseline = marginFor(
      project: _project,
      allocations: widget.repository.getAllocations(_project.id),
      schedule: schedule,
      people: widget.peopleRepository,
    );
    _project = _project.copyWith(
      status: ProjectStatus.active,
      baselineEndDate: schedule.projectEnd,
      plannedEndDate: schedule.projectEnd,
      baselineCost: baseline.cost,
      baselineMargin: baseline.margin,
      marginTrend: [
        MarginSnapshot(
          at: DateTime.now(),
          cost: baseline.cost,
          margin: baseline.margin,
        ),
      ],
    );
    widget.projectRepository.saveProject(_project);
    setState(() {});
  }

  void _toggleRecipeItem(String itemId, bool complete) {
    final completed = {..._project.completedItemIds};
    complete ? completed.add(itemId) : completed.remove(itemId);
    _project = _project.copyWith(completedItemIds: completed.toList());
    widget.projectRepository.saveProject(_project);
    // Assurance progress is part of the audit trail, so completing/reopening a
    // gate item shows up in the Change Log like every other meaningful action.
    final label = catalogItemById(itemId)?.label ?? itemId;
    _logEvent(
      complete ? EventKind.completed : EventKind.revision,
      complete ? 'Assurance item completed' : 'Assurance item reopened',
      taskName: label,
      actor: widget.currentPersonName,
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final phases = _phases;
    final tasks = _tasks;
    final schedule = _calculate(tasks);
    final (statusText, statusColor) = switch (_project.status) {
      ProjectStatus.planning => ('Planning', BluShift.purple),
      ProjectStatus.active => ('Active project', BluShift.blue),
      ProjectStatus.complete => ('Complete', BluShift.green),
    };
    return Scaffold(
      body: Row(
        children: [
          AppSidebar(
            items: const [
              SidebarItem(
                id: 'overview',
                label: 'Overview',
                icon: Icons.dashboard_outlined,
              ),
              SidebarItem(
                id: 'delivery',
                label: 'Delivery',
                icon: Icons.speed_outlined,
              ),
              SidebarItem(
                id: 'timeline',
                label: 'Timeline',
                icon: Icons.view_timeline_outlined,
              ),
              SidebarItem(
                id: 'recipe',
                label: 'Recipe',
                icon: Icons.fact_check_outlined,
              ),
              SidebarItem(
                id: 'allocation',
                label: 'Allocation',
                icon: Icons.people_alt_outlined,
              ),
              SidebarItem(
                id: 'commercials',
                label: 'Commercials',
                icon: Icons.payments_outlined,
              ),
              SidebarItem(
                id: 'changes',
                label: 'Change Log',
                icon: Icons.history,
              ),
            ],
            selectedId: _selectedView,
            onSelect: (view) => setState(() => _selectedView = view),
            onBack: () => Navigator.of(context).pop(),
            contextTitle: _project.name,
            contextSubtitle: statusText,
            contextColor: statusColor,
          ),
          Expanded(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1340),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
                    child: _selectedView == 'overview'
                        ? ProjectOverviewView(
                            project: _project,
                            taskCount: tasks.length,
                            rollup: rollupFor(
                              project: _project,
                              tasks: tasks,
                              today: DateTime.now(),
                              changes: widget.repository.getScheduleChanges(
                                _project.id,
                              ),
                            ),
                            onOpenPlan: () =>
                                setState(() => _selectedView = 'timeline'),
                            onOpenRecipe: () =>
                                setState(() => _selectedView = 'recipe'),
                            onOpenDelivery: () =>
                                setState(() => _selectedView = 'delivery'),
                          )
                        : _selectedView == 'delivery'
                        ? _buildDelivery(schedule)
                        : _selectedView == 'commercials'
                        ? CommercialsView(
                            project: _project,
                            allocations: widget.repository.getAllocations(
                              _project.id,
                            ),
                            schedule: schedule,
                            people: widget.peopleRepository,
                          )
                        : _selectedView == 'recipe'
                        ? RecipeView(
                            selectedItemIds: _project.selectedItemIds,
                            completedItemIds: _project.completedItemIds,
                            onToggle: _toggleRecipeItem,
                          )
                        : _selectedView == 'changes'
                        ? _ChangeLogView(
                            changes: widget.repository.getScheduleChanges(
                              _project.id,
                            ),
                            events: widget.repository.getEvents(_project.id),
                          )
                        : _selectedView == 'allocation'
                        ? AllocationView(
                            projectId: _project.id,
                            projectName: _project.name,
                            phases: phases,
                            tasks: tasks,
                            allocations: widget.repository.getAllocations(
                              _project.id,
                            ),
                            schedule: schedule,
                            people: widget.peopleRepository,
                            onSave: (allocation) {
                              widget.repository.saveAllocation(allocation);
                              setState(() {});
                            },
                            onDelete: (allocationId) {
                              widget.repository.deleteAllocation(allocationId);
                              setState(() {});
                            },
                            onOpenTask: (task) => _openTask(task),
                          )
                        : phases.isEmpty
                        ? _EmptyTimeline(onAddPhase: _addPhase)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _TimelineToolbar(
                                showDetails: _showDetails,
                                onAddPhase: _addPhase,
                                onAddTask: _openTask,
                                onToggleDetails: () => setState(
                                  () => _showDetails = !_showDetails,
                                ),
                                isPlanning:
                                    _project.status == ProjectStatus.planning,
                                isSprintBased: _project.isSprintBased,
                                onFixPlan: _fixPlan,
                                targetEnd: _project.targetEndDate,
                                targetLocked: _project.isTargetLocked,
                                onEditTarget: _editTarget,
                              ),
                              const SizedBox(height: 12),
                              _EndDateBanner(
                                targetEnd: _project.targetEndDate,
                                plannedEnd: schedule.projectEnd,
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: GanttBoard(
                                  phases: phases,
                                  tasks: tasks,
                                  schedule: schedule,
                                  collapsedPhaseIds: _collapsedPhaseIds,
                                  collapsedTaskIds: _collapsedTaskIds,
                                  showDetails: _showDetails,
                                  assigneesByTaskId: _assigneesByTaskId(),
                                  onTogglePhase: _togglePhase,
                                  onToggleTask: _toggleTask,
                                  onOpenTask: _openTask,
                                  onDragCreate: _dragCreate,
                                  onPhaseAction: _phaseAction,
                                  onTaskAction: _taskAction,
                                  targetDate: _project.targetEndDate,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineToolbar extends StatelessWidget {
  const _TimelineToolbar({
    required this.showDetails,
    required this.onAddPhase,
    required this.onAddTask,
    required this.onToggleDetails,
    required this.isPlanning,
    required this.isSprintBased,
    required this.onFixPlan,
    required this.targetEnd,
    required this.targetLocked,
    required this.onEditTarget,
  });

  final bool showDetails;
  final VoidCallback onAddPhase;
  final VoidCallback onAddTask;
  final VoidCallback onToggleDetails;
  final bool isPlanning;
  final bool isSprintBased;
  final VoidCallback onFixPlan;
  final DateTime? targetEnd;
  final bool targetLocked;
  final VoidCallback onEditTarget;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 10,
      children: [
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('add-phase-button'),
              onPressed: onAddPhase,
              icon: const Icon(Icons.add, size: 18),
              label: Text(isSprintBased ? 'Sprint' : 'Phase'),
            ),
            FilledButton.icon(
              key: const Key('add-task-button'),
              onPressed: onAddTask,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Task'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('target-date-button'),
              onPressed: onEditTarget,
              icon: Icon(
                targetLocked ? Icons.lock_outline : Icons.flag_outlined,
                size: 18,
              ),
              label: Text(
                targetEnd == null
                    ? 'Set target'
                    : 'Target ${formatDate(targetEnd!)}',
              ),
            ),
            OutlinedButton.icon(
              key: const Key('toggle-details-button'),
              onPressed: onToggleDetails,
              icon: Icon(
                showDetails
                    ? Icons.view_sidebar_outlined
                    : Icons.table_rows_outlined,
                size: 18,
              ),
              label: Text(
                showDetails ? 'Hide allocation & progress' : 'Show allocation & progress',
              ),
            ),
            if (isPlanning)
              FilledButton.icon(
                key: const Key('fix-plan-button'),
                onPressed: onFixPlan,
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Fix plan'),
              ),
          ],
        ),
      ],
    );
  }
}

class _EndDateBanner extends StatelessWidget {
  const _EndDateBanner({required this.targetEnd, required this.plannedEnd});

  final DateTime? targetEnd;
  final DateTime? plannedEnd;

  @override
  Widget build(BuildContext context) {
    final isLate =
        targetEnd != null &&
        plannedEnd != null &&
        plannedEnd!.isAfter(targetEnd!);
    final color = isLate ? BluShift.amber : BluShift.green;
    final background = isLate ? BluShift.amberBg : BluShift.greenBg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(
            isLate ? Icons.warning_amber_rounded : Icons.check_circle_outline,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              plannedEnd == null
                  ? 'Add tasks to calculate the project end.'
                  : targetEnd == null
                  ? 'Calculated project end: ${formatDate(plannedEnd!)}'
                  : isLate
                  ? 'Calculated end ${formatDate(plannedEnd!)} is after the target ${formatDate(targetEnd!)}.'
                  : 'On target · Calculated project end ${formatDate(plannedEnd!)}.',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ChangeLogView extends StatelessWidget {
  const _ChangeLogView({required this.changes, required this.events});

  final List<ScheduleChange> changes;
  final List<ProjectEvent> events;

  @override
  Widget build(BuildContext context) {
    if (changes.isEmpty && events.isEmpty) {
      return const _ComingSoonView(
        icon: Icons.history,
        title: 'No activity yet',
        message:
            'Completions, blockers, assignments and schedule decisions will appear here.',
      );
    }
    final entries = <(DateTime, Widget)>[
      for (final change in changes) (change.detectedAt, _changeCard(change)),
      for (final event in events) (event.at, _eventRow(event)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => entries[index].$2,
    );
  }

  Widget _eventRow(ProjectEvent event) {
    final (icon, color) = switch (event.kind) {
      EventKind.completed => (Icons.check_circle_outline, BluShift.green),
      EventKind.blocked => (Icons.block, BluShift.red),
      EventKind.atRisk => (Icons.error_outline, BluShift.amber),
      EventKind.assigned => (Icons.person_add_alt, BluShift.blue),
      EventKind.unassigned => (Icons.person_remove_alt_1, BluShift.muted),
      EventKind.note => (Icons.chat_bubble_outline, BluShift.blue),
      EventKind.decision => (Icons.gavel_outlined, BluShift.purple),
      EventKind.revision => (Icons.edit_calendar_outlined, BluShift.purple),
    };
    return Card(
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        title: Text(
          event.taskName == null
              ? event.summary
              : '${event.taskName} · ${event.summary}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '${event.actor == null ? '' : '${event.actor} · '}${formatDate(event.at)}',
        ),
      ),
    );
  }

  Widget _changeCard(ScheduleChange change) {
    final confirmed = change.decision == ScheduleDecision.confirmed;
    return Card(
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: change.isRevision
              ? BluShift.purpleBg
              : confirmed
              ? BluShift.greenBg
              : BluShift.amberBg,
          child: Icon(
            change.isRevision
                ? Icons.edit_calendar_outlined
                : confirmed
                ? Icons.check
                : Icons.warning_amber_rounded,
            color: change.isRevision
                ? BluShift.purple
                : confirmed
                ? BluShift.green
                : BluShift.amber,
          ),
        ),
        title: Text(
          change.isRevision
              ? 'Plan revision · ${change.triggerTaskName}'
              : change.triggerTaskName,
        ),
        subtitle: Text(
          change.isRevision
              ? 'Revised ${change.items.length} task date(s)'
              : '${confirmed ? 'Shifted' : 'Held'} · '
                    '${formatDate(change.plannedEnd)} → ${formatDate(change.actualEnd)}',
        ),
        trailing: Text(
          change.appliedProjectEnd == null
              ? 'No project end'
              : 'Ends ${formatDate(change.appliedProjectEnd!)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        children: [
          for (final item in change.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(child: Text(item.taskName)),
                  Text(
                    '${formatDate(item.oldStart)}–${formatDate(item.oldEnd)} → '
                    '${formatDate(item.proposedStart)}–${formatDate(item.proposedEnd)}',
                  ),
                ],
              ),
            ),
          if (change.note != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Note: ${change.note}'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ComingSoonView extends StatelessWidget {
  const _ComingSoonView({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _EmptyTimeline extends StatelessWidget {
  const _EmptyTimeline({required this.onAddPhase});

  final VoidCallback onAddPhase;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.view_timeline_outlined,
                size: 30,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Build your project plan',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Start with a phase, then add tasks and schedule them directly on the timeline.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              key: const Key('add-first-phase-button'),
              onPressed: onAddPhase,
              icon: const Icon(Icons.add),
              label: const Text('Add first phase'),
            ),
          ],
        ),
      ),
    );
  }
}

bool _sameDate(DateTime first, DateTime second) {
  return first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
