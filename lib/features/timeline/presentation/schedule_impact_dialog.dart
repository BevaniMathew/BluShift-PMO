import 'package:flutter/material.dart';
import 'package:project_planner/features/projects/presentation/create_project_dialog.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';

class ImpactDecision {
  const ImpactDecision({required this.confirmed, this.note});

  final bool confirmed;
  final String? note;
}

Future<ImpactDecision?> showScheduleImpactDialog({
  required BuildContext context,
  required PlanTask trigger,
  required DateTime plannedEnd,
  required DateTime actualEnd,
  required DateTime? oldProjectEnd,
  required DateTime? proposedProjectEnd,
  required List<ScheduleChangeItem> items,
}) {
  return showDialog<ImpactDecision>(
    context: context,
    builder: (context) => _ScheduleImpactDialog(
      trigger: trigger,
      plannedEnd: plannedEnd,
      actualEnd: actualEnd,
      oldProjectEnd: oldProjectEnd,
      proposedProjectEnd: proposedProjectEnd,
      items: items,
    ),
  );
}

class _ScheduleImpactDialog extends StatefulWidget {
  const _ScheduleImpactDialog({
    required this.trigger,
    required this.plannedEnd,
    required this.actualEnd,
    required this.oldProjectEnd,
    required this.proposedProjectEnd,
    required this.items,
  });

  final PlanTask trigger;
  final DateTime plannedEnd;
  final DateTime actualEnd;
  final DateTime? oldProjectEnd;
  final DateTime? proposedProjectEnd;
  final List<ScheduleChangeItem> items;

  @override
  State<_ScheduleImpactDialog> createState() => _ScheduleImpactDialogState();
}

class _ScheduleImpactDialogState extends State<_ScheduleImpactDialog> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _finish(bool confirmed) {
    Navigator.of(context).pop(
      ImpactDecision(
        confirmed: confirmed,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final late = widget.actualEnd.isAfter(widget.plannedEnd);
    return AlertDialog(
      title: Text(late ? 'Completed later than planned' : 'Completed early'),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.trigger.name} was planned to finish '
                '${formatDate(widget.plannedEnd)} and completed '
                '${formatDate(widget.actualEnd)}.',
              ),
              const SizedBox(height: 16),
              if (widget.items.isEmpty)
                const Text(
                  'No dependent task dates need to move because another constraint controls the schedule.',
                )
              else
                ...widget.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F6FA),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.taskName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${formatDate(item.oldStart)}–'
                            '${formatDate(item.oldEnd)}  →  '
                            '${formatDate(item.proposedStart)}–'
                            '${formatDate(item.proposedEnd)}',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Project end: '
                '${widget.oldProjectEnd == null ? 'Not set' : formatDate(widget.oldProjectEnd!)}'
                ' → '
                '${widget.proposedProjectEnd == null ? 'Not set' : formatDate(widget.proposedProjectEnd!)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Decision note (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('keep-dependent-dates-button'),
          onPressed: () => _finish(false),
          child: const Text('Keep dependent dates'),
        ),
        FilledButton(
          key: const Key('shift-dependent-dates-button'),
          onPressed: () => _finish(true),
          child: Text(
            late ? 'Move dependent tasks' : 'Pull dependent tasks earlier',
          ),
        ),
      ],
    );
  }
}
