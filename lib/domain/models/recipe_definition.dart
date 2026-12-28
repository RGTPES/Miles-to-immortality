import 'package:miles_to_immortality/domain/models/item_quantity.dart';

/// Supported crafting stations in Region 1.
enum CraftStation {
  yQuan('y_quan'),
  tiemRen('tiem_ren');

  const CraftStation(this.jsonValue);
  final String jsonValue;

  static CraftStation fromJson(String value) {
    return CraftStation.values.firstWhere(
      (CraftStation e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown CraftStation: $value'),
    );
  }
}

/// Crafting recipe loaded from `assets/data/recipes.json` (0 AP cost).
class RecipeDefinition {
  const RecipeDefinition({
    required this.recipeId,
    required this.name,
    required this.station,
    required this.silverCost,
    required this.ingredients,
    required this.resultItemId,
    required this.resultQuantity,
    this.requiredTier = 1,
  });

  factory RecipeDefinition.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('ap_cost')) {
      throw const FormatException(
        'RecipeDefinition must not define ap_cost (crafting always costs 0 AP).',
      );
    }
    final rawIngredients = json['ingredients'] as List<dynamic>;
    return RecipeDefinition(
      recipeId: json['recipe_id'] as String,
      name: json['name'] as String,
      station: CraftStation.fromJson(json['station'] as String),
      requiredTier: (json['required_tier'] as num?)?.toInt() ?? 1,
      silverCost: (json['silver_cost'] as num).toInt(),
      ingredients: rawIngredients
          .map((dynamic e) => ItemQuantity.fromJson(e as Map<String, dynamic>))
          .toList(),
      resultItemId: json['result_item_id'] as String,
      resultQuantity: (json['result_quantity'] as num).toInt(),
    );
  }

  final String recipeId;
  final String name;
  final CraftStation station;
  final int requiredTier;
  final int silverCost;
  final List<ItemQuantity> ingredients;
  final String resultItemId;
  final int resultQuantity;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'recipe_id': recipeId,
      'name': name,
      'station': station.jsonValue,
      'required_tier': requiredTier,
      'silver_cost': silverCost,
      'ingredients': ingredients.map((ItemQuantity e) => e.toJson()).toList(),
      'result_item_id': resultItemId,
      'result_quantity': resultQuantity,
    };
  }
}
