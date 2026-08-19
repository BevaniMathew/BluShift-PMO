import 'package:flutter/material.dart';
import 'package:project_planner/core/auth/auth_gate.dart';
import 'package:project_planner/core/firebase/firebase_repositories.dart';
import 'package:project_planner/core/shell/workspace_root.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/recipe/data/recipe_repository.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/data/in_memory_project_repository.dart';
import 'package:project_planner/features/timeline/data/in_memory_project_plan_repository.dart';
import 'package:project_planner/features/timeline/data/in_memory_task_template_repository.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';

class ProjectPlannerApp extends StatefulWidget {
  const ProjectPlannerApp({super.key, this.useFirebase = false});

  final bool useFirebase;

  @override
  State<ProjectPlannerApp> createState() => _ProjectPlannerAppState();
}

class _ProjectPlannerAppState extends State<ProjectPlannerApp> {
  late final InMemoryProjectRepository _repository;
  late final InMemoryProjectPlanRepository _planRepository;
  late final PeopleRepository _peopleRepository;
  late final RecipeRepository _recipeRepository;
  late final TaskTemplateRepository _taskTemplateRepository;

  @override
  void initState() {
    super.initState();
    _repository = InMemoryProjectRepository.seeded();
    _planRepository = InMemoryProjectPlanRepository.seeded();
    _peopleRepository = PeopleRepository.seeded();
    _recipeRepository = InMemoryRecipeRepository.seeded();
    _taskTemplateRepository = InMemoryTaskTemplateRepository.seeded();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Project Planner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: widget.useFirebase
          ? AuthGate(
              child: _FirebaseWorkspace(peopleRepository: _peopleRepository),
            )
          : WorkspaceRoot(
              repository: _repository,
              planRepository: _planRepository,
              peopleRepository: _peopleRepository,
              recipeRepository: _recipeRepository,
              taskTemplateRepository: _taskTemplateRepository,
            ),
    );
  }
}

class _FirebaseWorkspace extends StatefulWidget {
  const _FirebaseWorkspace({required this.peopleRepository});

  final PeopleRepository peopleRepository;

  @override
  State<_FirebaseWorkspace> createState() => _FirebaseWorkspaceState();
}

class _FirebaseWorkspaceState extends State<_FirebaseWorkspace> {
  late final Future<FirebaseRepositories> _repositories;

  @override
  void initState() {
    super.initState();
    _repositories = FirebaseRepositories.load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FirebaseRepositories>(
      future: _repositories,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      'Could not load Project Planner',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          );
        }
        final repositories = snapshot.data;
        if (repositories == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return WorkspaceRoot(
          repository: repositories.projects,
          planRepository: repositories.plans,
          peopleRepository: widget.peopleRepository,
          recipeRepository: repositories.recipes,
          taskTemplateRepository: repositories.taskTemplates,
        );
      },
    );
  }
}
