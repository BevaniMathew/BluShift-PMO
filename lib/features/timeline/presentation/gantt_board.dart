import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

class GanttBoard extends StatelessWidget {
  const GanttBoard({
    super.key,
    required this.phases,
    required this.tasks,
    required this.schedule,
    required this.collapsedPhaseIds,
    required this.collapsedTaskIds,
    required this.showDetails,
    required this.onTogglePhase,
    required this.onToggleTask,
    required this.onOpenTask,
    required this.onDragCreate,
    required this.onPhaseAction,
    required this.onTaskAction,
    this.assigneesByTaskId = const {},
    this.targetDate,
  });

  static const rowHeight = 46.0;
  static const dayWidth = 48.0;

  final List<Phase> phases;
  final List<PlanTask> tasks;

  /// Display names of the people allocated to each task, keyed by task id.
  final Map<String, String> assigneesByTaskId;
  final ScheduleResult schedule;
  final Set<String> collapsedPhaseIds;
  final Set<String> collapsedTaskIds;
  final bool showDetails;
  final ValueChanged<String> onTogglePhase;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<PlanTask> onOpenTask;
  final void Function(Phase phase, DateTime start, DateTime end) onDragCreate;
  final void Function(Phase phase, String action) onPhaseAction;
  final void Function(PlanTask task, String action) onTaskAction;
  final DateTime? targetDate;

