import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:project_planner/features/recipe/data/recipe_repository.dart';
import 'package:project_planner/features/recipe/domain/project_recipe.dart';
import 'package:project_planner/features/projects/data/in_memory_project_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/timeline/data/in_memory_project_plan_repository.dart';
import 'package:project_planner/features/timeline/data/in_memory_task_template_repository.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_event.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';
import 'package:project_planner/features/timeline/domain/task_template.dart';
import 'package:project_planner/features/timeline/domain/task_template_repository.dart';

class FirebaseRepositories {
  FirebaseRepositories._({
    required this.projects,
    required this.plans,
    required this.recipes,
    required this.taskTemplates,
  });

  final ProjectRepository projects;
  final ProjectPlanRepository plans;
  final RecipeRepository recipes;
  final TaskTemplateRepository taskTemplates;

  static Future<FirebaseRepositories> load() async {
    final firestore = FirebaseFirestore.instance;
    final recipeCache = await _loadRecipeCache(firestore);
    final templateCache = await _loadTaskTemplateCache(firestore);
    final projectSnapshot = await firestore.collection('projects').get();
    if (projectSnapshot.docs.isEmpty) {
      return _seed(firestore, recipeCache, templateCache);
    }

    final projects = projectSnapshot.docs
        .map((doc) => _projectFromMap(doc.id, doc.data()))
        .toList();
    final phases = <Phase>[];
    final tasks = <PlanTask>[];
    final changes = <ScheduleChange>[];
    final allocations = <TaskAllocation>[];
    final events = <ProjectEvent>[];
    for (final project in projects) {
      final root = firestore.collection('projects').doc(project.id);
      final snapshots = await Future.wait([
        root.collection('phases').get(),
        root.collection('tasks').get(),
        root.collection('scheduleChanges').get(),
        root.collection('allocations').get(),
        root.collection('events').get(),
      ]);
      phases.addAll(
        snapshots[0].docs.map(
          (doc) => _phaseFromMap(project.id, doc.id, doc.data()),
        ),
      );
      tasks.addAll(
        snapshots[1].docs.map(
          (doc) => _taskFromMap(project.id, doc.id, doc.data()),
        ),
      );
      changes.addAll(
        snapshots[2].docs.map(
          (doc) => _changeFromMap(project.id, doc.id, doc.data()),
        ),
      );
      allocations.addAll(
        snapshots[3].docs.map(
          (doc) => _allocationFromMap(project.id, doc.id, doc.data()),
        ),
      );
      events.addAll(
        snapshots[4].docs.map(
          (doc) => _eventFromMap(project.id, doc.id, doc.data()),
        ),
      );
    }
    return _build(
      firestore,
      recipeCache: recipeCache,
      templateCache: templateCache,
      projects: projects,
      phases: phases,
      tasks: tasks,
      changes: changes,
      allocations: allocations,
      events: events,
    );
  }

  /// Load recipes from Firestore, seeding the collection with the built-in
  /// defaults on first run. A missing engagement type falls back to its
  /// default inside [InMemoryRecipeRepository], so newly added types are safe.
  static Future<InMemoryRecipeRepository> _loadRecipeCache(
    FirebaseFirestore firestore,
  ) async {
    final snapshot = await firestore.collection('recipes').get();
    if (snapshot.docs.isEmpty) {
      final cache = InMemoryRecipeRepository.seeded();
      final batch = firestore.batch();
      for (final recipe in cache.getAll()) {
        batch.set(
          firestore.collection('recipes').doc(recipe.engagementType.name),
          _recipeToMap(recipe),
        );
      }
      await batch.commit();
      return cache;
    }
    final recipes = <EngagementType, ProjectRecipe>{};
    for (final doc in snapshot.docs) {
      final recipe = _recipeFromMap(doc.id, doc.data());
      if (recipe != null) recipes[recipe.engagementType] = recipe;
    }
    return InMemoryRecipeRepository(recipes);
  }

