import 'package:miles_to_immortality/domain/engines/inventory_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Result wrapper for crafting operations (always 0 AP).
class CraftingResult {
  const CraftingResult({
    required this.success,
    required this.state,
    required this.message,
  });

  final bool success;
  final PlayerState state;
  final String message;
}

/// Pure-Dart crafting engine for `y_quan` and `tiem_ren` stations (0 AP cost).
class CraftingEngine {
  const CraftingEngine();

  static const InventoryEngine _inventoryEngine = InventoryEngine();

  /// Returns true when [recipe] is supported by [node]'s crafting stations and tier cap.
  bool isRecipeAvailableAtNode({
    required NodeDefinition node,
    required RecipeDefinition recipe,
  }) {
    return node.availableStations.contains(recipe.station) &&
        recipe.requiredTier <= node.maxCraftTier;
  }

  /// Returns recipes available at [node] for the given [station].
  List<RecipeDefinition> availableRecipesForNode({
    required NodeDefinition node,
    required CraftStation station,
    required List<RecipeDefinition> allRecipes,
  }) {
    if (!node.availableStations.contains(station)) {
      return const <RecipeDefinition>[];
    }
    return allRecipes
        .where(
          (RecipeDefinition r) =>
              r.station == station &&
              isRecipeAvailableAtNode(node: node, recipe: r),
        )
        .toList();
  }

  /// Returns true when the player holds enough silver and all required ingredients.
  bool canCraft({
    required PlayerState state,
    required RecipeDefinition recipe,
  }) {
    if (state.silver < recipe.silverCost) {
      return false;
    }
    for (final ingredient in recipe.ingredients) {
      if (_inventoryEngine.countItem(state, ingredient.itemId) <
          ingredient.quantity) {
        return false;
      }
    }
    return true;
  }

  /// Crafts [recipe] at [node] after validating station and tier availability (0 AP).
  CraftingResult craftAtNode({
    required PlayerState state,
    required NodeDefinition node,
    required RecipeDefinition recipe,
    required Map<String, ItemDefinition> itemsById,
  }) {
    if (!isRecipeAvailableAtNode(node: node, recipe: recipe)) {
      return CraftingResult(
        success: false,
        state: state,
        message: 'Khu vực này chưa hỗ trợ chế tác ${recipe.name}.',
      );
    }
    return craft(state: state, recipe: recipe, itemsById: itemsById);
  }

  /// Crafts [recipe] using silver and materials only (0 AP).
  CraftingResult craft({
    required PlayerState state,
    required RecipeDefinition recipe,
    required Map<String, ItemDefinition> itemsById,
  }) {
    if (state.silver < recipe.silverCost) {
      return CraftingResult(
        success: false,
        state: state,
        message: 'Không đủ Bạc để chế tác ${recipe.name}.',
      );
    }

    final resultItem = itemsById[recipe.resultItemId];
    if (resultItem == null) {
      return CraftingResult(
        success: false,
        state: state,
        message: 'Không tìm thấy dữ liệu vật phẩm thành phẩm.',
      );
    }

    var workingState = state;
    for (final ingredient in recipe.ingredients) {
      final deducted = _inventoryEngine.removeItemById(
        state: workingState,
        itemId: ingredient.itemId,
        quantity: ingredient.quantity,
      );
      if (deducted == null) {
        return CraftingResult(
          success: false,
          state: state,
          message: 'Thiếu nguyên liệu chế tác ${recipe.name}.',
        );
      }
      workingState = deducted;
    }

    workingState = workingState.copyWith(
      silver: workingState.silver - recipe.silverCost,
    );
    workingState = _inventoryEngine.addItem(
      state: workingState,
      item: resultItem,
      quantity: recipe.resultQuantity,
    );

    return CraftingResult(
      success: true,
      state: workingState,
      message: 'Chế tác thành công ${resultItem.name} x${recipe.resultQuantity}.',
    );
  }
}
