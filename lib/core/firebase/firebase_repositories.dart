import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:project_planner/features/projects/data/in_memory_project_repository.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';
import 'package:project_planner/features/timeline/data/in_memory_project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';

class FirebaseRepositories {
  FirebaseRepositories._({required this.projects, required this.plans});

  final ProjectRepository projects;
  final ProjectPlanRepository plans;

  static Future<FirebaseRepositories> load() async {
    final firestore = FirebaseFirestore.instance;
    final projectSnapshot = await firestore.collection('projects').get();
    if (projectSnapshot.docs.isEmpty) {
      return _seed(firestore);
    }

    final projects = projectSnapshot.docs
        .map((doc) => _projectFromMap(doc.id, doc.data()))
        .toList();
    final phases = <Phase>[];
    final tasks = <PlanTask>[];
    final changes = <ScheduleChange>[];
    final allocations = <TaskAllocation>[];
    for (final project in projects) {
      final root = firestore.collection('projects').doc(project.id);
      final snapshots = await Future.wait([
        root.collection('phases').get(),
        root.collection('tasks').get(),
        root.collection('scheduleChanges').get(),
        root.collection('allocations').get(),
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
    }
    return _build(
      firestore,
      projects: projects,
      phases: phases,
      tasks: tasks,
      changes: changes,
      allocations: allocations,
    );
  }

  static Future<FirebaseRepositories> _seed(FirebaseFirestore firestore) async {
    final projectSeed = InMemoryProjectRepository.seeded();
    final planSeed = InMemoryProjectPlanRepository.seeded();
    final projects = projectSeed.getProjects();
    final phases = <Phase>[];
    final tasks = <PlanTask>[];
    final changes = <ScheduleChange>[];
    final allocations = <TaskAllocation>[];
    for (final project in projects) {
      phases.addAll(planSeed.getPhases(project.id));
      tasks.addAll(planSeed.getTasks(project.id));
      changes.addAll(planSeed.getScheduleChanges(project.id));
      allocations.addAll(planSeed.getAllocations(project.id));
    }
    final repositories = _build(
      firestore,
      projects: projects,
      phases: phases,
      tasks: tasks,
      changes: changes,
      allocations: allocations,
    );
    await (repositories.projects as _FirestoreProjectRepository).syncAll();
    await (repositories.plans as _FirestorePlanRepository).syncAll(projects);
    return repositories;
  }

  static FirebaseRepositories _build(
    FirebaseFirestore firestore, {
    required List<Project> projects,
    required List<Phase> phases,
    required List<PlanTask> tasks,
    required List<ScheduleChange> changes,
    required List<TaskAllocation> allocations,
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
        ),
      ),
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
  Project createProject({
    required String name,
    required DateTime startDate,
    DateTime? targetEndDate,
  }) {
    final project = _cache.createProject(
      name: name,
      startDate: startDate,
      targetEndDate: targetEndDate,
    );
    unawaited(_save(project));
    return project;
  }

  @override
  Project saveProject(Project project) {
    final saved = _cache.saveProject(project);
    unawaited(_save(saved));
    return saved;
  }

  Future<void> syncAll() => Future.wait(_cache.getProjects().map(_save));

  Future<void> _save(Project project) => _firestore
      .collection('projects')
      .doc(project.id)
      .set(_projectToMap(project));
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
  Phase addPhase({required String projectId, required String name}) {
    _projectIds.add(projectId);
    final value = _cache.addPhase(projectId: projectId, name: name);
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
}

Map<String, dynamic> _projectToMap(Project value) => {
  'name': value.name,
  'startDate': Timestamp.fromDate(value.startDate),
  'targetEndDate': _timestamp(value.targetEndDate),
  'plannedEndDate': _timestamp(value.plannedEndDate),
  'baselineEndDate': _timestamp(value.baselineEndDate),
  'status': value.status.name,
  'progress': value.progress,
  'unresolvedChanges': value.unresolvedChanges,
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
);

Map<String, dynamic> _phaseToMap(Phase value) => {
  'name': value.name,
  'sortOrder': value.sortOrder,
};

Phase _phaseFromMap(String projectId, String id, Map<String, dynamic> map) =>
    Phase(
      id: id,
      projectId: projectId,
      name: map['name'] as String,
      sortOrder: (map['sortOrder'] as num).toInt(),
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

Timestamp? _timestamp(DateTime? value) =>
    value == null ? null : Timestamp.fromDate(value);

DateTime? _date(Object? value) => value is Timestamp ? value.toDate() : null;
