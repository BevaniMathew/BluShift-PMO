import 'package:project_planner/features/timeline/domain/phase.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';
import 'package:project_planner/features/timeline/domain/project_event.dart';
import 'package:project_planner/features/timeline/domain/project_plan_repository.dart';
import 'package:project_planner/features/timeline/domain/schedule_change.dart';
import 'package:project_planner/features/timeline/domain/task_allocation.dart';

class InMemoryProjectPlanRepository implements ProjectPlanRepository {
  InMemoryProjectPlanRepository({
    List<Phase>? phases,
    List<PlanTask>? tasks,
    List<ScheduleChange>? changes,
    List<TaskAllocation>? allocations,
    List<ProjectEvent>? events,
  }) : _phases = phases ?? [],
       _tasks = tasks ?? [],
       _changes = changes ?? [],
       _allocations = allocations ?? [],
       _events = events ?? [];

  factory InMemoryProjectPlanRepository.seeded() {
    return InMemoryProjectPlanRepository(
      phases: [
        const Phase(
          id: 'discovery',
          projectId: 'website-relaunch',
          name: 'Discovery',
          sortOrder: 0,
        ),
        const Phase(
          id: 'delivery',
          projectId: 'website-relaunch',
          name: 'Delivery',
          sortOrder: 1,
        ),
        const Phase(
          id: 'launch',
          projectId: 'website-relaunch',
          name: 'Launch',
          sortOrder: 2,
        ),
        // CRM Migration (full delivery · planning)
        const Phase(
          id: 'crm-init',
          projectId: 'crm-migration',
          name: '1. Initiation & Discovery',
          sortOrder: 0,
        ),
        const Phase(
          id: 'crm-analysis',
          projectId: 'crm-migration',
          name: '2. Analysis & Design',
          sortOrder: 1,
        ),
        const Phase(
          id: 'crm-build',
          projectId: 'crm-migration',
          name: '3. Build & Configure',
          sortOrder: 2,
        ),
        // Data Warehouse (implementation · active)
        const Phase(
          id: 'dw-analysis',
          projectId: 'data-warehouse',
          name: '2. Analysis & Design',
          sortOrder: 0,
        ),
        const Phase(
          id: 'dw-build',
          projectId: 'data-warehouse',
          name: '3. Build & Configure',
          sortOrder: 1,
        ),
        const Phase(
          id: 'dw-test',
          projectId: 'data-warehouse',
          name: '4. Testing & Validation',
          sortOrder: 2,
        ),
        const Phase(
          id: 'dw-deploy',
          projectId: 'data-warehouse',
          name: '5. Deployment & HyperCare',
          sortOrder: 3,
        ),
        // Mobile App Discovery (discovery · active)
        const Phase(
          id: 'md-init',
          projectId: 'mobile-discovery',
          name: '1. Initiation & Discovery',
          sortOrder: 0,
        ),
        const Phase(
          id: 'md-analysis',
          projectId: 'mobile-discovery',
          name: '2. Analysis & Design',
          sortOrder: 1,
        ),
        // Managed Support (retainer · active)
        const Phase(
          id: 'ms-support',
          projectId: 'managed-support',
          name: '6. Support & Continuous Improvement',
          sortOrder: 0,
        ),
        // Fintech MVP (startup build · sprint-based, time-boxed)
        Phase(
          id: 'fin-s1',
          projectId: 'fintech-mvp',
          name: 'Sprint 1',
          sortOrder: 0,
          startDate: DateTime(2026, 8, 3),
          endDate: DateTime(2026, 8, 14),
        ),
        Phase(
          id: 'fin-s2',
          projectId: 'fintech-mvp',
          name: 'Sprint 2',
          sortOrder: 1,
          startDate: DateTime(2026, 8, 17),
          endDate: DateTime(2026, 8, 28),
        ),
        Phase(
          id: 'fin-s3',
          projectId: 'fintech-mvp',
          name: 'Sprint 3',
          sortOrder: 2,
          startDate: DateTime(2026, 8, 31),
          endDate: DateTime(2026, 9, 11),
        ),
        // Q3 Enhancements (enhancement bucket · sprint-based)
        Phase(
          id: 'we-s1',
          projectId: 'web-enhancements',
          name: 'Sprint 1',
          sortOrder: 0,
          startDate: DateTime(2026, 9, 14),
          endDate: DateTime(2026, 9, 25),
        ),
        Phase(
          id: 'we-s2',
          projectId: 'web-enhancements',
          name: 'Sprint 2',
          sortOrder: 1,
          startDate: DateTime(2026, 9, 28),
          endDate: DateTime(2026, 10, 9),
        ),
      ],
      tasks: [
        PlanTask(
          id: 'requirements',
          projectId: 'website-relaunch',
          phaseId: 'discovery',
          name: 'Requirements',
          owner: 'Bevani',
          durationDays: 2,
          manualStartDate: DateTime(2026, 9, 14),
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 14),
          baselineEndDate: DateTime(2026, 9, 15),
        ),
        PlanTask(
          id: 'build',
          projectId: 'website-relaunch',
          phaseId: 'delivery',
          name: 'Build',
          owner: 'Ezile',
          durationDays: 1,
          manualStartDate: DateTime(2026, 9, 16),
          percentComplete: 38,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 16),
          baselineEndDate: DateTime(2026, 9, 24),
        ),
        PlanTask(
          id: 'frontend',
          projectId: 'website-relaunch',
          phaseId: 'delivery',
          name: 'Frontend build',
          owner: 'Ezile',
          durationDays: 5,
          manualStartDate: DateTime(2026, 9, 16),
          percentComplete: 75,
          executionStatus: TaskExecutionStatus.inProgress,
          parentTaskId: 'build',
          dependencyTaskIds: const ['requirements'],
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 16),
          baselineEndDate: DateTime(2026, 9, 22),
        ),
        PlanTask(
          id: 'integration',
          projectId: 'website-relaunch',
          phaseId: 'delivery',
          name: 'Integration testing',
          owner: 'Bevani',
          durationDays: 2,
          manualStartDate: DateTime(2026, 9, 23),
          percentComplete: 0,
          parentTaskId: 'build',
          dependencyTaskIds: const ['frontend'],
          sortOrder: 1,
          baselineStartDate: DateTime(2026, 9, 23),
          baselineEndDate: DateTime(2026, 9, 24),
        ),
        PlanTask(
          id: 'uat',
          projectId: 'website-relaunch',
          phaseId: 'launch',
          name: 'UAT',
          owner: 'Client',
          durationDays: 3,
          manualStartDate: DateTime(2026, 9, 25),
          percentComplete: 0,
          dependencyTaskIds: const ['build'],
          sortOrder: 0,
          baselineStartDate: DateTime(2026, 9, 25),
          baselineEndDate: DateTime(2026, 9, 29),
        ),
        PlanTask(
          id: 'go-live',
          projectId: 'website-relaunch',
          phaseId: 'launch',
          name: 'Go-live',
          owner: 'Bevani',
          durationDays: 1,
          manualStartDate: DateTime(2026, 10, 1),
          percentComplete: 0,
          dependencyTaskIds: const ['uat'],
          isMilestone: true,
          sortOrder: 1,
          baselineStartDate: DateTime(2026, 9, 30),
          baselineEndDate: DateTime(2026, 9, 30),
        ),
        // ---- CRM Migration (planning) ----
        PlanTask(
          id: 'crm-kickoff',
          projectId: 'crm-migration',
          phaseId: 'crm-init',
          name: 'Kickoff & charter',
          owner: 'Bevani',
          durationDays: 2,
          manualStartDate: DateTime(2026, 10, 5),
          percentComplete: 0,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'crm-audit',
          projectId: 'crm-migration',
          phaseId: 'crm-init',
          name: 'Data audit',
          owner: 'Daniel',
          durationDays: 4,
          manualStartDate: DateTime(2026, 10, 5),
          dependencyTaskIds: const ['crm-kickoff'],
          percentComplete: 0,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'crm-brd',
          projectId: 'crm-migration',
          phaseId: 'crm-analysis',
          name: 'Requirements (BRD)',
          owner: 'Sheldon',
          durationDays: 5,
          manualStartDate: DateTime(2026, 10, 5),
          dependencyTaskIds: const ['crm-audit'],
          percentComplete: 0,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'crm-design',
          projectId: 'crm-migration',
          phaseId: 'crm-analysis',
          name: 'Migration design',
          owner: 'Daniel',
          durationDays: 4,
          manualStartDate: DateTime(2026, 10, 5),
          dependencyTaskIds: const ['crm-brd'],
          percentComplete: 0,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'crm-mapping',
          projectId: 'crm-migration',
          phaseId: 'crm-build',
          name: 'Field mapping build',
          owner: 'Daniel',
          durationDays: 6,
          manualStartDate: DateTime(2026, 10, 5),
          dependencyTaskIds: const ['crm-design'],
          percentComplete: 0,
          sortOrder: 0,
        ),
        // ---- Data Warehouse (active) ----
        PlanTask(
          id: 'dw-map',
          projectId: 'data-warehouse',
          phaseId: 'dw-analysis',
          name: 'Source data mapping',
          owner: 'Daniel',
          durationDays: 4,
          manualStartDate: DateTime(2026, 8, 3),
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'dw-schema',
          projectId: 'data-warehouse',
          phaseId: 'dw-analysis',
          name: 'Warehouse schema design',
          owner: 'Sheldon',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 3),
          dependencyTaskIds: const ['dw-map'],
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'dw-etl',
          projectId: 'data-warehouse',
          phaseId: 'dw-build',
          name: 'ETL pipeline build',
          owner: 'Daniel',
          durationDays: 8,
          manualStartDate: DateTime(2026, 8, 3),
          dependencyTaskIds: const ['dw-schema'],
          percentComplete: 60,
          executionStatus: TaskExecutionStatus.inProgress,
          health: TaskHealth.atRisk,
          sortOrder: 0,
          description:
              'Build the nightly ETL that loads the three source systems '
              '(CRM, billing, support) into the warehouse staging schema. Use '
              'the mapping from "Source data mapping" and the target schema '
              'from "Warehouse schema design". Idempotent reruns required.',
          acceptanceCriteria: const [
            AcceptanceCriterion(
              id: 'ac-etl-1',
              text: 'All three sources load into staging with row counts '
                  'reconciled to source (±0).',
              met: true,
            ),
            AcceptanceCriterion(
              id: 'ac-etl-2',
              text: 'Re-running the pipeline produces no duplicate rows '
                  '(idempotent).',
            ),
            AcceptanceCriterion(
              id: 'ac-etl-3',
              text: 'Failed loads raise an alert and leave staging in its '
                  'prior clean state.',
            ),
          ],
        ),
        PlanTask(
          id: 'dw-report',
          projectId: 'data-warehouse',
          phaseId: 'dw-build',
          name: 'Report layer',
          owner: 'Sheldon',
          durationDays: 6,
          manualStartDate: DateTime(2026, 8, 3),
          dependencyTaskIds: const ['dw-schema'],
          percentComplete: 30,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'dw-sit',
          projectId: 'data-warehouse',
          phaseId: 'dw-test',
          name: 'SIT execution',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 3),
          dependencyTaskIds: const ['dw-etl'],
          percentComplete: 0,
          health: TaskHealth.blocked,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'dw-cutover',
          projectId: 'data-warehouse',
          phaseId: 'dw-deploy',
          name: 'Cutover plan',
          owner: 'Sheldon',
          durationDays: 3,
          manualStartDate: DateTime(2026, 8, 3),
          dependencyTaskIds: const ['dw-sit'],
          percentComplete: 0,
          sortOrder: 0,
        ),
        // ---- Mobile App Discovery (active) ----
        PlanTask(
          id: 'md-interviews',
          projectId: 'mobile-discovery',
          phaseId: 'md-init',
          name: 'Stakeholder interviews',
          owner: 'Sheldon',
          durationDays: 3,
          manualStartDate: DateTime(2026, 8, 10),
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'md-audit',
          projectId: 'mobile-discovery',
          phaseId: 'md-init',
          name: 'Current-state audit',
          owner: 'Ezile',
          durationDays: 4,
          manualStartDate: DateTime(2026, 8, 10),
          dependencyTaskIds: const ['md-interviews'],
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'md-workshop',
          projectId: 'mobile-discovery',
          phaseId: 'md-analysis',
          name: 'Requirements workshop',
          owner: 'Sheldon',
          durationDays: 3,
          manualStartDate: DateTime(2026, 8, 10),
          dependencyTaskIds: const ['md-audit'],
          percentComplete: 70,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'md-wireframes',
          projectId: 'mobile-discovery',
          phaseId: 'md-analysis',
          name: 'Prototype wireframes',
          owner: 'Ezile',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 10),
          dependencyTaskIds: const ['md-audit'],
          percentComplete: 40,
          executionStatus: TaskExecutionStatus.inProgress,
          health: TaskHealth.atRisk,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'md-report',
          projectId: 'mobile-discovery',
          phaseId: 'md-analysis',
          name: 'Discovery report',
          owner: 'Sheldon',
          durationDays: 2,
          manualStartDate: DateTime(2026, 8, 10),
          dependencyTaskIds: const ['md-workshop', 'md-wireframes'],
          percentComplete: 0,
          sortOrder: 2,
        ),
        // ---- Managed Support (active) ----
        PlanTask(
          id: 'ms-triage',
          projectId: 'managed-support',
          phaseId: 'ms-support',
          name: 'Ticket triage — August',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 3),
          percentComplete: 50,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'ms-runbook',
          projectId: 'managed-support',
          phaseId: 'ms-support',
          name: 'Runbook updates',
          owner: 'Ezile',
          durationDays: 3,
          manualStartDate: DateTime(2026, 8, 3),
          percentComplete: 20,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'ms-sla',
          projectId: 'managed-support',
          phaseId: 'ms-support',
          name: 'SLA report',
          owner: 'Daniel',
          durationDays: 2,
          manualStartDate: DateTime(2026, 8, 3),
          dependencyTaskIds: const ['ms-triage'],
          percentComplete: 0,
          sortOrder: 2,
        ),
        PlanTask(
          id: 'ms-perf',
          projectId: 'managed-support',
          phaseId: 'ms-support',
          name: 'Performance tuning',
          owner: 'Ezile',
          durationDays: 4,
          manualStartDate: DateTime(2026, 8, 3),
          percentComplete: 10,
          executionStatus: TaskExecutionStatus.inProgress,
          health: TaskHealth.blocked,
          sortOrder: 3,
        ),
        // ---- Fintech MVP (sprint-based) ----
        PlanTask(
          id: 'fin-auth',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s1',
          name: 'Auth & onboarding',
          owner: 'Ezile',
          durationDays: 4,
          manualStartDate: DateTime(2026, 8, 3),
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'fin-dash',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s1',
          name: 'Account dashboard',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 3),
          percentComplete: 100,
          executionStatus: TaskExecutionStatus.done,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'fin-kyc',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s1',
          name: 'KYC integration',
          owner: 'Sheldon',
          durationDays: 4,
          manualStartDate: DateTime(2026, 8, 10),
          percentComplete: 80,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 2,
        ),
        PlanTask(
          id: 'fin-pay',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s2',
          name: 'Payments API',
          owner: 'Ezile',
          durationDays: 6,
          manualStartDate: DateTime(2026, 8, 17),
          percentComplete: 50,
          executionStatus: TaskExecutionStatus.inProgress,
          health: TaskHealth.atRisk,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'fin-ledger',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s2',
          name: 'Transaction ledger',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 17),
          percentComplete: 30,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'fin-notif',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s2',
          name: 'Notifications',
          owner: 'Sheldon',
          durationDays: 3,
          manualStartDate: DateTime(2026, 8, 24),
          percentComplete: 0,
          health: TaskHealth.blocked,
          sortOrder: 2,
        ),
        PlanTask(
          id: 'fin-report',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s3',
          name: 'Reporting module',
          owner: 'Ezile',
          durationDays: 4,
          manualStartDate: DateTime(2026, 8, 31),
          percentComplete: 0,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'fin-admin',
          projectId: 'fintech-mvp',
          phaseId: 'fin-s3',
          name: 'Admin console',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 8, 31),
          percentComplete: 0,
          sortOrder: 1,
        ),
        // ---- Q3 Enhancements (enhancement bucket · sprint-based) ----
        PlanTask(
          id: 'we-search',
          projectId: 'web-enhancements',
          phaseId: 'we-s1',
          name: 'Search revamp',
          owner: 'Ezile',
          durationDays: 4,
          manualStartDate: DateTime(2026, 9, 14),
          percentComplete: 60,
          executionStatus: TaskExecutionStatus.inProgress,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'we-cms',
          projectId: 'web-enhancements',
          phaseId: 'we-s1',
          name: 'Blog CMS',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 9, 14),
          percentComplete: 40,
          executionStatus: TaskExecutionStatus.inProgress,
          health: TaskHealth.atRisk,
          sortOrder: 1,
        ),
        PlanTask(
          id: 'we-seo',
          projectId: 'web-enhancements',
          phaseId: 'we-s1',
          name: 'SEO metadata',
          owner: 'Ezile',
          durationDays: 3,
          manualStartDate: DateTime(2026, 9, 21),
          percentComplete: 0,
          sortOrder: 2,
        ),
        PlanTask(
          id: 'we-analytics',
          projectId: 'web-enhancements',
          phaseId: 'we-s2',
          name: 'Analytics dashboard',
          owner: 'Daniel',
          durationDays: 5,
          manualStartDate: DateTime(2026, 9, 28),
          percentComplete: 0,
          sortOrder: 0,
        ),
        PlanTask(
          id: 'we-ab',
          projectId: 'web-enhancements',
          phaseId: 'we-s2',
          name: 'A/B testing hooks',
          owner: 'Ezile',
          durationDays: 4,
          manualStartDate: DateTime(2026, 9, 28),
          percentComplete: 0,
          sortOrder: 1,
        ),
      ],
      changes: [],
      allocations: [
        const TaskAllocation(
          id: 'allocation-1',
          projectId: 'website-relaunch',
          taskId: 'frontend',
          person: 'Ezile',
          role: 'Developer',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'allocation-2',
          projectId: 'website-relaunch',
          taskId: 'frontend',
          person: 'Bevani',
          role: 'Project lead',
          hoursPerDay: 2,
        ),
        const TaskAllocation(
          id: 'allocation-3',
          projectId: 'website-relaunch',
          taskId: 'integration',
          person: 'Bevani',
          role: 'QA lead',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'allocation-4',
          projectId: 'website-relaunch',
          taskId: 'uat',
          person: 'Client',
          role: 'UAT',
          hoursPerDay: 4,
        ),
        // Data Warehouse
        const TaskAllocation(
          id: 'dw-alloc-1',
          projectId: 'data-warehouse',
          taskId: 'dw-etl',
          person: 'Daniel',
          role: 'Data engineer',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'dw-alloc-2',
          projectId: 'data-warehouse',
          taskId: 'dw-report',
          person: 'Sheldon',
          role: 'BI developer',
          hoursPerDay: 6,
        ),
        const TaskAllocation(
          id: 'dw-alloc-3',
          projectId: 'data-warehouse',
          taskId: 'dw-sit',
          person: 'Daniel',
          role: 'QA',
          hoursPerDay: 6,
        ),
        // Mobile Discovery
        const TaskAllocation(
          id: 'md-alloc-1',
          projectId: 'mobile-discovery',
          taskId: 'md-wireframes',
          person: 'Ezile',
          role: 'Designer',
          hoursPerDay: 6,
        ),
        // Managed Support
        const TaskAllocation(
          id: 'ms-alloc-1',
          projectId: 'managed-support',
          taskId: 'ms-triage',
          person: 'Daniel',
          role: 'Support',
          hoursPerDay: 4,
        ),
        // Fintech MVP
        const TaskAllocation(
          id: 'fin-alloc-1',
          projectId: 'fintech-mvp',
          taskId: 'fin-pay',
          person: 'Ezile',
          role: 'Developer',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'fin-alloc-2',
          projectId: 'fintech-mvp',
          taskId: 'fin-ledger',
          person: 'Daniel',
          role: 'Developer',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'fin-alloc-3',
          projectId: 'fintech-mvp',
          taskId: 'fin-kyc',
          person: 'Sheldon',
          role: 'Developer',
          hoursPerDay: 6,
        ),
        // Q3 Enhancements
        const TaskAllocation(
          id: 'we-alloc-1',
          projectId: 'web-enhancements',
          taskId: 'we-search',
          person: 'Ezile',
          role: 'Developer',
          hoursPerDay: 8,
        ),
        const TaskAllocation(
          id: 'we-alloc-2',
          projectId: 'web-enhancements',
          taskId: 'we-cms',
          person: 'Daniel',
          role: 'Developer',
          hoursPerDay: 8,
        ),
      ],
    );
  }

  final List<Phase> _phases;
  final List<PlanTask> _tasks;
  final List<ScheduleChange> _changes;
  final List<TaskAllocation> _allocations;
  final List<ProjectEvent> _events;

  @override
  List<ProjectEvent> getEvents(String projectId) {
    final events =
        _events.where((e) => e.projectId == projectId).toList()
          ..sort((a, b) => b.at.compareTo(a.at));
    return List.unmodifiable(events);
  }

  @override
  void addEvent(ProjectEvent event) => _events.add(event);

  @override
  void deleteProjectData(String projectId) {
    _phases.removeWhere((p) => p.projectId == projectId);
    _tasks.removeWhere((t) => t.projectId == projectId);
    _changes.removeWhere((c) => c.projectId == projectId);
    _allocations.removeWhere((a) => a.projectId == projectId);
    _events.removeWhere((e) => e.projectId == projectId);
  }

  @override
  List<TaskAllocation> getAllocations(String projectId) => List.unmodifiable(
    _allocations.where((item) => item.projectId == projectId),
  );

  @override
  TaskAllocation saveAllocation(TaskAllocation allocation) {
    final index = _allocations.indexWhere((item) => item.id == allocation.id);
    if (index == -1) {
      _allocations.add(allocation);
    } else {
      _allocations[index] = allocation;
    }
    return allocation;
  }

  @override
  void deleteAllocation(String allocationId) {
    _allocations.removeWhere((item) => item.id == allocationId);
  }

  @override
  List<Phase> getPhases(String projectId) {
    final phases = _phases
        .where((phase) => phase.projectId == projectId)
        .toList();
    phases.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List.unmodifiable(phases);
  }

  @override
  List<PlanTask> getTasks(String projectId) {
    final tasks = _tasks.where((task) => task.projectId == projectId).toList();
    tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List.unmodifiable(tasks);
  }

  @override
  Phase addPhase({
    required String projectId,
    required String name,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final phase = Phase(
      id: 'phase-${_phases.length + 1}',
      projectId: projectId,
      name: name.trim(),
      sortOrder: getPhases(projectId).length,
      startDate: startDate,
      endDate: endDate,
    );
    _phases.add(phase);
    return phase;
  }

  @override
  Phase renamePhase({required String phaseId, required String name}) {
    final index = _phases.indexWhere((phase) => phase.id == phaseId);
    final renamed = _phases[index].copyWith(name: name.trim());
    _phases[index] = renamed;
    return renamed;
  }

  @override
  Phase updatePhase({
    required String phaseId,
    required String name,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final index = _phases.indexWhere((phase) => phase.id == phaseId);
    final updated = _phases[index].copyWith(
      name: name.trim(),
      startDate: startDate,
      endDate: endDate,
    );
    _phases[index] = updated;
    return updated;
  }

  @override
  void movePhase({required String phaseId, required int direction}) {
    final phase = _phases.firstWhere((candidate) => candidate.id == phaseId);
    final projectPhases = getPhases(phase.projectId);
    final currentIndex = projectPhases.indexWhere(
      (candidate) => candidate.id == phaseId,
    );
    final targetIndex = currentIndex + direction;
    if (targetIndex < 0 || targetIndex >= projectPhases.length) return;
    final target = projectPhases[targetIndex];
    _replacePhaseOrder(phase, target.sortOrder);
    _replacePhaseOrder(target, phase.sortOrder);
  }

  void _replacePhaseOrder(Phase phase, int sortOrder) {
    final index = _phases.indexWhere((candidate) => candidate.id == phase.id);
    _phases[index] = phase.copyWith(sortOrder: sortOrder);
  }

  @override
  bool deletePhase(String phaseId) {
    if (_tasks.any((task) => task.phaseId == phaseId)) return false;
    _phases.removeWhere((phase) => phase.id == phaseId);
    return true;
  }

  @override
  PlanTask saveTask(PlanTask task) {
    final index = _tasks.indexWhere((candidate) => candidate.id == task.id);
    if (index == -1) {
      _tasks.add(task);
    } else {
      _tasks[index] = task;
    }
    return task;
  }

  @override
  void moveTask({required String taskId, required int direction}) {
    final task = _tasks.firstWhere((candidate) => candidate.id == taskId);
    final siblings =
        _tasks
            .where(
              (candidate) =>
                  candidate.projectId == task.projectId &&
                  candidate.phaseId == task.phaseId &&
                  candidate.parentTaskId == task.parentTaskId,
            )
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final currentIndex = siblings.indexWhere(
      (candidate) => candidate.id == taskId,
    );
    final targetIndex = currentIndex + direction;
    if (targetIndex < 0 || targetIndex >= siblings.length) return;
    final target = siblings[targetIndex];
    _replaceTaskOrder(task, target.sortOrder);
    _replaceTaskOrder(target, task.sortOrder);
  }

  void _replaceTaskOrder(PlanTask task, int sortOrder) {
    final index = _tasks.indexWhere((candidate) => candidate.id == task.id);
    _tasks[index] = task.copyWith(sortOrder: sortOrder);
  }

  @override
  void deleteTask(String taskId) {
    final descendantIds = _tasks
        .where((task) => task.parentTaskId == taskId)
        .map((task) => task.id)
        .toSet();
    _tasks.removeWhere(
      (task) => task.id == taskId || descendantIds.contains(task.id),
    );
    for (var index = 0; index < _tasks.length; index++) {
      final task = _tasks[index];
      if (task.dependencyTaskIds.contains(taskId) ||
          task.dependencyTaskIds.any(descendantIds.contains)) {
        _tasks[index] = task.copyWith(
          dependencyTaskIds: task.dependencyTaskIds
              .where(
                (dependencyId) =>
                    dependencyId != taskId &&
                    !descendantIds.contains(dependencyId),
              )
              .toList(),
        );
      }
    }
  }

  @override
  List<ScheduleChange> getScheduleChanges(String projectId) {
    final changes =
        _changes.where((change) => change.projectId == projectId).toList()
          ..sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
    return List.unmodifiable(changes);
  }

  @override
  void addScheduleChange(ScheduleChange change) {
    _changes.add(change);
  }
}
