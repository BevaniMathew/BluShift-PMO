import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// The Delivery section: a Kanban of timeline tasks in columns
/// (To do / In progress / Blocked / Done), with phase and person filters.
/// Blocked is its own column, driven by task health; the remaining columns are
/// workflow status. Cards are drag-and-droppable between columns.
/// One Kanban column. [blocked] columns are health-driven and have no status.
class _ColumnSpec {
  const _ColumnSpec(this.label, this.color, {this.status, this.blocked = false});

  final String label;
  final Color color;
  final TaskExecutionStatus? status;
  final bool blocked;
}

/// To do / In progress / Blocked / Done — the fixed column set.
const _kanbanColumns = <_ColumnSpec>[
  _ColumnSpec('To do', BluShift.muted, status: TaskExecutionStatus.notStarted),
  _ColumnSpec(
    'In progress',
    BluShift.blue,
    status: TaskExecutionStatus.inProgress,
  ),
  _ColumnSpec('Blocked', BluShift.red, blocked: true),
  _ColumnSpec('Done', BluShift.green, status: TaskExecutionStatus.done),
];

class DeliveryKanbanView extends StatefulWidget {
  const DeliveryKanbanView({
    super.key,
    required this.project,
    required this.phases,
    required this.tasks,
    required this.allocations,
    required this.schedule,
    required this.people,
    required this.onOpenTask,
    required this.onResolvePending,
    required this.onCardMoved,
    this.title = 'Delivery board',
    this.eyebrow = 'DELIVERY',
  });

  final Project project;
  final List<Phase> phases;
  final List<PlanTask> tasks;
  final List<TaskAllocation> allocations;
  final ScheduleResult schedule;
  final List<Person> people;
  final ValueChanged<PlanTask> onOpenTask;
  final ValueChanged<PlanTask> onResolvePending;

  /// Called when a card is dragged to a different column, carrying the target
  /// execution status and health that column implies.
  final void Function(PlanTask task, TaskExecutionStatus status, TaskHealth health)
  onCardMoved;
  final String title;
  final String eyebrow;

  @override
  State<DeliveryKanbanView> createState() => _DeliveryKanbanViewState();
}

class _DeliveryKanbanViewState extends State<DeliveryKanbanView> {
  String? _phaseId;
  String? _person;

  /// The people actually allocated to a task — the ones carrying hours and
  /// cost. The legacy [PlanTask.owner] label is intentionally excluded so a
  /// board avatar always corresponds to a real allocation.
  List<String> _assignees(PlanTask t) {
    final names = <String>{};
    for (final a in widget.allocations) {
      if (a.taskId == t.id) names.add(a.person);
    }
    return names.toList();
  }

  bool _matches(PlanTask t) {
    if (_phaseId != null && t.phaseId != _phaseId) return false;
    if (_person != null && !_assignees(t).contains(_person)) return false;
    return true;
  }

  bool _isBlocked(PlanTask t) =>
      t.health == TaskHealth.blocked &&
      t.executionStatus != TaskExecutionStatus.done;

  _ColumnSpec _columnOf(PlanTask t) {
    if (_isBlocked(t)) return _kanbanColumns.firstWhere((c) => c.blocked);
    return _kanbanColumns.firstWhere(
      (c) => !c.blocked && c.status == t.executionStatus,
    );
  }

  /// Apply a drag onto [column]: dropping on Blocked flags the card blocked
  /// (keeping its status); dropping on any other column unblocks it and sets
  /// that column's status.
  void _moveTo(PlanTask task, _ColumnSpec column) {
    if (column.blocked) {
      if (_isBlocked(task)) return;
      final status = task.executionStatus == TaskExecutionStatus.done
          ? TaskExecutionStatus.inProgress
          : task.executionStatus;
      widget.onCardMoved(task, status, TaskHealth.blocked);
      return;
    }
    final health = task.health == TaskHealth.blocked
        ? TaskHealth.onTrack
        : task.health;
    if (task.executionStatus == column.status && task.health == health) return;
    widget.onCardMoved(task, column.status!, health);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.project.status == ProjectStatus.planning) {
      return const _Empty(
        icon: Icons.view_kanban_outlined,
        title: 'Baseline the plan to manage delivery',
        message: 'Fix the plan, then track tickets here as they move.',
      );
    }

    final parentIds = widget.tasks
        .map((t) => t.parentTaskId)
        .whereType<String>()
        .toSet();
    final board = widget.tasks
        .where((t) => !parentIds.contains(t.id) && _matches(t))
        .toList();
    final pending = widget.tasks.where((t) => t.awaitingDecision).toList();

