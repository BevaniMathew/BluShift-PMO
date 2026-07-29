import 'package:flutter/material.dart';
import 'package:project_planner/core/download/download.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/features/timeline/domain/allocation_csv.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

class AllocationView extends StatefulWidget {
  const AllocationView({
    super.key,
    required this.projectId,
    required this.projectName,
    required this.phases,
    required this.tasks,
    required this.allocations,
    required this.schedule,
    required this.onSave,
    required this.onDelete,
    required this.onOpenTask,
  });

  final String projectId;
  final String projectName;
  final List<Phase> phases;
  final List<PlanTask> tasks;
  final List<TaskAllocation> allocations;
  final ScheduleResult schedule;
  final ValueChanged<TaskAllocation> onSave;
  final ValueChanged<String> onDelete;
  final ValueChanged<PlanTask> onOpenTask;

  @override
  State<AllocationView> createState() => _AllocationViewState();
}

class _AllocationViewState extends State<AllocationView> {
  static const _capacity = 8.0;
  final Set<String> _expandedPeople = {};
  late DateTime _visibleStart;
  late DateTime _visibleEnd;

  @override
  void initState() {
    super.initState();
    final range = _projectRange;
    _visibleStart = range.$1;
    _visibleEnd = range.$2;
  }

  (DateTime, DateTime) get _projectRange {
    if (widget.schedule.tasks.isEmpty) {
      final today = DateTime.now();
      return (today, today);
    }
    var first = widget.schedule.tasks.values.first.start;
    var last = widget.schedule.tasks.values.first.end;
    for (final task in widget.schedule.tasks.values) {
      if (task.start.isBefore(first)) first = task.start;
      if (task.end.isAfter(last)) last = task.end;
    }
    return (first, last);
  }

  List<DateTime> get _dates {
    if (widget.schedule.tasks.isEmpty) return [];
    final dates = <DateTime>[];
    for (
      var date = _visibleStart;
      !date.isAfter(_visibleEnd);
      date = date.add(const Duration(days: 1))
    ) {
      if (date.weekday <= DateTime.friday) dates.add(date);
    }
    return dates;
  }

