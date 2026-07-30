import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/framework/domain/delivery_framework.dart';

/// Per-project delivery framework. Shows only the assurance items the project
/// tracks (seeded from its recipe at setup), grouped by stage. Completion state
/// is persisted on the project via [onToggle].
class FrameworkView extends StatelessWidget {
  const FrameworkView({
    super.key,
    required this.selectedItemIds,
    required this.completedItemIds,
    required this.onToggle,
  });

  final List<String> selectedItemIds;
  final List<String> completedItemIds;
  final void Function(String itemId, bool complete) onToggle;

  @override
  Widget build(BuildContext context) {
    final selected = selectedItemIds.toSet();
    final completed = completedItemIds.toSet();

    // Stages that carry at least one selected item, in catalog order.
    final stages = [
      for (final stage in deliveryFramework)
        if (stage.items.any((i) => selected.contains(i.id))) stage,
    ];

    final total = selected.length;
    final done = completed.where(selected.contains).length;

    if (stages.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Text(
            'No framework items are configured for this project.\n'
            'Set them up in Admin → Project recipes, or add them at project setup.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Delivery framework',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text('$done of $total assurance items complete'),
                ],
              ),
            ),
            _ProgressPill(done: done, total: total),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ListView.separated(
            itemCount: stages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final stage = stages[index];
              final stageItems = stage.items
                  .where((i) => selected.contains(i.id))
                  .toList();
              final complete = stageItems
                  .where((i) => completed.contains(i.id))
                  .length;
              return Card(
                child: ExpansionTile(
                  initiallyExpanded: index == 0,
                  leading: CircleAvatar(child: Text('${stage.number}')),
                  title: Text(stage.name),
                  subtitle: Text(
                    '$complete of ${stageItems.length} complete · '
                    'Gate ${stage.number}: ${stage.gateSummary}',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  children: [
                    for (final kind in GateKind.values)
                      _ChecklistSection(
                        title: kind.label,
                        items: stageItems
                            .where((i) => i.kind == kind)
                            .toList(),
                        completed: completed,
                        onToggle: onToggle,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProgressPill extends StatelessWidget {
  const _ProgressPill({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0 : (done * 100 / total).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: BluShift.lightBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$pct%',
        style: BluShift.mono.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: BluShift.blueDark,
        ),
      ),
    );
  }
}

class _ChecklistSection extends StatelessWidget {
  const _ChecklistSection({
    required this.title,
    required this.items,
    required this.completed,
    required this.onToggle,
  });

  final String title;
  final List<CatalogItem> items;
  final Set<String> completed;
  final void Function(String itemId, bool complete) onToggle;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final item in items)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: completed.contains(item.id),
              title: Text(item.label),
              secondary: item.kind == GateKind.deliverable
                  ? const Icon(Icons.attach_file, size: 18)
                  : null,
              onChanged: (value) => onToggle(item.id, value ?? false),
            ),
        ],
      ),
    );
  }
}
