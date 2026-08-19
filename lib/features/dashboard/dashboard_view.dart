import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/commercials/margin.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/projects/domain/project_rollup.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// Portfolio dashboard: at-a-glance health, average-progress and margin
/// graphs, and cross-project attention — all drilling into a project.
class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.repository,
    required this.planRepository,
    required this.peopleRepository,
    required this.onOpenProject,
    this.onArchiveProject,
    this.onRestoreProject,
    this.onDeleteProject,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final ValueChanged<Project> onOpenProject;
  final ValueChanged<Project>? onArchiveProject;
  final ValueChanged<Project>? onRestoreProject;
  final ValueChanged<Project>? onDeleteProject;

  ScheduleResult? _scheduleFor(String projectId) {
    try {
      return const ScheduleCalculator().calculate(
        planRepository.getTasks(projectId).map(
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

  Margin _marginOf(Project project, ScheduleResult? schedule) {
    if (schedule == null) {
      return Margin(sale: project.salePrice ?? 0, cost: 0, hours: 0);
    }
    return marginFor(
      project: project,
      allocations: planRepository.getAllocations(project.id),
      schedule: schedule,
      people: peopleRepository,
    );
  }

  @override
  Widget build(BuildContext context) {
    final allProjects = repository.getProjects();
    // Archived projects drop out of every active portfolio view; they live in
    // their own section at the bottom where they can be restored or deleted.
    final projects = allProjects.where((p) => !p.archived).toList();
    final archivedProjects = allProjects.where((p) => p.archived).toList();
    final active = projects
        .where((p) => p.status == ProjectStatus.active)
        .toList();
    final today = DateTime.now();

    var totalSale = 0.0;
    var totalCost = 0.0;
    var scheduleErrorCount = 0;
    final progressBars = <_ProgressBar>[];
    final rollups = <String, ProjectRollup>{};

    for (final project in projects) {
      final schedule = _scheduleFor(project.id);
      // A project whose schedule won't calculate has no reliable cost, so it is
      // left out of the portfolio margin entirely rather than counted as full
      // sale against zero cost — which would silently inflate margin.
      if (schedule == null) {
        scheduleErrorCount++;
      } else {
        final margin = _marginOf(project, schedule);
        totalSale += margin.sale;
        totalCost += margin.cost;
      }
      final rollup = rollupFor(
        project: project,
        tasks: planRepository.getTasks(project.id),
        today: today,
        changes: planRepository.getScheduleChanges(project.id),
      );
      rollups[project.id] = rollup;
      if (project.status != ProjectStatus.complete) {
        progressBars.add(
          _ProgressBar(
            label: project.code ?? project.name.split(' ').first,
            value: rollup.progress.toDouble(),
          ),
        );
      }
    }

    final avgProgress = active.isEmpty
        ? 0
        : (active.fold<int>(0, (s, p) => s + (rollups[p.id]?.progress ?? 0)) /
                  active.length)
              .round();
    final totalMargin = totalSale - totalCost;
    final marginPct = totalSale <= 0 ? null : totalMargin / totalSale;

    return ListView(
      key: const Key('dashboard-scroll'),
      children: [
        Text('PORTFOLIO', style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Text('Dashboard', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Health, progress and margin across every engagement.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        _StatTiles(
          total: projects.length,
          active: active.length,
          avgProgress: avgProgress,
          marginPct: marginPct,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > 720;
            final progress = _ProgressChartCard(bars: progressBars);
            final margin = _MarginCard(
              sale: totalSale,
              cost: totalCost,
              margin: totalMargin,
              marginPct: marginPct,
              scheduleErrorCount: scheduleErrorCount,
            );
            if (!wide) {
              return Column(
                children: [progress, const SizedBox(height: 16), margin],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: progress),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: margin),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 28),
        _NeedsAttention(
          projects: projects,
          rollups: rollups,
          onOpenProject: onOpenProject,
        ),
        const SizedBox(height: 28),
        _ProjectsBoard(
          projects: projects,
          rollups: rollups,
          onOpenProject: onOpenProject,
          onArchiveProject: onArchiveProject,
          onDeleteProject: onDeleteProject,
        ),
        if (archivedProjects.isNotEmpty) ...[
          const SizedBox(height: 28),
          _ArchivedSection(
            projects: archivedProjects,
            onOpenProject: onOpenProject,
            onRestoreProject: onRestoreProject,
            onDeleteProject: onDeleteProject,
          ),
        ],
      ],
    );
  }
}

/// Cross-project "needs attention": every project with blocked, at-risk,
/// overdue or pending-decision work, most urgent first. Each row drills into
/// the project so a PM can act on it.
class _NeedsAttention extends StatelessWidget {
  const _NeedsAttention({
    required this.projects,
    required this.rollups,
    required this.onOpenProject,
  });

  final List<Project> projects;
  final Map<String, ProjectRollup> rollups;
  final ValueChanged<Project> onOpenProject;

  int _severity(ProjectRollup r) =>
      r.blockedCount * 1000 +
      r.overdueCount * 100 +
      r.pendingDecisionCount * 10 +
      r.atRiskCount;

  @override
  Widget build(BuildContext context) {
    final flagged =
        projects
            .where((p) => rollups[p.id]?.needsAttention ?? false)
            .toList()
          ..sort(
            (a, b) => _severity(rollups[b.id]!).compareTo(
              _severity(rollups[a.id]!),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('NEEDS ATTENTION', style: BluShift.sectionLabel),
        const SizedBox(height: 10),
        if (flagged.isEmpty)
          Card(
            child: const ListTile(
              leading: Icon(Icons.check_circle_outline, color: BluShift.green),
              title: Text('Nothing needs attention'),
              subtitle: Text(
                'No blocked, overdue, at-risk or pending items across the portfolio.',
              ),
            ),
          )
        else
          for (final project in flagged)
            _AttentionTile(
              project: project,
              rollup: rollups[project.id]!,
              onTap: () => onOpenProject(project),
            ),
      ],
    );
  }
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({
    required this.project,
    required this.rollup,
    required this.onTap,
  });

  final Project project;
  final ProjectRollup rollup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reasons = <(String, Color)>[
      if (rollup.blockedCount > 0)
        ('${rollup.blockedCount} blocked', BluShift.red),
      if (rollup.overdueCount > 0)
        ('${rollup.overdueCount} overdue', BluShift.amber),
      if (rollup.pendingDecisionCount > 0)
        ('${rollup.pendingDecisionCount} pending decision', BluShift.purple),
      if (rollup.atRiskCount > 0)
        ('${rollup.atRiskCount} at risk', BluShift.amber),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.error_outline, color: BluShift.amber),
        title: Text(
          project.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(project.client),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, color) in reasons) ...[
              _Pill(label: label, color: color),
              const SizedBox(width: 6),
            ],
            const Icon(Icons.chevron_right, color: BluShift.muted),
          ],
        ),
      ),
    );
  }
}

