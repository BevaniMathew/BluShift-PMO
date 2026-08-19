import 'package:project_planner/features/timeline/domain/plan_task.dart';

/// A reusable task template that pre-fills a new task's name, details and
/// acceptance criteria. Two kinds coexist in one library:
///
/// * **Library templates** ([catalogItemId] is null) — engineering-task
///   patterns like "API endpoint" or "Data migration".
/// * **Deliverable templates** ([catalogItemId] set) — attached to a governance
///   recipe catalog item (e.g. the BRD deliverable), so a PM turning a
///   governance deliverable into a task starts from house-standard criteria.
///
/// Applying a template never links the task back to it (no structural coupling);
/// it only copies content the PM can then edit.
class TaskTemplate {
  const TaskTemplate({
    required this.id,
    required this.name,
    this.description = '',
    this.acceptanceCriteria = const [],
    this.catalogItemId,
  });

  final String id;
  final String name;
  final String description;

  /// The default acceptance criteria. Stored with [AcceptanceCriterion.met]
  /// false; fresh copies (with new ids, unticked) are made when applied.
  final List<AcceptanceCriterion> acceptanceCriteria;

  /// When set, this template is attached to that governance catalog item.
  final String? catalogItemId;

  bool get isDeliverableTemplate => catalogItemId != null;

  /// Fresh, unticked criteria for a task, with ids unique to this application so
  /// two templates applied to one task can't collide.
  List<AcceptanceCriterion> criteriaFor(String seed) => [
    for (var i = 0; i < acceptanceCriteria.length; i++)
      AcceptanceCriterion(
        id: 'ac-$seed-$i',
        text: acceptanceCriteria[i].text,
      ),
  ];

  TaskTemplate copyWith({
    String? name,
    String? description,
    List<AcceptanceCriterion>? acceptanceCriteria,
    String? catalogItemId,
    bool clearCatalogItem = false,
  }) {
    return TaskTemplate(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      acceptanceCriteria: acceptanceCriteria ?? this.acceptanceCriteria,
      catalogItemId: clearCatalogItem
          ? null
          : catalogItemId ?? this.catalogItemId,
    );
  }
}

/// Built-in templates seeded into the repository. The admin can edit, add to or
/// delete these; they are only the starting library.
List<TaskTemplate> defaultTaskTemplates() => const [
  // ---- Engineering library (not tied to the governance catalog) ----------
  TaskTemplate(
    id: 'tpl-api-endpoint',
    name: 'API endpoint',
    description:
        'Build and document a REST endpoint: request/response contract, '
        'validation, auth, and error handling. Note the route and payload '
        'shape here.',
    acceptanceCriteria: [
      AcceptanceCriterion(
        id: 'seed-api-1',
        text: 'Happy-path request returns the agreed response shape.',
      ),
      AcceptanceCriterion(
        id: 'seed-api-2',
        text: 'Invalid input returns a validation error, not a 500.',
      ),
      AcceptanceCriterion(
        id: 'seed-api-3',
        text: 'Endpoint is covered by an automated test.',
      ),
      AcceptanceCriterion(
        id: 'seed-api-4',
        text: 'Auth/permissions enforced for protected routes.',
      ),
    ],
  ),
  TaskTemplate(
    id: 'tpl-data-migration',
    name: 'Data migration',
    description:
        'Move data from the source into the new schema. Capture source, '
        'target, transformation rules and the rollback plan.',
    acceptanceCriteria: [
      AcceptanceCriterion(
        id: 'seed-mig-1',
        text: 'Row counts reconcile between source and target (±0).',
      ),
      AcceptanceCriterion(
        id: 'seed-mig-2',
        text: 'Re-running the migration is idempotent (no duplicates).',
      ),
      AcceptanceCriterion(
        id: 'seed-mig-3',
        text: 'A rollback path is tested and documented.',
      ),
    ],
  ),
  TaskTemplate(
    id: 'tpl-ui-screen',
    name: 'UI screen / component',
    description:
        'Build a screen or component to the agreed design. Link the design '
        'and note any states (loading, empty, error).',
    acceptanceCriteria: [
      AcceptanceCriterion(
        id: 'seed-ui-1',
        text: 'Matches the design across the target breakpoints.',
      ),
      AcceptanceCriterion(
        id: 'seed-ui-2',
        text: 'Loading, empty and error states handled.',
      ),
      AcceptanceCriterion(
        id: 'seed-ui-3',
        text: 'Keyboard and screen-reader accessible.',
      ),
    ],
  ),
  TaskTemplate(
    id: 'tpl-bugfix',
    name: 'Bug fix',
    description:
        'Diagnose and fix a defect. Record the reproduction steps, root '
        'cause and the fix here.',
    acceptanceCriteria: [
      AcceptanceCriterion(
        id: 'seed-bug-1',
        text: 'Root cause identified (not just the symptom).',
      ),
      AcceptanceCriterion(
        id: 'seed-bug-2',
        text: 'A regression test reproduces the bug and now passes.',
      ),
      AcceptanceCriterion(
        id: 'seed-bug-3',
        text: 'No new failures introduced.',
      ),
    ],
  ),
  // ---- Deliverable templates (attached to governance catalog items) ------
  TaskTemplate(
    id: 'tpl-brd',
    name: 'Business Requirements Document',
    description:
        'Capture business requirements: scope, functional and non-functional '
        'requirements, and assumptions. Circulate for sign-off.',
    catalogItemId: 's2.d.0',
    acceptanceCriteria: [
      AcceptanceCriterion(
        id: 'seed-brd-1',
        text: 'All in-scope requirements captured and uniquely referenced.',
      ),
      AcceptanceCriterion(
        id: 'seed-brd-2',
        text: 'Non-functional requirements included.',
      ),
      AcceptanceCriterion(
        id: 'seed-brd-3',
        text: 'Reviewed and signed off by the client sponsor.',
      ),
    ],
  ),
  TaskTemplate(
    id: 'tpl-uat',
    name: 'UAT Plan, Test Scripts & Results',
    description:
        'Prepare and run UAT: test scripts mapped to requirements, entry/exit '
        'criteria, and a results log for sign-off.',
    catalogItemId: 's4.d.1',
    acceptanceCriteria: [
      AcceptanceCriterion(
        id: 'seed-uat-1',
        text: 'Every in-scope requirement has at least one test script.',
      ),
      AcceptanceCriterion(
        id: 'seed-uat-2',
        text: 'Results logged; no open critical/high defects at exit.',
      ),
      AcceptanceCriterion(
        id: 'seed-uat-3',
        text: 'Client UAT sign-off recorded.',
      ),
    ],
  ),
];