  /// Load task templates from Firestore, seeding the collection with the
  /// built-in defaults on first run.
  static Future<InMemoryTaskTemplateRepository> _loadTaskTemplateCache(
    FirebaseFirestore firestore,
  ) async {
    final snapshot = await firestore.collection('taskTemplates').get();
    if (snapshot.docs.isEmpty) {
      final cache = InMemoryTaskTemplateRepository.seeded();
      final batch = firestore.batch();
      for (final template in cache.getTemplates()) {
        batch.set(
          firestore.collection('taskTemplates').doc(template.id),
          _taskTemplateToMap(template),
        );
      }
      await batch.commit();
      return cache;
    }
    final templates = [
      for (final doc in snapshot.docs)
        _taskTemplateFromMap(doc.id, doc.data()),
    ];
    return InMemoryTaskTemplateRepository(templates);
  }

  static Future<FirebaseRepositories> _seed(
    FirebaseFirestore firestore,
    InMemoryRecipeRepository recipeCache,
    InMemoryTaskTemplateRepository templateCache,
  ) async {
    final projectSeed = InMemoryProjectRepository.seeded();
    final planSeed = InMemoryProjectPlanRepository.seeded();
    final projects = projectSeed.getProjects();
    final phases = <Phase>[];
    final tasks = <PlanTask>[];
    final changes = <ScheduleChange>[];
    final allocations = <TaskAllocation>[];
    final events = <ProjectEvent>[];
    for (final project in projects) {
      phases.addAll(planSeed.getPhases(project.id));
      tasks.addAll(planSeed.getTasks(project.id));
      changes.addAll(planSeed.getScheduleChanges(project.id));
      allocations.addAll(planSeed.getAllocations(project.id));
      events.addAll(planSeed.getEvents(project.id));
    }
    final repositories = _build(
      firestore,
      recipeCache: recipeCache,
      templateCache: templateCache,
      projects: projects,
      phases: phases,
      tasks: tasks,
      changes: changes,
      allocations: allocations,
      events: events,
    );
    await (repositories.projects as _FirestoreProjectRepository).syncAll();
    await (repositories.plans as _FirestorePlanRepository).syncAll(projects);
    return repositories;
  }

  static FirebaseRepositories _build(
    FirebaseFirestore firestore, {
    required InMemoryRecipeRepository recipeCache,
    required InMemoryTaskTemplateRepository templateCache,
    required List<Project> projects,
    required List<Phase> phases,
    required List<PlanTask> tasks,
    required List<ScheduleChange> changes,
    required List<TaskAllocation> allocations,
    required List<ProjectEvent> events,
  }) {
    return FirebaseRepositories._(
      projects: _FirestoreProjectRepository(
        firestore,
        InMemoryProjectRepository(projects),
      ),
      plans: _FirestorePlanRepository(
        firestore,
        projects.map((project) => project.id).toSet(),
        InMemoryProjectPlanRepository(
          phases: phases,
          tasks: tasks,
          changes: changes,
          allocations: allocations,
          events: events,
        ),
      ),
      recipes: _FirestoreRecipeRepository(firestore, recipeCache),
      taskTemplates: _FirestoreTaskTemplateRepository(firestore, templateCache),
    );
  }
}

class _FirestoreProjectRepository implements ProjectRepository {
  _FirestoreProjectRepository(this._firestore, this._cache);

  final FirebaseFirestore _firestore;
  final InMemoryProjectRepository _cache;

  @override
  List<Project> getProjects() => _cache.getProjects();

  @override
  String nextProjectId() => _cache.nextProjectId();

  @override
  Project saveProject(Project project) {
    final saved = _cache.saveProject(project);
    unawaited(_save(saved));
    return saved;
  }

  Future<void> syncAll() => Future.wait(_cache.getProjects().map(_save));

  @override
  void deleteProject(String id) {
    _cache.deleteProject(id);
    unawaited(_firestore.collection('projects').doc(id).delete());
  }

  Future<void> _save(Project project) => _firestore
      .collection('projects')
      .doc(project.id)
      .set(_projectToMap(project));
}

class _FirestoreRecipeRepository implements RecipeRepository {
  _FirestoreRecipeRepository(this._firestore, this._cache);

