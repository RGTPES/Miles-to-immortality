import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/crafting_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  const itemsById = <String, ItemDefinition>{
    'item_mat_sat_tho': ItemDefinition(
      itemId: 'item_mat_sat_tho',
      name: 'Quặng Sắt Thô',
      category: ItemCategory.material,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: null,
      sellPrice: 6,
      description: 'Quặng.',
    ),
    'item_mat_da_thu': ItemDefinition(
      itemId: 'item_mat_da_thu',
      name: 'Da Thú',
      category: ItemCategory.material,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: null,
      sellPrice: 8,
      description: 'Da.',
    ),
    'item_wpn_hac_thiet_kiem': ItemDefinition(
      itemId: 'item_wpn_hac_thiet_kiem',
      name: 'Hắc Thiết Trọng Kiếm',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.weapon,
      requirements: ItemRequirements(lv: 3, reqStr: 6, reqDex: 3),
      statsBonus: StatsBonus(atk: 4, def: 1, maxHp: 0, spd: -1),
      consumableEffect: null,
      sellPrice: 45,
      description: 'Kiếm.',
    ),
  };

  const recipe = RecipeDefinition(
    recipeId: 'recipe_wpn_hac_thiet_kiem',
    name: 'Rèn Hắc Thiết Trọng Kiếm',
    station: CraftStation.tiemRen,
    silverCost: 30,
    ingredients: <ItemQuantity>[
      ItemQuantity(itemId: 'item_mat_sat_tho', quantity: 3),
      ItemQuantity(itemId: 'item_mat_da_thu', quantity: 1),
    ],
    resultItemId: 'item_wpn_hac_thiet_kiem',
    resultQuantity: 1,
  );

  const engine = CraftingEngine();

  group('CraftingEngine', () {
    test('crafts item for 0 AP even when currentAp is 0', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentAp: 0,
        silver: 35,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_ore',
            itemId: 'item_mat_sat_tho',
            quantity: 4,
          ),
          InventoryEntry(
            instanceId: 'stack_hide',
            itemId: 'item_mat_da_thu',
            quantity: 1,
          ),
        ],
      );

      final result = engine.craft(
        state: state,
        recipe: recipe,
        itemsById: itemsById,
      );

      expect(result.success, isTrue);
      expect(result.state.currentAp, 0);
      expect(result.state.silver, 5);
      expect(
        result.state.inventory
            .where((InventoryEntry e) => e.itemId == 'item_mat_sat_tho')
            .single
            .quantity,
        1,
      );
      expect(
        result.state.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_wpn_hac_thiet_kiem',
        ),
        isTrue,
      );
    });

    test('fails cleanly without deducting partial resources when silver or ingredient is missing', () {
      final lowSilver = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        silver: 29,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_ore',
            itemId: 'item_mat_sat_tho',
            quantity: 3,
          ),
          InventoryEntry(
            instanceId: 'stack_hide',
            itemId: 'item_mat_da_thu',
            quantity: 1,
          ),
        ],
      );

      final failedSilver = engine.craft(
        state: lowSilver,
        recipe: recipe,
        itemsById: itemsById,
      );
      expect(failedSilver.success, isFalse);
      expect(failedSilver.state.silver, 29);
      expect(failedSilver.state.inventory.length, 2);

      final lowMat = lowSilver.copyWith(
        silver: 50,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_ore',
            itemId: 'item_mat_sat_tho',
            quantity: 2,
          ),
          InventoryEntry(
            instanceId: 'stack_hide',
            itemId: 'item_mat_da_thu',
            quantity: 1,
          ),
        ],
      );
      final failedMat = engine.craft(
        state: lowMat,
        recipe: recipe,
        itemsById: itemsById,
      );
      expect(failedMat.success, isFalse);
      expect(failedMat.state.silver, 50);
    });

    test('filters and validates recipes by node availableStations and maxCraftTier', () {
      const tier3Forge = RecipeDefinition(
        recipeId: 'recipe_t3_forge',
        name: 'Kiếm Bậc 3',
        station: CraftStation.tiemRen,
        requiredTier: 3,
        silverCost: 30,
        ingredients: <ItemQuantity>[
          ItemQuantity(itemId: 'item_mat_sat_tho', quantity: 1),
        ],
        resultItemId: 'item_wpn_hac_thiet_kiem',
        resultQuantity: 1,
      );
      const tier2Alch = RecipeDefinition(
        recipeId: 'recipe_t2_alch',
        name: 'Thuốc Bậc 2',
        station: CraftStation.yQuan,
        requiredTier: 2,
        silverCost: 10,
        ingredients: <ItemQuantity>[
          ItemQuantity(itemId: 'item_mat_sat_tho', quantity: 1),
        ],
        resultItemId: 'item_wpn_hac_thiet_kiem',
        resultQuantity: 1,
      );
      const village = NodeDefinition(
        nodeId: 'node_01_thanh_khe_thon',
        name: 'Làng',
        recommendedLv: 1,
        unlockApCost: 0,
        requiredFlags: <String>[],
        connectedNodes: <String>[],
        gatherActivities: <GatherActivity>[],
        secretEvents: <SecretEventDefinition>[],
        enemyIds: <String>[],
        npcIds: <String>[],
        availableStations: <CraftStation>[CraftStation.yQuan],
        maxCraftTier: 2,
        description: 'Làng.',
      );

      expect(
        engine.isRecipeAvailableAtNode(node: village, recipe: tier2Alch),
        isTrue,
      );
      expect(
        engine.isRecipeAvailableAtNode(node: village, recipe: tier3Forge),
        isFalse,
      );
      expect(
        engine.availableRecipesForNode(
          node: village,
          station: CraftStation.yQuan,
          allRecipes: const <RecipeDefinition>[tier2Alch, tier3Forge],
        ),
        const <RecipeDefinition>[tier2Alch],
      );
      expect(
        engine.availableRecipesForNode(
          node: village,
          station: CraftStation.tiemRen,
          allRecipes: const <RecipeDefinition>[tier2Alch, tier3Forge],
        ),
        isEmpty,
      );

      final state = PlayerState.initial(initialDate: '2026-12-28').copyWith(
        silver: 50,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'ore',
            itemId: 'item_mat_sat_tho',
            quantity: 2,
          ),
        ],
      );
      final rejected = engine.craftAtNode(
        state: state,
        node: village,
        recipe: tier3Forge,
        itemsById: itemsById,
      );
      expect(rejected.success, isFalse);
      expect(rejected.state.silver, 50);
    });
  });
}
