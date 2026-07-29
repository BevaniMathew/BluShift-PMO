import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/commercials/margin.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// Per-project commercials: sale vs derived cost, margin (baseline vs
/// projected), and a cost burn-down that moves as the schedule changes.
class CommercialsView extends StatelessWidget {
  const CommercialsView({
    super.key,
    required this.project,
    required this.allocations,
    required this.schedule,
    required this.people,
  });

  final Project project;
  final List<TaskAllocation> allocations;
  final ScheduleResult schedule;
  final PeopleRepository people;

  static const _calendar = WorkingDayCalendar();

  @override
  Widget build(BuildContext context) {
    final m = marginFor(
      project: project,
      allocations: allocations,
      schedule: schedule,
      people: people,
    );
    final hasSale = (project.salePrice ?? 0) > 0;
    final baselineMargin = project.baselineMargin;
    final variance = baselineMargin == null ? null : m.margin - baselineMargin;

    return ListView(
      children: [
        Text('COMMERCIALS', style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Text('Margin & burn-down', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Cost is derived from allocated hours × each person’s cost rate.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        if (!hasSale)
          const _Note(
            'No sale price set. Add one in project setup to see margin.',
          ),
        _Tiles(margin: m, baselineMargin: baselineMargin, variance: variance),
        const SizedBox(height: 20),
        _BurnDownCard(
          points: _weeklyCumulativeCost(),
          sale: project.salePrice ?? 0,
        ),
        const SizedBox(height: 16),
        _MarginTrendCard(trend: project.marginTrend),
      ],
    );
  }

  List<double> _weeklyCumulativeCost() {
    // Effective range per allocation.
    DateTime? projectStart;
    DateTime? projectEnd;
    final ranges = <(DateTime, DateTime, double)>[];
    for (final a in allocations) {
      final start = a.inheritsTaskDates
          ? schedule.tasks[a.taskId]?.start
          : a.startDate;
      final end = a.inheritsTaskDates
          ? schedule.tasks[a.taskId]?.end
          : a.endDate;
      if (start == null || end == null || end.isBefore(start)) continue;
      final rate = people.byName(a.person)?.costRate ?? 0;
      ranges.add((start, end, a.hoursPerDay * rate));
      projectStart = projectStart == null || start.isBefore(projectStart)
          ? start
          : projectStart;
      projectEnd = projectEnd == null || end.isAfter(projectEnd)
          ? end
          : projectEnd;
    }
    final firstStart = projectStart;
    final lastEnd = projectEnd;
    if (firstStart == null || lastEnd == null) return const [];

    // Monday of the first week.
    var weekStart = _calendar.normalize(firstStart);
    weekStart = weekStart.subtract(Duration(days: weekStart.weekday - 1));
    final weekCount =
        (lastEnd.difference(weekStart).inDays / 7).floor() + 1;
    final weekly = List<double>.filled(weekCount, 0);

    for (final (start, end, dailyCost) in ranges) {
      var cursor = _calendar.normalize(start);
      final last = _calendar.normalize(end);
      while (!cursor.isAfter(last)) {
        if (_calendar.isWorkingDay(cursor)) {
          final index = (cursor.difference(weekStart).inDays / 7).floor();
          if (index >= 0 && index < weekCount) weekly[index] += dailyCost;
        }
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    final cumulative = <double>[];
    var running = 0.0;
    for (final w in weekly) {
      running += w;
      cumulative.add(running);
    }
    return cumulative;
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.margin,
    required this.baselineMargin,
    required this.variance,
  });

  final Margin margin;
  final double? baselineMargin;
  final double? variance;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth > 720 ? 4 : 2;
        final marginColor = margin.margin >= 0 ? BluShift.green : BluShift.red;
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
            _tile('Sale price', formatMoney(margin.sale), null, BluShift.blue),
            _tile('Projected cost', formatMoney(margin.cost),
                '${margin.hours.round()} h', BluShift.navyMid),
            _tile(
              'Projected margin',
              formatMoney(margin.margin),
              margin.marginPct == null
                  ? null
                  : '${(margin.marginPct! * 100).round()}%',
              marginColor,
            ),
            _tile(
              'Baseline margin',
              baselineMargin == null ? '—' : formatMoney(baselineMargin!),
              variance == null
                  ? 'at Fix Plan'
                  : '${variance! >= 0 ? '+' : ''}${formatMoney(variance!)} vs now',
              BluShift.purple,
            ),
          ],
        );
      },
    );
  }

  Widget _tile(String label, String value, String? sub, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label.toUpperCase(), style: BluShift.sectionLabel),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: BluShift.mono.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            Text(
              sub ?? '',
              style: const TextStyle(color: BluShift.muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _BurnDownCard extends StatelessWidget {
  const _BurnDownCard({required this.points, required this.sale});

  final List<double> points;
  final double sale;

  @override
  Widget build(BuildContext context) {
    final maxCost = points.isEmpty ? 0.0 : points.last;
    final maxY = [maxCost, sale].reduce((a, b) => a > b ? a : b) * 1.15;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('COST BURN-DOWN', style: BluShift.sectionLabel),
            const SizedBox(height: 4),
            Text(
              'Cumulative projected cost by week vs sale price',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 220,
              child: points.length < 2
                  ? const Center(
                      child: Text(
                        'Allocate people to tasks to see the burn-down.',
                        style: TextStyle(color: BluShift.muted),
                      ),
                    )
                  : LineChart(
                      LineChartData(
                        minY: 0,
                        maxY: maxY <= 0 ? 1 : maxY,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: BluShift.borderSoft,
                            strokeWidth: 1,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 26,
                              interval: 1,
                              getTitlesWidget: (value, meta) {
                                final i = value.toInt();
                                if (i < 0 || i >= points.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'W${i + 1}',
                                    style: const TextStyle(
                                      color: BluShift.muted,
                                      fontSize: 10,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineBarsData: [
                          // Sale reference line
                          if (sale > 0)
                            LineChartBarData(
                              spots: [
                                FlSpot(0, sale),
                                FlSpot((points.length - 1).toDouble(), sale),
                              ],
                              color: BluShift.green,
                              barWidth: 2,
                              dotData: const FlDotData(show: false),
                              dashArray: [6, 4],
                            ),
                          // Cost burn-down
                          LineChartBarData(
                            spots: [
                              for (var i = 0; i < points.length; i++)
                                FlSpot(i.toDouble(), points[i]),
                            ],
                            color: BluShift.blue,
                            barWidth: 3,
                            isCurved: true,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              color: BluShift.blue.withValues(alpha: 0.10),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _legend('Projected cost', BluShift.blue),
                const SizedBox(width: 16),
                _legend('Sale price', BluShift.green),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(String label, Color color) {
    return Row(
      children: [
        Container(width: 12, height: 3, color: color),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: BluShift.body, fontSize: 12)),
      ],
    );
  }
}

class _MarginTrendCard extends StatelessWidget {
  const _MarginTrendCard({required this.trend});

  final List<MarginSnapshot> trend;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('MARGIN TREND', style: BluShift.sectionLabel),
            const SizedBox(height: 4),
            Text(
              'Projected margin at each plan change',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 160,
              child: trend.length < 2
                  ? const Center(
                      child: Text(
                        'Trend appears after the baseline and a plan change.',
                        style: TextStyle(color: BluShift.muted),
                      ),
                    )
                  : LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: BluShift.borderSoft,
                            strokeWidth: 1,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (var i = 0; i < trend.length; i++)
                                FlSpot(i.toDouble(), trend[i].margin),
                            ],
                            color: BluShift.purple,
                            barWidth: 3,
                            isCurved: true,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(
                              show: true,
                              color: BluShift.purple.withValues(alpha: 0.10),
                            ),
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

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: BluShift.amberBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BluShift.amber.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: BluShift.amber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(color: BluShift.amber)),
          ),
        ],
      ),
    );
  }
}
