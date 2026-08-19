import 'package:project_planner/features/timeline/domain/task_template.dart';

/// Store of reusable task templates (the library the PM picks from when adding a
/// task). Seeded from [defaultTaskTemplates]; edited in the admin view.
abstract interface class TaskTemplateRepository {
  List<TaskTemplate> getTemplates();

  TaskTemplate saveTemplate(TaskTemplate template);

  void deleteTemplate(String id);
}
