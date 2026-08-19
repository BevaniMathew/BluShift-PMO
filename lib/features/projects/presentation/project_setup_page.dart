import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/recipe/data/recipe_repository.dart';
import 'package:project_planner/features/recipe/domain/delivery_recipe.dart';
import 'package:project_planner/features/people/people_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:scheduling_engine/scheduling_engine.dart';

/// Full-page guided project setup. Replaces the old create-project dialog.
/// Returns the created [Project] (already persisted and seeded) via
/// `Navigator.pop`, or null if cancelled.
class ProjectSetupPage extends StatefulWidget {
  const ProjectSetupPage({
    super.key,
    required this.repository,
    required this.planRepository,
    required this.peopleRepository,
    required this.recipeRepository,
    required this.currentUserName,
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final RecipeRepository recipeRepository;

  /// The logged-in user; the project manager field is pre-filled with this.
  final String currentUserName;

  @override
  State<ProjectSetupPage> createState() => _ProjectSetupPageState();
}

class _ProjectSetupPageState extends State<ProjectSetupPage> {
  static const _calendar = WorkingDayCalendar();

  int _step = 0;
  bool _showErrors = false;

  // Step 1 — Project & client
  final _name = TextEditingController();
  final _client = TextEditingController();
  final _code = TextEditingController();
  final _description = TextEditingController();
  EngagementType _engagement = EngagementType.fullDelivery;
  String? _parentProjectId;

  // Step 2 — Schedule
  DateTime _startDate = DateTime.now();
  DateTime? _targetEndDate;

  // Step 3 — Commercial
  ContractType? _contractType;
  final _budget = TextEditingController();
  final _budgetedHours = TextEditingController();
  final _sow = TextEditingController();

  // Step 4 — Team
  String? _projectManager;
  final Set<String> _team = {};

  // Recipe (auto-applied from the admin config; no wizard UI). Seeds the
  // project's tracked items and, for sprint engagements, sprint defaults.
  final Set<int> _stages = {};
  final Set<String> _items = {};
  int _sprintLengthWeeks = 2;
  int _sprintCount = 3;
  int _featuresPerSprint = 4;

  DeliveryModel get _model => _engagement.deliveryModel;

  List<Person> get _people => widget.peopleRepository.getPeople();

  List<Project> get _staged => widget.repository
      .getProjects()
      .where((p) => p.parentProjectId == null)
      .toList();

  @override
  void initState() {
    super.initState();
    _applyRecipe(_engagement);
    // Pre-fill the project manager with the current user.
    _projectManager = widget.currentUserName;
  }

  /// Load the admin-managed recipe for [type] into the wizard's working state.
  void _applyRecipe(EngagementType type) {
    final recipe = widget.recipeRepository.getRecipe(type);
    _stages
      ..clear()
      ..addAll(recipe.enabledStageNumbers);
    _items
      ..clear()
      ..addAll(recipe.enabledItemIds);
    _sprintLengthWeeks = recipe.sprintLengthWeeks;
    _sprintCount = recipe.sprintCount;
    _featuresPerSprint = recipe.featuresPerSprint;
  }

  // The recipe is a pre-fill, not a lock: the PM can tick stages/items on or
  // off here before creating (and again later on the Recipe tab).
  void _toggleStage(int number, bool on) {
    setState(() {
      final stageItems = itemIdsForStages({number});
      if (on) {
        _stages.add(number);
        _items.addAll(stageItems);
      } else {
        _stages.remove(number);
        _items.removeAll(stageItems);
      }
    });
  }

  void _toggleItem(String id, bool on) {
    setState(() => on ? _items.add(id) : _items.remove(id));
  }

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    _code.dispose();
    _description.dispose();
    _budget.dispose();
    _budgetedHours.dispose();
    _sow.dispose();
    super.dispose();
  }

  List<String> get _stepLabels => const [
    'Project',
    'Schedule',
    'Commercial',
    'Team',
    'Review',
  ];

  (String, String) get _stepHeading => switch (_step) {
    0 => ('Project & client', 'Who is this for and what kind of engagement?'),
    1 => ('Schedule', 'When does delivery run?'),
    2 => ('Commercial', 'Optional — contract and sale price drive margin.'),
    3 => ('Team', 'Who manages this and who delivers it?'),
    _ => ('Review & create', 'Confirm the setup, then create the workspace.'),
  };

  void _onEngagementChanged(EngagementType value) {
    setState(() {
      _engagement = value;
      _applyRecipe(value);
      if (value != EngagementType.enhancementBucket) _parentProjectId = null;
    });
  }

  void _applyParentPrefill() {
    final parent = _staged.where((p) => p.id == _parentProjectId).toList();
    if (parent.isEmpty) return;
    final p = parent.first;
    setState(() {
      if (_client.text.trim().isEmpty) _client.text = p.client;
      if (_projectManager == null && p.projectManager != null) {
        _projectManager = p.projectManager;
      }
      for (final member in p.team) {
        _team.add(member);
      }
    });
  }

  List<String> _errorsForStep(int step) {
    switch (step) {
      case 0:
        return [
          if (_name.text.trim().isEmpty) 'Enter a project name',
          if (_client.text.trim().isEmpty) 'Enter a client or account',
          if (_engagement == EngagementType.enhancementBucket &&
              _parentProjectId == null)
            'Select the original project this bucket enhances',
        ];
      case 1:
        return [
          if (_targetEndDate != null &&
              !_targetEndDate!.isAfter(_startDate))
            'Target end date must be after the start date',
        ];
      case 2:
        return [
          if (_budget.text.trim().isNotEmpty &&
              double.tryParse(_budget.text.replaceAll(RegExp(r'[,\s]'), '')) ==
                  null)
            'Enter a valid sale price, or leave it blank',
          if (_budgetedHours.text.trim().isNotEmpty &&
              double.tryParse(
                    _budgetedHours.text.replaceAll(RegExp(r'[,\s]'), ''),
                  ) ==
                  null)
            'Enter valid budgeted hours, or leave it blank',
        ];
      case 3:
        return [
          if (_projectManager == null || _projectManager!.isEmpty)
            'Select a project manager',
        ];
      default:
        return const [];
    }
  }

  void _next() {
    final errors = _errorsForStep(_step);
    if (errors.isNotEmpty) {
      setState(() => _showErrors = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errors.first)));
      return;
    }
    setState(() {
      _showErrors = false;
      _step++;
    });
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _showErrors = false;
      _step--;
    });
  }

  void _goTo(int step) {
    if (step <= _step) setState(() => _step = step);
  }

  /// Selected item ids in stable catalog order. For staged projects, restricted
  /// to items whose stage is selected.
  List<String> _orderedSelectedItems() => [
    for (final item in recipeCatalog)
      if (_items.contains(item.id) &&
          (_model == DeliveryModel.sprints ||
              _stages.contains(item.stageNumber)))
        item.id,
  ];

  /// Back-to-back working-day sprint windows seeded at creation. Startup and
  /// enhancement projects get three sprints; the PM tunes lengths, dates, and
  /// add/remove sprints in the baseline planning stage.
  List<(String, DateTime, DateTime)> _sprintWindows({int count = 3}) {
    final windows = <(String, DateTime, DateTime)>[];
    var start = _calendar.normalize(_startDate);
    if (!_calendar.isWorkingDay(start)) start = _calendar.nextWorkingDay(start);
    final durationDays = _sprintLengthWeeks * 5;
    for (var i = 1; i <= count; i++) {
      final end = _calendar.endDate(start: start, durationDays: durationDays);
      windows.add(('Sprint $i', start, end));
      start = _calendar.nextWorkingDay(end);
    }
    return windows;
  }

  void _create() {
    final id = widget.repository.nextProjectId();
    final budget = double.tryParse(_budget.text.replaceAll(RegExp(r'[,\s]'), ''));
    final hours = double.tryParse(
      _budgetedHours.text.replaceAll(RegExp(r'[,\s]'), ''),
    );

    final project = Project(
      id: id,
      name: _name.text.trim(),
      startDate: _calendar.normalize(_startDate),
      status: ProjectStatus.planning,
      progress: 0,
      targetEndDate: _targetEndDate,
      client: _client.text.trim(),
      code: _code.text.trim().isEmpty ? null : _code.text.trim(),
      engagementType: _engagement,
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      contractType: _contractType,
      salePrice: budget,
      budgetedHours: hours,
      sowReference: _sow.text.trim().isEmpty ? null : _sow.text.trim(),
      projectManager: _projectManager,
      team: _team.toList(),
      parentProjectId: _parentProjectId,
      selectedStageNumbers: _model == DeliveryModel.staged
          ? (_stages.toList()..sort())
          : const [],
      selectedItemIds: _orderedSelectedItems(),
      sprintLengthWeeks: _model == DeliveryModel.sprints
          ? _sprintLengthWeeks
          : null,
      sprintCount: _model == DeliveryModel.sprints ? _sprintCount : null,
      featuresPerSprint: _model == DeliveryModel.sprints
          ? _featuresPerSprint
          : null,
    );
    widget.repository.saveProject(project);

    if (_model == DeliveryModel.staged) {
      // Stages come straight from the admin recipe for this engagement type.
      for (final number in _stages.toList()..sort()) {
        final stage = deliveryRecipe[number - 1];
        widget.planRepository.addPhase(
          projectId: id,
          name: '$number. ${stage.name}',
        );
      }
    } else {
      // Startup / enhancement projects: auto-create the recipe's sprint count.
      for (final window in _sprintWindows(count: _sprintCount)) {
        widget.planRepository.addPhase(
          projectId: id,
          name: window.$1,
          startDate: window.$2,
          endDate: window.$3,
        );
      }
    }

    Navigator.of(context).pop(project);
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = _stepHeading;
    final isLast = _step == _stepLabels.length - 1;
    return Scaffold(
      body: Row(
        children: [
          _WizardRail(
            labels: _stepLabels,
            current: _step,
            engagementLabel: _engagement.label,
            onSelect: _goTo,
            onCancel: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(36, 32, 36, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'STEP ${_step + 1} OF ${_stepLabels.length}',
                                style: BluShift.sectionLabel,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                title,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                subtitle,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 24),
                              _buildStep(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _Footer(
                    isFirst: _step == 0,
                    isLast: isLast,
                    onBack: _back,
                    onNext: isLast ? _create : _next,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep() => switch (_step) {
    0 => _stepProject(),
    1 => _stepSchedule(),
    2 => _stepCommercial(),
    3 => _stepTeam(),
    _ => _stepReview(),
  };

  // ---- Step 1: Project & client ----------------------------------------

  Widget _stepProject() {
    final nameError = _showErrors && _name.text.trim().isEmpty
        ? 'Required'
        : null;
    final clientError = _showErrors && _client.text.trim().isEmpty
        ? 'Required'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Project name',
          child: TextField(
            key: const Key('project-name-field'),
            controller: _name,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'e.g. Website Relaunch',
              errorText: nameError,
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _Field(
                label: 'Client / account',
                child: TextField(
                  key: const Key('project-client-field'),
                  controller: _client,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'e.g. BluShift Operations',
                    errorText: clientError,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              flex: 2,
              child: _Field(
                label: 'Project code',
                optional: true,
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(hintText: 'e.g. WEB-2026'),
                ),
              ),
            ),
          ],
        ),
        _Field(
          label: 'Engagement type',
          child: _EngagementPicker(
            value: _engagement,
            onChanged: _onEngagementChanged,
          ),
        ),
        if (_engagement == EngagementType.enhancementBucket)
          _Field(
            label: 'Original project',
            child: DropdownButtonFormField<String>(
              key: const Key('parent-project-field'),
              initialValue: _parentProjectId,
              decoration: InputDecoration(
                hintText: 'Select the delivery this enhances',
                errorText: _showErrors && _parentProjectId == null
                    ? 'Required'
                    : null,
              ),
              items: [
                for (final p in _staged)
                  DropdownMenuItem(value: p.id, child: Text(p.name)),
              ],
              onChanged: (value) {
                setState(() => _parentProjectId = value);
                _applyParentPrefill();
              },
            ),
          ),
        _Field(
          label: 'Objective / description',
          optional: true,
          child: TextField(
            controller: _description,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'What outcome is this project delivering?',
            ),
          ),
        ),
      ],
    );
  }

  // ---- Step 2: Schedule -------------------------------------------------

  Widget _stepSchedule() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Field(
                label: 'Start date',
                child: _DateField(
                  value: formatDate(_startDate),
                  onTap: () async {
                    final picked = await _pickDate(_startDate);
                    if (picked != null) setState(() => _startDate = picked);
                  },
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Field(
                label: 'Target end',
                optional: true,
                child: _DateField(
                  value: _targetEndDate == null
                      ? 'Not set'
                      : formatDate(_targetEndDate!),
                  onTap: () async {
                    final picked = await _pickDate(_targetEndDate ?? _startDate);
                    if (picked != null) setState(() => _targetEndDate = picked);
                  },
                ),
              ),
            ),
          ],
        ),
        const _InfoNote(
          icon: Icons.event_available_outlined,
          text: 'Working calendar: Monday–Friday · Timezone: Africa/Johannesburg',
        ),
      ],
    );
  }

  Future<DateTime?> _pickDate(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2020),
    lastDate: DateTime(2040),
  );

  // ---- Step 3: Commercial ----------------------------------------------

  Widget _stepCommercial() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Contract type',
          optional: true,
          child: Wrap(
            spacing: 8,
            children: [
              for (final type in ContractType.values)
                ChoiceChip(
                  label: Text(type.label),
                  selected: _contractType == type,
                  onSelected: (v) => setState(
                    () => _contractType = v ? type : null,
                  ),
                ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _Field(
                label: 'Sale price (ZAR)',
                optional: true,
                child: TextField(
                  controller: _budget,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    prefixText: 'R ',
                    hintText: '0',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Field(
                label: 'Budgeted hours',
                optional: true,
                child: TextField(
                  controller: _budgetedHours,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '0'),
                ),
              ),
            ),
          ],
        ),
        _Field(
          label: 'SoW / contract reference',
          optional: true,
          child: TextField(
            controller: _sow,
            decoration: const InputDecoration(hintText: 'e.g. SOW-2026-014'),
          ),
        ),
      ],
    );
  }

  // ---- Step 4: Team & governance ---------------------------------------

  Widget _stepTeam() {
    final names = _people.map((p) => p.name).toList();
    final pmError = _showErrors && (_projectManager == null)
        ? 'Required'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Project manager',
          child: DropdownButtonFormField<String>(
            key: const Key('pm-field'),
            initialValue: names.contains(_projectManager)
                ? _projectManager
                : null,
            decoration: InputDecoration(
              hintText: 'Accountable owner',
              errorText: pmError,
              helperText: 'Pre-filled with you — change if someone else leads.',
            ),
            items: [
              for (final name in names)
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (v) => setState(() => _projectManager = v),
          ),
        ),
        _Field(
          label: 'Delivery team',
          optional: true,
          child: _MultiSelectDropdown(
            key: const Key('delivery-team-field'),
            hint: 'Select organisation members',
            options: names,
            selected: _team,
            onChanged: (next) => setState(() {
              _team
                ..clear()
                ..addAll(next);
            }),
          ),
        ),
        const _InfoNote(
          icon: Icons.groups_outlined,
          text: 'Team members and their cost/sale rates are configured by an '
              'admin under People. Selections here feed allocation and margin.',
        ),
      ],
    );
  }

  // ---- Step 5: Review ---------------------------------------------------

  Widget _stepReview() {
    final phaseCount = _stages.length;
    final structureLabel = _model == DeliveryModel.staged
        ? '$phaseCount stage${phaseCount == 1 ? '' : 's'} seeded as phases'
        : '3 sprints seeded — tune lengths and dates in planning';
    final parent = _staged.where((p) => p.id == _parentProjectId).toList();
    final reviewCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _name.text.trim().isEmpty ? 'Untitled project' : _name.text.trim(),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              '${_engagement.label} · ${_client.text.trim()}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Divider(height: 28),
            _ReviewRow(label: 'Delivery model', value: _model == DeliveryModel.sprints ? 'Sprint-based' : 'Staged (gated)'),
            if (parent.isNotEmpty)
              _ReviewRow(label: 'Enhances', value: parent.first.name),
            _ReviewRow(
              label: 'Schedule',
              value: _targetEndDate == null
                  ? 'Starts ${formatDate(_startDate)}'
                  : '${formatDate(_startDate)} → target ${formatDate(_targetEndDate!)}',
            ),
            _ReviewRow(
              label: 'Project manager',
              value: _projectManager ?? 'Not set',
            ),
            _ReviewRow(
              label: 'Team',
              value: _team.isEmpty ? 'None yet' : _team.join(', '),
            ),
            if (_contractType != null || _budget.text.trim().isNotEmpty)
              _ReviewRow(
                label: 'Commercial',
                value: [
                  if (_contractType != null) _contractType!.label,
                  if (_budget.text.trim().isNotEmpty) 'R ${_budget.text.trim()}',
                  if (_budgetedHours.text.trim().isNotEmpty)
                    '${_budgetedHours.text.trim()}h',
                ].join(' · '),
              ),
            _ReviewRow(label: 'Structure', value: structureLabel),
            _ReviewRow(
              label: 'Recipe',
              value:
                  '${_engagement.label} · ${_orderedSelectedItems().length} tracked item${_orderedSelectedItems().length == 1 ? '' : 's'}',
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [reviewCard, const SizedBox(height: 16), _scopeEditor()],
    );
  }

  /// Editable recipe scope at setup — fulfils the admin promise that a PM can
  /// tune the recipe per project. Staged projects tick stages and their
  /// assurance items; sprint projects tick the flat assurance checklist.
  Widget _scopeEditor() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Customise scope',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Adjust what this project tracks. You can change it later on the '
              'Recipe tab.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (_model == DeliveryModel.staged)
              for (final stage in deliveryRecipe)
                _StageScopeTile(
                  stage: stage,
                  stageOn: _stages.contains(stage.number),
                  selectedItems: _items,
                  onToggleStage: (on) => _toggleStage(stage.number, on),
                  onToggleItem: _toggleItem,
                )
            else
              for (final item in recipeCatalog)
                CheckboxListTile(
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  value: _items.contains(item.id),
                  title: Text(item.label),
                  subtitle: Text('Stage ${item.stageNumber} · ${item.kind.label}'),
                  onChanged: (v) => _toggleItem(item.id, v ?? false),
                ),
          ],
        ),
      ),
    );
  }
}

