import 'package:project_planner/features/recipe/domain/project_recipe.dart';
import 'package:project_planner/features/projects/domain/project.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';

class InMemoryProjectRepository implements ProjectRepository {
  InMemoryProjectRepository([List<Project>? projects])
    : _projects = projects ?? <Project>[];

  factory InMemoryProjectRepository.seeded() {
    final seeds = <Project>[
      Project(
        id: 'website-relaunch',
        name: 'Website Relaunch',
        startDate: DateTime(2026, 9, 14),
        targetEndDate: DateTime(2026, 10, 1),
        plannedEndDate: DateTime(2026, 10, 1),
        status: ProjectStatus.active,
        progress: 38,
        client: 'BluShift Operations',
        code: 'WEB-2026',
        engagementType: EngagementType.build,
        projectManager: 'Bevani',
        contractType: ContractType.fixedPrice,
        salePrice: 750000,
        budgetedHours: 620,
        team: const ['Bevani', 'Ezile'],
        selectedStageNumbers: const [1, 2, 3, 4, 5],
      ),
      Project(
        id: 'crm-migration',
        name: 'CRM Migration',
        startDate: DateTime(2026, 10, 5),
        targetEndDate: DateTime(2026, 11, 13),
        plannedEndDate: DateTime(2026, 11, 18),
        status: ProjectStatus.planning,
        progress: 0,
        unresolvedChanges: 1,
        client: 'BluShift Operations',
        code: 'CRM-2026',
        engagementType: EngagementType.fullDelivery,
        projectManager: 'Bevani',
        contractType: ContractType.timeAndMaterials,
        team: const ['Bevani', 'Daniel', 'Sheldon'],
        selectedStageNumbers: const [1, 2, 3, 4, 5, 6],
      ),
      Project(
        id: 'data-warehouse',
        name: 'Data Warehouse',
        startDate: DateTime(2026, 8, 3),
        targetEndDate: DateTime(2026, 10, 30),
        plannedEndDate: DateTime(2026, 10, 30),
        status: ProjectStatus.active,
        progress: 46,
        client: 'Northwind Retail',
        code: 'DWH-2026',
        engagementType: EngagementType.implementation,
        projectManager: 'Bevani',
        contractType: ContractType.fixedPrice,
        salePrice: 920000,
        budgetedHours: 780,
        team: const ['Daniel', 'Sheldon'],
        selectedStageNumbers: const [2, 3, 4, 5],
      ),
      Project(
        id: 'mobile-discovery',
        name: 'Mobile App Discovery',
        startDate: DateTime(2026, 8, 10),
        targetEndDate: DateTime(2026, 9, 4),
        plannedEndDate: DateTime(2026, 9, 4),
        status: ProjectStatus.active,
        progress: 55,
        client: 'Sea Me',
        code: 'MOB-2026',
        engagementType: EngagementType.discovery,
        projectManager: 'Bevani',
        contractType: ContractType.fixedPrice,
        salePrice: 180000,
        budgetedHours: 160,
        team: const ['Sheldon', 'Ezile'],
        selectedStageNumbers: const [1, 2],
      ),
      Project(
        id: 'managed-support',
        name: 'Managed Support',
        startDate: DateTime(2026, 8, 3),
        status: ProjectStatus.active,
        progress: 32,
        client: 'BluShift Operations',
        code: 'SUP-2026',
        engagementType: EngagementType.retainer,
        projectManager: 'Bevani',
        contractType: ContractType.retainer,
        salePrice: 180000,
        budgetedHours: 240,
        team: const ['Daniel', 'Ezile'],
        selectedStageNumbers: const [6],
      ),
      Project(
        id: 'fintech-mvp',
        name: 'Fintech MVP',
        startDate: DateTime(2026, 8, 3),
        targetEndDate: DateTime(2026, 9, 11),
        plannedEndDate: DateTime(2026, 9, 11),
        status: ProjectStatus.active,
        progress: 42,
        client: 'PayLoop',
        code: 'FIN-2026',
        engagementType: EngagementType.startupBuild,
        projectManager: 'Bevani',
        contractType: ContractType.fixedPrice,
        salePrice: 480000,
        budgetedHours: 640,
        team: const ['Ezile', 'Daniel', 'Sheldon'],
        sprintLengthWeeks: 2,
        sprintCount: 3,
        featuresPerSprint: 4,
      ),
      Project(
        id: 'web-enhancements',
        name: 'Q3 Enhancements',
        startDate: DateTime(2026, 9, 14),
        targetEndDate: DateTime(2026, 10, 9),
        plannedEndDate: DateTime(2026, 10, 9),
        status: ProjectStatus.active,
        progress: 24,
        client: 'BluShift Operations',
        code: 'WEB-ENH-Q3',
        engagementType: EngagementType.enhancementBucket,
        projectManager: 'Bevani',
        contractType: ContractType.timeAndMaterials,
        salePrice: 220000,
        budgetedHours: 300,
        team: const ['Ezile', 'Daniel'],
        parentProjectId: 'website-relaunch',
        sprintLengthWeeks: 2,
        sprintCount: 2,
        featuresPerSprint: 3,
      ),
    ];
    return InMemoryProjectRepository([
      for (final project in seeds)
        project.selectedItemIds.isEmpty
            ? project.copyWith(
                selectedItemIds:
                    defaultRecipeFor(project.engagementType)
                        .enabledItemIds
                        .toList(),
              )
            : project,
    ]);
  }

  final List<Project> _projects;

  @override
  List<Project> getProjects() => List.unmodifiable(_projects);

  var _sequence = 0;

  @override
  String nextProjectId() {
    _sequence++;
    return 'project-${_projects.length + _sequence}';
  }

  @override
  Project saveProject(Project project) {
    final index = _projects.indexWhere(
      (candidate) => candidate.id == project.id,
    );
    if (index == -1) {
      _projects.add(project);
    } else {
      _projects[index] = project;
    }
    return project;
  }

  @override
  void deleteProject(String id) {
    _projects.removeWhere((project) => project.id == id);
  }
}
