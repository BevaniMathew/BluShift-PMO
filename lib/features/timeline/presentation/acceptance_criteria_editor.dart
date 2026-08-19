import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';

/// Editor for a task's acceptance criteria (its definition of done).
///
/// Two modes, matching the PM/developer boundary:
/// * [editable] true (PM): add, remove and rewrite criteria.
/// * [editable] false (developer): criteria text is locked, but each item can
///   still be ticked [AcceptanceCriterion.met] as the work is completed.
///
/// The current list is surfaced via [onChanged]; the caller persists it when the
/// dialog is saved.
class AcceptanceCriteriaEditor extends StatefulWidget {
  const AcceptanceCriteriaEditor({
    super.key,
    required this.criteria,
    required this.onChanged,
    this.editable = false,
  });

  final List<AcceptanceCriterion> criteria;
  final ValueChanged<List<AcceptanceCriterion>> onChanged;
  final bool editable;

  @override
  State<AcceptanceCriteriaEditor> createState() =>
      _AcceptanceCriteriaEditorState();
}

class _AcceptanceCriteriaEditorState extends State<AcceptanceCriteriaEditor> {
  late List<AcceptanceCriterion> _items;
  final _controllers = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    _items = [...widget.criteria];
    for (final item in _items) {
      _controllers[item.id] = TextEditingController(text: item.text);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged(_items);

  void _toggle(String id, bool met) {
    setState(() {
      _items = [
        for (final item in _items)
          item.id == id ? item.copyWith(met: met) : item,
      ];
    });
    _emit();
  }

  void _editText(String id, String text) {
    _items = [
      for (final item in _items)
        item.id == id ? item.copyWith(text: text) : item,
    ];
    _emit();
  }

  void _add() {
    final id = 'ac-${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _items = [..._items, AcceptanceCriterion(id: id, text: '')];
      _controllers[id] = TextEditingController();
    });
    _emit();
  }

  void _remove(String id) {
    setState(() {
      _items = _items.where((item) => item.id != id).toList();
      _controllers.remove(id)?.dispose();
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final metCount = _items.where((item) => item.met).length;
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
          Row(
            children: [
              Text('ACCEPTANCE CRITERIA', style: BluShift.sectionLabel),
              const Spacer(),
              if (_items.isNotEmpty)
                Text(
                  '$metCount / ${_items.length} met',
                  style: BluShift.mono.copyWith(
                    fontSize: 12,
                    color: metCount == _items.length
                        ? BluShift.green
                        : BluShift.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                widget.editable
                    ? 'No criteria yet. Add what "done" means for this task.'
                    : 'No acceptance criteria set for this task.',
                style: const TextStyle(color: BluShift.muted),
              ),
            )
          else
            for (final item in _items) _row(item),
          if (widget.editable) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('add-criterion-button'),
                onPressed: _add,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add criterion'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(AcceptanceCriterion item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 34,
            child: Checkbox(
              key: Key('criterion-check-${item.id}'),
              value: item.met,
              onChanged: (value) => _toggle(item.id, value ?? false),
            ),
          ),
          Expanded(
            child: widget.editable
                ? TextField(
                    controller: _controllers[item.id],
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Criterion…',
                    ),
                    onChanged: (text) => _editText(item.id, text),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      item.text,
                      style: TextStyle(
                        color: BluShift.body,
                        decoration: item.met
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: BluShift.muted,
                      ),
                    ),
                  ),
          ),
          if (widget.editable)
            IconButton(
              key: Key('criterion-remove-${item.id}'),
              tooltip: 'Remove',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18, color: BluShift.muted),
              onPressed: () => _remove(item.id),
            ),
        ],
      ),
    );
  }
}
