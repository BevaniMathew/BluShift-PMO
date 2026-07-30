import 'package:flutter/material.dart';
import 'package:project_planner/core/format.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/framework/data/recipe_repository.dart';
import 'package:project_planner/features/framework/domain/delivery_framework.dart';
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
  });

  final ProjectRepository repository;
  final ProjectPlanRepository planRepository;
  final PeopleRepository peopleRepository;
  final RecipeRepository recipeRepository;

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

  // Step 4 — Team & governance
  String? _projectManager;
  String? _sponsor;
  final Set<String> _team = {};
  final List<_StakeholderDraft> _stakeholders = [];
  final _newPerson = TextEditingController();

  // Step 5 — Framework / Sprints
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

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    _code.dispose();
    _description.dispose();
    _budget.dispose();
    _budgetedHours.dispose();
    _sow.dispose();
    _newPerson.dispose();
    super.dispose();
  }

  List<String> get _stepLabels => [
    'Project',
    'Schedule',
    'Commercial',
    'Team',
    _model == DeliveryModel.sprints ? 'Sprints' : 'Framework',
    'Review',
  ];

  (String, String) get _stepHeading => switch (_step) {
    0 => ('Project & client', 'Who is this for and what kind of engagement?'),
    1 => ('Schedule', 'When does delivery run?'),
    2 => ('Commercial', 'Optional — contract and sale price drive margin.'),
    3 => ('Team & governance', 'Who is accountable and who delivers?'),
    4 =>
      _model == DeliveryModel.sprints
          ? ('Sprints', 'Cost the sprints and the features they carry.')
          : ('Delivery framework', 'Choose the stages this engagement runs.'),
    _ => ('Review & create', 'Confirm the setup, then create the workspace.'),
  };

  void _onEngagementChanged(EngagementType value) {
    setState(() {
      _engagement = value;
      _applyRecipe(value);
      if (value != EngagementType.enhancementBucket) _parentProjectId = null;
    });
  }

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
      case 3:
        return [
          if (_projectManager == null || _projectManager!.isEmpty)
            'Select a project manager',
        ];
      case 4:
        return [
          if (_model == DeliveryModel.staged && _stages.isEmpty)
            'Select at least one stage',
          if (_model == DeliveryModel.sprints && _sprintCount < 1)
            'Add at least one sprint',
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
    for (final item in frameworkCatalog)
      if (_items.contains(item.id) &&
          (_model == DeliveryModel.sprints ||
              _stages.contains(item.stageNumber)))
        item.id,
  ];

  List<(String, DateTime, DateTime)> _sprintWindows() {
    final windows = <(String, DateTime, DateTime)>[];
    var start = _calendar.normalize(_startDate);
    if (!_calendar.isWorkingDay(start)) start = _calendar.nextWorkingDay(start);
    final durationDays = _sprintLengthWeeks * 5;
    for (var i = 1; i <= _sprintCount; i++) {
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
    final stakeholders = [
      for (final s in _stakeholders)
        if (s.name.text.trim().isNotEmpty)
          Stakeholder(name: s.name.text.trim(), role: s.role.text.trim()),
    ];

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
      sponsor: _sponsor,
      team: _team.toList(),
      stakeholders: stakeholders,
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
      for (final number in _stages.toList()..sort()) {
        final stage = deliveryFramework[number - 1];
        widget.planRepository.addPhase(
          projectId: id,
          name: '$number. ${stage.name}',
        );
      }
    } else {
      for (final window in _sprintWindows()) {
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
    4 => _model == DeliveryModel.sprints ? _stepSprints() : _stepStages(),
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
        Row(
          children: [
            Expanded(
              child: _Field(
                label: 'Project manager',
                child: DropdownButtonFormField<String>(
                  key: const Key('pm-field'),
                  initialValue: _projectManager,
                  decoration: InputDecoration(
                    hintText: 'Accountable owner',
                    errorText: pmError,
                  ),
                  items: [
                    for (final name in names)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (v) => setState(() => _projectManager = v),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Field(
                label: 'Sponsor',
                optional: true,
                child: DropdownButtonFormField<String>(
                  initialValue: _sponsor,
                  decoration: const InputDecoration(hintText: 'Project sponsor'),
                  items: [
                    for (final name in names)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (v) => setState(() => _sponsor = v),
                ),
              ),
            ),
          ],
        ),
        _Field(
          label: 'Delivery team',
          optional: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in names)
                    FilterChip(
                      label: Text(name),
                      selected: _team.contains(name),
                      onSelected: (v) => setState(
                        () => v ? _team.add(name) : _team.remove(name),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newPerson,
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Add a person by name',
                      ),
                      onSubmitted: (_) => _addPerson(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: _addPerson,
                    child: const Text('Add'),
                  ),
                ],
              ),
            ],
          ),
        ),
        _Field(
          label: 'Stakeholders',
          optional: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _stakeholders.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _stakeholders[i].name,
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Name',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _stakeholders[i].role,
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Role / org',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _stakeholders.removeAt(i).dispose();
                        }),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _stakeholders.add(_StakeholderDraft())),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add stakeholder'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _addPerson() {
    final name = _newPerson.text.trim();
    if (name.isEmpty) return;
    final person = widget.peopleRepository.addPerson(name: name);
    setState(() {
      _team.add(person.name);
      _newPerson.clear();
    });
  }

  // ---- Step 5a: Stages (staged) ----------------------------------------

  Widget _stepStages() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _InfoNote(
          icon: Icons.tune,
          text: 'Pre-filled from the recipe for this engagement type. '
              'Adjust stages or individual items for this project.',
        ),
        const SizedBox(height: 12),
        for (final stage in deliveryFramework)
          _StageOverrideCard(
            stage: stage,
            stageOn: _stages.contains(stage.number),
            items: _items,
            onToggleStage: (on) => _toggleStage(stage.number, on),
            onToggleItem: (id, on) => setState(
              () => on ? _items.add(id) : _items.remove(id),
            ),
          ),
      ],
    );
  }

  // ---- Step 5b: Sprints (sprint-based) ---------------------------------

  Widget _stepSprints() {
    final windows = _sprintWindows();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Field(
                label: 'Sprint length',
                child: DropdownButtonFormField<int>(
                  initialValue: _sprintLengthWeeks,
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('1 week')),
                    DropdownMenuItem(value: 2, child: Text('2 weeks')),
                    DropdownMenuItem(value: 3, child: Text('3 weeks')),
                    DropdownMenuItem(value: 4, child: Text('4 weeks')),
                  ],
                  onChanged: (v) =>
                      setState(() => _sprintLengthWeeks = v ?? 2),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Field(
                label: 'Number of sprints',
                child: _Stepper(
                  value: _sprintCount,
                  min: 1,
                  max: 24,
                  onChanged: (v) => setState(() => _sprintCount = v),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Field(
                label: 'Features / sprint',
                child: _Stepper(
                  value: _featuresPerSprint,
                  min: 1,
                  max: 20,
                  onChanged: (v) => setState(() => _featuresPerSprint = v),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('SPRINT SCHEDULE', style: BluShift.sectionLabel),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              children: [
                for (final w in windows)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.bolt_outlined,
                      color: BluShift.blue,
                    ),
                    title: Text(
                      w.$1,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('$_featuresPerSprint features planned'),
                    trailing: Text(
                      '${formatDate(w.$2)} – ${formatDate(w.$3)}',
                      style: BluShift.mono.copyWith(
                        fontSize: 12.5,
                        color: BluShift.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('ASSURANCE CHECKLIST', style: BluShift.sectionLabel),
        const SizedBox(height: 4),
        Text(
          'Tracked across the sprints. Pre-filled from the recipe — adjust as needed.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        for (final stage in deliveryFramework)
          _StageOverrideCard(
            stage: stage,
            stageOn: true,
            stageSelectable: false,
            items: _items,
            onToggleStage: (_) {},
            onToggleItem: (id, on) => setState(
              () => on ? _items.add(id) : _items.remove(id),
            ),
          ),
      ],
    );
  }

  // ---- Step 6: Review ---------------------------------------------------

  Widget _stepReview() {
    final phaseCount = _model == DeliveryModel.staged
        ? _stages.length
        : _sprintCount;
    final structureLabel = _model == DeliveryModel.staged
        ? '$phaseCount stage${phaseCount == 1 ? '' : 's'} seeded as phases'
        : '$_sprintCount sprint${_sprintCount == 1 ? '' : 's'} × '
              '$_sprintLengthWeeks week${_sprintLengthWeeks == 1 ? '' : 's'}';
    final parent = _staged.where((p) => p.id == _parentProjectId).toList();
    return Card(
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
              label: 'Assurance',
              value:
                  '${_orderedSelectedItems().length} framework item${_orderedSelectedItems().length == 1 ? '' : 's'} tracked',
            ),
          ],
        ),
      ),
    );
  }
}

/// A stage block for the setup wizard: an optional stage on/off checkbox plus
/// per-item toggles. Shared shape with the admin editor.
class _StageOverrideCard extends StatelessWidget {
  const _StageOverrideCard({
    required this.stage,
    required this.stageOn,
    required this.items,
    required this.onToggleStage,
    required this.onToggleItem,
    this.stageSelectable = true,
  });

  final DeliveryStage stage;
  final bool stageOn;
  final bool stageSelectable;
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
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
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
            if (stageOn)
              for (final kind in GateKind.values)
                _KindGroup(
                  kind: kind,
                  items: stageItems.where((i) => i.kind == kind).toList(),
                  selected: items,
                  onToggle: onToggleItem,
                ),
          ],
        ),
      ),
    );
  }
}