/// The filterable portfolio projects board that fills the bottom half of the
/// dashboard, below the graphs.
class _ProjectsBoard extends StatefulWidget {
  const _ProjectsBoard({
    required this.projects,
    required this.rollups,
    required this.onOpenProject,
    this.onArchiveProject,
    this.onDeleteProject,
  });

  final List<Project> projects;
  final Map<String, ProjectRollup> rollups;
  final ValueChanged<Project> onOpenProject;
  final ValueChanged<Project>? onArchiveProject;
  final ValueChanged<Project>? onDeleteProject;

  @override
  State<_ProjectsBoard> createState() => _ProjectsBoardState();
}

class _ProjectsBoardState extends State<_ProjectsBoard> {
  ProjectStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.projects
        .where((p) => _filter == null || p.status == _filter)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('PROJECTS', style: BluShift.sectionLabel),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _filter == null,
              onSelected: (_) => setState(() => _filter = null),
            ),
            for (final status in ProjectStatus.values)
              ChoiceChip(
                label: Text(_statusLabel(status)),
                selected: _filter == status,
                onSelected: (_) => setState(() => _filter = status),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('No projects in this view.')),
          )
        else
          for (final project in filtered)
            _ProjectBoardTile(
              project: project,
              rollup: widget.rollups[project.id],
              onTap: () => widget.onOpenProject(project),
              onArchive: widget.onArchiveProject,
              onDelete: widget.onDeleteProject,
            ),
      ],
    );
  }
}

