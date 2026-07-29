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
}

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