  Future<void> _pickRangeDate(bool end) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: end ? _visibleEnd : _visibleStart,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (selected == null) return;
    setState(() {
      if (end) {
        _visibleEnd = selected.isBefore(_visibleStart)
            ? _visibleStart
            : selected;
      } else {
        _visibleStart = selected;
        if (_visibleEnd.isBefore(selected)) _visibleEnd = selected;
      }
    });
  }

  void _export({required bool entireProject}) {
    final range = entireProject ? _projectRange : (_visibleStart, _visibleEnd);
    final csv = AllocationCsv.build(
      projectId: widget.projectId,
      projectName: widget.projectName,
      from: range.$1,
      to: range.$2,
      phases: widget.phases,
      tasks: widget.tasks,
      allocations: widget.allocations,
      schedule: widget.schedule,
    );
    downloadTextFile(
      filename:
          '${widget.projectName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-allocations.csv',
      content: csv,
      mimeType: 'text/csv;charset=utf-8',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          entireProject
              ? 'Full-project allocation CSV downloaded.'
              : 'Visible allocation period downloaded.',
        ),
      ),
    );
  }

  DateTime _start(TaskAllocation allocation) => allocation.inheritsTaskDates
      ? widget.schedule.tasks[allocation.taskId]!.start
      : allocation.startDate!;

  DateTime _end(TaskAllocation allocation) => allocation.inheritsTaskDates
      ? widget.schedule.tasks[allocation.taskId]!.end
      : allocation.endDate!;

  double _hours(TaskAllocation allocation, DateTime date) {
    if (date.isBefore(_start(allocation)) || date.isAfter(_end(allocation))) {
      return 0;
    }
    return allocation.hoursPerDay;
  }

  Future<void> _edit([TaskAllocation? allocation]) async {
    final parentIds = widget.tasks
        .map((task) => task.parentTaskId)
        .whereType<String>()
        .toSet();
    final result = await showAllocationDialog(
      context: context,
      projectId: widget.projectId,
      tasks: widget.tasks
          .where((task) => !parentIds.contains(task.id) && !task.isMilestone)
          .toList(),
      schedule: widget.schedule,
      allocation: allocation,
    );
    if (result != null) widget.onSave(result);
  }

  @override
  Widget build(BuildContext context) {
    final dates = _dates;
    final people =
        widget.allocations.map((item) => item.person).toSet().toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'People allocation',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Planned hours per working day · capacity warning above 8h',
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: const Key('allocation-from-date'),
                  onPressed: () => _pickRangeDate(false),
                  child: Text('From ${formatDate(_visibleStart)}'),
                ),
                OutlinedButton(
                  key: const Key('allocation-to-date'),
                  onPressed: () => _pickRangeDate(true),
                  child: Text('To ${formatDate(_visibleEnd)}'),
                ),
                PopupMenuButton<bool>(
                  key: const Key('export-allocation-button'),
                  tooltip: 'Export allocation CSV',
                  onSelected: (entireProject) =>
                      _export(entireProject: entireProject),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: false,
                      child: Text('Export visible period'),
                    ),
                    PopupMenuItem(
                      value: true,
                      child: Text('Export entire project'),
                    ),
                  ],
                  child: OutlinedButton.icon(
                    onPressed: null,
                    icon: Icon(Icons.download_outlined),
                    label: Text('Export CSV'),
                  ),
                ),
                FilledButton.icon(
                  key: const Key('add-allocation-button'),
                  onPressed: widget.tasks.isEmpty ? null : _edit,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add person'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: people.isEmpty
              ? const Center(
                  child: Text('Add a person allocation to see daily demand.'),
                )
              : Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: 260 + dates.length * 76,
                      child: ListView(
                        children: [
                          _GridHeader(dates: dates),
                          for (final person in people) ...[
                            _personRow(person, dates),
                            if (_expandedPeople.contains(person))
                              ...widget.allocations
                                  .where((item) => item.person == person)
                                  .map((item) => _contributionRow(item, dates)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _personRow(String person, List<DateTime> dates) {
    final items = widget.allocations
        .where((item) => item.person == person)
        .toList();
    final expanded = _expandedPeople.contains(person);
    return Container(
      key: Key('allocation-person-$person'),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE6E9EF))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            height: 62,
            child: ListTile(
              key: Key('allocation-person-toggle-$person'),
              dense: true,
              leading: CircleAvatar(child: Text(person[0].toUpperCase())),
              title: Text(
                person,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${items.length} task contribution(s)'),
              trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
              onTap: () => setState(() {
                expanded
                    ? _expandedPeople.remove(person)
                    : _expandedPeople.add(person);
              }),
            ),
          ),
          for (final date in dates)
            _HoursCell(
              hours: items.fold(0, (sum, item) => sum + _hours(item, date)),
              capacity: _capacity,
            ),
        ],
      ),
    );
  }

  Widget _contributionRow(TaskAllocation allocation, List<DateTime> dates) {
    final task = widget.tasks.firstWhere(
      (candidate) => candidate.id == allocation.taskId,
    );
    return Container(
      color: const Color(0xFFF8FAFD),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            height: 54,
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: 52, right: 8),
              dense: true,
              title: Text(task.name),
              subtitle: Text(
                allocation.role.isEmpty
                    ? '${allocation.hoursPerDay.g}h/day'
                    : '${allocation.role} · ${allocation.hoursPerDay.g}h/day',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'open') widget.onOpenTask(task);
                  if (value == 'edit') _edit(allocation);
                  if (value == 'delete') widget.onDelete(allocation.id);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'open', child: Text('Open task')),
                  PopupMenuItem(value: 'edit', child: Text('Edit allocation')),
                  PopupMenuItem(value: 'delete', child: Text('Remove')),
                ],
              ),
            ),
          ),
          for (final date in dates)
            _HoursCell(hours: _hours(allocation, date), capacity: _capacity),
        ],
      ),
    );
  }
}

class _GridHeader extends StatelessWidget {
  const _GridHeader({required this.dates});

