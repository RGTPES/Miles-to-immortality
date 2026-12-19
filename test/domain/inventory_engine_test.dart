import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/inventory_engine.dart';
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
        lv: 3,
        realmName: 'Phàm Thể - Luyện Nhục',
        requiredExp: 220,
        requiredItems: <ItemQuantity>[],
        baseStats: BaseStats(str: 5, dex: 4, con: 5, spi: 0),
        freeStatPoints: 1,
      ),
    ],
  );
}

Map<String, ItemDefinition> _buildItems() {
  return const <String, ItemDefinition>{
    'item_mat_sat_tho': ItemDefinition(
      itemId: 'item_mat_sat_tho',
      name: 'Quặng Sắt Thô',
      category: ItemCategory.material,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: null,
      sellPrice: 6,
      description: 'Quặng sắt.',
    ),
    'item_med_thang_duoc': ItemDefinition(
      itemId: 'item_med_thang_duoc',
      name: 'Thang Dược',
      category: ItemCategory.consumable,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: ConsumableEffect(
        healHp: 10,
        grantExp: 20,
        grantStatPoints: 1,
      ),
      sellPrice: 15,
      description: 'Thuốc.',
    ),
    'item_quest_lenh_bai': ItemDefinition(
      itemId: 'item_quest_lenh_bai',
      name: 'Lệnh Bài Cũ',
      category: ItemCategory.questItem,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: null,
      sellPrice: 0,
      description: 'Vật phẩm nhiệm vụ.',
    ),
    'item_wpn_dao_san_cu': ItemDefinition(
      itemId: 'item_wpn_dao_san_cu',
      name: 'Dao Săn Cũ',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.weapon,
      requirements: ItemRequirements(lv: 1, reqStr: 2, reqDex: 2),
      statsBonus: StatsBonus(atk: 1, def: 0, maxHp: 0, spd: 0),
      consumableEffect: null,
      sellPrice: 8,
      description: 'Dao cũ.',
    ),
    'item_wpn_hac_thiet_kiem': ItemDefinition(
      itemId: 'item_wpn_hac_thiet_kiem',
      name: 'Hắc Thiết Trọng Kiếm',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.weapon,
      requirements: ItemRequirements(lv: 3, reqStr: 6, reqDex: 5),
      statsBonus: StatsBonus(atk: 4, def: 1, maxHp: 0, spd: -1),
      consumableEffect: null,
      sellPrice: 45,
      description: 'Kiếm nặng.',
    ),
    'item_acc_ngoc_boi': ItemDefinition(
      itemId: 'item_acc_ngoc_boi',
      name: 'Bội Ngọc Dưỡng Khí',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.accessory,
      requirements: ItemRequirements(lv: 1, reqStr: 2, reqDex: 2),
      statsBonus: StatsBonus(atk: 0, def: 0, maxHp: 10, spd: 1),
      consumableEffect: null,
      sellPrice: 20,
      description: 'Tăng 10 sinh lực.',
    ),
  };
}

