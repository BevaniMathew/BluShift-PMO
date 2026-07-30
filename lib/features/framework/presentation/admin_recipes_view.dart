import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/framework/data/recipe_repository.dart';
import 'package:project_planner/features/framework/domain/delivery_framework.dart';
import 'package:project_planner/features/framework/domain/project_recipe.dart';
import 'package:project_planner/features/projects/domain/project.dart';

/// Admin control point for the per-engagement-type recipes. Pick a type on the
/// left; tick the stages and assurance items that appear when a project of that
/// type is created. Changes are the pre-fill at setup, not a hard lock.
class AdminRecipesView extends StatefulWidget {
  const AdminRecipesView({super.key, required this.recipeRepository});

  final RecipeRepository recipeRepository;

  @override
  State<AdminRecipesView> createState() => _AdminRecipesViewState();
}

class _AdminRecipesViewState extends State<AdminRecipesView> {
  static const _order = [
    EngagementType.fullDelivery,
    EngagementType.build,
    EngagementType.implementation,
    EngagementType.discovery,
    EngagementType.retainer,
    EngagementType.startupBuild,
    EngagementType.enhancementBucket,
  ];

  late EngagementType _type;
  late Set<int> _stages;
  late Set<String> _items;
  late int _sprintLengthWeeks;
  late int _sprintCount;
  late int _featuresPerSprint;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _type = _order.first;
    _load(_type);
  }

  void _load(EngagementType type) {
    final recipe = widget.recipeRepository.getRecipe(type);
    _type = type;
    _stages = {...recipe.enabledStageNumbers};
    _items = {...recipe.enabledItemIds};
    _sprintLengthWeeks = recipe.sprintLengthWeeks;
    _sprintCount = recipe.sprintCount;
    _featuresPerSprint = recipe.featuresPerSprint;
    _dirty = false;
  }

  bool get _isSprint => _type.deliveryModel == DeliveryModel.sprints;

  void _select(EngagementType type) {
    if (type == _type) return;
    setState(() => _load(type));
  }

  void _toggleStage(int number, bool on) {
    setState(() {
      final stageItems = itemIdsForStages({number});
      if (on) {
        _stages.add(number);
        _items.addAll(stageItems); // default the whole stage on
      } else {
        _stages.remove(number);
        _items.removeAll(stageItems);
      }
      _dirty = true;
    });
  }

  void _toggleItem(String id, bool on) {
    setState(() {
      on ? _items.add(id) : _items.remove(id);
      _dirty = true;
    });
  }

  void _save() {
    widget.recipeRepository.saveRecipe(
      ProjectRecipe(
        engagementType: _type,
        enabledStageNumbers: {..._stages},
        enabledItemIds: {..._items},
        sprintLengthWeeks: _sprintLengthWeeks,
        sprintCount: _sprintCount,
        featuresPerSprint: _featuresPerSprint,
      ),
    );
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${_type.label} recipe saved')));
  }

  void _resetToDefault() {
    setState(() {
      final recipe = defaultRecipeFor(_type);
      _stages = {...recipe.enabledStageNumbers};
      _items = {...recipe.enabledItemIds};
      _sprintLengthWeeks = recipe.sprintLengthWeeks;
      _sprintCount = recipe.sprintCount;
      _featuresPerSprint = recipe.featuresPerSprint;
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ADMIN', style: BluShift.sectionLabel),
        const SizedBox(height: 8),
        Text('Project recipes', style: Theme.of(context).textTheme.displaySmall),
        const SizedBox(height: 6),
        Text(
          'Control what each engagement type carries when a project is created. '
          'This is the default the PM sees at setup — they can still adjust per project.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 20),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 240, child: _typeList()),
              const SizedBox(width: 20),
              Expanded(child: _editor()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _typeList() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: ListView(
          children: [
            for (final type in _order)
              _TypeRow(
                type: type,
                selected: type == _type,
                itemCount: widget.recipeRepository
                    .getRecipe(type)
                    .enabledItemIds
                    .length,
                onTap: () => _select(type),
              ),
          ],
        ),
      ),
    );
  }

  Widget _editor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _editorHeader(),
        const SizedBox(height: 12),
        if (_isSprint) ...[
          _SprintDefaultsCard(
            lengthWeeks: _sprintLengthWeeks,
            count: _sprintCount,
            featuresPerSprint: _featuresPerSprint,
            onLength: (v) => setState(() {
              _sprintLengthWeeks = v;
              _dirty = true;
            }),
            onCount: (v) => setState(() {
              _sprintCount = v;
              _dirty = true;
            }),
            onFeatures: (v) => setState(() {
              _featuresPerSprint = v;
              _dirty = true;
            }),
          ),
          const SizedBox(height: 12),
          Text('ASSURANCE CHECKLIST', style: BluShift.sectionLabel),
          const SizedBox(height: 6),
          Text(
            'Sprint engagements do not run staged phases. Tick the items this '
            'type should track across its sprints.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
        ],
        Expanded(
          child: ListView(
            children: [
              for (final stage in deliveryFramework)
                _StageCard(
                  stage: stage,
                  stageSelectable: !_isSprint,
                  stageOn: _isSprint || _stages.contains(stage.number),
                  items: _items,
                  onToggleStage: (on) => _toggleStage(stage.number, on),
                  onToggleItem: _toggleItem,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _editorHeader() {
    final stageCount = _stages.length;
    final summary = _isSprint
        ? '${_items.length} assurance items · sprint-based'
        : '$stageCount stage${stageCount == 1 ? '' : 's'} · ${_items.length} items';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_type.label, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(summary, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: _resetToDefault,
          icon: const Icon(Icons.restart_alt, size: 18),
          label: const Text('Reset to default'),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _dirty ? _save : null,
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Save recipe'),
        ),
      ],
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({
    required this.type,
    required this.selected,
    required this.itemCount,
    required this.onTap,
  });

  final EngagementType type;
  final bool selected;
  final int itemCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sprint = type.deliveryModel == DeliveryModel.sprints;
    return Material(
      color: selected ? BluShift.lightBlue : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                sprint ? Icons.bolt_outlined : Icons.layers_outlined,
                size: 18,
                color: selected ? BluShift.blue : BluShift.faint,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected ? BluShift.navy : BluShift.ink,
                      ),
                    ),
                    Text(
                      '$itemCount items',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: BluShift.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stage,
    required this.stageSelectable,
    required this.stageOn,
    required this.items,
    required this.onToggleStage,
    required this.onToggleItem,
  });

  final DeliveryStage stage;
  final bool stageSelectable;
  final bool stageOn;
  final Set<String> items;
  final ValueChanged<bool> onToggleStage;
  final void Function(String id, bool on) onToggleItem;

  @override
  Widget build(BuildContext context) {
    final stageItems = stage.items;
    final onCount = stageItems.where((i) => items.contains(i.id)).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (stageSelectable)
                  Checkbox(
                    value: stageOn,
                    onChanged: (v) => onToggleStage(v ?? false),
                  )
                else
                  const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${stage.number}. ${stage.name}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Text(
                  '$onCount / ${stageItems.length}',
                  style: BluShift.mono.copyWith(
                    fontSize: 12.5,
                    color: BluShift.muted,
                  ),
                ),
              ],
            ),
            if (stageOn) ...[
              const Divider(height: 16),
              for (final kind in GateKind.values)
                _kindGroup(context, kind, stageItems),
            ],
          ],
        ),
      ),
    );
  }

  Widget _kindGroup(
    BuildContext context,
    GateKind kind,
    List<CatalogItem> stageItems,
  ) {
    final group = stageItems.where((i) => i.kind == kind).toList();
    if (group.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 6, bottom: 2),
          child: Text(kind.label, style: BluShift.sectionLabel),
        ),
        for (final item in group)
          CheckboxListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 4),
            controlAffinity: ListTileControlAffinity.leading,
            value: items.contains(item.id),
            title: Text(item.label),
            onChanged: (v) => onToggleItem(item.id, v ?? false),
          ),
      ],
    );
  }
}

