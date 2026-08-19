import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/recipe/domain/delivery_recipe.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_template.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';
import 'package:project_planner/features/timeline/presentation/acceptance_criteria_editor.dart';

/// Admin control point for the reusable task-template library. Pick a template
/// on the left; edit its name, details, acceptance criteria and (optionally) the
/// governance deliverable it is attached to. Templates pre-fill a task when a PM
/// adds one; they never link the task back.
class AdminTaskTemplatesView extends StatefulWidget {
  const AdminTaskTemplatesView({super.key, required this.repository});

  final TaskTemplateRepository repository;

  @override
  State<AdminTaskTemplatesView> createState() => _AdminTaskTemplatesViewState();
}

class _AdminTaskTemplatesViewState extends State<AdminTaskTemplatesView> {
  late List<TaskTemplate> _templates;
  String? _selectedId;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  late List<AcceptanceCriterion> _criteria;
  String? _catalogItemId;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _templates = widget.repository.getTemplates();
    if (_templates.isNotEmpty) _load(_templates.first);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  TaskTemplate? get _selected =>
      _templates.where((t) => t.id == _selectedId).firstOrNull;

  void _load(TaskTemplate template) {
    _selectedId = template.id;
    _nameController.text = template.name;
    _descriptionController.text = template.description;
    _criteria = [...template.acceptanceCriteria];
    _catalogItemId = template.catalogItemId;
    _dirty = false;
  }

  void _select(TaskTemplate template) {
    if (template.id == _selectedId) return;
    setState(() => _load(template));
  }

  void _newTemplate() {
    final id = 'tpl-${DateTime.now().microsecondsSinceEpoch}';
    final template = TaskTemplate(id: id, name: 'New template');
    widget.repository.saveTemplate(template);
    setState(() {
      _templates = widget.repository.getTemplates();
      _load(template);
    });
  }

  void _save() {
    final id = _selectedId;
    if (id == null) return;
    widget.repository.saveTemplate(
      TaskTemplate(
        id: id,
        name: _nameController.text.trim().isEmpty
            ? 'Untitled template'
            : _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        acceptanceCriteria: _criteria
            .where((c) => c.text.trim().isNotEmpty)
            .toList(),
        catalogItemId: _catalogItemId,
      ),
    );
    setState(() {
      _templates = widget.repository.getTemplates();
      _dirty = false;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Template saved')));
  }

  Future<void> _delete() async {
    final template = _selected;
    if (template == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete template?'),
        content: Text(
          '"${template.name}" will be removed from the library. Tasks already '
          'created from it are unaffected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    widget.repository.deleteTemplate(template.id);
    setState(() {
      _templates = widget.repository.getTemplates();
      if (_templates.isEmpty) {
        _selectedId = null;
      } else {
        _load(_templates.first);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ADMIN', style: BluShift.sectionLabel),
        const SizedBox(height: 8),
        Text('Task templates', style: Theme.of(context).textTheme.displaySmall),
        const SizedBox(height: 6),
        Text(
          'Reusable task starters. A PM can apply one when adding a task to '
          'pre-fill its details and acceptance criteria — they can still edit '
          'everything afterwards.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 20),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 260, child: _list()),
              const SizedBox(width: 20),
              Expanded(child: _editor()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _list() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const Key('new-template-button'),
          onPressed: _newTemplate,
          icon: const Icon(Icons.add),
          label: const Text('New template'),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListView(
              children: [
                for (final template in _templates)
                  ListTile(
                    key: Key('template-row-${template.id}'),
                    selected: template.id == _selectedId,
                    selectedTileColor: BluShift.wash,
                    title: Text(
                      template.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      template.isDeliverableTemplate ? 'Deliverable' : 'Library',
                    ),
                    onTap: () => _select(template),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _editor() {
    if (_selected == null) {
      return const Card(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Text('Add a template to get started.'),
          ),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            TextField(
              key: const Key('template-name-field'),
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Template name'),
              onChanged: (_) => setState(() => _dirty = true),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('template-description-field'),
              controller: _descriptionController,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Default details / context',
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() => _dirty = true),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              key: const Key('template-catalog-field'),
              initialValue: _catalogItemById(_catalogItemId) == null
                  ? null
                  : _catalogItemId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Attach to governance deliverable (optional)',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('None — library template'),
                ),
                for (final item in recipeCatalog)
                  if (item.kind == GateKind.deliverable)
                    DropdownMenuItem(
                      value: item.id,
                      child: Text(
                        'S${item.stageNumber} · ${item.label}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: (value) =>
                  setState(() {
                    _catalogItemId = value;
                    _dirty = true;
                  }),
            ),
            const SizedBox(height: 16),
            AcceptanceCriteriaEditor(
              key: ValueKey('criteria-$_selectedId'),
              editable: true,
              criteria: _criteria,
              onChanged: (value) {
                _criteria = value;
                _dirty = true;
              },
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  key: const Key('delete-template-button'),
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
                FilledButton(
                  key: const Key('save-template-button'),
                  onPressed: _dirty ? _save : null,
                  child: const Text('Save template'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  CatalogItem? _catalogItemById(String? id) =>
      id == null ? null : catalogItemById(id);
}
