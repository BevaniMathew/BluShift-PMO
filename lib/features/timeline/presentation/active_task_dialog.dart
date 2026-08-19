import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:project_planner/features/timeline/presentation/acceptance_criteria_editor.dart';
import 'package:project_planner/features/timeline/presentation/assignees_editor.dart';
import 'package:project_planner/features/timeline/presentation/dependency_picker.dart';
import 'package:project_planner/features/timeline/presentation/task_activity.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

Future<PlanTask?> showActiveTaskDialog({
  required BuildContext context,
  required PlanTask task,
  required ScheduledTask scheduled,
  required List<Phase> phases,
  required List<PlanTask> tasks,
  required String authorName,
  required List<TaskAllocation> assignees,
  required List<Person> people,
  required ValueChanged<TaskAllocation> onAssign,
  required ValueChanged<String> onUnassign,
  required ValueChanged<List<TaskNote>> onNotesChanged,
}) {
  return showDialog<PlanTask>(
    context: context,
    builder: (context) => _ActiveTaskDialog(
      task: task,
      scheduled: scheduled,
      phases: phases,
      tasks: tasks,
      authorName: authorName,
      assignees: assignees,
      people: people,
      onAssign: onAssign,
      onUnassign: onUnassign,
      onNotesChanged: onNotesChanged,
    ),
  );
}

class _ActiveTaskDialog extends StatefulWidget {
  const _ActiveTaskDialog({
    required this.task,
    required this.scheduled,
    required this.phases,
    required this.tasks,
    required this.authorName,
    required this.assignees,
    required this.people,
    required this.onAssign,
    required this.onUnassign,
    required this.onNotesChanged,
  });

  final PlanTask task;
  final ScheduledTask scheduled;
  final List<Phase> phases;
  final List<PlanTask> tasks;
  final String authorName;
  final List<TaskAllocation> assignees;
  final List<Person> people;
  final ValueChanged<TaskAllocation> onAssign;
  final ValueChanged<String> onUnassign;
  final ValueChanged<List<TaskNote>> onNotesChanged;

  @override
  State<_ActiveTaskDialog> createState() => _ActiveTaskDialogState();
}

