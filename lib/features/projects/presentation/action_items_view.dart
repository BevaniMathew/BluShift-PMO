import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_event.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// Portfolio-wide action-items board: every project's leaf tasks in workflow
/// status columns (To do / In progress / Done), filterable to one project.
/// Health is a card badge; dragging a card between columns changes its status.
class ActionItemsView extends StatefulWidget {
  const ActionItemsView({
    super.key,
    required this.projectRepository,
    required this.planRepository,
    required this.onOpenProject,
    required this.onCreateProject,
    this.currentPersonName = 'Bevani',
  });

  final ProjectRepository projectRepository;
  final ProjectPlanRepository planRepository;
  final ValueChanged<Project> onOpenProject;
  final VoidCallback onCreateProject;
  final String currentPersonName;

  @override
  State<ActionItemsView> createState() => _ActionItemsViewState();
}

class _Item {
  const _Item(this.project, this.task);
  final Project project;
  final PlanTask task;
}

class _ActionItemsViewState extends State<ActionItemsView> {
  String? _projectId;

  List<_Item> _items() {
    final items = <_Item>[];
    for (final project in widget.projectRepository.getProjects()) {
      if (project.archived) continue;
      if (_projectId != null && project.id != _projectId) continue;
      final tasks = widget.planRepository.getTasks(project.id);
      final parentIds = tasks
          .map((t) => t.parentTaskId)
          .whereType<String>()
          .toSet();
      for (final task in tasks) {
        if (parentIds.contains(task.id)) continue;
        items.add(_Item(project, task));
      }
    }
    return items;
  }

  ScheduleResult? _scheduleFor(String projectId) {
    try {
      return const ScheduleCalculator().calculate(
        widget.planRepository.getTasks(projectId).map(
          (t) => ScheduleTaskInput(
            id: t.id,
            durationDays: t.durationDays,
            manualStart: t.manualStartDate,
            dependencyIds: t.dependencyTaskIds,
            parentId: t.parentTaskId,
            isMilestone: t.isMilestone,
            effectiveEnd: t.effectiveEndDate,
          ),
        ),
      );
    } on ScheduleValidationException {
      return null;
    }
  }

  /// Mirrors the delivery board: dragging to Done records completion **on plan**
  /// (actual end = committed end) so status, timeline and the change log stay in
  /// sync, and dropping out of Done clears the completion. An off-plan finish is
  /// still made from the task card, where it raises a PM decision.
  void _changeStatus(_Item item, TaskExecutionStatus status) {
    final task = item.task;
    if (task.executionStatus == status) return;
    var updated = task.copyWith(executionStatus: status);
    if (status == TaskExecutionStatus.done) {
      final committedEnd =
          _scheduleFor(item.project.id)?.tasks[task.id]?.end ??
          task.baselineEndDate;
      updated = updated.copyWith(
        percentComplete: 100,
        actualEndDate: committedEnd,
      );
    } else if (task.executionStatus == TaskExecutionStatus.done) {
      updated = updated.copyWith(
        percentComplete: status == TaskExecutionStatus.notStarted ? 0 : 90,
        clearActualEnd: true,
        clearEffectiveEnd: true,
        awaitingDecision: false,
      );
    } else if (status == TaskExecutionStatus.notStarted) {
      updated = updated.copyWith(percentComplete: 0);
    }
    widget.planRepository.saveTask(updated);
    if (status == TaskExecutionStatus.done &&
        task.executionStatus != TaskExecutionStatus.done) {
      _log(item.project.id, EventKind.completed, 'Completed', task.name);
    }
    setState(() {});
  }

  void _log(String projectId, EventKind kind, String summary, String taskName) {
    widget.planRepository.addEvent(
      ProjectEvent(
        id: 'evt-${DateTime.now().microsecondsSinceEpoch}',
        projectId: projectId,
        at: DateTime.now(),
        kind: kind,
        summary: summary,
        taskName: taskName,
        actor: widget.currentPersonName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final projects = widget.projectRepository
        .getProjects()
        .where((p) => !p.archived)
        .toList();
    final items = _items();
    final columns = <(String, TaskExecutionStatus, Color)>[
      ('To do', TaskExecutionStatus.notStarted, BluShift.muted),
      ('In progress', TaskExecutionStatus.inProgress, BluShift.blue),
      ('Done', TaskExecutionStatus.done, BluShift.green),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('BLUSHIFT DELIVERY', style: BluShift.sectionLabel),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Action Items',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Every open task across the portfolio. Drag to change status.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String?>(
                    key: const Key('action-items-project-filter'),
                    initialValue: _projectId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    hint: const Text('All projects'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All projects'),
                      ),
                      for (final p in projects)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _projectId = v),
                  ),
                ),
                FilledButton.icon(
                  key: const Key('create-project-button'),
                  onPressed: widget.onCreateProject,
                  icon: const Icon(Icons.add, size: 19),
                  label: const Text('Create project'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: MediaQuery.sizeOf(context).width - 340,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (label, status, color) in columns)
                    _Column(
                      label: label,
                      color: color,
                      onAccept: (item) => _changeStatus(item, status),
                      items: items
                          .where((i) => i.task.executionStatus == status)
                          .toList(),
                      onOpen: widget.onOpenProject,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.label,
    required this.color,
    required this.items,
    required this.onAccept,
    required this.onOpen,
  });

  final String label;
  final Color color;
  final List<_Item> items;
  final ValueChanged<_Item> onAccept;
  final ValueChanged<Project> onOpen;

  @override
  Widget build(BuildContext context) {
    return DragTarget<_Item>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => onAccept(d.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        return Container(
          width: 300,
          margin: const EdgeInsets.only(right: 14),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: hovering ? BluShift.lightBlue : BluShift.wash,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hovering ? BluShift.blue : BluShift.border,
              width: hovering ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      label.toUpperCase(),
                      style: BluShift.sectionLabel.copyWith(color: BluShift.ink),
                    ),
                    const Spacer(),
                    Text(
                      '${items.length}',
                      style: BluShift.mono.copyWith(
                        fontSize: 12.5,
                        color: BluShift.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'Drop here',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: BluShift.faint,
                            ),
                          ),
                        ),
                      )
                    : ListView(
                        children: [
                          for (final item in items)
                            Draggable<_Item>(
                              data: item,
                              dragAnchorStrategy: childDragAnchorStrategy,
                              feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(
                                  width: 280,
                                  child: _Card(item: item, onTap: () {}),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: _Card(item: item, onTap: () {}),
                              ),
                              child: _Card(
                                item: item,
                                onTap: () => onOpen(item.project),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.item, required this.onTap});

  final _Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (healthColor, healthLabel) = switch (item.task.health) {
      TaskHealth.onTrack => (BluShift.green, 'On track'),
      TaskHealth.atRisk => (BluShift.amber, 'At risk'),
      TaskHealth.blocked => (BluShift.red, 'Blocked'),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: BluShift.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.task.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: healthColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: healthColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            healthLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: healthColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: BluShift.wash,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.project.name,
                        style: const TextStyle(
                          fontSize: 11,
                          color: BluShift.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${item.task.percentComplete}%',
                  style: BluShift.mono.copyWith(
                    fontSize: 11.5,
                    color: BluShift.body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
