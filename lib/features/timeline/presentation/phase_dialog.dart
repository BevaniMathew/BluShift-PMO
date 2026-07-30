import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';

/// The result of editing a sprint: its name and time-box.
class SprintDraft {
  const SprintDraft({
    required this.name,
    required this.start,
    required this.end,
  });

  final String name;
  final DateTime start;
  final DateTime end;
}

/// Add or edit a sprint (a time-boxed phase). Captures a name and a custom
/// start/end range so sprints can have variable lengths.
Future<SprintDraft?> showSprintDialog(
  BuildContext context, {
  String? initialName,
  required DateTime initialStart,
  required DateTime initialEnd,
}) {
  return showDialog<SprintDraft>(
    context: context,
    builder: (context) {
      var name = initialName ?? '';
      var start = initialStart;
      var end = initialEnd;
      return StatefulBuilder(
        builder: (context, setLocal) {
          Future<void> pick(bool isStart) async {
            final picked = await showDatePicker(
              context: context,
              initialDate: isStart ? start : end,
              firstDate: DateTime(2020),
              lastDate: DateTime(2040),
            );
            if (picked == null) return;
            setLocal(() {
              if (isStart) {
                start = picked;
                if (end.isBefore(start)) end = start;
              } else {
                end = picked.isBefore(start) ? start : picked;
              }
            });
          }

          return AlertDialog(
            title: Text(initialName == null ? 'Add sprint' : 'Edit sprint'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: const Key('sprint-name-field'),
                    autofocus: true,
                    initialValue: initialName,
                    decoration: const InputDecoration(
                      labelText: 'Sprint name',
                      hintText: 'e.g. Sprint 1',
                    ),
                    onChanged: (value) => name = value,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _DatePickField(
                          label: 'Start',
                          value: start,
                          onTap: () => pick(true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DatePickField(
                          label: 'End',
                          value: end,
                          onTap: () => pick(false),
                        ),
                      ),
                    ],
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
                key: const Key('submit-sprint-button'),
                onPressed: () {
                  final trimmed = name.trim();
                  if (trimmed.isEmpty) return;
                  Navigator.of(context).pop(
                    SprintDraft(name: trimmed, start: start, end: end),
                  );
                },
                child: Text(initialName == null ? 'Add sprint' : 'Save sprint'),
              ),
            ],
          );
        },
      );
    },
  );
}

class _DatePickField extends StatelessWidget {
  const _DatePickField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(formatDate(value)),
      ),
    );
  }
}

Future<String?> showPhaseDialog(BuildContext context, {String? initialName}) {
  var phaseName = initialName ?? '';
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(initialName == null ? 'Add phase' : 'Rename phase'),
      content: SizedBox(
        width: 420,
        child: TextFormField(
          key: const Key('phase-name-field'),
          autofocus: true,
          initialValue: initialName,
          decoration: const InputDecoration(
            labelText: 'Phase name',
            hintText: 'e.g. Discovery',
          ),
          onChanged: (value) => phaseName = value,
          onFieldSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.of(context).pop(value.trim());
            }
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('submit-phase-button'),
          onPressed: () {
            if (phaseName.trim().isNotEmpty) {
              Navigator.of(context).pop(phaseName.trim());
            }
          },
          child: Text(initialName == null ? 'Add phase' : 'Save name'),
        ),
      ],
    ),
  );
}
