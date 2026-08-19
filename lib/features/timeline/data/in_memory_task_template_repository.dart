import 'package:project_planner/features/timeline/domain/task_template.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';

/// In-memory store, seeded from the built-in defaults. Used directly in the
/// local (non-Firebase) app and as the cache behind the Firestore repository.
class InMemoryTaskTemplateRepository implements TaskTemplateRepository {
  InMemoryTaskTemplateRepository([List<TaskTemplate>? templates])
    : _templates = [...(templates ?? defaultTaskTemplates())];

  factory InMemoryTaskTemplateRepository.seeded() =>
      InMemoryTaskTemplateRepository();

  final List<TaskTemplate> _templates;

  @override
  List<TaskTemplate> getTemplates() => List.unmodifiable(_templates);

  @override
  TaskTemplate saveTemplate(TaskTemplate template) {
    final index = _templates.indexWhere((t) => t.id == template.id);
    if (index == -1) {
      _templates.add(template);
    } else {
      _templates[index] = template;
    }
    return template;
  }

  @override
  void deleteTemplate(String id) {
    _templates.removeWhere((t) => t.id == id);
  }
}
