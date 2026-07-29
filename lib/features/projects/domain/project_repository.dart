import 'package:project_planner/features/projects/domain/project.dart';

abstract interface class ProjectRepository {
  List<Project> getProjects();

  Project createProject({
    required String name,
    required DateTime startDate,
    DateTime? targetEndDate,
  });

  Project saveProject(Project project);
}
