import 'package:project_planner/features/projects/domain/project.dart';

abstract interface class ProjectRepository {
  List<Project> getProjects();

  /// Returns a fresh, unused project id. The caller builds a full [Project]
  /// with it and persists via [saveProject].
  String nextProjectId();

  Project saveProject(Project project);

  /// Permanently remove a project record. Plan data (phases/tasks/etc.) is
  /// purged separately via [ProjectPlanRepository.deleteProjectData].
  void deleteProject(String id);
}
