enum ProjectStatus { planning, active, complete }

enum DeliveryModel { staged, sprints }

/// How a project is delivered and costed. Drives the setup wizard branch and
/// the way phases are seeded.
enum EngagementType {
  fullDelivery,
  build,
  implementation,
  discovery,
  retainer,
  startupBuild,
  enhancementBucket,
}

enum ContractType { fixedPrice, timeAndMaterials, retainer }

extension EngagementTypeX on EngagementType {
  String get label => switch (this) {
    EngagementType.fullDelivery => 'Full delivery',
    EngagementType.build => 'Build',
    EngagementType.implementation => 'Implementation',
    EngagementType.discovery => 'Discovery',
    EngagementType.retainer => 'Retainer / support',
    EngagementType.startupBuild => 'Startup build (MVP)',
    EngagementType.enhancementBucket => 'Enhancement bucket',
  };

  String get blurb => switch (this) {
    EngagementType.fullDelivery => 'Gated 6-stage lifecycle, start to support.',
    EngagementType.build => 'Initiation through deployment.',
    EngagementType.implementation => 'Design through deployment.',
    EngagementType.discovery => 'Initiation and analysis only.',
    EngagementType.retainer => 'Ongoing managed support.',
    EngagementType.startupBuild => 'MVP delivered in costed sprints.',
    EngagementType.enhancementBucket => 'Sprints of features on an existing delivery.',
  };

  DeliveryModel get deliveryModel => switch (this) {
    EngagementType.startupBuild ||
    EngagementType.enhancementBucket => DeliveryModel.sprints,
    _ => DeliveryModel.staged,
  };
}

extension ContractTypeX on ContractType {
  String get label => switch (this) {
    ContractType.fixedPrice => 'Fixed price',
    ContractType.timeAndMaterials => 'Time & materials',
    ContractType.retainer => 'Retainer',
  };
}

class Stakeholder {
  const Stakeholder({required this.name, this.role = ''});

  final String name;
  final String role;
}

/// A point-in-time projected margin, used to draw the margin trend.
class MarginSnapshot {
  const MarginSnapshot({
    required this.at,
    required this.cost,
    required this.margin,
  });

  final DateTime at;
  final double cost;
  final double margin;
}

class Project {
  const Project({
    required this.id,
    required this.name,
    required this.startDate,
    required this.status,
    required this.progress,
    this.targetEndDate,
    this.plannedEndDate,
    this.baselineEndDate,
    this.unresolvedChanges = 0,
    // Identity & context
    this.client = '',
    this.code,
    this.engagementType = EngagementType.fullDelivery,
    this.description,
    this.timezone = 'Africa/Johannesburg',
    // Commercial
    this.contractType,
    this.currency = 'ZAR',
    this.salePrice,
    this.budgetedHours,
    this.sowReference,
    this.baselineCost,
    this.baselineMargin,
    this.marginTrend = const [],
    // Governance
    this.projectManager,
    this.sponsor,
    this.team = const [],
    this.stakeholders = const [],
    // Structure
    this.parentProjectId,
    this.selectedStageNumbers = const [],
    this.selectedItemIds = const [],
    this.completedItemIds = const [],
    this.sprintLengthWeeks,
    this.sprintCount,
    this.featuresPerSprint,
    this.archived = false,
  });

  final String id;
  final String name;
  final DateTime startDate;
  final DateTime? targetEndDate;
  final DateTime? plannedEndDate;
  final DateTime? baselineEndDate;
  final ProjectStatus status;
  final int progress;
  final int unresolvedChanges;

  final String client;
  final String? code;
  final EngagementType engagementType;
  final String? description;
  final String timezone;

  final ContractType? contractType;
  final String currency;
  final double? salePrice;
  final double? budgetedHours;
  final String? sowReference;
  final double? baselineCost;
  final double? baselineMargin;
  final List<MarginSnapshot> marginTrend;

  final String? projectManager;
  final String? sponsor;
  final List<String> team;
  final List<Stakeholder> stakeholders;

  final String? parentProjectId;
  final List<int> selectedStageNumbers;

  /// Catalog item ids this project's recipe tracks, seeded from the recipe
  /// at setup and adjustable per project.
  final List<String> selectedItemIds;

  /// Which of [selectedItemIds] are marked complete on the recipe tab.
  final List<String> completedItemIds;

  final int? sprintLengthWeeks;
  final int? sprintCount;
  final int? featuresPerSprint;

  /// Soft-removed: hidden from active portfolio views but kept and restorable.
  final bool archived;

  DeliveryModel get deliveryModel => engagementType.deliveryModel;

  bool get isSprintBased => deliveryModel == DeliveryModel.sprints;

  bool get isEnhancementBucket =>
      engagementType == EngagementType.enhancementBucket;

  bool get isLate {
    final target = targetEndDate;
    final planned = plannedEndDate;
    return target != null && planned != null && planned.isAfter(target);
  }

  /// The target end date is fixed once a baseline plan has been committed
  /// (Fix Plan sets [baselineEndDate]). Before then the PM may still adjust it.
  bool get isTargetLocked => baselineEndDate != null;

  Project copyWith({
    String? name,
    DateTime? targetEndDate,
    DateTime? plannedEndDate,
    DateTime? baselineEndDate,
    ProjectStatus? status,
    int? progress,
    double? salePrice,
    double? baselineCost,
    double? baselineMargin,
    List<MarginSnapshot>? marginTrend,
    List<String>? selectedItemIds,
    List<String>? completedItemIds,
    bool? archived,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      startDate: startDate,
      targetEndDate: targetEndDate ?? this.targetEndDate,
      plannedEndDate: plannedEndDate ?? this.plannedEndDate,
      baselineEndDate: baselineEndDate ?? this.baselineEndDate,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      unresolvedChanges: unresolvedChanges,
      client: client,
      code: code,
      engagementType: engagementType,
      description: description,
      timezone: timezone,
      contractType: contractType,
      currency: currency,
      salePrice: salePrice ?? this.salePrice,
      budgetedHours: budgetedHours,
      sowReference: sowReference,
      baselineCost: baselineCost ?? this.baselineCost,
      baselineMargin: baselineMargin ?? this.baselineMargin,
      marginTrend: marginTrend ?? this.marginTrend,
      projectManager: projectManager,
      sponsor: sponsor,
      team: team,
      stakeholders: stakeholders,
      parentProjectId: parentProjectId,
      selectedStageNumbers: selectedStageNumbers,
      selectedItemIds: selectedItemIds ?? this.selectedItemIds,
      completedItemIds: completedItemIds ?? this.completedItemIds,
      sprintLengthWeeks: sprintLengthWeeks,
      sprintCount: sprintCount,
      featuresPerSprint: featuresPerSprint,
      archived: archived ?? this.archived,
    );
  }
}
