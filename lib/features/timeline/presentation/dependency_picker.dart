import 'package:flutter/material.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';

Future<Set<String>?> showDependencyPicker({
  required BuildContext context,
  required List<PlanTask> options,
  required Set<String> selectedIds,
}) {
  return showDialog<Set<String>>(
    context: context,
    builder: (context) =>
        _DependencyPicker(options: options, selectedIds: selectedIds),
  );
}

class _DependencyPicker extends StatefulWidget {
  const _DependencyPicker({required this.options, required this.selectedIds});

  final List<PlanTask> options;
  final Set<String> selectedIds;

  @override
  State<_DependencyPicker> createState() => _DependencyPickerState();
}

class _DependencyPickerState extends State<_DependencyPicker> {
  late final Set<String> _selected = {...widget.selectedIds};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final visible = widget.options
        .where(
          (task) => query.isEmpty || task.name.toLowerCase().contains(query),
        )
        .toList();
    return AlertDialog(
      title: const Text('Select dependencies'),
      content: SizedBox(
        width: 560,
        height: 480,
        child: Column(
          children: [
            TextField(
              key: const Key('dependency-search-field'),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Search tasks',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: visible.isEmpty
                  ? const Center(child: Text('No matching tasks'))
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final task = visible[index];
                        return CheckboxListTile(
                          key: Key('dependency-option-${task.id}'),
                          value: _selected.contains(task.id),
                          title: Text(task.name),
                          subtitle: Text(task.owner),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (selected) => setState(() {
                            if (selected ?? false) {
                              _selected.add(task.id);
                            } else {
                              _selected.remove(task.id);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('apply-dependencies-button'),
          onPressed: () => Navigator.of(context).pop(_selected),
          child: Text('Apply (${_selected.length})'),
        ),
      ],
    );
  }
}

class DependencyField extends StatelessWidget {
  const DependencyField({
    super.key,
    required this.tasksById,
    required this.selectedIds,
    required this.onEdit,
  });

  final Map<String, PlanTask> tasksById;
  final Set<String> selectedIds;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final selected = selectedIds
        .map((id) => tasksById[id])
        .whereType<PlanTask>()
        .toList();
    return InkWell(
      key: const Key('edit-dependencies-field'),
      onTap: onEdit,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Dependencies',
          helperText: 'Starts after all selected tasks finish',
          suffixIcon: const Icon(Icons.chevron_right),
        ),
        child: Text(
          selected.isEmpty
              ? 'None — uses its manual start'
              : selected.length == 1
              ? selected.first.name
              : '${selected.length} tasks selected',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
