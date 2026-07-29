import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';

class InMemoryProjectRepository implements ProjectRepository {
  InMemoryProjectRepository([List<Project>? projects])
    : _projects = projects ?? <Project>[];

  factory InMemoryProjectRepository.seeded() {
    return InMemoryProjectRepository([
      Project(
        id: 'website-relaunch',
        name: 'Website Relaunch',
        startDate: DateTime(2026, 9, 14),
        targetEndDate: DateTime(2026, 10, 1),
        plannedEndDate: DateTime(2026, 10, 1),
        status: ProjectStatus.active,
        progress: 38,
      ),
      Project(
        id: 'crm-migration',
        name: 'CRM Migration',
        startDate: DateTime(2026, 10, 5),
        targetEndDate: DateTime(2026, 11, 13),
        plannedEndDate: DateTime(2026, 11, 18),
        status: ProjectStatus.planning,
        progress: 0,
        unresolvedChanges: 1,
      ),
    ]);
  }

  final List<Project> _projects;

  @override
  List<Project> getProjects() => List.unmodifiable(_projects);

  @override
  Project createProject({
    required String name,
    required DateTime startDate,
    DateTime? targetEndDate,
  }) {
    final project = Project(
      id: 'project-${_projects.length + 1}',
      name: name.trim(),
      startDate: startDate,
      targetEndDate: targetEndDate,
      status: ProjectStatus.planning,
      progress: 0,
    );
    _projects.add(project);
    return project;
  }

  @override
  Project saveProject(Project project) {
    final index = _projects.indexWhere(
      (candidate) => candidate.id == project.id,
    );
    if (index == -1) {
      _projects.add(project);
    } else {
      _projects[index] = project;
    }
    return project;
  }
}
