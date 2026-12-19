import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/cultivation_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

StatsProgressionConfig _buildProgression() {
  return const StatsProgressionConfig(
    stepRewards: StepRewardsConfig(
      milestone1000Exp: 30,
      milestone2000Exp: 50,
      secludedCultivationExpPerAp: 25,
    ),
    levels: <LevelProgression>[
      LevelProgression(
        lv: 1,
        realmName: 'Phàm Nhân',
        requiredExp: 0,
        requiredItems: <ItemQuantity>[],
        baseStats: BaseStats(str: 2, dex: 2, con: 2, spi: 0),
        freeStatPoints: 0,
      ),
      LevelProgression(
        lv: 2,
        realmName: 'Phàm Thể - Luyện Bì',
        requiredExp: 150,
        requiredItems: <ItemQuantity>[
          ItemQuantity(itemId: 'item_med_thang_duoc_luyen_bi', quantity: 1),
        ],
        baseStats: BaseStats(str: 3, dex: 3, con: 4, spi: 0),
        freeStatPoints: 1,
      ),
      LevelProgression(
        lv: 8,
        realmName: 'Đại Tông Sư',
        requiredExp: 640,
        requiredItems: <ItemQuantity>[],
        baseStats: BaseStats(str: 18, dex: 17, con: 19, spi: 0),
        freeStatPoints: 2,
      ),
      LevelProgression(
        lv: 9,
        realmName: 'Khai Linh Tầng 1',
        requiredExp: 300,
        requiredItems: <ItemQuantity>[
          ItemQuantity(itemId: 'item_quest_co_ngoc_dan_linh', quantity: 1),
        ],
        baseStats: BaseStats(str: 15, dex: 15, con: 16, spi: 5),
        freeStatPoints: 2,
      ),
    ],
  );
}

Map<String, ItemDefinition> _buildItems() {
  return const <String, ItemDefinition>{
    'item_wpn_hac_thiet_kiem': ItemDefinition(
      itemId: 'item_wpn_hac_thiet_kiem',
      name: 'Hắc Thiết Trọng Kiếm',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.weapon,
      requirements: ItemRequirements(lv: 1, reqStr: 2, reqDex: 2),
      statsBonus: StatsBonus(atk: 4, def: 1, maxHp: 0, spd: -1),
      consumableEffect: null,
      sellPrice: 45,
      description: 'Kiếm nặng.',
    ),
    'item_arm_ho_tam_giap': ItemDefinition(
      itemId: 'item_arm_ho_tam_giap',
      name: 'Đại Tông Sư Chiến Giáp',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.armor,
      requirements: ItemRequirements(lv: 8, reqStr: 18, reqDex: 17),
      statsBonus: StatsBonus(atk: 0, def: 6, maxHp: 20, spd: 0),
      consumableEffect: null,
      sellPrice: 120,
      description: 'Giáp nặng đỉnh phong.',
    ),
  };
}

