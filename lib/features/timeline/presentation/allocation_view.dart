import 'package:flutter/material.dart';
import 'package:project_planner/core/download/download.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/features/people/people_repository.dart';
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
    required this.people,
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
  final PeopleRepository people;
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

  /// The visible weekdays grouped into weeks (each starting Monday), so the grid
  /// can show a weekly total column after each week.
  List<List<DateTime>> get _weeks {
    final weeks = <List<DateTime>>[];
    for (final date in _dates) {
      if (weeks.isEmpty || date.weekday == DateTime.monday) {
        weeks.add(<DateTime>[date]);
      } else {
        weeks.last.add(date);
      }
    }
    return weeks;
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

  // Null when the allocation follows a task that no longer has a schedule entry
  // (deleted or turned into a milestone after the allocation was made). Callers
  // treat that as zero demand rather than crashing the whole board.
  DateTime? _start(TaskAllocation allocation) => allocation.inheritsTaskDates
      ? widget.schedule.tasks[allocation.taskId]?.start
      : allocation.startDate;

  DateTime? _end(TaskAllocation allocation) => allocation.inheritsTaskDates
      ? widget.schedule.tasks[allocation.taskId]?.end
      : allocation.endDate;

  double _hours(TaskAllocation allocation, DateTime date) {
    final start = _start(allocation);
    final end = _end(allocation);
    if (start == null || end == null) return 0;
    if (date.isBefore(start) || date.isAfter(end)) return 0;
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
      people: widget.people.getPeople(),
      allocation: allocation,
    );
    if (result != null) widget.onSave(result);
  }

  List<_PersonGroup> _groups() {
    final map = <String, _PersonGroup>{};
    for (final a in widget.allocations) {
      final person = widget.people.byIdOrName(a.personId, a.person);
      final key = person?.id ?? a.personId ?? a.person.toLowerCase();
      map.putIfAbsent(
        key,
        () => _PersonGroup(
          key: key,
          name: person?.name ?? a.person,
          capacity: person?.dailyCapacityHours ?? _capacity,
          hasRate: (person?.costRate ?? 0) > 0,
        ),
      ).items.add(a);
    }
    return map.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    final dates = _dates;
    final weeks = _weeks;
    final groups = _groups();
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
                  'Planned hours per working day · flags days above a '
                  "person's daily capacity",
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
          child: groups.isEmpty
              ? const Center(
                  child: Text('Add a person allocation to see daily demand.'),
                )
              : Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: 260 + dates.length * 76 + weeks.length * 84,
                      child: ListView(
                        children: [
                          _GridHeader(weeks: weeks),
                          for (final group in groups) ...[
                            _personRow(group, weeks),
                            if (_expandedPeople.contains(group.key))
                              ...group.items.map(
                                (item) =>
                                    _contributionRow(item, group, weeks),
                              ),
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

  double _sumHours(List<TaskAllocation> items, DateTime date) =>
      items.fold(0, (sum, item) => sum + _hours(item, date));

  Widget _personRow(_PersonGroup group, List<List<DateTime>> weeks) {
    final items = group.items;
    final expanded = _expandedPeople.contains(group.key);
    return Container(
      key: Key('allocation-person-${group.name}'),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE6E9EF))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            height: 62,
            child: ListTile(
              key: Key('allocation-person-toggle-${group.name}'),
              dense: true,
              leading: CircleAvatar(child: Text(group.name[0].toUpperCase())),
              title: Text(
                group.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                group.hasRate
                    ? '${items.length} task contribution(s)'
                    : '${items.length} task(s) · no cost rate set',
                style: group.hasRate
                    ? null
                    : const TextStyle(color: BluShift.amber),
              ),
              trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
              onTap: () => setState(() {
                expanded
                    ? _expandedPeople.remove(group.key)
                    : _expandedPeople.add(group.key);
              }),
            ),
          ),
          for (final week in weeks) ...[
            for (final date in week)
              _HoursCell(
                hours: _sumHours(items, date),
                capacity: group.capacity,
              ),
            _TotalCell(
              hours: week.fold(0, (sum, date) => sum + _sumHours(items, date)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _contributionRow(
    TaskAllocation allocation,
    _PersonGroup group,
    List<List<DateTime>> weeks,
  ) {
    final task = widget.tasks
        .where((candidate) => candidate.id == allocation.taskId)
        .firstOrNull;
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
              title: Text(task?.name ?? 'Removed task'),
              subtitle: Text(
                allocation.role.isEmpty
                    ? '${allocation.hoursPerDay.g}h/day'
                    : '${allocation.role} · ${allocation.hoursPerDay.g}h/day',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'open' && task != null) widget.onOpenTask(task);
                  if (value == 'edit') _edit(allocation);
                  if (value == 'delete') widget.onDelete(allocation.id);
                },
                itemBuilder: (_) => [
                  if (task != null)
                    const PopupMenuItem(value: 'open', child: Text('Open task')),
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit allocation'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Remove')),
                ],
              ),
            ),
          ),
          for (final week in weeks) ...[
            for (final date in week)
              _HoursCell(
                hours: _hours(allocation, date),
                capacity: group.capacity,
              ),
            _TotalCell(
              hours: week.fold(
                0,
                (sum, date) => sum + _hours(allocation, date),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A person's rolled-up allocation rows, resolved to a real [Person] so the
/// board can use their actual daily capacity and flag a missing cost rate.
class _PersonGroup {
  _PersonGroup({
    required this.key,
    required this.name,
    required this.capacity,
    required this.hasRate,
  });

  final String key;
  final String name;
  final double capacity;
  final bool hasRate;
  final List<TaskAllocation> items = [];
}

class _GridHeader extends StatelessWidget {
  const _GridHeader({required this.weeks});

  final List<List<DateTime>> weeks;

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
          for (final week in weeks) ...[
            for (final date in week)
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
            const SizedBox(
              width: 84,
              height: 58,
              child: Center(
                child: Text(
                  'Week\ntotal',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: BluShift.body,
                  ),
                ),
              ),
            ),
          ],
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

/// A per-week total cell, sitting after each week's day cells.
class _TotalCell extends StatelessWidget {
  const _TotalCell({required this.hours});

  final double hours;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 54,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFF1F4F8),
        border: Border(left: BorderSide(color: BluShift.border)),
      ),
      child: hours == 0
          ? Text('–', style: BluShift.mono.copyWith(color: BluShift.faint))
          : Text(
              '${hours.g}h',
              style: BluShift.mono.copyWith(
                fontWeight: FontWeight.w700,
                color: BluShift.ink,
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
  required List<Person> people,
  TaskAllocation? allocation,
}) {
  return showDialog<TaskAllocation>(
    context: context,
    builder: (context) => _AllocationDialog(
      projectId: projectId,
      tasks: tasks,
      schedule: schedule,
      people: people,
      allocation: allocation,
    ),
  );
}

class _AllocationDialog extends StatefulWidget {
  const _AllocationDialog({
    required this.projectId,
    required this.tasks,
    required this.schedule,
    required this.people,
    this.allocation,
  });

  final String projectId;
  final List<PlanTask> tasks;
  final ScheduleResult schedule;
  final List<Person> people;
  final TaskAllocation? allocation;

  @override
  State<_AllocationDialog> createState() => _AllocationDialogState();
}

class _AllocationDialogState extends State<_AllocationDialog> {
  final _formKey = GlobalKey<FormState>();
  late String _taskId;
  String? _personId;
  late final TextEditingController _role;
  late final TextEditingController _hours;
  late bool _inherits;
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    _taskId = widget.allocation?.taskId ?? widget.tasks.first.id;
    _personId = _resolvePersonId(widget.allocation);
    _role = TextEditingController(text: widget.allocation?.role);
    _hours = TextEditingController(
      text: widget.allocation?.hoursPerDay.g ?? '8',
    );
    _inherits = widget.allocation?.inheritsTaskDates ?? true;
    final scheduled = widget.schedule.tasks[_taskId];
    _start = widget.allocation?.startDate ?? scheduled?.start ?? DateTime.now();
    _end = widget.allocation?.endDate ?? scheduled?.end ?? _start;
  }

  /// Match an existing allocation to a person by stored id first, then by name
  /// (legacy data), so editing preselects the right person.
  String? _resolvePersonId(TaskAllocation? allocation) {
    if (allocation == null) return null;
    for (final p in widget.people) {
      if (p.id == allocation.personId) return p.id;
    }
    for (final p in widget.people) {
      if (p.name.toLowerCase() == allocation.person.toLowerCase()) return p.id;
    }
    return null;
  }

  @override
  void dispose() {
    _role.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _selectTask(String id) {
    final scheduled = widget.schedule.tasks[id];
    setState(() {
      _taskId = id;
      if (_inherits && scheduled != null) {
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
    if (_personId == null) return;
    if (!_inherits && _end.isBefore(_start)) return;
    final person = widget.people.firstWhere((p) => p.id == _personId);
    Navigator.of(context).pop(
      TaskAllocation(
        id:
            widget.allocation?.id ??
            'allocation-${DateTime.now().microsecondsSinceEpoch}',
        projectId: widget.projectId,
        taskId: _taskId,
        person: person.name,
        personId: person.id,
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
    final scheduled = widget.schedule.tasks[_taskId];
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
                    child: DropdownButtonFormField<String>(
                      key: const Key('allocation-person-field'),
                      initialValue: _personId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Person'),
                      items: [
                        for (final p in widget.people)
                          DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              p.costRate <= 0 ? '${p.name} · no cost rate' : p.name,
                            ),
                          ),
                      ],
                      validator: (value) => value == null ? 'Required' : null,
                      onChanged: (value) {
                        final person = widget.people
                            .where((p) => p.id == value)
                            .firstOrNull;
                        setState(() {
                          _personId = value;
                          if (person != null && _role.text.trim().isEmpty) {
                            _role.text = person.jobTitle;
                          }
                        });
                      },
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
                  scheduled == null
                      ? '${formatDate(_start)} – ${formatDate(_end)}'
                      : '${formatDate(scheduled.start)} – ${formatDate(scheduled.end)}',
                ),
                value: _inherits,
                onChanged: (value) => setState(() {
                  _inherits = value;
                  if (value && scheduled != null) {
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
