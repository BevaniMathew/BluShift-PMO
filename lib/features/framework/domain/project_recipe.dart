import 'package:project_planner/features/framework/domain/delivery_framework.dart';
import 'package:project_planner/features/projects/domain/project.dart';

/// The curated "recipe" for an engagement type: which stages run and which
/// assurance items appear when a project of this type is created. Editable in
/// the admin view and used as the pre-fill (not a hard lock) at project setup.
class ProjectRecipe {
  const ProjectRecipe({
    required this.engagementType,
    required this.enabledStageNumbers,
    required this.enabledItemIds,
    this.sprintLengthWeeks = 2,
    this.sprintCount = 3,
    this.featuresPerSprint = 4,
  });

  final EngagementType engagementType;

  /// Staged model: which of stages 1–6 seed as phases. Empty for sprint types.
  final Set<int> enabledStageNumbers;

  /// Catalog item ids ticked on for this type — the per-project checklist seed.
  final Set<String> enabledItemIds;

  /// Sprint defaults (only meaningful for sprint-based types).
  final int sprintLengthWeeks;
  final int sprintCount;
  final int featuresPerSprint;

  DeliveryModel get deliveryModel => engagementType.deliveryModel;

  ProjectRecipe copyWith({
    Set<int>? enabledStageNumbers,
    Set<String>? enabledItemIds,
    int? sprintLengthWeeks,
    int? sprintCount,
    int? featuresPerSprint,
  }) {
    return ProjectRecipe(
      engagementType: engagementType,
      enabledStageNumbers: enabledStageNumbers ?? this.enabledStageNumbers,
      enabledItemIds: enabledItemIds ?? this.enabledItemIds,
      sprintLengthWeeks: sprintLengthWeeks ?? this.sprintLengthWeeks,
      sprintCount: sprintCount ?? this.sprintCount,
      featuresPerSprint: featuresPerSprint ?? this.featuresPerSprint,
    );
  }
}

/// Factory for the out-of-the-box recipe of each engagement type. These are the
/// seed values; the admin view edits copies stored in the repository.
ProjectRecipe defaultRecipeFor(EngagementType type) {
  switch (type) {
    case EngagementType.fullDelivery:
      // The master superset: every stage, every item.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {1, 2, 3, 4, 5, 6},
        enabledItemIds: allFrameworkItemIds,
      );

    case EngagementType.build:
      // Initiation through deployment — all items in stages 1–5.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {1, 2, 3, 4, 5},
        enabledItemIds: itemIdsForStages(const {1, 2, 3, 4, 5}),
      );

    case EngagementType.implementation:
      // Design through deployment; data migration off by default.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {2, 3, 4, 5},
        enabledItemIds: itemIdsForStages(const {2, 3, 4, 5})
          ..remove('s2.d.5'),
      );

    case EngagementType.discovery:
      // Initiation + analysis only, curated light. No build architecture.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {1, 2},
        enabledItemIds: {
          's1.d.1', // Project Charter
          's1.d.3', // Stakeholder Register
          's1.d.4', // Initial Risk & Assumptions Log
          's1.d.5', // Commercial Baseline
          's1.d.6', // Kickoff Deck
          's1.c.1', // Charter approved
          's1.c.2', // Stakeholders aligned
          's2.d.0', // BRD
          's2.d.1', // As-Is process maps
          's2.d.2', // To-Be process maps
          's2.d.6', // UX Wireframes / Prototypes
          's2.d.7', // Updated Risk Register
          's2.c.0', // Requirements signed off
        },
      );

    case EngagementType.retainer:
      // Ongoing managed support — stage 6 only, close-out artifacts dropped.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {6},
        enabledItemIds: {
          's6.d.1', // Runbook / Knowledge Base
          's6.d.2', // Support SLA Agreement
          's6.d.4', // Continuous Improvement Roadmap
          's6.i.0', // Support team onboarding complete
          's6.c.1', // SLA support activated
        },
      );

    case EngagementType.startupBuild:
      // Sprint-based MVP — lean cross-stage checklist, no stage phases.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {},
        enabledItemIds: {
          's1.d.1', // Project Charter (lean)
          's1.d.3', // Stakeholder Register
          's2.d.6', // UX Wireframes / Prototypes
          's3.d.1', // Development Specifications
          's3.d.3', // Unit Test Cases & Results
          's3.d.4', // Sprint Demo Notes & Backlog Tracking
          's4.d.1', // UAT Plan, Test Scripts & Results
          's4.d.2', // Defect Register
          's5.d.0', // Go-Live Readiness Checklist
        },
        sprintLengthWeeks: 2,
        sprintCount: 3,
        featuresPerSprint: 4,
      );

    case EngagementType.enhancementBucket:
      // Sprint-based on an existing delivery — minimal; governance inherited.
      return ProjectRecipe(
        engagementType: type,
        enabledStageNumbers: const {},
        enabledItemIds: {
          's3.d.3', // Unit Test Cases & Results
          's3.d.4', // Sprint Demo Notes & Backlog Tracking
          's4.d.2', // Defect Register
          's5.d.1', // Deployment Notes & Sign-off
        },
        sprintLengthWeeks: 2,
        sprintCount: 2,
        featuresPerSprint: 3,
      );
  }
}

Map<EngagementType, ProjectRecipe> defaultRecipes() => {
  for (final type in EngagementType.values) type: defaultRecipeFor(type),
};