void main() {
  final progression = _buildProgression();
  final itemsById = _buildItems();
  const engine = InventoryEngine();

  group('InventoryEngine', () {
    test('stacks material and consumable items while keeping equipment instances separate', () {
      var state = PlayerState.initial(initialDate: '2026-12-17');

      state = engine.addItem(
        state: state,
        item: itemsById['item_mat_sat_tho']!,
        quantity: 2,
      );
      state = engine.addItem(
        state: state,
        item: itemsById['item_mat_sat_tho']!,
        quantity: 3,
      );
      state = engine.addItem(
        state: state,
        item: itemsById['item_wpn_dao_san_cu']!,
        quantity: 2,
      );

      final oreEntries = state.inventory
          .where((InventoryEntry e) => e.itemId == 'item_mat_sat_tho')
          .toList();
      expect(oreEntries.length, 1);
      expect(oreEntries.single.quantity, 5);

      final weaponEntries = state.inventory
          .where((InventoryEntry e) => e.itemId == 'item_wpn_dao_san_cu')
          .toList();
      expect(weaponEntries.length, 2);
      expect(weaponEntries[0].instanceId, isNot(weaponEntries[1].instanceId));
    });

    test('uses consumable out of combat clamping HP to maxHp and granting exp/stat points', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentHp: 15,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_item_med_thang_duoc',
            itemId: 'item_med_thang_duoc',
            quantity: 1,
          ),
        ],
      );

      final result = engine.useConsumable(
        state: state,
        instanceId: 'stack_item_med_thang_duoc',
        progression: progression,
        itemsById: itemsById,
      );

      expect(result.success, isTrue);
      expect(result.state.currentHp, 20); // maxHp = 20
      expect(result.state.currentExp, 20);
      expect(result.state.unspentStatPoints, 1);
      expect(result.state.inventory, isEmpty);
    });

    test('prevents selling quest_item and credits silver for normal items', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_quest',
            itemId: 'item_quest_lenh_bai',
            quantity: 1,
          ),
          InventoryEntry(
            instanceId: 'stack_ore',
            itemId: 'item_mat_sat_tho',
            quantity: 3,
          ),
        ],
      );

      final blocked = engine.sellItem(
        state: state,
        instanceId: 'stack_quest',
        quantity: 1,
        itemsById: itemsById,
      );
      expect(blocked.success, isFalse);

      final sold = engine.sellItem(
        state: state,
        instanceId: 'stack_ore',
        quantity: 2,
        itemsById: itemsById,
      );
      expect(sold.success, isTrue);
      expect(sold.state.silver, 12);
      expect(sold.state.inventory.last.quantity, 1);
    });

    test('enforces lv/str/dex requirements when equipping and returns replaced item to inventory', () {
      final lowLevel = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'eq_1',
            itemId: 'item_wpn_dao_san_cu',
            quantity: 1,
          ),
          InventoryEntry(
            instanceId: 'eq_2',
            itemId: 'item_wpn_hac_thiet_kiem',
            quantity: 1,
          ),
        ],
      );

      final failedEquip = engine.equipItem(
        state: lowLevel,
        instanceId: 'eq_2',
        progression: progression,
        itemsById: itemsById,
      );
      expect(failedEquip.success, isFalse);

      final equippedFirst = engine.equipItem(
        state: lowLevel,
        instanceId: 'eq_1',
        progression: progression,
        itemsById: itemsById,
      );
      expect(equippedFirst.success, isTrue);
      expect(
        equippedFirst.state.equippedItems[EquipSlot.weapon],
        'item_wpn_dao_san_cu',
      );
      expect(equippedFirst.state.inventory.length, 1);

      final readyLv3 = equippedFirst.state.copyWith(
        lv: 3,
        bonusStr: 1,
        bonusDex: 1,
      );
      final swapped = engine.equipItem(
        state: readyLv3,
        instanceId: 'eq_2',
        progression: progression,
        itemsById: itemsById,
      );
      expect(swapped.success, isTrue);
      expect(
        swapped.state.equippedItems[EquipSlot.weapon],
        'item_wpn_hac_thiet_kiem',
      );
      expect(
        swapped.state.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_wpn_dao_san_cu',
        ),
        isTrue,
      );
    });

    test('enforces separate req_str and req_dex checks when lv is met, and clamps currentHp on unequip', () {
      final lv3MissingStr = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        lv: 3, // base str=5, dex=4
        bonusStr: 0,
        bonusDex: 1, // dex=5 ok, str=5 < reqStr 6
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'eq_heavy',
            itemId: 'item_wpn_hac_thiet_kiem',
            quantity: 1,
          ),
        ],
      );
      expect(
        engine
            .equipItem(
              state: lv3MissingStr,
              instanceId: 'eq_heavy',
              progression: progression,
              itemsById: itemsById,
            )
            .success,
        isFalse,
      );

      final lv3MissingDex = lv3MissingStr.copyWith(
        bonusStr: 1, // str=6 ok
        bonusDex: 0, // dex=4 < reqDex 5
      );
      expect(
        engine
            .equipItem(
              state: lv3MissingDex,
              instanceId: 'eq_heavy',
              progression: progression,
              itemsById: itemsById,
            )
            .success,
        isFalse,
      );

      // Unequipping item with maxHp bonus clamps currentHp to new maxHp
      final withHpAccessory = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentHp: 30, // base maxHp 20 + accessory 10
        equippedItems: const <EquipSlot, String?>{
          EquipSlot.weapon: null,
          EquipSlot.armor: null,
          EquipSlot.accessory: 'item_acc_ngoc_boi',
        },
      );
      final unequipped = engine.unequipItem(
        state: withHpAccessory,
        slot: EquipSlot.accessory,
        progression: progression,
        itemsById: itemsById,
      );
      expect(unequipped.success, isTrue);
      expect(unequipped.state.equippedItems[EquipSlot.accessory], isNull);
      expect(unequipped.state.currentHp, 20);
      expect(
        unequipped.state.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_acc_ngoc_boi',
        ),
        isTrue,
      );
    });

    test('evaluates canEquipItem accurately across category, lv, str, and dex', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(lv: 3);
      const okStats = DerivedStats(
        str: 6,
        dex: 5,
        con: 5,
        spi: 0,
        maxHp: 35,
        atk: 6,
        def: 2,
        spd: 5,
      );
      const lowStrStats = DerivedStats(
        str: 5,
        dex: 5,
        con: 5,
        spi: 0,
        maxHp: 35,
        atk: 5,
        def: 2,
        spd: 5,
      );

      expect(
        engine.canEquipItem(
          state: state,
          item: itemsById['item_mat_sat_tho']!,
          derivedStats: okStats,
        ),
        isFalse,
      );
      expect(
        engine.canEquipItem(
          state: state,
          item: itemsById['item_wpn_hac_thiet_kiem']!,
          derivedStats: lowStrStats,
        ),
        isFalse,
      );
      expect(
        engine.canEquipItem(
          state: state.copyWith(lv: 2),
          item: itemsById['item_wpn_hac_thiet_kiem']!,
          derivedStats: okStats,
        ),
        isFalse,
      );
      expect(
        engine.canEquipItem(
          state: state,
          item: itemsById['item_wpn_hac_thiet_kiem']!,
          derivedStats: okStats,
        ),
        isTrue,
      );
    });
  });
}