class _ActiveTaskDialogState extends State<_ActiveTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _progressController;
  late final TextEditingController _descriptionController;
  late String _phaseId;
  late String? _parentTaskId;
  late Set<String> _dependencyIds;
  late TaskHealth _health;
  DateTime? _actualEnd;
  late List<TaskNote> _notes;
  late List<AcceptanceCriterion> _criteria;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.task.name);
    _progressController = TextEditingController(
      text: '${widget.task.percentComplete}',
    );
    _descriptionController = TextEditingController(
      text: widget.task.description,
    );
    _phaseId = widget.task.phaseId;
    _parentTaskId = widget.task.parentTaskId;
    _dependencyIds = {...widget.task.dependencyTaskIds};
    _health = widget.task.health;
    _actualEnd = widget.task.actualEndDate;
    _notes = widget.task.notes;
    _criteria = [...widget.task.acceptanceCriteria];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _progressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  List<PlanTask> get _dependencyOptions {
    final childIds = widget.tasks
        .where((task) => task.parentTaskId == widget.task.id)
        .map((task) => task.id)
        .toSet();
    return widget.tasks
        .where(
          (task) => task.id != widget.task.id && !childIds.contains(task.id),
        )
        .toList();
  }

  List<PlanTask> get _parentOptions {
    final hasChildren = widget.tasks.any(
      (task) => task.parentTaskId == widget.task.id,
    );
    if (hasChildren || widget.task.isMilestone) return [];
    return widget.tasks
        .where(
          (task) =>
              task.id != widget.task.id &&
              task.phaseId == _phaseId &&
              task.parentTaskId == null &&
              !task.isMilestone,
        )
        .toList();
  }

  Future<void> _editDependencies() async {
    final selected = await showDependencyPicker(
      context: context,
      options: _dependencyOptions,
      selectedIds: _dependencyIds,
    );
    if (selected != null) setState(() => _dependencyIds = selected);
  }

  Future<void> _pickActualEnd() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _actualEnd ?? widget.scheduled.end,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (selected == null) return;
    setState(() {
      _actualEnd = selected;
      _progressController.text = '100';
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final progress = _actualEnd == null
        ? int.parse(_progressController.text)
        : 100;
    Navigator.of(context).pop(
      widget.task.copyWith(
        name: _nameController.text.trim(),
        phaseId: _phaseId,
        percentComplete: progress,
        parentTaskId: _parentTaskId,
        clearParent: _parentTaskId == null,
        dependencyTaskIds: _dependencyIds.toList(),
        actualEndDate: _actualEnd,
        executionStatus: _actualEnd != null
            ? TaskExecutionStatus.done
            : progress > 0
            ? TaskExecutionStatus.inProgress
            : TaskExecutionStatus.notStarted,
        health: _health,
        notes: _notes,
        description: _descriptionController.text.trim(),
        acceptanceCriteria: _criteria
            .where((c) => c.text.trim().isNotEmpty)
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksById = {for (final task in widget.tasks) task.id: task};
    final parentOptions = _parentOptions;
    return AlertDialog(
      title: const Text('Update task'),
      content: SizedBox(
        width: 680,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('active-task-name-field'),
                        controller: _nameController,
                        decoration: const InputDecoration(labelText: 'Name'),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _phaseId,
                        decoration: const InputDecoration(labelText: 'Phase'),
                        items: [
                          for (final phase in widget.phases)
                            DropdownMenuItem(
                              value: phase.id,
                              child: Text(phase.name),
                            ),
                        ],
                        onChanged: (value) => setState(() {
                          _phaseId = value!;
                          _parentTaskId = null;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: const Key('active-parent-field'),
                        isExpanded: true,
                        initialValue:
                            parentOptions.any(
                              (task) => task.id == _parentTaskId,
                            )
                            ? _parentTaskId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Parent task',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text(
                              'None — top-level',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          for (final candidate in parentOptions)
                            DropdownMenuItem(
                              value: candidate.id,
                              child: Text(
                                candidate.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: parentOptions.isEmpty
                            ? null
                            : (value) => setState(() => _parentTaskId = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('active-description-field'),
                  controller: _descriptionController,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Details / context',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                DependencyField(
                  tasksById: tasksById,
                  selectedIds: _dependencyIds,
                  onEdit: _editDependencies,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('active-progress-field'),
                        controller: _progressController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Progress',
                          suffixText: '%',
                        ),
                        validator: (value) {
                          final number = int.tryParse(value ?? '');
                          return number == null || number < 0 || number > 100
                              ? 'Enter 0–100'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<TaskHealth>(
                        initialValue: _health,
                        decoration: const InputDecoration(labelText: 'Health'),
                        items: const [
                          DropdownMenuItem(
                            value: TaskHealth.onTrack,
                            child: Text('On Track'),
                          ),
                          DropdownMenuItem(
                            value: TaskHealth.atRisk,
                            child: Text('At Risk'),
                          ),
                          DropdownMenuItem(
                            value: TaskHealth.blocked,
                            child: Text('Blocked'),
                          ),
                        ],
                        onChanged: (value) => setState(() => _health = value!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        key: const Key('active-actual-end-field'),
                        onTap: _pickActualEnd,
                        borderRadius: BorderRadius.circular(10),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Actual end',
                            suffixIcon: Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                            ),
                          ),
                          child: Text(
                            _actualEnd == null
                                ? 'Not completed'
                                : formatDate(_actualEnd!),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F6FA),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Planned start\n${formatDate(widget.scheduled.start)}',
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Planned end\n${formatDate(widget.scheduled.end)}',
                        ),
                      ),
                      const Icon(Icons.lock_outline, size: 18),
                      const SizedBox(width: 6),
                      const Text('Protected'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AssigneesEditor(
                  assignees: widget.assignees,
                  people: widget.people,
                  projectId: widget.task.projectId,
                  taskId: widget.task.id,
                  onAssign: widget.onAssign,
                  onUnassign: widget.onUnassign,
                ),
                const SizedBox(height: 16),
                TaskActivityThread(
                  notes: _notes,
                  authorName: widget.authorName,
                  onChanged: (value) {
                    _notes = value;
                    widget.onNotesChanged(value);
                  },
                ),
                const SizedBox(height: 16),
                AcceptanceCriteriaEditor(
                  editable: true,
                  criteria: _criteria,
                  onChanged: (value) => _criteria = value,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-active-task-button'),
          onPressed: _save,
          child: const Text('Save update'),
        ),
      ],
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
}