String _statusLabel(ProjectStatus status) => switch (status) {
  ProjectStatus.planning => 'Planning',
  ProjectStatus.active => 'Active',
  ProjectStatus.complete => 'Complete',
};

Color _statusColor(ProjectStatus status) => switch (status) {
  ProjectStatus.planning => BluShift.purple,
  ProjectStatus.active => BluShift.blue,
  ProjectStatus.complete => BluShift.green,
};

class _ProjectBoardTile extends StatelessWidget {
  const _ProjectBoardTile({
    required this.project,
    required this.rollup,
    required this.onTap,
    this.onArchive,
    this.onDelete,
  });

  final Project project;
  final ProjectRollup? rollup;
  final VoidCallback onTap;
  final ValueChanged<Project>? onArchive;
  final ValueChanged<Project>? onDelete;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(project.status);
    final progress = rollup?.progress ?? project.progress;
    final unresolved = rollup?.unresolvedChangeCount ?? project.unresolvedChanges;
    final blocked = rollup?.blockedCount ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            switch (project.status) {
              ProjectStatus.planning => Icons.edit_calendar_outlined,
              ProjectStatus.active => Icons.calendar_month_outlined,
              ProjectStatus.complete => Icons.check_circle_outline,
            },
            color: color,
            size: 19,
          ),
        ),
        title: Text(
          project.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${project.client} · $progress% complete'
          '${project.targetEndDate == null ? '' : ' · target ${formatDate(project.targetEndDate!)}'}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (blocked > 0) ...[
              _Pill(label: '$blocked blocked', color: BluShift.red),
              const SizedBox(width: 6),
            ] else if (project.isLate) ...[
              const _Pill(label: 'Past target', color: BluShift.amber),
              const SizedBox(width: 6),
            ] else if (unresolved > 0) ...[
              _Pill(
                label: '$unresolved unresolved',
                color: BluShift.amber,
              ),
              const SizedBox(width: 6),
            ],
            _Pill(label: _statusLabel(project.status), color: color),
            const SizedBox(width: 6),
            if (onArchive != null || onDelete != null)
              PopupMenuButton<String>(
                key: Key('project-actions-${project.id}'),
                tooltip: 'Project actions',
                onSelected: (value) {
                  if (value == 'archive') onArchive?.call(project);
                  if (value == 'delete') onDelete?.call(project);
                },
                itemBuilder: (context) => [
                  if (onArchive != null)
                    const PopupMenuItem(
                      value: 'archive',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.archive_outlined),
                        title: Text('Archive'),
                      ),
                    ),
                  if (onDelete != null)
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.delete_outline, color: BluShift.red),
                        title: Text('Delete…'),
                      ),
                    ),
                ],
              )
            else
              const Icon(Icons.chevron_right, color: BluShift.muted),
          ],
        ),
      ),
    );
  }
}

/// Archived projects: kept out of the active portfolio but restorable, or
/// permanently deletable, from here.
class _ArchivedSection extends StatelessWidget {
  const _ArchivedSection({
    required this.projects,
    required this.onOpenProject,
    required this.onRestoreProject,
    required this.onDeleteProject,
  });

  final List<Project> projects;
  final ValueChanged<Project> onOpenProject;
  final ValueChanged<Project>? onRestoreProject;
  final ValueChanged<Project>? onDeleteProject;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ARCHIVED', style: BluShift.sectionLabel),
        const SizedBox(height: 10),
        for (final project in projects)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              onTap: () => onOpenProject(project),
              leading: const Icon(
                Icons.inventory_2_outlined,
                color: BluShift.muted,
              ),
              title: Text(
                project.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(project.client),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onRestoreProject != null)
                    IconButton(
                      key: Key('restore-project-${project.id}'),
                      tooltip: 'Restore',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.unarchive_outlined),
                      onPressed: () => onRestoreProject!(project),
                    ),
                  if (onDeleteProject != null)
                    IconButton(
                      key: Key('delete-archived-${project.id}'),
                      tooltip: 'Delete permanently',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: BluShift.red,
                      ),
                      onPressed: () => onDeleteProject!(project),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ProgressBar {
  const _ProgressBar({required this.label, required this.value});
  final String label;
  final double value;
}