/// A dropdown-style multi-select over a fixed list of [options] (organisation
/// member names). Renders selected members as chips inside an input box and
/// opens a checkbox menu on tap.
class _MultiSelectDropdown extends StatelessWidget {
  const _MultiSelectDropdown({
    super.key,
    required this.hint,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String hint;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  Future<void> _open(BuildContext context) async {
    final working = {...selected};
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              title: const Text('Delivery team'),
              content: SizedBox(
                width: 360,
                child: options.isEmpty
                    ? const Text('No organisation members configured yet.')
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          for (final name in options)
                            CheckboxListTile(
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: working.contains(name),
                              title: Text(name),
                              onChanged: (v) => setLocal(() {
                                if (v ?? false) {
                                  working.add(name);
                                } else {
                                  working.remove(name);
                                }
                              }),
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
                  onPressed: () => Navigator.of(context).pop(working),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final chosen = options.where(selected.contains).toList();
    return InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: const InputDecoration(
          suffixIcon: Icon(Icons.arrow_drop_down),
        ),
        child: chosen.isEmpty
            ? Text(hint, style: TextStyle(color: BluShift.faint))
            : Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in chosen)
                    Chip(
                      label: Text(name),
                      visualDensity: VisualDensity.compact,
                      onDeleted: () =>
                          onChanged({...selected}..remove(name)),
                    ),
                ],
              ),
      ),
    );
  }
}

