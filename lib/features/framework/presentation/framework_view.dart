import 'package:flutter/material.dart';
import 'package:project_planner/features/framework/domain/delivery_framework.dart';

class FrameworkView extends StatefulWidget {
  const FrameworkView({super.key});

  @override
  State<FrameworkView> createState() => _FrameworkViewState();
}

class _FrameworkViewState extends State<FrameworkView> {
  final Set<String> _completed = {'1-d-0', '1-d-1', '1-d-3', '1-i-0', '1-c-0'};

  @override
  Widget build(BuildContext context) {
    final total = deliveryFramework.fold<int>(
      0,
      (sum, stage) =>
          sum +
          stage.deliverables.length +
          stage.internalGate.length +
          stage.clientGate.length,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivery framework',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text('${_completed.length} of $total assurance items complete'),
              ],
            ),
            OutlinedButton.icon(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Template library will be connected next.'),
                ),
              ),
              icon: const Icon(Icons.description_outlined),
              label: const Text('Browse templates'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ListView.separated(
            itemCount: deliveryFramework.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final stage = deliveryFramework[index];
              final stageKeys = [
                for (var i = 0; i < stage.deliverables.length; i++)
                  '${stage.number}-d-$i',
                for (var i = 0; i < stage.internalGate.length; i++)
                  '${stage.number}-i-$i',
                for (var i = 0; i < stage.clientGate.length; i++)
                  '${stage.number}-c-$i',
              ];
              final complete = stageKeys.where(_completed.contains).length;
              return Card(
                child: ExpansionTile(
                  initiallyExpanded: index == 0,
                  leading: CircleAvatar(child: Text('${stage.number}')),
                  title: Text(stage.name),
                  subtitle: Text(
                    '$complete of ${stageKeys.length} complete · '
                    'Gate ${stage.number}: ${stage.gateSummary}',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  children: [
                    _ChecklistSection(
                      title: 'Required deliverables',
                      items: stage.deliverables,
                      keyFor: (i) => '${stage.number}-d-$i',
                      completed: _completed,
                      onChanged: _toggle,
                    ),
                    _ChecklistSection(
                      title: 'Internal gate · BluShift',
                      items: stage.internalGate,
                      keyFor: (i) => '${stage.number}-i-$i',
                      completed: _completed,
                      onChanged: _toggle,
                    ),
                    _ChecklistSection(
                      title: 'Client gate',
                      items: stage.clientGate,
                      keyFor: (i) => '${stage.number}-c-$i',
                      completed: _completed,
                      onChanged: _toggle,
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

  void _toggle(String key, bool value) {
    setState(() {
      value ? _completed.add(key) : _completed.remove(key);
    });
  }
}

class _ChecklistSection extends StatelessWidget {
  const _ChecklistSection({
    required this.title,
    required this.items,
    required this.keyFor,
    required this.completed,
    required this.onChanged,
  });

  final String title;
  final List<String> items;
  final String Function(int index) keyFor;
  final Set<String> completed;
  final void Function(String key, bool value) onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (var index = 0; index < items.length; index++)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: completed.contains(keyFor(index)),
              title: Text(items[index]),
              secondary: index < 2
                  ? const Icon(Icons.attach_file, size: 18)
                  : null,
              onChanged: (value) => onChanged(keyFor(index), value ?? false),
            ),
        ],
      ),
    );
  }
}
