import 'package:flutter/material.dart';
import 'package:project_planner/core/shell/app_sidebar.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/dashboard/dashboard_view.dart';
import 'package:project_planner/features/recipe/data/recipe_repository.dart';
import 'package:project_planner/features/recipe/presentation/admin_recipes_view.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';
import 'package:project_planner/features/timeline/presentation/admin_task_templates_view.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/people/people_view.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/projects/presentation/action_items_view.dart';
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
    required this.taskTemplateRepository,
    required this.currentPerson,
    required this.onSwitchPerson,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final RecipeRepository recipeRepository;
  final TaskTemplateRepository taskTemplateRepository;
  final Person currentPerson;
  final ValueChanged<String> onSwitchPerson;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  String _section = 'dashboard';

  Future<void> _createProject() async {
    final project = await Navigator.of(context).push<Project>(
      MaterialPageRoute<Project>(
        builder: (context) => ProjectSetupPage(
          repository: widget.repository,
          planRepository: widget.planRepository,
          peopleRepository: widget.peopleRepository,
          recipeRepository: widget.recipeRepository,
          currentUserName: widget.currentPerson.name,
        ),
      ),
    );
    if (project == null || !mounted) return;
    setState(() {});
    await _openProject(project);
  }

  void _setArchived(Project project, bool archived) {
    widget.repository.saveProject(project.copyWith(archived: archived));
    setState(() {});
  }

  Future<void> _deleteProject(Project project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: BluShift.red),
        title: const Text('Delete project permanently?'),
        content: SizedBox(
          width: 440,
          child: Text(
            '“${project.name}” and all its tasks, allocations, schedule changes '
            'and history will be permanently removed. This cannot be undone.\n\n'
            'To keep the history but hide the project, archive it instead.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BluShift.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.planRepository.deleteProjectData(project.id);
    widget.repository.deleteProject(project.id);
    setState(() {});
  }

  Future<void> _openProject(Project project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TimelinePage(
          project: project,
          projectRepository: widget.repository,
          repository: widget.planRepository,
          peopleRepository: widget.peopleRepository,
          taskTemplateRepository: widget.taskTemplateRepository,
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
            items: [
              const SidebarItem(
                id: 'dashboard',
                label: 'Dashboard',
                icon: Icons.space_dashboard_outlined,
              ),
              const SidebarItem(
                id: 'projects',
                label: 'Action Items',
                icon: Icons.view_kanban_outlined,
              ),
              const SidebarItem(
                id: 'people',
                label: 'People',
                icon: Icons.groups_outlined,
              ),
              // Project recipes are admin-only; PMs never see or edit them.
              if (widget.currentPerson.isAdmin)
                const SidebarItem(
                  id: 'admin',
                  label: 'Project recipes',
                  icon: Icons.tune,
                ),
              if (widget.currentPerson.isAdmin)
                const SidebarItem(
                  id: 'templates',
                  label: 'Task templates',
                  icon: Icons.dashboard_customize_outlined,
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

  Widget _actionItems() => ActionItemsView(
    projectRepository: widget.repository,
    planRepository: widget.planRepository,
    onOpenProject: _openProject,
    onCreateProject: _createProject,
    currentPersonName: widget.currentPerson.name,
  );

  Widget _content() {
    switch (_section) {
      case 'people':
        return PeopleView(
          peopleRepository: widget.peopleRepository,
          canEdit: widget.currentPerson.isAdmin,
          // PMs can edit the rates their margins depend on (not roles), so the
          // "no cost rate" warning is no longer a dead-end.
          canEditRates: widget.currentPerson.isManager,
        );
      case 'admin':
        if (widget.currentPerson.isAdmin) {
          return AdminRecipesView(recipeRepository: widget.recipeRepository);
        }
        return _actionItems();
      case 'templates':
        if (widget.currentPerson.isAdmin) {
          return AdminTaskTemplatesView(
            repository: widget.taskTemplateRepository,
          );
        }
        return _actionItems();
      case 'projects':
        return _actionItems();
      default:
        return DashboardView(
          repository: widget.repository,
          planRepository: widget.planRepository,
          peopleRepository: widget.peopleRepository,
          onOpenProject: _openProject,
          onArchiveProject: (p) => _setArchived(p, true),
          onRestoreProject: (p) => _setArchived(p, false),
          onDeleteProject: _deleteProject,
        );
    }
  }
}
