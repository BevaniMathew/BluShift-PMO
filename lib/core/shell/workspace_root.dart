import 'package:flutter/material.dart';
import 'package:project_planner/features/developer/developer_home_page.dart';
import 'package:project_planner/features/recipe/data/recipe_repository.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/projects/presentation/projects_page.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';

/// Chooses which shell to show based on the current identity's role, and hosts
/// the "view as" switch between people. PMs get the full portfolio; developers
/// get their personal "My work" home.
class WorkspaceRoot extends StatefulWidget {
  const WorkspaceRoot({
    super.key,
    required this.repository,
    required this.planRepository,
    required this.peopleRepository,
    required this.recipeRepository,
    required this.taskTemplateRepository,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final RecipeRepository recipeRepository;
  final TaskTemplateRepository taskTemplateRepository;

  @override
  State<WorkspaceRoot> createState() => _WorkspaceRootState();
}

class _WorkspaceRootState extends State<WorkspaceRoot> {
  late String _personId;

  @override
  void initState() {
    super.initState();
    final people = widget.peopleRepository.getPeople();
    final pm = people.where((p) => p.isPm).toList();
    final manager = pm.isNotEmpty
        ? pm
        : people.where((p) => p.isManager).toList();
    _personId = manager.isNotEmpty ? manager.first.id : people.first.id;
  }

  void _switch(String id) => setState(() => _personId = id);

  @override
  Widget build(BuildContext context) {
    final people = widget.peopleRepository.getPeople();
    final person =
        widget.peopleRepository.byId(_personId) ?? people.first;
    if (person.isManager) {
      return ProjectsPage(
        key: ValueKey('pm-${person.id}'),
        repository: widget.repository,
        planRepository: widget.planRepository,
        peopleRepository: widget.peopleRepository,
        recipeRepository: widget.recipeRepository,
        taskTemplateRepository: widget.taskTemplateRepository,
        currentPerson: person,
        onSwitchPerson: _switch,
      );
    }
    return DeveloperHomePage(
      key: ValueKey('dev-${person.id}'),
      repository: widget.repository,
      planRepository: widget.planRepository,
      peopleRepository: widget.peopleRepository,
      currentPerson: person,
      onSwitchPerson: _switch,
    );
  }
}