  final FirebaseFirestore _firestore;
  final InMemoryRecipeRepository _cache;

  @override
  ProjectRecipe getRecipe(EngagementType type) => _cache.getRecipe(type);

  @override
  List<ProjectRecipe> getAll() => _cache.getAll();

  @override
  ProjectRecipe saveRecipe(ProjectRecipe recipe) {
    final saved = _cache.saveRecipe(recipe);
    unawaited(_save(saved));
    return saved;
  }

  @override
  ProjectRecipe resetRecipe(EngagementType type) {
    final saved = _cache.resetRecipe(type);
    unawaited(_save(saved));
    return saved;
  }

  Future<void> _save(ProjectRecipe recipe) => _firestore
      .collection('recipes')
      .doc(recipe.engagementType.name)
      .set(_recipeToMap(recipe));
}

class _FirestoreTaskTemplateRepository implements TaskTemplateRepository {
  _FirestoreTaskTemplateRepository(this._firestore, this._cache);

  final FirebaseFirestore _firestore;
  final InMemoryTaskTemplateRepository _cache;

  @override
  List<TaskTemplate> getTemplates() => _cache.getTemplates();

  @override
  TaskTemplate saveTemplate(TaskTemplate template) {
    final saved = _cache.saveTemplate(template);
    unawaited(
      _firestore
          .collection('taskTemplates')
          .doc(saved.id)
          .set(_taskTemplateToMap(saved)),
    );
    return saved;
  }

  @override
  void deleteTemplate(String id) {
    _cache.deleteTemplate(id);
    unawaited(_firestore.collection('taskTemplates').doc(id).delete());
  }
}

class _FirestorePlanRepository implements ProjectPlanRepository {
  _FirestorePlanRepository(this._firestore, this._projectIds, this._cache);

  final FirebaseFirestore _firestore;
  final Set<String> _projectIds;
  final InMemoryProjectPlanRepository _cache;

  DocumentReference<Map<String, dynamic>> _root(String projectId) =>
      _firestore.collection('projects').doc(projectId);

  Future<void> syncAll(List<Project> projects) async {
    for (final project in projects) {
      await _syncProject(project.id);
    }
  }

  Future<void> _syncProject(String projectId) async {
    final batch = _firestore.batch();
    final root = _root(projectId);
    for (final phase in _cache.getPhases(projectId)) {
      batch.set(root.collection('phases').doc(phase.id), _phaseToMap(phase));
    }
    for (final task in _cache.getTasks(projectId)) {
      batch.set(root.collection('tasks').doc(task.id), _taskToMap(task));
    }
    for (final change in _cache.getScheduleChanges(projectId)) {
      batch.set(
        root.collection('scheduleChanges').doc(change.id),
        _changeToMap(change),
      );
    }
    for (final allocation in _cache.getAllocations(projectId)) {
      batch.set(
        root.collection('allocations').doc(allocation.id),
        _allocationToMap(allocation),
      );
    }
    for (final event in _cache.getEvents(projectId)) {
      batch.set(root.collection('events').doc(event.id), _eventToMap(event));
    }
    await batch.commit();
  }

  @override
  List<Phase> getPhases(String projectId) => _cache.getPhases(projectId);

  @override
  List<PlanTask> getTasks(String projectId) => _cache.getTasks(projectId);

  @override
  List<ScheduleChange> getScheduleChanges(String projectId) =>
      _cache.getScheduleChanges(projectId);

  @override
  List<TaskAllocation> getAllocations(String projectId) =>
      _cache.getAllocations(projectId);