void main() {
  final progression = _buildProgression();
  final itemsById = _buildItems();
  const engine = CultivationEngine();

  group('CultivationEngine', () {
    test('computes derived stats using exact integer formulas and equipment bonuses', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        bonusStr: 2,
        bonusDex: 1,
        bonusCon: 1, // con = 2 + 1 = 3 => con ~/ 2 = 1
        equippedItems: const <EquipSlot, String?>{
          EquipSlot.weapon: 'item_wpn_hac_thiet_kiem',
          EquipSlot.armor: null,
          EquipSlot.accessory: null,
        },
      );

      final stats = engine.computeDerivedStats(
        state: state,
        progression: progression,
        itemsById: itemsById,
      );

      expect(stats.str, 4);
      expect(stats.dex, 3);
      expect(stats.con, 3);
      expect(stats.spi, 0);
      expect(stats.maxHp, 10 + 3 * 5); // 25
      expect(stats.atk, 4 + 4); // 8
      expect(stats.def, 1 + 1); // 2
      expect(stats.spd, 3 - 1); // 2
    });

    test('allocates free stat points to str, dex, con and rejects spi or insufficient points', () {
      final state = PlayerState.initial(initialDate: '2026-12-17')
          .copyWith(unspentStatPoints: 1);

      final failedSpi = engine.allocateStatPoint(
        state: state,
        attribute: AllocatableAttribute.spi,
      );
      expect(failedSpi.success, isFalse);

      final ok = engine.allocateStatPoint(
        state: state,
        attribute: AllocatableAttribute.str,
      );
      expect(ok.success, isTrue);
      expect(ok.state.bonusStr, 1);
      expect(ok.state.unspentStatPoints, 0);

      final failedEmpty = engine.allocateStatPoint(
        state: ok.state,
        attribute: AllocatableAttribute.con,
      );
      expect(failedEmpty.success, isFalse);
    });

    test('secluded cultivation spends 1..5 AP and grants configured exp', () {
      final state = PlayerState.initial(initialDate: '2026-12-17')
          .copyWith(currentAp: 4);

      expect(
        engine
            .secludedCultivation(
              state: state,
              apToSpend: 0,
              progression: progression,
            )
            .success,
        isFalse,
      );
      expect(
        engine
            .secludedCultivation(
              state: state,
              apToSpend: 6,
              progression: progression,
            )
            .success,
        isFalse,
      );
      expect(
        engine
            .secludedCultivation(
              state: state,
              apToSpend: 5,
              progression: progression,
            )
            .success,
        isFalse,
      );

      final ok = engine.secludedCultivation(
        state: state,
        apToSpend: 3,
        progression: progression,
      );
      expect(ok.success, isTrue);
      expect(ok.state.currentAp, 1);
      expect(ok.state.currentExp, 75);
    });

    test('breakthrough succeeds deterministically when exp and items are met, unlocking spi=5 at Lv 9', () {
      final readyLv1 = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentExp: 170,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'mat_1',
            itemId: 'item_med_thang_duoc_luyen_bi',
            quantity: 1,
          ),
        ],
      );

      final notEnoughExp = engine.attemptBreakthrough(
        state: readyLv1.copyWith(currentExp: 149),
        progression: progression,
        itemsById: itemsById,
      );
      expect(notEnoughExp.success, isFalse);

      final notEnoughItems = engine.attemptBreakthrough(
        state: readyLv1.copyWith(inventory: const <InventoryEntry>[]),
        progression: progression,
        itemsById: itemsById,
      );
      expect(notEnoughItems.success, isFalse);

      final lv2 = engine.attemptBreakthrough(
        state: readyLv1,
        progression: progression,
        itemsById: itemsById,
      );
      expect(lv2.success, isTrue);
      expect(lv2.state.lv, 2);
      expect(lv2.state.currentExp, 20);
      expect(lv2.state.unspentStatPoints, 1);
      expect(lv2.state.inventory, isEmpty);
      expect(lv2.state.currentHp, 30); // 10 + 4*5

      final readyLv8 = lv2.state.copyWith(
        lv: 8,
        currentExp: 300,
        equippedItems: const <EquipSlot, String?>{
          EquipSlot.weapon: null,
          EquipSlot.armor: 'item_arm_ho_tam_giap',
          EquipSlot.accessory: null,
        },
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'quest_1',
            itemId: 'item_quest_co_ngoc_dan_linh',
            quantity: 1,
          ),
        ],
      );
      final lv9 = engine.attemptBreakthrough(
        state: readyLv8,
        progression: progression,
        itemsById: itemsById,
      );
      expect(lv9.success, isTrue);
      expect(lv9.state.lv, 9);
      expect(lv9.state.equippedItems[EquipSlot.armor], isNull);
      expect(
        lv9.state.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_arm_ho_tam_giap',
        ),
        isTrue,
      );
      final lv9Stats = engine.computeDerivedStats(
        state: lv9.state,
        progression: progression,
        itemsById: itemsById,
      );
      expect(lv9Stats.spi, 5);
      expect(lv9Stats.maxHp, 10 + 16 * 5);
      expect(lv9.state.currentHp, 90);
    });

    test('previewSecludedExp returns configured EXP for 1..5 AP and 0 otherwise', () {
      expect(
        engine.previewSecludedExp(apToSpend: 0, progression: progression),
        0,
      );
      expect(
        engine.previewSecludedExp(apToSpend: 6, progression: progression),
        0,
      );
      expect(
        engine.previewSecludedExp(apToSpend: 3, progression: progression),
        75,
      );
    });
  });
}