    final personNames = <String>{};
    for (final t in widget.tasks) {
      personNames.addAll(_assignees(t));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.eyebrow, style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            Text(
              widget.title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _FilterDropdown(
                  hint: 'All phases',
                  value: _phaseId,
                  items: [for (final p in widget.phases) (p.id, p.name)],
                  onChanged: (v) => setState(() => _phaseId = v),
                ),
                _FilterDropdown(
                  hint: 'All people',
                  value: _person,
                  items: [for (final n in personNames) (n, n)],
                  onChanged: (v) => setState(() => _person = v),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (pending.isNotEmpty) ...[
          _PendingBanner(
            tasks: pending,
            onResolve: widget.onResolvePending,
          ),
          const SizedBox(height: 14),
        ],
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
                  for (final column in _kanbanColumns)
                    _Column(
                      label: column.label,
                      color: column.color,
                      onAcceptTask: (task) => _moveTo(task, column),
                      cards: [
                        for (final t
                            in board.where((t) => _columnOf(t) == column))
                          _Card(
                            key: ValueKey(t.id),
                            task: t,
                            phaseName: widget.phases
                                    .where((p) => p.id == t.phaseId)
                                    .map((p) => p.name)
                                    .firstOrNull ??
                                '',
                            assignees: _assignees(t),
                            due: widget.schedule.tasks[t.id]?.end,
                            onTap: () => widget.onOpenTask(t),
                          ),
                      ],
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
    required this.cards,
    required this.onAcceptTask,
  });

  final String label;
  final Color color;
  final List<_Card> cards;
  final ValueChanged<PlanTask> onAcceptTask;

  @override
  Widget build(BuildContext context) {
    return DragTarget<PlanTask>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onAcceptTask(details.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        return Container(
          width: 288,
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
                      '${cards.length}',
                      style: BluShift.mono.copyWith(
                        fontSize: 12.5,
                        color: BluShift.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: cards.isEmpty
                    ? const _DropHint()
                    : ListView(
                        children: [
                          for (final card in cards)
                            Draggable<PlanTask>(
                              data: card.task,
                              dragAnchorStrategy: childDragAnchorStrategy,
                              feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(width: 268, child: card),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: card,
                              ),
                              child: card,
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

class _DropHint extends StatelessWidget {
  const _DropHint();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'Drop here',
          style: TextStyle(fontSize: 11.5, color: BluShift.faint),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.task,
    required this.phaseName,
    required this.assignees,
    required this.due,
    required this.onTap,
  });

  final PlanTask task;
  final String phaseName;
  final List<String> assignees;
  final DateTime? due;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (healthColor, healthLabel) = switch (task.health) {
      TaskHealth.onTrack => (BluShift.green, 'On track'),
      TaskHealth.atRisk => (BluShift.amber, 'At risk'),
      TaskHealth.blocked => (BluShift.red, 'Blocked'),
    };
    final noteCount = task.notes.length;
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
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: healthColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        task.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    if (task.awaitingDecision)
                      const Icon(Icons.gavel_outlined, size: 15, color: BluShift.purple),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _HealthBadge(color: healthColor, label: healthLabel),
                    if (phaseName.isNotEmpty)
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
                          phaseName,
                          style: const TextStyle(
                            fontSize: 11,
                            color: BluShift.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ..._avatars(assignees),
                    const Spacer(),
                    if (noteCount > 0) ...[
                      const Icon(Icons.chat_bubble_outline, size: 13, color: BluShift.muted),
                      const SizedBox(width: 3),
                      Text(
                        '$noteCount',
                        style: const TextStyle(fontSize: 11.5, color: BluShift.muted),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      '${task.percentComplete}%',
                      style: BluShift.mono.copyWith(
                        fontSize: 11.5,
                        color: BluShift.body,
                      ),
                    ),
                  ],
                ),
                if (due != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Due ${formatDate(due!)}',
                    style: const TextStyle(fontSize: 11, color: BluShift.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _avatars(List<String> names) {
    final shown = names.take(3).toList();
    return [
      for (var i = 0; i < shown.length; i++)
        Padding(
          padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
          child: Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BluShift.lightBlue,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              shown[i].characters.first.toUpperCase(),
              style: const TextStyle(
                color: BluShift.blueDark,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      if (names.length > 3)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            '+${names.length - 3}',
            style: const TextStyle(fontSize: 11, color: BluShift.muted),
          ),
        ),
      if (names.isEmpty)
        const Text(
          'Unassigned',
          style: TextStyle(fontSize: 11, color: BluShift.faint),
        ),
    ];
  }
}

class _HealthBadge extends StatelessWidget {
  const _HealthBadge({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String hint;
  final String? value;
  final List<(String, String)> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      child: DropdownButtonFormField<String?>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        hint: Text(hint, overflow: TextOverflow.ellipsis),
        items: [
          DropdownMenuItem(value: null, child: Text(hint)),
          for (final (v, label) in items)
            DropdownMenuItem(
              value: v,
              child: Text(label, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.tasks, required this.onResolve});

  final List<PlanTask> tasks;
  final ValueChanged<PlanTask> onResolve;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BluShift.purpleBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BluShift.purple.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.gavel_outlined, size: 16, color: BluShift.purple),
              const SizedBox(width: 8),
              Text(
                '${tasks.length} decision${tasks.length == 1 ? '' : 's'} awaiting you',
                style: const TextStyle(
                  color: BluShift.purple,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in tasks)
                OutlinedButton(
                  onPressed: () => onResolve(t),
                  child: Text('Resolve · ${t.name}'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: BluShift.blueLight),
          const SizedBox(height: 14),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