// ---- Left rail ---------------------------------------------------------

class _WizardRail extends StatelessWidget {
  const _WizardRail({
    required this.labels,
    required this.current,
    required this.engagementLabel,
    required this.onSelect,
    required this.onCancel,
  });

  final List<String> labels;
  final int current;
  final String engagementLabel;
  final ValueChanged<int> onSelect;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [BluShift.navy, Color(0xFF13243B)],
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NEW PROJECT',
                    style: TextStyle(
                      color: BluShift.blueMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    engagementLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0x1AFFFFFF)),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (var i = 0; i < labels.length; i++)
                    _RailStep(
                      index: i,
                      label: labels[i],
                      state: i < current
                          ? _StepState.done
                          : i == current
                          ? _StepState.active
                          : _StepState.upcoming,
                      onTap: i <= current ? () => onSelect(i) : null,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: TextButton.icon(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  foregroundColor: BluShift.blueMuted,
                  alignment: Alignment.centerLeft,
                ),
                icon: const Icon(Icons.close, size: 18),
                label: const Text('Cancel setup'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _StepState { done, active, upcoming }

class _RailStep extends StatelessWidget {
  const _RailStep({
    required this.index,
    required this.label,
    required this.state,
    this.onTap,
  });

  final int index;
  final String label;
  final _StepState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = state == _StepState.active;
    final done = state == _StepState.done;
    final textColor = active || done ? Colors.white : BluShift.blueMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? Colors.white.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: done
                        ? BluShift.blue
                        : active
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.06),
                    shape: BoxShape.circle,
                  ),
                  child: done
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : Text(
                          '${index + 1}',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---- Footer ------------------------------------------------------------

class _Footer extends StatelessWidget {
  const _Footer({
    required this.isFirst,
    required this.isLast,
    required this.onBack,
    required this.onNext,
  });

  final bool isFirst;
  final bool isLast;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: BluShift.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton(
            onPressed: onBack,
            child: Text(isFirst ? 'Cancel' : 'Back'),
          ),
          FilledButton.icon(
            key: const Key('wizard-next-button'),
            onPressed: onNext,
            icon: Icon(isLast ? Icons.check : Icons.arrow_forward, size: 18),
            label: Text(isLast ? 'Create project workspace' : 'Continue'),
          ),
        ],
      ),
    );
  }
}

