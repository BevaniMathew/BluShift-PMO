import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';

/// Manages who is assigned to a task and their hours/day. Each assignee is a
/// [TaskAllocation], so assignment flows straight to the Allocation board and
/// Commercials cost. Read-only when [editable] is false.
class AssigneesEditor extends StatefulWidget {
  const AssigneesEditor({
    super.key,
    required this.assignees,
    required this.people,
    required this.projectId,
    required this.taskId,
    required this.onAssign,
    required this.onUnassign,
    this.editable = true,
  });

  final List<TaskAllocation> assignees;
  final List<Person> people;
  final String projectId;
  final String taskId;
  final ValueChanged<TaskAllocation> onAssign;
  final ValueChanged<String> onUnassign;
  final bool editable;

  @override
  State<AssigneesEditor> createState() => _AssigneesEditorState();
}

class _AssigneesEditorState extends State<AssigneesEditor> {
  late List<TaskAllocation> _assignees;

  /// The picked person's stable id (not their name), so the allocation links to
  /// a real Person and its cost rate can never be lost to a name mismatch.
  String? _pendingPersonId;
  int _pendingHours = 8;

  @override
  void initState() {
    super.initState();
    _assignees = [...widget.assignees];
  }

  void _add() {
    final id = _pendingPersonId;
    if (id == null) return;
    final person = widget.people.where((p) => p.id == id).firstOrNull;
    if (person == null) return;
    final allocation = TaskAllocation(
      id: 'alloc-${DateTime.now().microsecondsSinceEpoch}',
      projectId: widget.projectId,
      taskId: widget.taskId,
      personId: person.id,
      person: person.name,
      role: person.jobTitle,
      hoursPerDay: _pendingHours.toDouble(),
    );
    setState(() {
      _assignees = [..._assignees, allocation];
      _pendingPersonId = null;
    });
    widget.onAssign(allocation);
  }

  void _remove(TaskAllocation a) {
    setState(() => _assignees = _assignees.where((x) => x.id != a.id).toList());
    widget.onUnassign(a.id);
  }

  @override
  Widget build(BuildContext context) {
    final assignedIds = _assignees.map((a) => a.personId).whereType<String>().toSet();
    final assignedNames = _assignees.map((a) => a.person.toLowerCase()).toSet();
    final available = widget.people
        .where(
          (p) =>
              !assignedIds.contains(p.id) &&
              !assignedNames.contains(p.name.toLowerCase()),
        )
        .toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BluShift.wash,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BluShift.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ASSIGNED PEOPLE', style: BluShift.sectionLabel),
          const SizedBox(height: 12),
          if (_assignees.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                'No one assigned yet.',
                style: TextStyle(color: BluShift.muted),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in _assignees)
                  _AssigneeChip(
                    allocation: a,
                    editable: widget.editable,
                    onRemove: () => _remove(a),
                  ),
              ],
            ),
          if (widget.editable) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: const Key('assignee-person-field'),
                    initialValue: _pendingPersonId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Add a person',
                    ),
                    items: [
                      for (final p in available)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            p.costRate <= 0 ? '${p.name} · no cost rate' : p.name,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _pendingPersonId = v),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 96,
                  child: _HoursStepper(
                    value: _pendingHours,
                    onChanged: (v) => setState(() => _pendingHours = v),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  key: const Key('add-assignee-button'),
                  onPressed: _pendingPersonId == null ? null : _add,
                  child: const Text('Add'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AssigneeChip extends StatelessWidget {
  const _AssigneeChip({
    required this.allocation,
    required this.editable,
    required this.onRemove,
  });

  final TaskAllocation allocation;
  final bool editable;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BluShift.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BluShift.lightBlue,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              allocation.person.characters.first.toUpperCase(),
              style: const TextStyle(
                color: BluShift.blueDark,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            allocation.person,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(width: 6),
          Text(
            '${allocation.hoursPerDay.round()}h/day',
            style: BluShift.mono.copyWith(fontSize: 11, color: BluShift.muted),
          ),
          if (editable)
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.close, size: 15),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _HoursStepper extends StatelessWidget {
  const _HoursStepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.fromLTRB(10, 8, 6, 8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${value}h',
            style: BluShift.mono.copyWith(fontSize: 13, color: BluShift.ink),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: value < 12 ? () => onChanged(value + 1) : null,
                child: const Icon(Icons.keyboard_arrow_up, size: 16),
              ),
              InkWell(
                onTap: value > 1 ? () => onChanged(value - 1) : null,
                child: const Icon(Icons.keyboard_arrow_down, size: 16),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
