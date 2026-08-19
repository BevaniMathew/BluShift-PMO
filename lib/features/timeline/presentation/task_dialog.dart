import 'package:flutter/material.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:project_planner/features/timeline/domain/task_template.dart';
import 'package:project_planner/features/timeline/presentation/acceptance_criteria_editor.dart';
import 'package:project_planner/features/timeline/presentation/assignees_editor.dart';
import 'package:project_planner/features/timeline/presentation/dependency_picker.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// The result of the task dialog: the task plus the allocations chosen for it
/// (the allocation multi-select that replaces the old single owner field).
class TaskDraft {
  const TaskDraft({required this.task, required this.allocations});

  final PlanTask task;
  final List<TaskAllocation> allocations;
}

Future<TaskDraft?> showTaskDialog({
  required BuildContext context,
  required String projectId,
  required List<Phase> phases,
  required List<PlanTask> tasks,
  required ScheduleResult schedule,
  required List<Person> people,
  required List<TaskAllocation> allocations,
  List<TaskTemplate> templates = const [],
  PlanTask? task,
  String? initialPhaseId,
  DateTime? initialStart,
  DateTime? initialEnd,
  VoidCallback? onDelete,
}) {
  return showDialog<TaskDraft>(
    context: context,
    builder: (context) => _TaskDialog(
      projectId: projectId,
      phases: phases,
      tasks: tasks,
      schedule: schedule,
      people: people,
      allocations: allocations,
      templates: templates,
      task: task,
      initialPhaseId: initialPhaseId,
      initialStart: initialStart,
      initialEnd: initialEnd,
      onDelete: onDelete,
    ),
  );
}

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({
    required this.projectId,
    required this.phases,
    required this.tasks,
    required this.schedule,
    required this.people,
    required this.allocations,
    required this.templates,
    this.task,
    this.initialPhaseId,
    this.initialStart,
    this.initialEnd,
    this.onDelete,
  });

  final String projectId;
  final List<Phase> phases;
  final List<PlanTask> tasks;
  final ScheduleResult schedule;
  final List<Person> people;
  final List<TaskAllocation> allocations;
  final List<TaskTemplate> templates;
  final PlanTask? task;
  final String? initialPhaseId;
  final DateTime? initialStart;
  final DateTime? initialEnd;
  final VoidCallback? onDelete;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _calendar = const WorkingDayCalendar();
  static const _calculator = ScheduleCalculator();
  late final TextEditingController _nameController;
  late final TextEditingController _progressController;
  late final TextEditingController _descriptionController;
  late final String _taskId;
  late List<TaskAllocation> _allocations;
  late List<AcceptanceCriterion> _criteria;

  /// Bumped whenever [_criteria] is replaced wholesale (applying a template) so
  /// the criteria editor rebuilds from the new list instead of keeping its own.
  int _criteriaRev = 0;
  late String _phaseId;
  late DateTime _startDate;
  late DateTime _plannedEndDate;
  late Set<String> _dependencyTaskIds;
  String? _parentTaskId;
  late bool _isMilestone;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _taskId = task?.id ?? 'task-${DateTime.now().microsecondsSinceEpoch}';
    _allocations = [...widget.allocations];
    _nameController = TextEditingController(text: task?.name);
    _progressController = TextEditingController(
      text: '${task?.percentComplete ?? 0}',
    );
    _descriptionController = TextEditingController(text: task?.description);
    _criteria = [...?task?.acceptanceCriteria];
    _phaseId = task?.phaseId ?? widget.initialPhaseId ?? widget.phases.first.id;
    final scheduled = task == null ? null : widget.schedule.tasks[task.id];
    _startDate =
        widget.initialStart ??
        scheduled?.start ??
        task?.manualStartDate ??
        DateTime.now();
    _isMilestone = task?.isMilestone ?? false;
    _plannedEndDate =
        widget.initialEnd ??
        scheduled?.end ??
        (task == null || _isMilestone
            ? _startDate
            : _calendar.endDate(
                start: task.manualStartDate,
                durationDays: task.durationDays,
              ));
    _dependencyTaskIds = {...?task?.dependencyTaskIds};
    _parentTaskId = task?.parentTaskId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _progressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool end}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: end ? _plannedEndDate : _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (selected == null) return;
    setState(() {
      if (end) {
        _plannedEndDate = selected;
      } else {
        _startDate = selected;
        if (_isMilestone || _plannedEndDate.isBefore(selected)) {
          _plannedEndDate = selected;
        }
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    int duration;
    try {
      duration = _isMilestone
          ? 0
          : _calendar.workingDaysInclusive(_startDate, _plannedEndDate);
    } on ArgumentError {
      return;
    }
    if (!_isMilestone && duration < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose at least one working day.')),
      );
      return;
    }
    final task = PlanTask(
      id: _taskId,
      projectId: widget.projectId,
      phaseId: _phaseId,
      name: _nameController.text.trim(),
      owner: widget.task?.owner ?? '',
      durationDays: duration,
      manualStartDate: _startDate,
      percentComplete: int.parse(_progressController.text),
      parentTaskId: _parentTaskId,
      dependencyTaskIds: _dependencyTaskIds.toList(),
      isMilestone: _isMilestone,
      sortOrder: widget.task?.sortOrder ?? widget.tasks.length,
      baselineStartDate: widget.task?.baselineStartDate,
      baselineEndDate: widget.task?.baselineEndDate,
      actualEndDate: widget.task?.actualEndDate,
      effectiveEndDate: widget.task?.effectiveEndDate,
      executionStatus:
          widget.task?.executionStatus ?? TaskExecutionStatus.notStarted,
      health: widget.task?.health ?? TaskHealth.onTrack,
      notes: widget.task?.notes ?? const [],
      awaitingDecision: widget.task?.awaitingDecision ?? false,
      description: _descriptionController.text.trim(),
      acceptanceCriteria: _criteria
          .where((c) => c.text.trim().isNotEmpty)
          .toList(),
    );
    Navigator.of(context).pop(
      TaskDraft(task: task, allocations: _allocations),
    );
  }

  /// Pre-fill from a template without clobbering anything the PM already typed:
  /// fill empty name/details, and append the template's criteria as fresh,
  /// unticked items.
  void _applyTemplate(TaskTemplate template) {
    setState(() {
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = template.name;
      }
      if (template.description.isNotEmpty) {
        _descriptionController.text = _descriptionController.text.trim().isEmpty
            ? template.description
            : '${_descriptionController.text.trimRight()}\n\n${template.description}';
      }
      final seed = '${DateTime.now().microsecondsSinceEpoch}';
      _criteria = [..._criteria, ...template.criteriaFor(seed)];
      _criteriaRev++;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Applied template · ${template.name}')),
      );
  }

  Future<void> _editDependencies(List<PlanTask> options) async {
    final selected = await showDependencyPicker(
      context: context,
      options: options,
      selectedIds: _dependencyTaskIds,
    );
    if (selected == null || !mounted) return;

    // Validate the proposed dependencies against the whole plan before
    // applying, so a circular/conflicting link raises a warning popup and the
    // task is kept untouched rather than silently dropped on save.
    final conflict = _dependencyConflict(selected);
    if (conflict != null) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.error_outline, color: Colors.redAccent),
          title: const Text('Dependency conflict'),
          content: SizedBox(
            width: 420,
            child: Text(
              "$conflict\n\nThe dependency wasn't applied — this task's "
              'existing links are unchanged.',
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() {
      _dependencyTaskIds = selected;
      if (_dependencyTaskIds.isEmpty) return;
      final dependencyEnds = _dependencyTaskIds
          .map((id) => widget.schedule.tasks[id]?.end)
          .whereType<DateTime>()
          .toList();
      if (dependencyEnds.isEmpty) return;
      final latestEnd = dependencyEnds.reduce((a, b) => a.isAfter(b) ? a : b);
      final duration = _isMilestone
          ? 0
          : _calendar.workingDaysInclusive(_startDate, _plannedEndDate);
      // Auto-adjust: the dependent task starts the working day after the
      // latest dependency finishes.
      _startDate = _calendar.nextWorkingDay(latestEnd);
      _plannedEndDate = _isMilestone
          ? _startDate
          : _calendar.endDate(start: _startDate, durationDays: duration);
    });
  }

  /// Returns a human-readable message if applying [proposed] as this task's
  /// dependencies would break the schedule (cycle, self-reference, etc.),
  /// otherwise null.
  String? _dependencyConflict(Set<String> proposed) {
    final proposedTasks = <ScheduleTaskInput>[];
    for (final candidate in widget.tasks) {
      final isThis = candidate.id == _taskId;
      proposedTasks.add(
        ScheduleTaskInput(
          id: candidate.id,
          durationDays: candidate.durationDays,
          manualStart: candidate.manualStartDate,
          dependencyIds: isThis
              ? proposed.toList()
              : candidate.dependencyTaskIds,
          parentId: candidate.parentTaskId,
          isMilestone: candidate.isMilestone,
          effectiveEnd: candidate.effectiveEndDate,
        ),
      );
    }
    // A brand-new task is not yet in widget.tasks; add it so its links count.
    if (widget.tasks.every((t) => t.id != _taskId)) {
      proposedTasks.add(
        ScheduleTaskInput(
          id: _taskId,
          durationDays: _isMilestone ? 0 : 1,
          manualStart: _startDate,
          dependencyIds: proposed.toList(),
          parentId: _parentTaskId,
          isMilestone: _isMilestone,
        ),
      );
    }
    try {
      _calculator.calculate(proposedTasks);
      return null;
    } on ScheduleValidationException catch (error) {
      return error.message;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final dependencyOptions = widget.tasks
        .where((candidate) => candidate.id != widget.task?.id)
        .toList();
    final parentOptions = widget.tasks
        .where(
          (candidate) =>
              candidate.id != widget.task?.id &&
              candidate.phaseId == _phaseId &&
              candidate.parentTaskId == null &&
              !candidate.isMilestone,
        )
        .toList();
    return AlertDialog(
      title: Text(widget.task == null ? 'Add task' : 'Edit task'),
      content: SizedBox(
        width: 680,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.task == null && widget.templates.isNotEmpty) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PopupMenuButton<TaskTemplate>(
                      key: const Key('task-template-picker'),
                      tooltip: 'Start from a template',
                      onSelected: _applyTemplate,
                      itemBuilder: (context) => [
                        for (final template in widget.templates)
                          PopupMenuItem(
                            value: template,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(template.name),
                                Text(
                                  template.isDeliverableTemplate
                                      ? 'Deliverable'
                                      : 'Library',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      child: OutlinedButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.dashboard_customize_outlined),
                        label: const Text('Start from template'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('task-name-field'),
                        controller: _nameController,
                        autofocus: true,
                        decoration: const InputDecoration(labelText: 'Name'),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _phaseId,
                        decoration: const InputDecoration(labelText: 'Phase'),
                        items: [
                          for (final phase in widget.phases)
                            DropdownMenuItem(
                              value: phase.id,
                              child: Text(
                                phase.name,
                                overflow: TextOverflow.ellipsis,
                              ),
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
                TextFormField(
                  key: const Key('task-description-field'),
                  controller: _descriptionController,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Details / context',
                    alignLabelWithHint: true,
                    hintText:
                        'What the work is, why, links and anything the '
                        'developer needs to execute it.',
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 220,
                    child: TextFormField(
                      controller: _progressController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Progress',
                        suffixText: '%',
                      ),
                      validator: (value) {
                        final number = int.tryParse(value ?? '');
                        if (number == null || number < 0 || number > 100) {
                          return 'Enter 0–100';
                        }
                        return null;
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DateInput(
                        key: const Key('task-start-date'),
                        label: 'Start date',
                        value: _formatDate(_startDate),
                        onTap: () => _pickDate(end: false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _DateInput(
                        key: const Key('task-planned-end-date'),
                        label: 'Planned end',
                        value: _formatDate(_plannedEndDate),
                        onTap: _isMilestone
                            ? () {}
                            : () => _pickDate(end: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _isMilestone
                            ? 'milestone'
                            : _parentTaskId == null
                            ? 'task'
                            : 'subtask',
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'task', child: Text('Task')),
                          DropdownMenuItem(
                            value: 'subtask',
                            child: Text('Subtask'),
                          ),
                          DropdownMenuItem(
                            value: 'milestone',
                            child: Text('Milestone'),
                          ),
                        ],
                        onChanged: (value) => setState(() {
                          _isMilestone = value == 'milestone';
                          if (value != 'subtask') {
                            _parentTaskId = null;
                          } else if (_parentTaskId == null &&
                              parentOptions.isNotEmpty) {
                            _parentTaskId = parentOptions.first.id;
                          }
                          if (_isMilestone) {
                            _plannedEndDate = _startDate;
                          }
                        }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _parentTaskId,
                        decoration: const InputDecoration(
                          labelText: 'Parent task',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('None'),
                          ),
                          for (final candidate in parentOptions)
                            DropdownMenuItem(
                              value: candidate.id,
                              child: Text(candidate.name),
                            ),
                        ],
                        onChanged: _isMilestone
                            ? null
                            : (value) => setState(() => _parentTaskId = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DependencyField(
                  tasksById: {
                    for (final candidate in dependencyOptions)
                      candidate.id: candidate,
                  },
                  selectedIds: _dependencyTaskIds,
                  onEdit: dependencyOptions.isEmpty
                      ? () {}
                      : () => _editDependencies(dependencyOptions),
                ),
                const SizedBox(height: 16),
                AssigneesEditor(
                  assignees: _allocations,
                  people: widget.people,
                  projectId: widget.projectId,
                  taskId: _taskId,
                  onAssign: (allocation) => setState(
                    () => _allocations = [..._allocations, allocation],
                  ),
                  onUnassign: (id) => setState(
                    () => _allocations = _allocations
                        .where((a) => a.id != id)
                        .toList(),
                  ),
                ),
                const SizedBox(height: 16),
                AcceptanceCriteriaEditor(
                  key: ValueKey('criteria-$_criteriaRev'),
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
        if (widget.task != null && widget.onDelete != null)
          TextButton(
            onPressed: () {
              widget.onDelete!();
              Navigator.of(context).pop();
            },
            child: const Text('Delete task'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('submit-task-button'),
          onPressed: _save,
          child: Text(widget.task == null ? 'Add task' : 'Save task'),
        ),
      ],
    );
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    return null;
  }
}

class _DateInput extends StatelessWidget {
  const _DateInput({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(value),
      ),
    );
  }
}
