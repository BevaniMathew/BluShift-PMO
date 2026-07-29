import 'package:flutter/material.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/presentation/dependency_picker.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

Future<PlanTask?> showTaskDialog({
  required BuildContext context,
  required String projectId,
  required List<Phase> phases,
  required List<PlanTask> tasks,
  required ScheduleResult schedule,
  PlanTask? task,
  String? initialPhaseId,
  DateTime? initialStart,
  DateTime? initialEnd,
  VoidCallback? onDelete,
}) {
  return showDialog<PlanTask>(
    context: context,
    builder: (context) => _TaskDialog(
      projectId: projectId,
      phases: phases,
      tasks: tasks,
      schedule: schedule,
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
  late final TextEditingController _nameController;
  late final TextEditingController _ownerController;
  late final TextEditingController _progressController;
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
    _nameController = TextEditingController(text: task?.name);
    _ownerController = TextEditingController(text: task?.owner);
    _progressController = TextEditingController(
      text: '${task?.percentComplete ?? 0}',
    );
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
    _ownerController.dispose();
    _progressController.dispose();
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
    Navigator.of(context).pop(
      PlanTask(
        id: widget.task?.id ?? 'task-${DateTime.now().microsecondsSinceEpoch}',
        projectId: widget.projectId,
        phaseId: _phaseId,
        name: _nameController.text.trim(),
        owner: _ownerController.text.trim(),
        durationDays: duration,
        manualStartDate: _startDate,
        percentComplete: int.parse(_progressController.text),
        parentTaskId: _parentTaskId,
        dependencyTaskIds: _dependencyTaskIds.toList(),
        isMilestone: _isMilestone,
        sortOrder: widget.task?.sortOrder ?? widget.tasks.length,
        baselineStartDate: widget.task?.baselineStartDate,
        baselineEndDate: widget.task?.baselineEndDate,
      ),
    );
  }

  Future<void> _editDependencies(List<PlanTask> options) async {
    final selected = await showDependencyPicker(
      context: context,
      options: options,
      selectedIds: _dependencyTaskIds,
    );
    if (selected == null) return;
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
      _startDate = _calendar.nextWorkingDay(latestEnd);
      _plannedEndDate = _isMilestone
          ? _startDate
          : _calendar.endDate(start: _startDate, durationDays: duration);
    });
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
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('task-owner-field'),
                        controller: _ownerController,
                        decoration: const InputDecoration(labelText: 'Owner'),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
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
                  ],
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