  @override
  Phase addPhase({
    required String projectId,
    required String name,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    _projectIds.add(projectId);
    final value = _cache.addPhase(
      projectId: projectId,
      name: name,
      startDate: startDate,
      endDate: endDate,
    );
    unawaited(
      _root(
        projectId,
      ).collection('phases').doc(value.id).set(_phaseToMap(value)),
    );
    return value;
  }

  @override
  Phase renamePhase({required String phaseId, required String name}) {
    final value = _cache.renamePhase(phaseId: phaseId, name: name);
    unawaited(_syncProject(value.projectId));
    return value;
  }

  @override
  Phase updatePhase({
    required String phaseId,
    required String name,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final value = _cache.updatePhase(
      phaseId: phaseId,
      name: name,
      startDate: startDate,
      endDate: endDate,
    );
    unawaited(
      _root(
        value.projectId,
      ).collection('phases').doc(value.id).set(_phaseToMap(value)),
    );
    return value;
  }

  @override
  void movePhase({required String phaseId, required int direction}) {
    final projectId = _cache
        .getPhases(_projectIdForPhase(phaseId))
        .firstWhere((phase) => phase.id == phaseId)
        .projectId;
    _cache.movePhase(phaseId: phaseId, direction: direction);
    unawaited(_syncProject(projectId));
  }

  String _projectIdForPhase(String phaseId) {
    for (final project in _knownProjectIds) {
      if (_cache.getPhases(project).any((phase) => phase.id == phaseId)) {
        return project;
      }
    }
    throw StateError('Unknown phase $phaseId');
  }

  Iterable<String> get _knownProjectIds {
    return _projectIds;
  }

  Iterable<PlanTask> get _allTasks sync* {
    for (final projectId in _projectIds) {
      yield* _cache.getTasks(projectId);
    }
  }

  @override
  bool deletePhase(String phaseId) {
    final projectId = _projectIdForPhase(phaseId);
    final deleted = _cache.deletePhase(phaseId);
    if (deleted) {
      unawaited(_root(projectId).collection('phases').doc(phaseId).delete());
    }
    return deleted;
  }

  @override
  PlanTask saveTask(PlanTask task) {
    final value = _cache.saveTask(task);
    unawaited(
      _root(
        task.projectId,
      ).collection('tasks').doc(task.id).set(_taskToMap(task)),
    );
    return value;
  }

  @override
  void moveTask({required String taskId, required int direction}) {
    final task = _findTask(taskId);
    _cache.moveTask(taskId: taskId, direction: direction);
    unawaited(_syncProject(task.projectId));
  }

  @override
  void deleteTask(String taskId) {
    final task = _findTask(taskId);
    final before = _cache
        .getTasks(task.projectId)
        .map((item) => item.id)
        .toSet();
    _cache.deleteTask(taskId);
    final after = _cache
        .getTasks(task.projectId)
        .map((item) => item.id)
        .toSet();
    for (final deletedId in before.difference(after)) {
      unawaited(
        _root(task.projectId).collection('tasks').doc(deletedId).delete(),
      );
    }
    unawaited(_syncProject(task.projectId));
  }

  PlanTask _findTask(String taskId) => _allTasks.firstWhere(
    (task) => task.id == taskId,
    orElse: () => throw StateError('Unknown task $taskId'),
  );

  @override
  void addScheduleChange(ScheduleChange change) {
    _cache.addScheduleChange(change);
    unawaited(
      _root(
        change.projectId,
      ).collection('scheduleChanges').doc(change.id).set(_changeToMap(change)),
    );
  }

  @override
  TaskAllocation saveAllocation(TaskAllocation allocation) {
    final value = _cache.saveAllocation(allocation);
    unawaited(
      _root(allocation.projectId)
          .collection('allocations')
          .doc(allocation.id)
          .set(_allocationToMap(allocation)),
    );
    return value;
  }

  @override
  void deleteAllocation(String allocationId) {
    TaskAllocation? match;
    for (final projectId in _knownProjectIds) {
      for (final item in _cache.getAllocations(projectId)) {
        if (item.id == allocationId) match = item;
      }
    }
    if (match == null) return;
    _cache.deleteAllocation(allocationId);
    unawaited(
      _root(
        match.projectId,
      ).collection('allocations').doc(allocationId).delete(),
    );
  }

  @override
  List<ProjectEvent> getEvents(String projectId) =>
      _cache.getEvents(projectId);

  @override
  void addEvent(ProjectEvent event) {
    _cache.addEvent(event);
    unawaited(
      _root(
        event.projectId,
      ).collection('events').doc(event.id).set(_eventToMap(event)),
    );
  }

  @override
  void deleteProjectData(String projectId) {
    // Gather the doc ids before purging the cache, then batch-delete each
    // subcollection doc (Firestore doesn't cascade from the parent).
    final phaseIds = _cache.getPhases(projectId).map((p) => p.id).toList();
    final taskIds = _cache.getTasks(projectId).map((t) => t.id).toList();
    final changeIds =
        _cache.getScheduleChanges(projectId).map((c) => c.id).toList();
    final allocationIds =
        _cache.getAllocations(projectId).map((a) => a.id).toList();
    final eventIds = _cache.getEvents(projectId).map((e) => e.id).toList();
    _cache.deleteProjectData(projectId);
    _projectIds.remove(projectId);
    final root = _root(projectId);
    final batch = _firestore.batch();
    for (final id in phaseIds) {
      batch.delete(root.collection('phases').doc(id));
    }
    for (final id in taskIds) {
      batch.delete(root.collection('tasks').doc(id));
    }
    for (final id in changeIds) {
      batch.delete(root.collection('scheduleChanges').doc(id));
    }
    for (final id in allocationIds) {
      batch.delete(root.collection('allocations').doc(id));
    }
    for (final id in eventIds) {
      batch.delete(root.collection('events').doc(id));
    }
    unawaited(batch.commit());
  }
}

Map<String, dynamic> _recipeToMap(ProjectRecipe value) => {
  'enabledStageNumbers': value.enabledStageNumbers.toList()..sort(),
  'enabledItemIds': value.enabledItemIds.toList()..sort(),
  'sprintLengthWeeks': value.sprintLengthWeeks,
  'sprintCount': value.sprintCount,
  'featuresPerSprint': value.featuresPerSprint,
};

/// Returns null if the document id is not a known engagement type (e.g. a type
/// removed from the app) so the loader can skip it and fall back to defaults.
ProjectRecipe? _recipeFromMap(String id, Map<String, dynamic> map) {
  EngagementType? type;
  for (final value in EngagementType.values) {
    if (value.name == id) {
      type = value;
      break;
    }
  }
  if (type == null) return null;
  return ProjectRecipe(
    engagementType: type,
    enabledStageNumbers: {
      for (final e in map['enabledStageNumbers'] as List? ?? const [])
        (e as num).toInt(),
    },
    enabledItemIds: {
      for (final e in map['enabledItemIds'] as List? ?? const []) e as String,
    },
    sprintLengthWeeks: (map['sprintLengthWeeks'] as num?)?.toInt() ?? 2,
    sprintCount: (map['sprintCount'] as num?)?.toInt() ?? 3,
    featuresPerSprint: (map['featuresPerSprint'] as num?)?.toInt() ?? 4,
  );
}

Map<String, dynamic> _taskTemplateToMap(TaskTemplate value) => {
  'name': value.name,
  'description': value.description,
  'catalogItemId': value.catalogItemId,
  'acceptanceCriteria': value.acceptanceCriteria
      .map((c) => {'id': c.id, 'text': c.text, 'met': c.met})
      .toList(),
};

TaskTemplate _taskTemplateFromMap(String id, Map<String, dynamic> map) =>
    TaskTemplate(
      id: id,
      name: map['name'] as String? ?? 'Untitled template',
      description: map['description'] as String? ?? '',
      catalogItemId: map['catalogItemId'] as String?,
      acceptanceCriteria: [
        for (final raw in map['acceptanceCriteria'] as List? ?? const [])
          AcceptanceCriterion(
            id: (raw as Map<String, dynamic>)['id'] as String,
            text: raw['text'] as String? ?? '',
            met: raw['met'] as bool? ?? false,
          ),
      ],
    );

Map<String, dynamic> _projectToMap(Project value) => {
  'name': value.name,
  'startDate': Timestamp.fromDate(value.startDate),
  'targetEndDate': _timestamp(value.targetEndDate),
  'plannedEndDate': _timestamp(value.plannedEndDate),
  'baselineEndDate': _timestamp(value.baselineEndDate),
  'status': value.status.name,
  'progress': value.progress,
  'unresolvedChanges': value.unresolvedChanges,
  'client': value.client,
  'code': value.code,
  'engagementType': value.engagementType.name,
  'description': value.description,
  'timezone': value.timezone,
  'contractType': value.contractType?.name,
  'currency': value.currency,
  'salePrice': value.salePrice,
  'budgetedHours': value.budgetedHours,
  'sowReference': value.sowReference,
  'baselineCost': value.baselineCost,
  'baselineMargin': value.baselineMargin,
  'marginTrend': value.marginTrend
      .map(
        (s) => {
          'at': Timestamp.fromDate(s.at),
          'cost': s.cost,
          'margin': s.margin,
        },
      )
      .toList(),
  'projectManager': value.projectManager,
  'sponsor': value.sponsor,
  'team': value.team,
  'stakeholders': value.stakeholders
      .map((s) => {'name': s.name, 'role': s.role})
      .toList(),
  'parentProjectId': value.parentProjectId,
  'selectedStageNumbers': value.selectedStageNumbers,
  'selectedItemIds': value.selectedItemIds,
  'completedItemIds': value.completedItemIds,
  'sprintLengthWeeks': value.sprintLengthWeeks,
  'sprintCount': value.sprintCount,
  'featuresPerSprint': value.featuresPerSprint,
  'archived': value.archived,
};

Project _projectFromMap(String id, Map<String, dynamic> map) => Project(
  id: id,
  name: map['name'] as String,
  startDate: _date(map['startDate'])!,
  targetEndDate: _date(map['targetEndDate']),
  plannedEndDate: _date(map['plannedEndDate']),
  baselineEndDate: _date(map['baselineEndDate']),
  status: ProjectStatus.values.byName(map['status'] as String),
  progress: (map['progress'] as num).toInt(),
  unresolvedChanges: (map['unresolvedChanges'] as num?)?.toInt() ?? 0,
  client: map['client'] as String? ?? '',
  code: map['code'] as String?,
  engagementType: EngagementType.values.byName(
    map['engagementType'] as String? ?? 'fullDelivery',
  ),
  description: map['description'] as String?,
  timezone: map['timezone'] as String? ?? 'Africa/Johannesburg',
  contractType: map['contractType'] == null
      ? null
      : ContractType.values.byName(map['contractType'] as String),
  currency: map['currency'] as String? ?? 'ZAR',
  salePrice: (map['salePrice'] as num?)?.toDouble(),
  budgetedHours: (map['budgetedHours'] as num?)?.toDouble(),
  sowReference: map['sowReference'] as String?,
  baselineCost: (map['baselineCost'] as num?)?.toDouble(),
  baselineMargin: (map['baselineMargin'] as num?)?.toDouble(),
  marginTrend: [
    for (final raw in map['marginTrend'] as List? ?? const [])
      MarginSnapshot(
        at: _date((raw as Map<String, dynamic>)['at'])!,
        cost: (raw['cost'] as num).toDouble(),
        margin: (raw['margin'] as num).toDouble(),
      ),
  ],
  projectManager: map['projectManager'] as String?,
  sponsor: map['sponsor'] as String?,
  team: List<String>.from(map['team'] as List? ?? const []),
  stakeholders: [
    for (final raw in map['stakeholders'] as List? ?? const [])
      Stakeholder(
        name: (raw as Map<String, dynamic>)['name'] as String,
        role: raw['role'] as String? ?? '',
      ),
  ],
  parentProjectId: map['parentProjectId'] as String?,
  selectedStageNumbers: List<int>.from(
    (map['selectedStageNumbers'] as List? ?? const []).map(
      (e) => (e as num).toInt(),
    ),
  ),
  selectedItemIds: List<String>.from(
    map['selectedItemIds'] as List? ?? const [],
  ),
  completedItemIds: List<String>.from(
    map['completedItemIds'] as List? ?? const [],
  ),
  sprintLengthWeeks: (map['sprintLengthWeeks'] as num?)?.toInt(),
  sprintCount: (map['sprintCount'] as num?)?.toInt(),
  featuresPerSprint: (map['featuresPerSprint'] as num?)?.toInt(),
  archived: map['archived'] as bool? ?? false,
);

Map<String, dynamic> _phaseToMap(Phase value) => {
  'name': value.name,
  'sortOrder': value.sortOrder,
  'startDate': _timestamp(value.startDate),
  'endDate': _timestamp(value.endDate),
};

Phase _phaseFromMap(String projectId, String id, Map<String, dynamic> map) =>
    Phase(
      id: id,
      projectId: projectId,
      name: map['name'] as String,
      sortOrder: (map['sortOrder'] as num).toInt(),
      startDate: _date(map['startDate']),
      endDate: _date(map['endDate']),
    );

Map<String, dynamic> _taskToMap(PlanTask value) => {
  'phaseId': value.phaseId,
  'name': value.name,
  'owner': value.owner,
  'durationDays': value.durationDays,
  'manualStartDate': Timestamp.fromDate(value.manualStartDate),
  'percentComplete': value.percentComplete,
  'parentTaskId': value.parentTaskId,
  'dependencyTaskIds': value.dependencyTaskIds,
  'isMilestone': value.isMilestone,
  'sortOrder': value.sortOrder,
  'baselineStartDate': _timestamp(value.baselineStartDate),
  'baselineEndDate': _timestamp(value.baselineEndDate),
  'actualEndDate': _timestamp(value.actualEndDate),
  'effectiveEndDate': _timestamp(value.effectiveEndDate),
  'executionStatus': value.executionStatus.name,
  'health': value.health.name,
  'awaitingDecision': value.awaitingDecision,
  'description': value.description,
  'acceptanceCriteria': value.acceptanceCriteria
      .map((c) => {'id': c.id, 'text': c.text, 'met': c.met})
      .toList(),
  'notes': value.notes
      .map(
        (n) => {
          'id': n.id,
          'author': n.author,
          'createdAt': Timestamp.fromDate(n.createdAt),
          'text': n.text,
        },
      )
      .toList(),
};

PlanTask _taskFromMap(String projectId, String id, Map<String, dynamic> map) =>
    PlanTask(
      id: id,
      projectId: projectId,
      phaseId: map['phaseId'] as String,
      name: map['name'] as String,
      owner: map['owner'] as String? ?? '',
      durationDays: (map['durationDays'] as num).toInt(),
      manualStartDate: _date(map['manualStartDate'])!,
      percentComplete: (map['percentComplete'] as num).toInt(),
      parentTaskId: map['parentTaskId'] as String?,
      dependencyTaskIds: List<String>.from(
        map['dependencyTaskIds'] as List? ?? const [],
      ),
      isMilestone: map['isMilestone'] as bool? ?? false,
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      baselineStartDate: _date(map['baselineStartDate']),
      baselineEndDate: _date(map['baselineEndDate']),
      actualEndDate: _date(map['actualEndDate']),
      effectiveEndDate: _date(map['effectiveEndDate']),
      executionStatus: TaskExecutionStatus.values.byName(
        map['executionStatus'] as String? ?? 'notStarted',
      ),
      health: TaskHealth.values.byName(map['health'] as String? ?? 'onTrack'),
      awaitingDecision: map['awaitingDecision'] as bool? ?? false,
      description: map['description'] as String? ?? '',
      acceptanceCriteria: [
        for (final raw in map['acceptanceCriteria'] as List? ?? const [])
          AcceptanceCriterion(
            id: (raw as Map<String, dynamic>)['id'] as String,
            text: raw['text'] as String? ?? '',
            met: raw['met'] as bool? ?? false,
          ),
      ],
      notes: [
        for (final raw in map['notes'] as List? ?? const [])
          TaskNote(
            id: (raw as Map<String, dynamic>)['id'] as String,
            author: raw['author'] as String? ?? '',
            createdAt: _date(raw['createdAt'])!,
            text: raw['text'] as String? ?? '',
          ),
      ],
    );

Map<String, dynamic> _allocationToMap(TaskAllocation value) => {
  'taskId': value.taskId,
  'personId': value.personId,
  'person': value.person,
  'role': value.role,
  'hoursPerDay': value.hoursPerDay,
  'startDate': _timestamp(value.startDate),
  'endDate': _timestamp(value.endDate),
  'inheritsTaskDates': value.inheritsTaskDates,
};

TaskAllocation _allocationFromMap(
  String projectId,
  String id,
  Map<String, dynamic> map,
) => TaskAllocation(
  id: id,
  projectId: projectId,
  taskId: map['taskId'] as String,
  personId: map['personId'] as String?,
  person: map['person'] as String,
  role: map['role'] as String? ?? '',
  hoursPerDay: (map['hoursPerDay'] as num).toDouble(),
  startDate: _date(map['startDate']),
  endDate: _date(map['endDate']),
  inheritsTaskDates: map['inheritsTaskDates'] as bool? ?? true,
);

Map<String, dynamic> _changeToMap(ScheduleChange value) => {
  'triggerTaskId': value.triggerTaskId,
  'triggerTaskName': value.triggerTaskName,
  'detectedAt': Timestamp.fromDate(value.detectedAt),
  'actualEnd': Timestamp.fromDate(value.actualEnd),
  'plannedEnd': Timestamp.fromDate(value.plannedEnd),
  'oldProjectEnd': _timestamp(value.oldProjectEnd),
  'proposedProjectEnd': _timestamp(value.proposedProjectEnd),
  'appliedProjectEnd': _timestamp(value.appliedProjectEnd),
  'decision': value.decision.name,
  'note': value.note,
  'isRevision': value.isRevision,
  'items': value.items
      .map(
        (item) => {
          'taskId': item.taskId,
          'taskName': item.taskName,
          'oldStart': Timestamp.fromDate(item.oldStart),
          'oldEnd': Timestamp.fromDate(item.oldEnd),
          'proposedStart': Timestamp.fromDate(item.proposedStart),
          'proposedEnd': Timestamp.fromDate(item.proposedEnd),
        },
      )
      .toList(),
};

ScheduleChange _changeFromMap(
  String projectId,
  String id,
  Map<String, dynamic> map,
) => ScheduleChange(
  id: id,
  projectId: projectId,
  triggerTaskId: map['triggerTaskId'] as String,
  triggerTaskName: map['triggerTaskName'] as String,
  detectedAt: _date(map['detectedAt'])!,
  actualEnd: _date(map['actualEnd'])!,
  plannedEnd: _date(map['plannedEnd'])!,
  oldProjectEnd: _date(map['oldProjectEnd']),
  proposedProjectEnd: _date(map['proposedProjectEnd']),
  appliedProjectEnd: _date(map['appliedProjectEnd']),
  decision: ScheduleDecision.values.byName(map['decision'] as String),
  note: map['note'] as String? ?? '',
  isRevision: map['isRevision'] as bool? ?? false,
  items: [
    for (final raw in map['items'] as List? ?? const [])
      ScheduleChangeItem(
        taskId: (raw as Map<String, dynamic>)['taskId'] as String,
        taskName: raw['taskName'] as String,
        oldStart: _date(raw['oldStart'])!,
        oldEnd: _date(raw['oldEnd'])!,
        proposedStart: _date(raw['proposedStart'])!,
        proposedEnd: _date(raw['proposedEnd'])!,
      ),
  ],
);

Map<String, dynamic> _eventToMap(ProjectEvent value) => {
  'at': Timestamp.fromDate(value.at),
  'kind': value.kind.name,
  'summary': value.summary,
  'taskName': value.taskName,
  'actor': value.actor,
};

ProjectEvent _eventFromMap(String projectId, String id, Map<String, dynamic> map) =>
    ProjectEvent(
      id: id,
      projectId: projectId,
      at: _date(map['at'])!,
      kind: EventKind.values.byName(map['kind'] as String? ?? 'note'),
      summary: map['summary'] as String? ?? '',
      taskName: map['taskName'] as String?,
      actor: map['actor'] as String?,
    );

Timestamp? _timestamp(DateTime? value) =>
    value == null ? null : Timestamp.fromDate(value);

DateTime? _date(Object? value) => value is Timestamp ? value.toDate() : null;
