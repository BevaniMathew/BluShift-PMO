import 'package:flutter/material.dart';
import 'package:project_planner/features/projects/presentation/create_project_dialog.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';

Future<bool> showPlanRevisionDialog({
  required BuildContext context,
  required List<ScheduleChangeItem> items,
  required DateTime? oldProjectEnd,
  required DateTime? proposedProjectEnd,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Review schedule changes'),
          content: SizedBox(
            width: 680,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Changing the parent or dependencies affects the calculated schedule. Nothing will move until you apply it.',
                  ),
                  const SizedBox(height: 16),
                  for (final item in items)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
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
                          const SizedBox(height: 4),
                          Text(
                            '${formatDate(item.oldStart)}–${formatDate(item.oldEnd)}'
                            '  →  '
                            '${formatDate(item.proposedStart)}–${formatDate(item.proposedEnd)}',
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Project end: '
                    '${oldProjectEnd == null ? 'Not set' : formatDate(oldProjectEnd)}'
                    ' → '
                    '${proposedProjectEnd == null ? 'Not set' : formatDate(proposedProjectEnd)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel changes'),
            ),
            FilledButton(
              key: const Key('apply-plan-revision-button'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Apply changes'),
            ),
          ],
        ),
      ) ??
      false;
}
