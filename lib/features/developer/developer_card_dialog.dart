import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:project_planner/features/timeline/presentation/acceptance_criteria_editor.dart';
import 'package:project_planner/features/timeline/presentation/assignees_editor.dart';
import 'package:project_planner/features/timeline/presentation/task_activity.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// The developer's restricted view of a task. They can update progress, health
/// (incl. flag Blocked), post feedback, and mark their work complete — but
/// everything structural (dates, dependencies, phase) is read-only. Completing
/// off-plan defers the shift/hold decision to the PM (awaitingDecision).
Future<PlanTask?> showDeveloperCard({
  required BuildContext context,
  required PlanTask task,
  required ScheduledTask? scheduled,
  required String projectName,
  required String phaseName,
  required List<String> dependencyNames,
  required String authorName,
  required List<TaskAllocation> assignees,
  required List<Person> people,
  required ValueChanged<List<TaskNote>> onNotesChanged,
}) {
  return showDialog<PlanTask>(
    context: context,
    builder: (context) => _DeveloperCard(
      task: task,
      scheduled: scheduled,
      projectName: projectName,
      phaseName: phaseName,
      dependencyNames: dependencyNames,
      authorName: authorName,
      assignees: assignees,
      people: people,
      onNotesChanged: onNotesChanged,
    ),
  );
}

class _DeveloperCard extends StatefulWidget {
  const _DeveloperCard({
    required this.task,
    required this.scheduled,
    required this.projectName,
    required this.phaseName,
    required this.dependencyNames,
    required this.authorName,
    required this.assignees,
    required this.people,
    required this.onNotesChanged,
  });

  final PlanTask task;
  final ScheduledTask? scheduled;
  final String projectName;
  final String phaseName;
  final List<String> dependencyNames;
  final String authorName;
  final List<TaskAllocation> assignees;
  final List<Person> people;
  final ValueChanged<List<TaskNote>> onNotesChanged;

  @override
  State<_DeveloperCard> createState() => _DeveloperCardState();
}

class _DeveloperCardState extends State<_DeveloperCard> {
  late final TextEditingController _progress;
  late TaskHealth _health;
  DateTime? _actualEnd;
  late List<TaskNote> _notes;
  late List<AcceptanceCriterion> _criteria;

  @override
  void initState() {
    super.initState();
    _progress = TextEditingController(text: '${widget.task.percentComplete}');
    _health = widget.task.health;
    _actualEnd = widget.task.actualEndDate;
    _notes = widget.task.notes;
    _criteria = [...widget.task.acceptanceCriteria];
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  DateTime? get _committedEnd =>
      widget.scheduled?.end ?? widget.task.baselineEndDate;

  Future<void> _pickActualEnd() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _actualEnd ?? _committedEnd ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (selected == null) return;
    setState(() {
      _actualEnd = selected;
      _progress.text = '100';
    });
  }

  Future<void> _save() async {
    final done = _actualEnd != null;
    // Soft definition-of-done gate: completing with unmet acceptance criteria is
    // allowed, but the developer is warned first so nothing is closed by
    // accident.
    if (done) {
      final unmet = _criteria.where((c) => !c.met).length;
      if (unmet > 0) {
        final proceed = await _confirmIncompleteCriteria(unmet);
        if (proceed != true) return;
      }
    }
    if (!mounted) return;
    final progress = done
        ? 100
        : (int.tryParse(_progress.text) ?? widget.task.percentComplete).clamp(
            0,
            100,
          );
    final committed = _committedEnd;
    final awaiting =
        done &&
        committed != null &&
        !(_actualEnd!.year == committed.year &&
            _actualEnd!.month == committed.month &&
            _actualEnd!.day == committed.day);
    Navigator.of(context).pop(
      widget.task.copyWith(
        percentComplete: progress,
        health: _health,
        actualEndDate: _actualEnd,
        executionStatus: done
            ? TaskExecutionStatus.done
            : progress > 0
            ? TaskExecutionStatus.inProgress
            : TaskExecutionStatus.notStarted,
        notes: _notes,
        awaitingDecision: awaiting,
        acceptanceCriteria: _criteria,
      ),
    );
  }

