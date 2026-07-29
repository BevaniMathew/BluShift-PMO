import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/commercials/margin.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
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
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final ValueChanged<Project> onOpenProject;

  static const _calendar = WorkingDayCalendar();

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
    final projects = repository.getProjects();
    final active = projects
        .where((p) => p.status == ProjectStatus.active)
        .toList();
    final today = _calendar.normalize(DateTime.now());

    var totalSale = 0.0;
    var totalCost = 0.0;
    final progressBars = <_ProgressBar>[];
    final attention = <_AttentionRow>[];

    for (final project in projects) {
      final schedule = _scheduleFor(project.id);
      final margin = _marginOf(project, schedule);
      totalSale += margin.sale;
      totalCost += margin.cost;
      if (project.status != ProjectStatus.complete) {
        progressBars.add(
          _ProgressBar(
            label: project.code ?? project.name.split(' ').first,
            value: project.progress.toDouble(),
          ),
        );
      }
      // Cross-project attention
      final tasks = planRepository.getTasks(project.id);
      final parentIds = tasks
          .map((t) => t.parentTaskId)
          .whereType<String>()
          .toSet();
      for (final t in tasks) {
        if (t.awaitingDecision) {
          attention.add(_AttentionRow(project, t.name, _Kind.pending));
        }
      }
      for (final t in tasks.where(
        (t) =>
            !parentIds.contains(t.id) &&
            !t.isMilestone &&
            t.executionStatus != TaskExecutionStatus.done,
      )) {
        if (t.health == TaskHealth.blocked) {
          attention.add(_AttentionRow(project, t.name, _Kind.blocked));
        } else if (t.health == TaskHealth.atRisk) {
          attention.add(_AttentionRow(project, t.name, _Kind.atRisk));
        } else {
          final end = schedule?.tasks[t.id]?.end;
          if (end != null && end.isBefore(today)) {
            attention.add(_AttentionRow(project, t.name, _Kind.overdue));
          }
        }
      }
    }

    final avgProgress = active.isEmpty
        ? 0
        : (active.fold<int>(0, (s, p) => s + p.progress) / active.length)
              .round();
    final totalMargin = totalSale - totalCost;
    final marginPct = totalSale <= 0 ? null : totalMargin / totalSale;

    return ListView(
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
        const SizedBox(height: 24),
        Text('NEEDS ATTENTION', style: BluShift.sectionLabel),
        const SizedBox(height: 10),
        if (attention.isEmpty)
          const _AllClear()
        else
          for (final row in attention)
            _AttentionTile(row: row, onTap: () => onOpenProject(row.project)),
        const SizedBox(height: 20),
        Text('ACTIVE DELIVERY', style: BluShift.sectionLabel),
        const SizedBox(height: 10),
        for (final project in active)
          _ActiveTile(
            project: project,
            margin: _marginOf(project, _scheduleFor(project.id)),
            onTap: () => onOpenProject(project),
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

enum _Kind { pending, blocked, atRisk, overdue }

class _AttentionRow {
  const _AttentionRow(this.project, this.taskName, this.kind);
  final Project project;
  final String taskName;
  final _Kind kind;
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
            mainAxisExtent: 94,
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
  });

  final double sale;
  final double cost;
  final double margin;
  final double? marginPct;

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

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({required this.row, required this.onTap});

  final _AttentionRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (row.kind) {
      _Kind.pending => ('Decision', BluShift.purple, Icons.gavel_outlined),
      _Kind.blocked => ('Blocked', BluShift.red, Icons.block),
      _Kind.atRisk => ('At risk', BluShift.amber, Icons.error_outline),
      _Kind.overdue => ('Overdue', BluShift.amber, Icons.schedule),
    };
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
          child: Icon(icon, color: color, size: 19),
        ),
        title: Text(
          row.taskName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(row.project.name),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Pill(label: label, color: color),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: BluShift.muted),
          ],
        ),
      ),
    );
  }
}

class _ActiveTile extends StatelessWidget {
  const _ActiveTile({
    required this.project,
    required this.margin,
    required this.onTap,
  });

  final Project project;
  final Margin margin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: BluShift.blue.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.rocket_launch_outlined, color: BluShift.blue, size: 19),
        ),
        title: Text(
          project.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${project.client} · ${project.progress}% complete'
          '${margin.marginPct == null ? '' : ' · ${(margin.marginPct! * 100).round()}% margin'}',
        ),
        trailing: const Icon(Icons.chevron_right, color: BluShift.muted),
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

class _AllClear extends StatelessWidget {
  const _AllClear();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(Icons.check_circle_outline, size: 32, color: BluShift.green),
            const SizedBox(height: 8),
            Text('All clear', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'Nothing needs attention across the portfolio.',
              style: TextStyle(color: BluShift.muted),
            ),
          ],
        ),
      ),
    );
  }
}
