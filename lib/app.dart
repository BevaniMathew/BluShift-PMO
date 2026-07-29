import 'package:flutter/material.dart';
import 'package:project_planner/core/auth/auth_gate.dart';
import 'package:project_planner/core/firebase/firebase_repositories.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/projects/data/in_memory_project_repository.dart';
import 'package:project_planner/features/projects/presentation/projects_page.dart';
import 'package:project_planner/features/timeline/data/in_memory_project_plan_repository.dart';

class ProjectPlannerApp extends StatefulWidget {
  const ProjectPlannerApp({super.key, this.useFirebase = false});

  final bool useFirebase;

  @override
  State<ProjectPlannerApp> createState() => _ProjectPlannerAppState();
}

class _ProjectPlannerAppState extends State<ProjectPlannerApp> {
  late final InMemoryProjectRepository _repository;
  late final InMemoryProjectPlanRepository _planRepository;

  @override
  void initState() {
    super.initState();
    _repository = InMemoryProjectRepository.seeded();
    _planRepository = InMemoryProjectPlanRepository.seeded();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Project Planner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: widget.useFirebase
          ? const AuthGate(child: _FirebaseWorkspace())
          : ProjectsPage(
              repository: _repository,
              planRepository: _planRepository,
            ),
    );
  }
}

class _FirebaseWorkspace extends StatefulWidget {
  const _FirebaseWorkspace();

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
        return ProjectsPage(
          repository: repositories.projects,
          planRepository: repositories.plans,
        );
      },
    );
  }
}
