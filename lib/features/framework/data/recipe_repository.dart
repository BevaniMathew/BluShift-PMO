import 'package:project_planner/features/framework/domain/project_recipe.dart';
import 'package:project_planner/features/projects/domain/project.dart';

/// Store of the per-engagement-type recipes that drive what a new project of
/// each type carries. Read at project setup; edited in the admin view.
abstract interface class RecipeRepository {
  ProjectRecipe getRecipe(EngagementType type);

  List<ProjectRecipe> getAll();

  ProjectRecipe saveRecipe(ProjectRecipe recipe);

  /// Restore a single engagement type to its built-in default.
  ProjectRecipe resetRecipe(EngagementType type);
}

/// In-memory store, seeded from the built-in defaults. Used directly in the
/// local (non-Firebase) app and as the cache behind the Firestore repository.
class InMemoryRecipeRepository implements RecipeRepository {
  InMemoryRecipeRepository([Map<EngagementType, ProjectRecipe>? recipes])
    : _recipes = recipes ?? defaultRecipes();

  factory InMemoryRecipeRepository.seeded() => InMemoryRecipeRepository();

  final Map<EngagementType, ProjectRecipe> _recipes;

  @override
  ProjectRecipe getRecipe(EngagementType type) =>
      _recipes[type] ?? defaultRecipeFor(type);

  @override
  List<ProjectRecipe> getAll() => [
    for (final type in EngagementType.values) getRecipe(type),
  ];

  @override
  ProjectRecipe saveRecipe(ProjectRecipe recipe) {
    _recipes[recipe.engagementType] = recipe;
    return recipe;
  }

  @override
  ProjectRecipe resetRecipe(EngagementType type) =>
      saveRecipe(defaultRecipeFor(type));
}