class _KindGroup extends StatelessWidget {
  const _KindGroup({
    required this.kind,
    required this.items,
    required this.selected,
    required this.onToggle,
  });

  final GateKind kind;
  final List<CatalogItem> items;
  final Set<String> selected;
  final void Function(String id, bool on) onToggle;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
          child: Text(kind.label, style: BluShift.sectionLabel),
        ),
        for (final item in items)
          CheckboxListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 4),
            controlAffinity: ListTileControlAffinity.leading,
            value: selected.contains(item.id),
            title: Text(item.label),
            onChanged: (v) => onToggle(item.id, v ?? false),
          ),
      ],
    );
  }
}

class _StakeholderDraft {
  final TextEditingController name = TextEditingController();
  final TextEditingController role = TextEditingController();
  void dispose() {
    name.dispose();
    role.dispose();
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

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(contentPadding: EdgeInsets.fromLTRB(12, 8, 8, 8)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$value',
            style: BluShift.mono.copyWith(fontSize: 16, color: BluShift.ink),
          ),
          Row(
            children: [
              _StepBtn(
                icon: Icons.remove,
                onTap: value > min ? () => onChanged(value - 1) : null,
              ),
              const SizedBox(width: 4),
              _StepBtn(
                icon: Icons.add,
                onTap: value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null ? BluShift.wash : BluShift.lightBlue,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(
          icon,
          size: 16,
          color: onTap == null ? BluShift.faint : BluShift.blueDark,
        ),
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