class _StatTiles extends StatelessWidget {
  const _StatTiles({
    required this.total,
    required this.active,
    required this.avgProgress,
    required this.marginPct,
  });

  final int total;
  final int active;
  final int avgProgress;
  final double? marginPct;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth > 720 ? 4 : 2;
        return GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 104,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          children: [
            _tile('Total projects', '$total', Icons.folder_copy_outlined, BluShift.blue),
            _tile('Active delivery', '$active', Icons.rocket_launch_outlined, BluShift.green),
            _tile('Avg. progress', '$avgProgress%', Icons.donut_large, BluShift.purple),
            _tile(
              'Portfolio margin',
              marginPct == null ? '—' : '${(marginPct! * 100).round()}%',
              Icons.savings_outlined,
              BluShift.amber,
            ),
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
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: BluShift.mono.copyWith(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: BluShift.navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressChartCard extends StatelessWidget {
  const _ProgressChartCard({required this.bars});

  final List<_ProgressBar> bars;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('AVERAGE PROGRESS', style: BluShift.sectionLabel),
            const SizedBox(height: 4),
            Text(
              'Percent complete by project',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 200,
              child: bars.isEmpty
                  ? const Center(
                      child: Text(
                        'No active projects',
                        style: TextStyle(color: BluShift.muted),
                      ),
                    )
                  : BarChart(
                      BarChartData(
                        maxY: 100,
                        alignment: BarChartAlignment.spaceAround,
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: 25,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: BluShift.borderSoft,
                            strokeWidth: 1,
                          ),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 30,
                              interval: 25,
                              getTitlesWidget: (value, meta) => Text(
                                '${value.toInt()}',
                                style: const TextStyle(
                                  color: BluShift.muted,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 34,
                              getTitlesWidget: (value, meta) {
                                final i = value.toInt();
                                if (i < 0 || i >= bars.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    bars[i].label,
                                    style: const TextStyle(
                                      color: BluShift.body,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          for (var i = 0; i < bars.length; i++)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: bars[i].value,
                                  color: BluShift.blue,
                                  width: 20,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                  backDrawRodData: BackgroundBarChartRodData(
                                    show: true,
                                    toY: 100,
                                    color: BluShift.lightBlue,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarginCard extends StatelessWidget {
  const _MarginCard({
    required this.sale,
    required this.cost,
    required this.margin,
    required this.marginPct,
    this.scheduleErrorCount = 0,
  });

  final double sale;
  final double cost;
  final double margin;
  final double? marginPct;

  /// How many projects were left out of these totals because their schedule
  /// wouldn't calculate. Surfaced so the margin is never silently understated.
  final int scheduleErrorCount;

  @override
  Widget build(BuildContext context) {
    final costShare = sale <= 0 ? 0.0 : (cost / sale).clamp(0, 1).toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('PORTFOLIO MARGIN', style: BluShift.sectionLabel),
            const SizedBox(height: 4),
            Text(
              'Sale vs cost',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      startDegreeOffset: -90,
                      sectionsSpace: 2,
                      centerSpaceRadius: 46,
                      sections: [
                        PieChartSectionData(
                          value: costShare,
                          color: BluShift.navyMid,
                          radius: 18,
                          showTitle: false,
                        ),
                        PieChartSectionData(
                          value: (1 - costShare),
                          color: BluShift.green,
                          radius: 18,
                          showTitle: false,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        marginPct == null
                            ? '—'
                            : '${(marginPct! * 100).round()}%',
                        style: BluShift.mono.copyWith(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: BluShift.navy,
                        ),
                      ),
                      const Text(
                        'margin',
                        style: TextStyle(color: BluShift.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _legendRow('Sale', formatMoney(sale), BluShift.blue),
            _legendRow('Cost', formatMoney(cost), BluShift.navyMid),
            _legendRow('Margin', formatMoney(margin), BluShift.green),
            if (scheduleErrorCount > 0) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 15,
                    color: BluShift.amber,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$scheduleErrorCount project${scheduleErrorCount == 1 ? '' : 's'} '
                      'excluded — schedule error',
                      style: const TextStyle(
                        color: BluShift.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _legendRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: const TextStyle(color: BluShift.body)),
          ),
          Text(
            value,
            style: BluShift.mono.copyWith(fontSize: 13, color: BluShift.ink),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

