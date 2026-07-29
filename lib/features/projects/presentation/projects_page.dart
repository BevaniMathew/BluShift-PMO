import 'package:flutter/material.dart';
import 'package:project_planner/features/framework/domain/delivery_framework.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/projects/presentation/create_project_dialog.dart';
import 'package:project_planner/features/timeline/presentation/timeline_page.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({
    super.key,
    required this.repository,
    required this.planRepository,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  ProjectStatus? _filter;

  Future<void> _createProject() async {
    final project = await showDialog<Project>(
      context: context,
      builder: (context) => CreateProjectDialog(repository: widget.repository),
    );
    if (project == null || !mounted) return;
    for (final stage in deliveryFramework) {
      widget.planRepository.addPhase(
        projectId: project.id,
        name: '${stage.number}. ${stage.name}',
      );
    }
    setState(() {});
    await _openProject(project);
  }

  Future<void> _openProject(Project project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TimelinePage(
          project: project,
          projectRepository: widget.repository,
          repository: widget.planRepository,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final allProjects = widget.repository.getProjects();
    final projects = allProjects
        .where((project) => _filter == null || project.status == _filter)
        .toList();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ProjectsHeader(onCreate: _createProject),
                  const SizedBox(height: 22),
                  _PortfolioSummary(projects: allProjects),
                  const SizedBox(height: 22),
                  _ProjectFilters(
                    selected: _filter,
                    onSelected: (value) => setState(() => _filter = value),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: projects.isEmpty
                        ? const _EmptyProjects()
                        : ListView.separated(
                            itemCount: projects.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final project = projects[index];
                              return _ProjectCard(
                                project: project,
                                onTap: () => _openProject(project),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectsHeader extends StatelessWidget {
  const _ProjectsHeader({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 20,
      runSpacing: 16,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Delivery portfolio',
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 6),
            Text(
              'One framework, a clear view of health, and fewer delivery surprises.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
        FilledButton.icon(
          key: const Key('create-project-button'),
          onPressed: onCreate,
          icon: const Icon(Icons.add, size: 19),
          label: const Text('Create project'),
        ),
      ],
    );
  }
}

class _PortfolioSummary extends StatelessWidget {
  const _PortfolioSummary({required this.projects});

  final List<Project> projects;

  @override
  Widget build(BuildContext context) {
    final active = projects
        .where((project) => project.status == ProjectStatus.active)
        .length;
    final atRisk = projects
        .where((project) => project.isLate || project.unresolvedChanges > 0)
        .length;
    final average = projects.isEmpty
        ? 0
        : projects.fold<int>(0, (sum, project) => sum + project.progress) ~/
              projects.length;
    return GridView.count(
      crossAxisCount: MediaQuery.sizeOf(context).width > 760 ? 4 : 2,
      childAspectRatio: 1.55,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _PortfolioMetric(
          label: 'Total projects',
          value: '${projects.length}',
          icon: Icons.folder_copy_outlined,
          color: const Color(0xFF246BFD),
        ),
        _PortfolioMetric(
          label: 'Active delivery',
          value: '$active',
          icon: Icons.rocket_launch_outlined,
          color: const Color(0xFF21875A),
        ),
        _PortfolioMetric(
          label: 'Need attention',
          value: '$atRisk',
          icon: Icons.warning_amber_rounded,
          color: const Color(0xFFE67E22),
        ),
        _PortfolioMetric(
          label: 'Avg. progress',
          value: '$average%',
          icon: Icons.donut_large,
          color: const Color(0xFF8064E8),
        ),
      ],
    );
  }
}

class _PortfolioMetric extends StatelessWidget {
  const _PortfolioMetric({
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  Text(value, style: Theme.of(context).textTheme.titleLarge),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectFilters extends StatelessWidget {
  const _ProjectFilters({required this.selected, required this.onSelected});

  final ProjectStatus? selected;
  final ValueChanged<ProjectStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: const Text('All'),
          selected: selected == null,
          onSelected: (_) => onSelected(null),
        ),
        for (final status in ProjectStatus.values)
          ChoiceChip(
            label: Text(statusLabel(status)),
            selected: selected == status,
            onSelected: (_) => onSelected(status),
          ),
      ],
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap});

  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              _StatusIcon(status: project.status),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            project.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _StatusBadge(status: project.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 24,
                      runSpacing: 6,
                      children: [
                        _Meta(
                          label: 'Target',
                          value: project.targetEndDate == null
                              ? 'Not set'
                              : formatDate(project.targetEndDate!),
                        ),
                        _Meta(
                          label: 'Planned',
                          value: project.plannedEndDate == null
                              ? 'Not set'
                              : formatDate(project.plannedEndDate!),
                        ),
                        _Meta(label: 'Progress', value: '${project.progress}%'),
                      ],
                    ),
                  ],
                ),
              ),
              if (project.isLate)
                const _AttentionBadge(label: 'Past target')
              else if (project.unresolvedChanges > 0)
                _AttentionBadge(
                  label: '${project.unresolvedChanges} unresolved',
                ),
              const SizedBox(width: 12),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.status});

  final ProjectStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ProjectStatus.planning => const Color(0xFF8064E8),
      ProjectStatus.active => const Color(0xFF246BFD),
      ProjectStatus.complete => const Color(0xFF21875A),
    };
    final icon = switch (status) {
      ProjectStatus.planning => Icons.edit_calendar_outlined,
      ProjectStatus.active => Icons.calendar_month_outlined,
      ProjectStatus.complete => Icons.check_circle_outline,
    };
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final ProjectStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F3F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        statusLabel(status),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$label  '),
          TextSpan(
            text: value,
            style: const TextStyle(
              color: Color(0xFF162033),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttentionBadge extends StatelessWidget {
  const _AttentionBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2E8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFA64B00),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('No projects in this view.'));
  }
}

String statusLabel(ProjectStatus status) => switch (status) {
  ProjectStatus.planning => 'Planning',
  ProjectStatus.active => 'Active',
  ProjectStatus.complete => 'Complete',
};
