class DeliveryStage {
  const DeliveryStage({
    required this.number,
    required this.name,
    required this.deliverables,
    required this.internalGate,
    required this.clientGate,
    required this.gateSummary,
  });

  final int number;
  final String name;
  final List<String> deliverables;
  final List<String> internalGate;
  final List<String> clientGate;
  final String gateSummary;

  /// Every assurance item in this stage, as flat catalog entries with stable
  /// ids. Order: deliverables, then internal gate, then client gate.
  List<CatalogItem> get items => [
    for (var i = 0; i < deliverables.length; i++)
      CatalogItem(
        id: 's$number.d.$i',
        stageNumber: number,
        kind: GateKind.deliverable,
        label: deliverables[i],
      ),
    for (var i = 0; i < internalGate.length; i++)
      CatalogItem(
        id: 's$number.i.$i',
        stageNumber: number,
        kind: GateKind.internalGate,
        label: internalGate[i],
      ),
    for (var i = 0; i < clientGate.length; i++)
      CatalogItem(
        id: 's$number.c.$i',
        stageNumber: number,
        kind: GateKind.clientGate,
        label: clientGate[i],
      ),
  ];
}

/// The three kinds of assurance item a stage carries.
enum GateKind { deliverable, internalGate, clientGate }

extension GateKindX on GateKind {
  String get label => switch (this) {
    GateKind.deliverable => 'Deliverable',
    GateKind.internalGate => 'Internal gate · BluShift',
    GateKind.clientGate => 'Client gate',
  };
}

/// A single, addressable assurance item in the framework catalog. Its [id] is
/// stable (`s{stage}.{d|i|c}.{index}`) so recipes and projects can reference it.
class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.stageNumber,
    required this.kind,
    required this.label,
  });

  final String id;
  final int stageNumber;
  final GateKind kind;
  final String label;
}

/// Flat catalog of every assurance item across all six stages — the editable
/// superset that recipes curate down.
final List<CatalogItem> frameworkCatalog = [
  for (final stage in deliveryFramework) ...stage.items,
];

/// All catalog item ids — the "full delivery" selection.
Set<String> get allFrameworkItemIds => {
  for (final item in frameworkCatalog) item.id,
};

/// Item ids belonging to the given stage numbers.
Set<String> itemIdsForStages(Iterable<int> stageNumbers) => {
  for (final item in frameworkCatalog)
    if (stageNumbers.contains(item.stageNumber)) item.id,
};

CatalogItem? catalogItemById(String id) {
  for (final item in frameworkCatalog) {
    if (item.id == id) return item;
  }
  return null;
}

DeliveryStage stageByNumber(int number) =>
    deliveryFramework[number - 1];

const deliveryFramework = [
  DeliveryStage(
    number: 1,
    name: 'Initiation & Discovery',
    deliverables: [
      'Master Services Agreement (MSA) / Statement of Work (SoW)',
      'Project Charter',
      'Governance Framework & RACI Matrix',
      'Stakeholder Register',
      'Initial Risk & Assumptions Log',
      'Commercial Baseline',
      'Kickoff Deck',
    ],
    internalGate: ['Resourcing confirmed', 'Commercial model validated'],
    clientGate: ['SoW signed', 'Charter approved', 'Stakeholders aligned'],
    gateSummary: 'SoW & Charter signed',
  ),
  DeliveryStage(
    number: 2,
    name: 'Analysis & Design',
    deliverables: [
      'Business Requirements Document (BRD)',
      'Current State Process Maps (As-Is)',
      'Future State Process Maps (To-Be)',
      'Solution Architecture Document',
      'Integration Design Outline',
      'Data Migration Strategy',
      'UX Wireframes / Prototypes',
      'Updated Risk Register',
    ],
    internalGate: [
      'Requirements completeness check',
      'Architecture reviewed for scalability and compliance',
      'Commercial variance checked against SoW assumptions',
    ],
    clientGate: [
      'Requirements signed off',
      'Architecture & To-Be design approved',
    ],
    gateSummary: 'Requirements & Design approved',
  ),
  DeliveryStage(
    number: 3,
    name: 'Build & Configure',
    deliverables: [
      'Configuration Workbook',
      'Development Specifications',
      'Integration Design Document',
      'Unit Test Cases & Results',
      'Sprint Demo Notes & Backlog Tracking',
      'Updated Risk & Issue Log',
    ],
    internalGate: [
      'Code/config quality review complete',
      'Test coverage reviewed',
      'Budget burn checked against completion',
    ],
    clientGate: [
      'Sprint demos accepted',
      'Feature readiness for SIT confirmed',
    ],
    gateSummary: 'Build reviewed + unit testing passed',
  ),
  DeliveryStage(
    number: 4,
    name: 'Testing & Validation',
    deliverables: [
      'SIT Plan & Results',
      'UAT Plan, Test Scripts & Results',
      'Defect Register',
      'Training Plan & Materials',
      'Cutover / Deployment Plan',
      'Updated Risk & Issue Log',
    ],
    internalGate: [
      'SIT passed with no critical defects',
      'Training content reviewed internally',
      'Revenue recognition checked against delivery stage',
    ],
    clientGate: ['UAT sign-off', 'Cutover plan approved', 'Training delivered'],
    gateSummary: 'UAT signed-off + training complete',
  ),
  DeliveryStage(
    number: 5,
    name: 'Deployment & HyperCare',
    deliverables: [
      'Go-Live Readiness Checklist',
      'Deployment Notes & Sign-off',
      'HyperCare Support Plan',
      'Issue & Resolution Log',
      'Daily HyperCare Reports',
    ],
    internalGate: [
      'Deployment readiness confirmed by tech lead and PM',
      'Final margin reconciled before go-live',
    ],
    clientGate: ['Go-live approved', 'HyperCare monitoring in place'],
    gateSummary: 'Go-live readiness confirmed',
  ),
  DeliveryStage(
    number: 6,
    name: 'Support & Continuous Improvement',
    deliverables: [
      'Service Transition Pack',
      'Runbook / Knowledge Base',
      'Support SLA Agreement',
      'Post-Implementation Review (PIR)',
      'Continuous Improvement Roadmap',
      'Lessons Learned Register',
    ],
    internalGate: [
      'Support team onboarding complete',
      'PIR held internally',
      'Close-out reconciled against baseline',
    ],
    clientGate: [
      'PIR held with client',
      'SLA support activated',
      'Final closure sign-off',
    ],
    gateSummary: 'PIR complete + SLA live',
  ),
];