  Future<bool?> _confirmIncompleteCriteria(int unmet) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: BluShift.amber),
        title: const Text('Acceptance criteria not all met'),
        content: SizedBox(
          width: 420,
          child: Text(
            '$unmet acceptance criter${unmet == 1 ? 'ion is' : 'ia are'} not '
            'ticked. You can still mark this complete, but the definition of '
            'done is unmet.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Go back'),
          ),
          FilledButton(
            key: const Key('confirm-incomplete-criteria'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Complete anyway'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheduled = widget.scheduled;
    return AlertDialog(
      title: Text(widget.task.name),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Read-only context
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BluShift.wash,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BluShift.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ctx('Project', widget.projectName),
                    _ctx('Phase', widget.phaseName),
                    if (scheduled != null)
                      _ctx(
                        'Planned',
                        '${formatDate(scheduled.start)} – ${formatDate(scheduled.end)}',
                      ),
                    _ctx(
                      'Depends on',
                      widget.dependencyNames.isEmpty
                          ? 'Nothing'
                          : widget.dependencyNames.join(', '),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(Icons.lock_outline, size: 15, color: BluShift.muted),
                          SizedBox(width: 6),
                          Text(
                            'Dates & scope are managed by your PM',
                            style: TextStyle(color: BluShift.muted, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.task.description.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: BluShift.wash,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: BluShift.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('DETAILS', style: BluShift.sectionLabel),
                      const SizedBox(height: 8),
                      Text(
                        widget.task.description,
                        style: const TextStyle(color: BluShift.body),
                      ),
                    ],
                  ),
                ),
              ],
              if (widget.task.acceptanceCriteria.isNotEmpty) ...[
                const SizedBox(height: 16),
                AcceptanceCriteriaEditor(
                  editable: false,
                  criteria: _criteria,
                  onChanged: (value) => _criteria = value,
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('dev-progress-field'),
                      controller: _progress,
                      keyboardType: TextInputType.number,
                      enabled: _actualEnd == null,
                      decoration: const InputDecoration(
                        labelText: 'Progress',
                        suffixText: '%',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<TaskHealth>(
                      key: const Key('dev-health-field'),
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
                      onChanged: (v) => setState(() => _health = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InkWell(
                key: const Key('dev-actual-end-field'),
                onTap: _pickActualEnd,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Mark complete (actual end date)',
                    suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                  ),
                  child: Text(
                    _actualEnd == null
                        ? 'Not completed'
                        : formatDate(_actualEnd!),
                  ),
                ),
              ),
              if (_actualEnd != null && _isOffPlan())
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: _OffPlanNote(),
                ),
              const SizedBox(height: 16),
              AssigneesEditor(
                assignees: widget.assignees,
                people: widget.people,
                projectId: widget.task.projectId,
                taskId: widget.task.id,
                onAssign: (_) {},
                onUnassign: (_) {},
                editable: false,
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
          key: const Key('dev-save-button'),
          onPressed: _save,
          child: const Text('Save update'),
        ),
      ],
    );
  }

  bool _isOffPlan() {
    final c = _committedEnd;
    if (_actualEnd == null || c == null) return false;
    return !(_actualEnd!.year == c.year &&
        _actualEnd!.month == c.month &&
        _actualEnd!.day == c.day);
  }

  Widget _ctx(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label.toUpperCase(), style: BluShift.sectionLabel),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: BluShift.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OffPlanNote extends StatelessWidget {
  const _OffPlanNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: BluShift.purpleBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BluShift.purple.withValues(alpha: 0.3)),
      ),
      child: const Row(
        children: [
          Icon(Icons.gavel_outlined, size: 16, color: BluShift.purple),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'This differs from the planned date. Your PM will review whether '
              'dependent work shifts.',
              style: TextStyle(color: BluShift.purple, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