// ---- Small shared building blocks -------------------------------------

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.child,
    this.optional = false,
  });

  final String label;
  final Widget child;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label.toUpperCase(), style: BluShift.sectionLabel),
              if (optional) ...[
                const SizedBox(width: 6),
                Text(
                  '· optional',
                  style: BluShift.sectionLabel.copyWith(
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.value, required this.onTap});

  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: const InputDecoration(
          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(value),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: BluShift.wash,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BluShift.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: BluShift.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _EngagementPicker extends StatelessWidget {
  const _EngagementPicker({required this.value, required this.onChanged});

  final EngagementType value;
  final ValueChanged<EngagementType> onChanged;

  static const _staged = [
    EngagementType.fullDelivery,
    EngagementType.build,
    EngagementType.implementation,
    EngagementType.discovery,
    EngagementType.retainer,
  ];
  static const _sprint = [
    EngagementType.startupBuild,
    EngagementType.enhancementBucket,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _group(context, 'STAGED · GATED LIFECYCLE', _staged),
        const SizedBox(height: 12),
        _group(context, 'SPRINT-BASED', _sprint),
      ],
    );
  }

  Widget _group(BuildContext context, String heading, List<EngagementType> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: BluShift.sectionLabel.copyWith(fontSize: 10, color: BluShift.faint),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final type in items)
              _EngagementCard(
                type: type,
                selected: value == type,
                onTap: () => onChanged(type),
              ),
          ],
        ),
      ],
    );
  }
}