  final List<DateTime> dates;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Container(
      color: const Color(0xFFF1F4F8),
      child: Row(
        children: [
          const SizedBox(
            width: 260,
            height: 58,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Person / task',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          for (final date in dates)
            SizedBox(
              width: 76,
              height: 58,
              child: Center(
                child: Text(
                  '${weekdays[date.weekday - 1]}\n${date.day} ${_month(date.month)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _month(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];
}

class _HoursCell extends StatelessWidget {
  const _HoursCell({required this.hours, required this.capacity});

  final double hours;
  final double capacity;

  @override
  Widget build(BuildContext context) {
    final over = hours > capacity;
    return Container(
      key: over ? const Key('capacity-warning-cell') : null,
      width: 76,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: over
            ? BluShift.redBg
            : hours > 0
            ? BluShift.lightBlue
            : Colors.transparent,
        border: const Border(left: BorderSide(color: BluShift.border)),
      ),
      child: hours == 0
          ? Text('–', style: BluShift.mono.copyWith(color: BluShift.faint))
          : Text(
              '${hours.g}h',
              style: BluShift.mono.copyWith(
                color: over ? BluShift.red : BluShift.blueDark,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

extension on double {
  String get g =>
      this == roundToDouble() ? toInt().toString() : toStringAsFixed(1);
}

Future<TaskAllocation?> showAllocationDialog({
  required BuildContext context,
  required String projectId,
  required List<PlanTask> tasks,
  required ScheduleResult schedule,
  TaskAllocation? allocation,
}) {
  return showDialog<TaskAllocation>(
    context: context,
    builder: (context) => _AllocationDialog(
      projectId: projectId,
      tasks: tasks,
      schedule: schedule,
      allocation: allocation,
    ),
  );
}

class _AllocationDialog extends StatefulWidget {
  const _AllocationDialog({
    required this.projectId,
    required this.tasks,
    required this.schedule,
    this.allocation,
  });

  final String projectId;
  final List<PlanTask> tasks;
  final ScheduleResult schedule;
  final TaskAllocation? allocation;

  @override
  State<_AllocationDialog> createState() => _AllocationDialogState();
}

class _AllocationDialogState extends State<_AllocationDialog> {
  final _formKey = GlobalKey<FormState>();
  late String _taskId;
  late final TextEditingController _person;
  late final TextEditingController _role;
  late final TextEditingController _hours;
  late bool _inherits;
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    _taskId = widget.allocation?.taskId ?? widget.tasks.first.id;
    _person = TextEditingController(text: widget.allocation?.person);
    _role = TextEditingController(text: widget.allocation?.role);
    _hours = TextEditingController(
      text: widget.allocation?.hoursPerDay.g ?? '8',
    );
    _inherits = widget.allocation?.inheritsTaskDates ?? true;
    final scheduled = widget.schedule.tasks[_taskId]!;
    _start = widget.allocation?.startDate ?? scheduled.start;
    _end = widget.allocation?.endDate ?? scheduled.end;
  }

  @override
  void dispose() {
    _person.dispose();
    _role.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _selectTask(String id) {
    final scheduled = widget.schedule.tasks[id]!;
    setState(() {
      _taskId = id;
      if (_inherits) {
        _start = scheduled.start;
        _end = scheduled.end;
      }
    });
  }

  Future<void> _pick(bool end) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: end ? _end : _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (selected == null) return;
    setState(() {
      if (end) {
        _end = selected;
      } else {
        _start = selected;
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (!_inherits && _end.isBefore(_start)) return;
    Navigator.of(context).pop(
      TaskAllocation(
        id:
            widget.allocation?.id ??
            'allocation-${DateTime.now().microsecondsSinceEpoch}',
        projectId: widget.projectId,
        taskId: _taskId,
        person: _person.text.trim(),
        personId: widget.allocation?.personId,
        role: _role.text.trim(),
        hoursPerDay: double.parse(_hours.text),
        startDate: _inherits ? null : _start,
        endDate: _inherits ? null : _end,
        inheritsTaskDates: _inherits,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheduled = widget.schedule.tasks[_taskId]!;
    return AlertDialog(
      title: Text(widget.allocation == null ? 'Add person' : 'Edit allocation'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _taskId,
                decoration: const InputDecoration(labelText: 'Task'),
                items: [
                  for (final task in widget.tasks)
                    DropdownMenuItem(value: task.id, child: Text(task.name)),
                ],
                onChanged: (value) => _selectTask(value!),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('allocation-person-field'),
                      controller: _person,
                      decoration: const InputDecoration(labelText: 'Person'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Required'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _role,
                      decoration: const InputDecoration(
                        labelText: 'Role (optional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 120,
                    child: TextFormField(
                      key: const Key('allocation-hours-field'),
                      controller: _hours,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Hours/day'),
                      validator: (value) {
                        final parsed = double.tryParse(value ?? '');
                        return parsed == null || parsed <= 0
                            ? 'Enter hours'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Follow task dates'),
                subtitle: Text(
                  '${formatDate(scheduled.start)} – ${formatDate(scheduled.end)}',
                ),
                value: _inherits,
                onChanged: (value) => setState(() {
                  _inherits = value;
                  if (value) {
                    _start = scheduled.start;
                    _end = scheduled.end;
                  }
                }),
              ),
              if (!_inherits)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pick(false),
                        child: Text('From ${formatDate(_start)}'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pick(true),
                        child: Text('To ${formatDate(_end)}'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-allocation-button'),
          onPressed: _save,
          child: const Text('Save allocation'),
        ),
      ],
    );
  }
}
