import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/shell/app_sidebar.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/dashboard/dashboard_view.dart';
import 'package:project_planner/features/framework/data/recipe_repository.dart';
import 'package:project_planner/features/framework/presentation/admin_recipes_view.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/people/people_view.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/projects/presentation/project_setup_page.dart';
import 'package:project_planner/features/timeline/presentation/timeline_page.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({
    super.key,
    required this.repository,
    required this.planRepository,
    required this.peopleRepository,
    required this.recipeRepository,
    required this.currentPerson,
    required this.onSwitchPerson,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final RecipeRepository recipeRepository;
  final Person currentPerson;
  final ValueChanged<String> onSwitchPerson;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  ProjectStatus? _filter;
  String _section = 'dashboard';

  Future<void> _createProject() async {
    final project = await Navigator.of(context).push<Project>(
      MaterialPageRoute<Project>(
        builder: (context) => ProjectSetupPage(
          repository: widget.repository,
          planRepository: widget.planRepository,
          peopleRepository: widget.peopleRepository,
          recipeRepository: widget.recipeRepository,
        ),
      ),
    );
    if (project == null || !mounted) return;
    setState(() {});
    await _openProject(project);
  }

  List<Widget> _projectRows(List<Project> filtered, List<Project> all) {
    final byId = {for (final p in all) p.id: p};
    final rendered = <String>{};
    final widgets = <Widget>[];
    void addCard(Project p, {bool indent = false, String? parentName}) {
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 12));
      widgets.add(
        _ProjectCard(
          project: p,
          indent: indent,
          parentName: parentName,
          onTap: () => _openProject(p),
        ),
      );
      rendered.add(p.id);
    }

    for (final p in filtered.where((e) => e.parentProjectId == null)) {
      addCard(p);
      for (final child in filtered.where((c) => c.parentProjectId == p.id)) {
        addCard(child, indent: true, parentName: p.name);
      }
    }
    for (final child in filtered.where(
      (c) => c.parentProjectId != null && !rendered.contains(c.id),
    )) {
      addCard(
        child,
        indent: true,
        parentName: byId[child.parentProjectId]?.name,
      );
    }
    return widgets;
  }

  Future<void> _openProject(Project project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TimelinePage(
          project: project,
          projectRepository: widget.repository,
          repository: widget.planRepository,
          peopleRepository: widget.peopleRepository,
          currentPersonName: widget.currentPerson.name,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          AppSidebar(
            items: const [
              SidebarItem(
                id: 'dashboard',
                label: 'Dashboard',
                icon: Icons.space_dashboard_outlined,
              ),
              SidebarItem(
                id: 'projects',
                label: 'Projects',
                icon: Icons.folder_copy_outlined,
              ),
              SidebarItem(
                id: 'people',
                label: 'People',
                icon: Icons.groups_outlined,
              ),
              SidebarItem(
                id: 'admin',
                label: 'Project recipes',
                icon: Icons.tune,
              ),
            ],
            selectedId: _section,
            onSelect: (id) => setState(() => _section = id),
            viewAsPeople: widget.peopleRepository.getPeople(),
            currentPerson: widget.currentPerson,
            onSwitchPerson: widget.onSwitchPerson,
          ),
          Expanded(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
                    child: _content(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    switch (_section) {
      case 'people':
        return PeopleView(
          peopleRepository: widget.peopleRepository,
          canEdit: widget.currentPerson.isAdmin,
        );
      case 'admin':
        return AdminRecipesView(recipeRepository: widget.recipeRepository);
      case 'projects':
        return _projectsList();
      default:
        return DashboardView(
          repository: widget.repository,
          planRepository: widget.planRepository,
          peopleRepository: widget.peopleRepository,
          onOpenProject: _openProject,
        );
    }
  }

  Widget _projectsList() {
    final allProjects = widget.repository.getProjects();
    final projects = allProjects
        .where((project) => _filter == null || project.status == _filter)
        .toList();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProjectsHeader(onCreate: _createProject),
          const SizedBox(height: 22),
          _ProjectFilters(
            selected: _filter,
            onSelected: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 18),
          if (projects.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: _EmptyProjects(),
            )
          else
            ..._projectRows(projects, allProjects),
        ],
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
            Text('BLUSHIFT DELIVERY', style: BluShift.sectionLabel),
            const SizedBox(height: 8),
            Text('Projects', style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 6),
            Text(
              'Every engagement, grouped and filterable.',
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
  const _ProjectCard({
    required this.project,
    required this.onTap,
    this.indent = false,
    this.parentName,
  });

  final Project project;
  final VoidCallback onTap;
  final bool indent;
  final String? parentName;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent ? 32 : 0),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (parentName != null) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.subdirectory_arrow_right,
                        size: 15,
                        color: BluShift.blue,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Enhancement of $parentName',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            color: BluShift.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                    if (project.isLate) ...[
                      const SizedBox(height: 12),
                      const _AttentionBadge(label: 'Past target'),
                    ] else if (project.unresolvedChanges > 0) ...[
                      const SizedBox(height: 12),
                      _AttentionBadge(
                        label: '${project.unresolvedChanges} unresolved',
                      ),
                    ],
                  ],
                ),
              ),
                    const SizedBox(width: 12),
                    const Icon(Icons.chevron_right),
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

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.status});

  final ProjectStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    final icon = switch (status) {
      ProjectStatus.planning => Icons.edit_calendar_outlined,
      ProjectStatus.active => Icons.calendar_month_outlined,
      ProjectStatus.complete => Icons.check_circle_outline,
    };
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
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
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        statusLabel(status).toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label.toUpperCase(), style: BluShift.sectionLabel),
        const SizedBox(height: 3),
        Text(
          value,
          style: BluShift.mono.copyWith(fontSize: 13.5, color: BluShift.ink),
        ),
      ],
    );
  }
}

class _AttentionBadge extends StatelessWidget {
  const _AttentionBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: BluShift.amberBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BluShift.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 15, color: BluShift.amber),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: BluShift.amber,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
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

Color _statusColor(ProjectStatus status) => switch (status) {
  ProjectStatus.planning => BluShift.purple,
  ProjectStatus.active => BluShift.blue,
  ProjectStatus.complete => BluShift.green,
};