class _EngagementCard extends StatelessWidget {
  const _EngagementCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final EngagementType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 224,
      child: Material(
        color: selected ? BluShift.lightBlue : Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? BluShift.blue : BluShift.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: selected ? BluShift.blue : BluShift.faint,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        type.label,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? BluShift.navy : BluShift.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  type.blurb,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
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

/// One stage row in the setup wizard's scope editor: a stage on/off checkbox
/// that expands to its individual assurance items.
class _StageScopeTile extends StatelessWidget {
  const _StageScopeTile({
    required this.stage,
    required this.stageOn,
    required this.selectedItems,
    required this.onToggleStage,
    required this.onToggleItem,
  });

  final DeliveryStage stage;
  final bool stageOn;
  final Set<String> selectedItems;
  final ValueChanged<bool> onToggleStage;
  final void Function(String id, bool on) onToggleItem;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(left: 16, bottom: 8),
      leading: Checkbox(
        value: stageOn,
        onChanged: (v) => onToggleStage(v ?? false),
      ),
      title: Text('${stage.number}. ${stage.name}'),
      children: [
        for (final item in stage.items)
          CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            value: selectedItems.contains(item.id),
            title: Text(item.label),
            subtitle: Text(item.kind.label),
            onChanged: (v) => onToggleItem(item.id, v ?? false),
          ),
      ],
    );
  }
}
