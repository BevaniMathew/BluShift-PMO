import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/framework/domain/delivery_framework.dart';
import 'package:project_planner/features/projects/domain/project.dart';

class ProjectOverviewView extends StatelessWidget {
  const ProjectOverviewView({
    super.key,
    required this.project,
    required this.taskCount,
    required this.onOpenPlan,
    required this.onOpenFramework,
    required this.onOpenDelivery,
  });

  final Project project;
  final int taskCount;
  final VoidCallback onOpenPlan;
  final VoidCallback onOpenFramework;
  final VoidCallback onOpenDelivery;

  @override
  Widget build(BuildContext context) {
    final planning = project.status == ProjectStatus.planning;
    return ListView(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 20,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  planning ? 'Set up the project' : 'Project overview',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 5),
                Text(
                  planning
                      ? 'Complete the essentials, build the plan, then baseline it.'
                      : 'Keep delivery, health and stage-gate evidence together.',
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: planning ? onOpenPlan : onOpenFramework,
              icon: Icon(
                planning ? Icons.view_timeline_outlined : Icons.fact_check,
              ),
              label: Text(
                planning ? 'Build baseline plan' : 'Review current gate',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width > 900 ? 4 : 2,
          childAspectRatio: 2.4,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _MetricCard(
              label: 'Project health',
              value: planning ? 'Planning' : 'On track',
              icon: planning ? Icons.pending_outlined : Icons.check_circle,
              color: planning ? BluShift.purple : BluShift.green,
            ),
            _MetricCard(
              label: 'Overall progress',
              value: '${project.progress}%',
              icon: Icons.donut_large,
              color: BluShift.blue,
            ),
            _MetricCard(
              label: 'Plan tasks',
              value: '$taskCount',
              icon: Icons.task_alt,
              color: BluShift.navy,
            ),
            const _MetricCard(
              label: 'Current gate',
              value: 'Gate 1',
              icon: Icons.flag_outlined,
              color: BluShift.amber,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Guided workflow',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                _WorkflowStep(
                  number: 1,
                  title: 'Project details & stakeholders',
                  subtitle:
                      'Core details captured. Stakeholder register is ready in project files.',
                  status: 'Complete',
                  complete: true,
                ),
                _WorkflowStep(
                  number: 2,
                  title: 'Baseline project plan',
                  subtitle: taskCount == 0
                      ? 'Add tasks, dependencies, owners and dates.'
                      : '$taskCount tasks ready for review and baseline.',
                  status: planning ? 'In progress' : 'Complete',
                  complete: !planning,
                  onTap: onOpenPlan,
                ),
                _WorkflowStep(
                  number: 3,
                  title: 'Manage delivery',
                  subtitle:
                      'Assign task cards and keep progress, health and conversations current.',
                  status: planning ? 'Locked' : 'Available',
                  complete: false,
                  onTap: planning ? null : onOpenDelivery,
                ),
                _WorkflowStep(
                  number: 4,
                  title: 'Stage gates & assurance',
                  subtitle:
                      '${deliveryFramework.length} gates with deliverables, internal and client checklists.',
                  status: 'Ready',
                  complete: false,
                  onTap: onOpenFramework,
                  last: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.folder_copy_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Project files',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const Chip(label: Text('Storage connection next')),
                  ],
                ),
                const SizedBox(height: 16),
                const Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _FolderChip(label: '01 Initiation'),
                    _FolderChip(label: '02 Analysis & Design'),
                    _FolderChip(label: '03 Build'),
                    _FolderChip(label: '04 Testing'),
                    _FolderChip(label: '05 Deployment'),
                    _FolderChip(label: '06 Support & Closure'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.1),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BluShift.sectionLabel,
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: BluShift.mono.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: BluShift.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkflowStep extends StatelessWidget {
  const _WorkflowStep({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.complete,
    this.onTap,
    this.last = false,
  });

  final int number;
  final String title;
  final String subtitle;
  final String status;
  final bool complete;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: complete
                  ? BluShift.green
                  : BluShift.lightBlue,
              foregroundColor: complete ? Colors.white : BluShift.navy,
              child: complete
                  ? const Icon(Icons.check, size: 18)
                  : Text('$number'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitle),
                  if (!last) const Divider(height: 24),
                ],
              ),
            ),
            Chip(label: Text(status)),
          ],
        ),
      ),
    );
  }
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: const Icon(Icons.folder_outlined, size: 18),
      label: Text(label),
    );
  }
}
