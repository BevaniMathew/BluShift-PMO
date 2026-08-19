import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/shell/app_sidebar.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/developer/developer_card_dialog.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_event.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

typedef _Assigned = (Project project, PlanTask task, ScheduledTask? scheduled);

/// The developer shell. A personal "My work" board across all their projects,
/// plus read-only context for each project they're on.
class DeveloperHomePage extends StatefulWidget {
  const DeveloperHomePage({
    super.key,
    required this.repository,
    required this.planRepository,
    required this.peopleRepository,
    required this.currentPerson,
    required this.onSwitchPerson,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final Person currentPerson;
  final ValueChanged<String> onSwitchPerson;

  @override
  State<DeveloperHomePage> createState() => _DeveloperHomePageState();
}

class _DeveloperHomePageState extends State<DeveloperHomePage> {
  static const _calendar = WorkingDayCalendar();
  String _selected = 'mywork';

  String get _me => widget.currentPerson.name;

  ScheduleResult? _scheduleFor(String projectId) {
    final tasks = widget.planRepository.getTasks(projectId);
    try {
      return const ScheduleCalculator().calculate(
        tasks.map(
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

  bool _mine(Project project, PlanTask task) {
    if (task.owner.toLowerCase() == _me.toLowerCase()) return true;
    return widget.planRepository
        .getAllocations(project.id)
        .any((a) => a.taskId == task.id && a.person.toLowerCase() == _me.toLowerCase());
  }

  List<_Assigned> get _assigned {
    final out = <_Assigned>[];
    for (final project in widget.repository.getProjects()) {
      if (project.archived) continue;
      final schedule = _scheduleFor(project.id);
      for (final task in widget.planRepository.getTasks(project.id)) {
        if (task.isMilestone) continue;
        if (_mine(project, task)) {
          out.add((project, task, schedule?.tasks[task.id]));
        }
      }
    }
    return out;
  }

  List<Project> get _myProjects {
    final ids = <String>{};
    final projects = <Project>[];
    for (final a in _assigned) {
      if (ids.add(a.$1.id)) projects.add(a.$1);
    }
    return projects;
  }

  Future<void> _openCard(_Assigned item) async {
    final project = item.$1;
    final task = item.$2;
    final tasks = widget.planRepository.getTasks(project.id);
    final phases = widget.planRepository.getPhases(project.id);
    final phaseName = phases
        .where((p) => p.id == task.phaseId)
        .map((p) => p.name)
        .firstOrNull;
    final depNames = [
      for (final id in task.dependencyTaskIds)
        tasks.where((t) => t.id == id).map((t) => t.name).firstOrNull ?? id,
    ];
    final updated = await showDeveloperCard(
      context: context,
      task: task,
      scheduled: item.$3,
      projectName: project.name,
      phaseName: phaseName ?? 'Unassigned',
      dependencyNames: depNames,
      authorName: _me,
      assignees: widget.planRepository
          .getAllocations(project.id)
          .where((a) => a.taskId == task.id)
          .toList(),
      people: widget.peopleRepository.getPeople(),
      onNotesChanged: (notes) => _persistNotes(project.id, task, notes),
    );
    if (updated == null || !mounted) return;
    widget.planRepository.saveTask(updated);
    if (updated.executionStatus == TaskExecutionStatus.done &&
        task.executionStatus != TaskExecutionStatus.done) {
      _log(project.id, EventKind.completed, 'Completed', task.name);
    } else if (updated.health == TaskHealth.blocked &&
        task.health != TaskHealth.blocked) {
      _log(project.id, EventKind.blocked, 'Flagged blocked', task.name);
    }
    setState(() {});
  }

  void _persistNotes(String projectId, PlanTask task, List<TaskNote> notes) {
    final fresh = widget.planRepository
        .getTasks(projectId)
        .firstWhere((t) => t.id == task.id, orElse: () => task);
    widget.planRepository.saveTask(fresh.copyWith(notes: notes));
    if (notes.isNotEmpty) {
      _log(projectId, EventKind.note, notes.last.text, task.name);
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
        actor: _me,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final projects = _myProjects;
    return Scaffold(
      body: Row(
        children: [
          AppSidebar(
            items: [
              const SidebarItem(
                id: 'mywork',
                label: 'My work',
                icon: Icons.check_circle_outline,
              ),
              for (final p in projects)
                SidebarItem(
                  id: 'p:${p.id}',
                  label: p.name,
                  icon: Icons.folder_outlined,
                ),
            ],
            selectedId: _selected,
            onSelect: (id) => setState(() => _selected = id),
            viewAsPeople: widget.peopleRepository.getPeople(),
            currentPerson: widget.currentPerson,
            onSwitchPerson: widget.onSwitchPerson,
          ),
          Expanded(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
                    child: _selected == 'mywork'
                        ? _board()
                        : _projectContext(_selected.substring(2)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- My work board ----------------------------------------------------

  Widget _board() {
    final assigned = _assigned;
    final active = assigned.where((a) => !_done(a.$2)).toList();
    final blocked =
        active.where((a) => a.$2.health == TaskHealth.blocked).length;
    final inProgress = active
        .where((a) => a.$2.executionStatus == TaskExecutionStatus.inProgress)
        .length;
    final dueThisWeek = active.where(_dueThisWeek).length;

    return ListView(
      children: [
        Text('MY WORK', style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Text('Hi, $_me', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Everything assigned to you across ${_myProjects.length} project${_myProjects.length == 1 ? '' : 's'}.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        _tiles(
          assigned: active.length,
          inProgress: inProgress,
          blocked: blocked,
          dueThisWeek: dueThisWeek,
        ),
        const SizedBox(height: 20),
        if (assigned.isEmpty)
          const _EmptyBoard()
        else ...[
          _HealthPie(tasks: active.map((a) => a.$2).toList()),
          const SizedBox(height: 20),
          Text('MY DELIVERY BOARD', style: BluShift.sectionLabel),
          const SizedBox(height: 4),
          Text(
            'Drag a card to change its status.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(height: 520, child: _kanban(assigned)),
        ],
      ],
    );
  }

  bool _isBlocked(PlanTask t) =>
      t.health == TaskHealth.blocked &&
      t.executionStatus != TaskExecutionStatus.done;

  Widget _kanban(List<_Assigned> assigned) {
    final columns = <({String label, TaskExecutionStatus? status, bool blocked, Color color})>[
      (label: 'To do', status: TaskExecutionStatus.notStarted, blocked: false, color: BluShift.muted),
      (label: 'In progress', status: TaskExecutionStatus.inProgress, blocked: false, color: BluShift.blue),
      (label: 'Blocked', status: null, blocked: true, color: BluShift.red),
      (label: 'Done', status: TaskExecutionStatus.done, blocked: false, color: BluShift.green),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: MediaQuery.sizeOf(context).width - 360,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final column in columns)
              _DevColumn(
                label: column.label,
                color: column.color,
                items: assigned
                    .where(
                      (a) => column.blocked
                          ? _isBlocked(a.$2)
                          : !_isBlocked(a.$2) &&
                                a.$2.executionStatus == column.status,
                    )
                    .toList(),
                onAccept: (a) => _moveCard(a, column.status, column.blocked),
                onOpen: _openCard,
              ),
          ],
        ),
      ),
    );
  }

  /// Drag between columns. Dragging to Done records completion **on plan**
  /// (actual end = committed end) so the board and timeline stay in sync
  /// without moving anyone else's dates. Finishing early or late is an off-plan
  /// completion the developer must make from the card, which raises a pending
  /// PM decision — a drag never does that silently. Dropping on Blocked flags
  /// the card blocked; dropping elsewhere clears the block.
  void _moveCard(_Assigned a, TaskExecutionStatus? columnStatus, bool blocked) {
    final task = a.$2;
    if (blocked) {
      if (_isBlocked(task)) return;
      widget.planRepository.saveTask(
        task.copyWith(
          health: TaskHealth.blocked,
          executionStatus: task.executionStatus == TaskExecutionStatus.done
              ? TaskExecutionStatus.inProgress
              : task.executionStatus,
        ),
      );
      setState(() {});
      return;
    }
    final status = columnStatus!;
    final health = task.health == TaskHealth.blocked
        ? TaskHealth.onTrack
        : task.health;
    if (task.executionStatus == status && task.health == health) return;
    var updated = task.copyWith(executionStatus: status, health: health);
    if (status == TaskExecutionStatus.done) {
      final committedEnd = a.$3?.end ?? task.baselineEndDate;
      updated = updated.copyWith(
        percentComplete: 100,
        actualEndDate: committedEnd,
      );
    } else if (task.executionStatus == TaskExecutionStatus.done) {
      // Leaving Done clears the completion so nothing is left half-finalised.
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
      _log(a.$1.id, EventKind.completed, 'Completed', task.name);
    }
    setState(() {});
  }

  bool _done(PlanTask t) => t.executionStatus == TaskExecutionStatus.done;

  bool _dueThisWeek(_Assigned a) {
    final end = a.$3?.end ?? a.$2.baselineEndDate;
    if (end == null) return false;
    final now = _calendar.normalize(DateTime.now());
    final horizon = now.add(const Duration(days: 7));
    return !end.isBefore(now) && !end.isAfter(horizon);
  }

  Widget _tiles({
    required int assigned,
    required int inProgress,
    required int blocked,
    required int dueThisWeek,
  }) {
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth > 720 ? 4 : 2;
        return GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 94,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          children: [
            _tile('Assigned', '$assigned', Icons.assignment_outlined, BluShift.blue),
            _tile('In progress', '$inProgress', Icons.timelapse, BluShift.purple),
            _tile('Blocked', '$blocked', Icons.block, BluShift.red),
            _tile('Due this week', '$dueThisWeek', Icons.event_outlined, BluShift.amber),
          ],
        );
      },
    );
  }

  Widget _tile(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    label.toUpperCase(),
                    style: BluShift.sectionLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 17),
                ),
              ],
            ),
            Text(
              value,
              style: BluShift.mono.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: BluShift.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Read-only project context ---------------------------------------

  Widget _projectContext(String projectId) {
    final project = widget.repository
        .getProjects()
        .where((p) => p.id == projectId)
        .firstOrNull;
    if (project == null) return const SizedBox.shrink();
    final phases = widget.planRepository.getPhases(projectId);
    final tasks = widget.planRepository.getTasks(projectId);
    final mine = _assigned.where((a) => a.$1.id == projectId).toList();

    return ListView(
      children: [
        Text(project.client.toUpperCase(), style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Text(project.name, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          '${_statusLabel(project.status)} · ${project.engagementType.label}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _ctxTile(
                'Progress',
                '${project.progress}%',
                Icons.donut_large,
                BluShift.blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ctxTile(
                'Planned end',
                project.plannedEndDate == null
                    ? 'Not set'
                    : formatDate(project.plannedEndDate!),
                Icons.flag_outlined,
                BluShift.purple,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ctxTile(
                'My cards',
                '${mine.length}',
                Icons.assignment_ind_outlined,
                BluShift.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          project.isSprintBased ? 'SPRINTS' : 'STAGES',
          style: BluShift.sectionLabel,
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final phase in phases)
                  _PhaseRow(
                    phase: phase,
                    tasks: tasks.where((t) => t.phaseId == phase.id).toList(),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('MY CARDS HERE', style: BluShift.sectionLabel),
        const SizedBox(height: 10),
        if (mine.isEmpty)
          const Text('Nothing assigned to you in this project.',
              style: TextStyle(color: BluShift.muted))
        else
          for (final item in mine) _MyCard(item: item, onTap: () => _openCard(item)),
      ],
    );
  }

  Widget _ctxTile(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label.toUpperCase(),
                    style: BluShift.sectionLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: BluShift.mono.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: BluShift.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(ProjectStatus status) => switch (status) {
    ProjectStatus.planning => 'Planning',
    ProjectStatus.active => 'Active',
    ProjectStatus.complete => 'Complete',
  };
}

/// Donut of the developer's active-task health mix (on track / at risk /
/// blocked) across all their projects.
class _HealthPie extends StatelessWidget {
  const _HealthPie({required this.tasks});

  final List<PlanTask> tasks;

  @override
  Widget build(BuildContext context) {
    final onTrack =
        tasks.where((t) => t.health == TaskHealth.onTrack).length;
    final atRisk = tasks.where((t) => t.health == TaskHealth.atRisk).length;
    final blocked = tasks.where((t) => t.health == TaskHealth.blocked).length;
    final total = tasks.length;
    final segments = <(String, int, Color)>[
      ('On track', onTrack, BluShift.green),
      ('At risk', atRisk, BluShift.amber),
      ('Blocked', blocked, BluShift.red),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('TASK HEALTH', style: BluShift.sectionLabel),
            const SizedBox(height: 4),
            Text(
              'Across your $total active card${total == 1 ? '' : 's'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                final chart = SizedBox(
                  height: 150,
                  width: 150,
                  child: total == 0
                      ? const Center(
                          child: Text(
                            'No active cards',
                            style: TextStyle(color: BluShift.muted),
                          ),
                        )
                      : PieChart(
                          PieChartData(
                            startDegreeOffset: -90,
                            sectionsSpace: 2,
                            centerSpaceRadius: 42,
                            sections: [
                              for (final (_, count, color) in segments)
                                if (count > 0)
                                  PieChartSectionData(
                                    value: count.toDouble(),
                                    color: color,
                                    radius: 20,
                                    showTitle: false,
                                  ),
                            ],
                          ),
                        ),
                );
                final legend = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (label, count, color) in segments)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(label,
                                style: const TextStyle(color: BluShift.body)),
                            const SizedBox(width: 8),
                            Text(
                              total == 0
                                  ? '0%'
                                  : '${(count / total * 100).round()}% ($count)',
                              style: BluShift.mono.copyWith(
                                fontSize: 12.5,
                                color: BluShift.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    chart,
                    const SizedBox(width: 24),
                    Expanded(child: legend),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A drag-target status column for the developer delivery board.
class _DevColumn extends StatelessWidget {
  const _DevColumn({
    required this.label,
    required this.color,
    required this.items,
    required this.onAccept,
    required this.onOpen,
  });

  final String label;
  final Color color;
  final List<_Assigned> items;
  final ValueChanged<_Assigned> onAccept;
  final ValueChanged<_Assigned> onOpen;

  @override
  Widget build(BuildContext context) {
    return DragTarget<_Assigned>(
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
                        child: Text(
                          'Drop here',
                          style:
                              TextStyle(fontSize: 11.5, color: BluShift.faint),
                        ),
                      )
                    : ListView(
                        children: [
                          for (final item in items)
                            Draggable<_Assigned>(
                              data: item,
                              dragAnchorStrategy: childDragAnchorStrategy,
                              feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(
                                  width: 280,
                                  child: _DevCard(item: item, onTap: () {}),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: _DevCard(item: item, onTap: () {}),
                              ),
                              child: _DevCard(
                                item: item,
                                onTap: () => onOpen(item),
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

class _DevCard extends StatelessWidget {
  const _DevCard({required this.item, required this.onTap});

  final _Assigned item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final task = item.$2;
    final end = item.$3?.end ?? task.baselineEndDate;
    final (healthLabel, healthColor) = switch (task.health) {
      TaskHealth.onTrack => ('On track', BluShift.green),
      TaskHealth.atRisk => ('At risk', BluShift.amber),
      TaskHealth.blocked => ('Blocked', BluShift.red),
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
                Row(
                  children: [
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
                      const Icon(Icons.gavel_outlined,
                          size: 15, color: BluShift.purple),
                  ],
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
                      child: Text(
                        healthLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: healthColor,
                          fontWeight: FontWeight.w700,
                        ),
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
                        item.$1.name,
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
                Row(
                  children: [
                    Text(
                      '${task.percentComplete}%',
                      style: BluShift.mono.copyWith(
                        fontSize: 11.5,
                        color: BluShift.body,
                      ),
                    ),
                    const Spacer(),
                    if (end != null)
                      Text(
                        'Due ${formatDate(end)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: BluShift.muted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MyCard extends StatelessWidget {
  const _MyCard({required this.item, required this.onTap});

  final _Assigned item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final task = item.$2;
    final end = item.$3?.end ?? task.baselineEndDate;
    final (healthLabel, healthColor) = switch (task.health) {
      TaskHealth.onTrack => ('On track', BluShift.green),
      TaskHealth.atRisk => ('At risk', BluShift.amber),
      TaskHealth.blocked => ('Blocked', BluShift.red),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        title: Text(
          task.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${item.$1.name}'
          '${end == null ? '' : ' · due ${formatDate(end)}'}'
          ' · ${task.percentComplete}%',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (task.awaitingDecision)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.gavel_outlined, size: 16, color: BluShift.purple),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: healthColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                healthLabel.toUpperCase(),
                style: TextStyle(
                  color: healthColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: BluShift.muted),
          ],
        ),
      ),
    );
  }
}

class _PhaseRow extends StatelessWidget {
  const _PhaseRow({required this.phase, required this.tasks});

  final Phase phase;
  final List<PlanTask> tasks;

  @override
  Widget build(BuildContext context) {
    final done = tasks
        .where((t) => t.executionStatus == TaskExecutionStatus.done)
        .length;
    return ListTile(
      dense: true,
      leading: const Icon(Icons.circle, size: 10, color: BluShift.blueLight),
      title: Text(
        phase.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      trailing: Text(
        tasks.isEmpty ? '—' : '$done / ${tasks.length} done',
        style: BluShift.mono.copyWith(fontSize: 12.5, color: BluShift.body),
      ),
    );
  }
}

class _EmptyBoard extends StatelessWidget {
  const _EmptyBoard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const Icon(Icons.beach_access_outlined, size: 34, color: BluShift.blueLight),
            const SizedBox(height: 12),
            Text('Nothing assigned yet', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'When your PM assigns you tasks, they show up here.',
              style: TextStyle(color: BluShift.muted),
            ),
          ],
        ),
      ),
    );
  }
}