class _SprintDefaultsCard extends StatelessWidget {
  const _SprintDefaultsCard({
    required this.lengthWeeks,
    required this.count,
    required this.featuresPerSprint,
    required this.onLength,
    required this.onCount,
    required this.onFeatures,
  });

  final int lengthWeeks;
  final int count;
  final int featuresPerSprint;
  final ValueChanged<int> onLength;
  final ValueChanged<int> onCount;
  final ValueChanged<int> onFeatures;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('SPRINT DEFAULTS', style: BluShift.sectionLabel),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Num(
                    label: 'Sprint length (weeks)',
                    value: lengthWeeks,
                    min: 1,
                    max: 4,
                    onChanged: onLength,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _Num(
                    label: 'Number of sprints',
                    value: count,
                    min: 1,
                    max: 24,
                    onChanged: onCount,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _Num(
                    label: 'Features / sprint',
                    value: featuresPerSprint,
                    min: 1,
                    max: 20,
                    onChanged: onFeatures,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$value',
              style: BluShift.mono.copyWith(fontSize: 16, color: BluShift.ink),
            ),
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: value > min ? () => onChanged(value - 1) : null,
                  icon: const Icon(Icons.remove, size: 18),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: value < max ? () => onChanged(value + 1) : null,
                  icon: const Icon(Icons.add, size: 18),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