  @override
  Widget build(BuildContext context) {
    final dates = _axisDates();
    final visibleRows = <_BoardRow>[];
    for (final phase in phases) {
      visibleRows.add(_BoardRow.phase(phase));
      if (!collapsedPhaseIds.contains(phase.id)) {
        final phaseTasks = tasks.where((task) => task.phaseId == phase.id);
        for (final task in phaseTasks.where(
          (task) => task.parentTaskId == null,
        )) {
          final children = phaseTasks
              .where((candidate) => candidate.parentTaskId == task.id)
              .toList();
          visibleRows.add(
            _BoardRow.task(
              task,
              hasChildren: children.isNotEmpty,
              isTaskCollapsed: collapsedTaskIds.contains(task.id),
            ),
          );
          if (!collapsedTaskIds.contains(task.id)) {
            for (final child in children) {
              visibleRows.add(_BoardRow.task(child));
            }
          }
        }
        visibleRows.add(_BoardRow.add(phase));
      }
    }
    final timelineWidth = dates.length * dayWidth;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep the details column and the timeline viewport within the
        // available width so the board never overflows; the timeline scrolls
        // horizontally within its own viewport instead.
        final rawDetails = showDetails ? 390.0 : 230.0;
        final detailsWidth = math.min(
          rawDetails,
          math.max(160.0, constraints.maxWidth - 160.0),
        );
        final viewportWidth = math.max(
          160.0,
          constraints.maxWidth - detailsWidth,
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: BluShift.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SingleChildScrollView(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: detailsWidth,
                    child: Column(
                      children: [
                        _DetailsHeader(showDetails: showDetails),
                        for (final row in visibleRows)
                          _DetailsRow(
                            row: row,
                            showDetails: showDetails,
                            isCollapsed:
                                row.phase != null &&
                                collapsedPhaseIds.contains(row.phase!.id),
                            assignees: row.task == null
                                ? ''
                                : assigneesByTaskId[row.task!.id] ?? '',
                            onTogglePhase: onTogglePhase,
                            onToggleTask: onToggleTask,
                            onOpenTask: onOpenTask,
                            onPhaseAction: onPhaseAction,
                            onTaskAction: onTaskAction,
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: viewportWidth,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: timelineWidth,
                        child: Column(
                          children: [
                            _DateHeader(dates: dates, targetDate: targetDate),
                            for (final row in visibleRows)
                              _TimelineRow(
                                row: row,
                                dates: dates,
                                schedule: schedule,
                                tasks: tasks,
                                targetDate: targetDate,
                                onOpenTask: onOpenTask,
                                onDragCreate: onDragCreate,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<DateTime> _axisDates() {
    // Span the whole plan, not a fixed window: task bars, their baselines and
    // the target-date marker all resolve by [dates.indexOf], so any date that
    // falls outside the axis simply won't render. The axis must therefore reach
    // from the earliest to the latest date anything needs to sit on.
    DateTime? earliest;
    DateTime? latest;
    void include(DateTime? value) {
      if (value == null) return;
      final day = DateTime(value.year, value.month, value.day);
      if (earliest == null || day.isBefore(earliest!)) earliest = day;
      if (latest == null || day.isAfter(latest!)) latest = day;
    }

    for (final task in schedule.tasks.values) {
      include(task.start);
      include(task.end);
    }
    for (final task in tasks) {
      include(task.baselineStartDate);
      include(task.baselineEndDate);
    }
    include(targetDate);

    var start = earliest ?? DateTime.now();
    start = DateTime(start.year, start.month, start.day);
    // Reach the latest date with a few days of breathing room, never fewer than
    // 35 days so short projects still read well, and cap the far edge so a stray
    // far-future date can't build a runaway axis.
    final target = (latest ?? start).add(const Duration(days: 3));
    const minDays = 35;
    const maxDays = 750;
    final dates = <DateTime>[start];
    while (dates.length < maxDays &&
        (dates.length < minDays || dates.last.isBefore(target))) {
      dates.add(dates.last.add(const Duration(days: 1)));
    }
    return dates;
  }
}

const _headerLabel = TextStyle(
  color: BluShift.blueMuted,
  fontSize: 11,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.1,
);

class _DetailsHeader extends StatelessWidget {
  const _DetailsHeader({required this.showDetails});

  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: GanttBoard.rowHeight,
      decoration: const BoxDecoration(color: BluShift.navy),
      child: Row(
        children: [
          const Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Text('PHASE / TASK', style: _headerLabel),
            ),
          ),
          if (showDetails) ...[
            const SizedBox(
              width: 90,
              child: Text('TEAM', style: _headerLabel),
            ),
            const SizedBox(
              width: 70,
              child: Text('% DONE', style: _headerLabel),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailsRow extends StatelessWidget {
  const _DetailsRow({
    required this.row,
    required this.showDetails,
    required this.isCollapsed,
    required this.assignees,
    required this.onTogglePhase,
    required this.onToggleTask,
    required this.onOpenTask,
    required this.onPhaseAction,
    required this.onTaskAction,
  });

  final _BoardRow row;
  final bool showDetails;
  final bool isCollapsed;
  final String assignees;
  final ValueChanged<String> onTogglePhase;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<PlanTask> onOpenTask;
  final void Function(Phase phase, String action) onPhaseAction;
  final void Function(PlanTask task, String action) onTaskAction;

  @override
  Widget build(BuildContext context) {
    final phase = row.phase;
    final task = row.task;
    final isPhase = phase != null && !row.isAddRow;
    return Container(
      height: GanttBoard.rowHeight,
      decoration: BoxDecoration(
        color: isPhase ? BluShift.wash : Colors.white,
        border: const Border(
          right: BorderSide(color: BluShift.border),
          bottom: BorderSide(color: BluShift.borderSoft),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: task == null ? null : Key('task-name-${task.id}'),
              onTap: task == null ? null : () => onOpenTask(task),
              child: Padding(
                padding: EdgeInsets.only(
                  left: isPhase
                      ? 4
                      : row.isAddRow
                      ? 30
                      : task!.parentTaskId == null
                      ? 18
                      : 46,
                  right: 8,
                ),
                child: Row(
                  children: [
                    if (isPhase)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onTogglePhase(phase.id),
                        icon: Icon(
                          isCollapsed ? Icons.chevron_right : Icons.expand_more,
                          size: 20,
                        ),
                      ),
                    if (row.isAddRow)
                      const Padding(
                        padding: EdgeInsets.only(right: 7),
                        child: Icon(Icons.add, size: 17),
                      ),
                    if (task != null && row.hasChildren)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onToggleTask(task.id),
                        icon: Icon(
                          row.isTaskCollapsed
                              ? Icons.chevron_right
                              : Icons.expand_more,
                          size: 20,
                        ),
                      ),
                    if (task?.isMilestone == true)
                      const Padding(
                        padding: EdgeInsets.only(right: 7),
                        child: Icon(Icons.diamond_outlined, size: 16),
                      ),
                    Expanded(
                      child: Text(
                        row.isAddRow
                            ? 'Drag across dates to add task'
                            : isPhase
                            ? phase.name
                            : task!.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isPhase
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: isPhase ? 14.5 : 14,
                          color: isPhase
                              ? BluShift.navy
                              : row.isAddRow
                              ? BluShift.muted
                              : BluShift.ink,
                        ),
                      ),
                    ),
                    if (isPhase)
                      PopupMenuButton<String>(
                        tooltip: 'Phase actions',
                        onSelected: (action) => onPhaseAction(phase, action),
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text(
                              phase.isTimeboxed ? 'Edit sprint' : 'Rename',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'up',
                            child: Text('Move up'),
                          ),
                          const PopupMenuItem(
                            value: 'down',
                            child: Text('Move down'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              phase.isTimeboxed
                                  ? 'Delete empty sprint'
                                  : 'Delete empty phase',
                            ),
                          ),
                        ],
                      ),
                    if (task != null)
                      PopupMenuButton<String>(
                        tooltip: 'Task actions',
                        onSelected: (action) => onTaskAction(task, action),
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'up', child: Text('Move up')),
                          PopupMenuItem(
                            value: 'down',
                            child: Text('Move down'),
                          ),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (showDetails) ...[
            SizedBox(
              width: 90,
              child: Text(
                assignees,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, color: BluShift.body),
              ),
            ),
            SizedBox(
              width: 70,
              child: task == null
                  ? const SizedBox.shrink()
                  : Text(
                      '${task.percentComplete}%',
                      style: BluShift.mono.copyWith(
                        fontSize: 13,
                        color: BluShift.ink,
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.dates, required this.targetDate});

  final List<DateTime> dates;
  final DateTime? targetDate;

  @override
  Widget build(BuildContext context) {
    const calendar = WorkingDayCalendar();
    return SizedBox(
      height: GanttBoard.rowHeight,
      child: Row(
        children: [
          for (final date in dates)
            Container(
              key: Key(
                'gantt-date-${date.year}-'
                '${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}',
              ),
              width: GanttBoard.dayWidth,
              decoration: BoxDecoration(
                color: calendar.isWorkingDay(date)
                    ? BluShift.navy
                    : BluShift.navyMid,
                border: Border(
                  left: _sameDate(date, targetDate)
                      ? const BorderSide(color: BluShift.red, width: 2)
                      : BorderSide.none,
                  right: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _weekday(date).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: BluShift.blueMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${date.day}',
                    style: BluShift.mono.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.row,
    required this.dates,
    required this.schedule,
    required this.tasks,
    required this.targetDate,
    required this.onOpenTask,
    required this.onDragCreate,
  });

  final _BoardRow row;
  final List<DateTime> dates;
  final ScheduleResult schedule;
  final List<PlanTask> tasks;
  final DateTime? targetDate;
  final ValueChanged<PlanTask> onOpenTask;
  final void Function(Phase phase, DateTime start, DateTime end) onDragCreate;

  @override
  Widget build(BuildContext context) {
    final phase = row.phase;
    final task = row.task;
    final range = row.isAddRow
        ? null
        : phase == null
        ? _taskRange(task!)
        : _phaseRange(phase.id);
    final baselineRange = task == null ? null : _baselineRange(task);
    const calendar = WorkingDayCalendar();
    var dragStartIndex = 0;
    var dragEndIndex = 0;
    return SizedBox(
      height: GanttBoard.rowHeight,
      child: Stack(
        children: [
          Row(
            children: [
              for (var index = 0; index < dates.length; index++)
                Container(
                  width: GanttBoard.dayWidth,
                  decoration: BoxDecoration(
                    color: !calendar.isWorkingDay(dates[index])
                        ? const Color(0xFFF1F3F7)
                        : phase == null
                        ? Colors.white
                        : BluShift.wash,
                    border: Border(
                      left: _sameDate(dates[index], targetDate)
                          ? const BorderSide(color: BluShift.red, width: 2)
                          : BorderSide.none,
                      right: const BorderSide(color: BluShift.borderSoft),
                      bottom: const BorderSide(color: BluShift.borderSoft),
                    ),
                  ),
                ),
            ],
          ),
          if (range != null)
            Positioned(
              left: range.$1 * GanttBoard.dayWidth + 4,
              top: phase == null ? 9 : 18,
              width: (range.$2 - range.$1 + 1) * GanttBoard.dayWidth - 8,
              height: phase == null ? 28 : 10,
              child: phase == null
                  ? task!.isMilestone
                        ? Center(
                            child: Transform.rotate(
                              angle: math.pi / 4,
                              child: InkWell(
                                key: Key('task-bar-${task.id}'),
                                onTap: () => onOpenTask(task),
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  color: BluShift.navy,
                                ),
                              ),
                            ),
                          )
                        : _ProgressBar(
                            task: task,
                            onTap: () => onOpenTask(task),
                          )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: BluShift.navyMid,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
            ),
          if (baselineRange != null && !task!.isMilestone)
            Positioned(
              left: baselineRange.$1 * GanttBoard.dayWidth + 4,
              bottom: 3,
              width:
                  (baselineRange.$2 - baselineRange.$1 + 1) *
                      GanttBoard.dayWidth -
                  8,
              height: 3,
              child: const ColoredBox(color: BluShift.faint),
            ),
          if (row.isAddRow)
            Positioned.fill(
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                child: GestureDetector(
                  key: Key('drag-create-${row.addPhase!.id}'),
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragStart: (details) {
                    dragStartIndex = _dateIndex(details.localPosition.dx);
                    dragEndIndex = dragStartIndex;
                  },
                  onHorizontalDragUpdate: (details) {
                    dragEndIndex = _dateIndex(details.localPosition.dx);
                  },
                  onHorizontalDragEnd: (_) {
                    final low = math.min(dragStartIndex, dragEndIndex);
                    final high = math.max(dragStartIndex, dragEndIndex);
                    onDragCreate(row.addPhase!, dates[low], dates[high]);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _dateIndex(double dx) {
    return (dx / GanttBoard.dayWidth).floor().clamp(0, dates.length - 1);
  }

  (int, int)? _taskRange(PlanTask task) {
    final scheduled = schedule.tasks[task.id];
    if (scheduled == null) return null;
    final start = dates.indexOf(scheduled.start);
    final end = dates.indexOf(scheduled.end);
    if (start == -1 || end == -1) return null;
    return (start, end);
  }

  (int, int)? _baselineRange(PlanTask task) {
    final startDate = task.baselineStartDate;
    final endDate = task.baselineEndDate;
    if (startDate == null || endDate == null) return null;
    final start = dates.indexOf(startDate);
    final end = dates.indexOf(endDate);
    if (start == -1 || end == -1) return null;
    return (start, end);
  }

  (int, int)? _phaseRange(String phaseId) {
    final phaseTasks = <ScheduledTask>[];
    for (final task in schedule.tasks.values) {
      final planTask = tasks.firstWhere((candidate) => candidate.id == task.id);
      if (planTask.phaseId == phaseId) phaseTasks.add(task);
    }
    if (phaseTasks.isEmpty) return null;
    final startDate = phaseTasks
        .map((task) => task.start)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final endDate = phaseTasks
        .map((task) => task.end)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final start = dates.indexOf(startDate);
    final end = dates.indexOf(endDate);
    if (start == -1 || end == -1) return null;
    return (start, end);
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.task, required this.onTap});

  final PlanTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fillColor = switch (task.health) {
      TaskHealth.onTrack => BluShift.blue,
      TaskHealth.atRisk => BluShift.amber,
      TaskHealth.blocked => BluShift.red,
    };
    final trackColor = switch (task.health) {
      TaskHealth.onTrack => BluShift.lightBlue,
      TaskHealth.atRisk => BluShift.amberBg,
      TaskHealth.blocked => BluShift.redBg,
    };
    return InkWell(
      key: Key('task-bar-${task.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: trackColor),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: task.percentComplete / 100,
              child: ColoredBox(color: fillColor),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  task.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: task.percentComplete >= 55
                        ? Colors.white
                        : BluShift.navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

class _BoardRow {
  const _BoardRow._({
    this.phase,
    this.task,
    this.hasChildren = false,
    this.isTaskCollapsed = false,
    this.addPhase,
  });

  factory _BoardRow.phase(Phase phase) => _BoardRow._(phase: phase);

  factory _BoardRow.task(
    PlanTask task, {
    bool hasChildren = false,
    bool isTaskCollapsed = false,
  }) => _BoardRow._(
    task: task,
    hasChildren: hasChildren,
    isTaskCollapsed: isTaskCollapsed,
  );

  factory _BoardRow.add(Phase phase) => _BoardRow._(addPhase: phase);

  final Phase? phase;
  final PlanTask? task;
  final bool hasChildren;
  final bool isTaskCollapsed;
  final Phase? addPhase;

  bool get isAddRow => addPhase != null;
}

String _weekday(DateTime date) {
  const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return labels[date.weekday - 1];
}

bool _sameDate(DateTime date, DateTime? other) {
  return other != null &&
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
}
