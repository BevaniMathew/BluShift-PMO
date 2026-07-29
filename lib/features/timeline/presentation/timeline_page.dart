import 'package:flutter/material.dart';
import 'package:project_planner/features/framework/presentation/framework_view.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/projects/presentation/create_project_dialog.dart';
import 'package:project_planner/features/projects/presentation/project_overview_view.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/presentation/active_task_dialog.dart';
import 'package:project_planner/features/timeline/presentation/allocation_view.dart';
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
  });

  final Project project;
  final ProjectRepository projectRepository;
  final ProjectPlanRepository repository;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  static const _calculator = ScheduleCalculator();

  final Set<String> _collapsedPhaseIds = {};
  final Set<String> _collapsedTaskIds = {};
  bool _showDetails = true;
  late String _selectedView;
  late Project _project;

  @override
  void initState() {
    super.initState();
    _project = widget.project;
    _selectedView = _project.status == ProjectStatus.active
        ? 'timeline'
        : 'overview';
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
    final name = await showPhaseDialog(context);
    if (name == null || !mounted) return;
    widget.repository.addPhase(projectId: _project.id, name: name);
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
    final saved = await showTaskDialog(
      context: context,
      projectId: _project.id,
      phases: _phases,
      tasks: _tasks,
      schedule: _calculate(),
      task: task,
      initialPhaseId: initialPhaseId,
      initialStart: initialStart,
      initialEnd: initialEnd,
      onDelete: task == null
          ? null
          : () {
              widget.repository.deleteTask(task.id);
              setState(() {});
            },
    );
    if (saved == null || !mounted) return;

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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    widget.repository.saveTask(saved);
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
      }
      currentSchedule = structuralSchedule;
      currentTask = structuralSchedule.tasks[task.id]!;
    }
    final actualEnd = updated.actualEndDate;
    if (actualEnd == null || _sameDate(actualEnd, currentTask.end)) {
      widget.repository.saveTask(updated);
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
    final appliedProjectEnd = decision.confirmed
        ? proposedSchedule.projectEnd
        : currentSchedule.projectEnd;
    _project = _project.copyWith(plannedEndDate: appliedProjectEnd);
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

  void _taskAction(PlanTask task, String action) {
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
        widget.repository.deleteTask(task.id);
        setState(() {});
    }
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
    _project = _project.copyWith(
      status: ProjectStatus.active,
      baselineEndDate: schedule.projectEnd,
      plannedEndDate: schedule.projectEnd,
    );
    widget.projectRepository.saveProject(_project);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final phases = _phases;
    final tasks = _tasks;
    final schedule = _calculate(tasks);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _WorkspaceHeader(
              project: _project,
              selectedView: _selectedView,
              onViewSelected: (view) => setState(() => _selectedView = view),
            ),
            const Divider(height: 1),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1440),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                    child: _selectedView == 'overview'
                        ? ProjectOverviewView(
                            project: _project,
                            taskCount: tasks.length,
                            onOpenPlan: () =>
                                setState(() => _selectedView = 'timeline'),
                            onOpenFramework: () =>
                                setState(() => _selectedView = 'framework'),
                          )
                        : _selectedView == 'framework'
                        ? const FrameworkView()
                        : _selectedView == 'changes'
                        ? _ChangeLogView(
                            changes: widget.repository.getScheduleChanges(
                              _project.id,
                            ),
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
                                onFixPlan: _fixPlan,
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
          ],
        ),
      ),
    );
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.project,
    required this.selectedView,
    required this.onViewSelected,
  });

  final Project project;
  final String selectedView;
  final ValueChanged<String> onViewSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to projects',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      project.status == ProjectStatus.planning
                          ? 'Planning'
                          : 'Active project',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'overview', label: Text('Overview')),
                ButtonSegment(value: 'timeline', label: Text('Timeline')),
                ButtonSegment(value: 'framework', label: Text('Framework')),
                ButtonSegment(value: 'allocation', label: Text('Allocation')),
                ButtonSegment(value: 'changes', label: Text('Change Log')),
              ],
              selected: {selectedView},
              onSelectionChanged: (selection) =>
                  onViewSelected(selection.first),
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
    required this.onFixPlan,
  });

  final bool showDetails;
  final VoidCallback onAddPhase;
  final VoidCallback onAddTask;
  final VoidCallback onToggleDetails;
  final bool isPlanning;
  final VoidCallback onFixPlan;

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
              label: const Text('Phase'),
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
          children: [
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
                showDetails ? 'Hide owner & progress' : 'Show owner & progress',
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
    final color = isLate ? const Color(0xFFC45214) : const Color(0xFF19704B);
    final background = isLate
        ? const Color(0xFFFFF3EA)
        : const Color(0xFFECF8F2);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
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
  const _ChangeLogView({required this.changes});

  final List<ScheduleChange> changes;

  @override
  Widget build(BuildContext context) {
    if (changes.isEmpty) {
      return const _ComingSoonView(
        icon: Icons.history,
        title: 'No schedule decisions yet',
        message: 'Confirmed and rejected completion impacts will appear here.',
      );
    }
    return ListView.separated(
      itemCount: changes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final change = changes[index];
        final confirmed = change.decision == ScheduleDecision.confirmed;
        return Card(
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: confirmed
                  ? const Color(0xFFECF8F2)
                  : const Color(0xFFFFF3EA),
              child: Icon(
                confirmed ? Icons.check : Icons.warning_amber_rounded,
                color: confirmed
                    ? const Color(0xFF19704B)
                    : const Color(0xFFC45214),
              ),
            ),
            title: Text(change.triggerTaskName),
            subtitle: Text(
              '${confirmed ? 'Confirmed' : 'Rejected'} · '
              '${formatDate(change.plannedEnd)} → '
              '${formatDate(change.actualEnd)}',
            ),
            trailing: Text(
              change.appliedProjectEnd == null
                  ? 'No project end'
                  : 'Project end ${formatDate(change.appliedProjectEnd!)}',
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
                        '${formatDate(item.oldStart)}–'
                        '${formatDate(item.oldEnd)} → '
                        '${formatDate(item.proposedStart)}–'
                        '${formatDate(item.proposedEnd)}',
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
      },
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
