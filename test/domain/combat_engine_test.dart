import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/combat_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

class _FixedRandom implements Random {
  _FixedRandom(this._doubles);

  final List<double> _doubles;
  int _dIndex = 0;

  @override
  bool nextBool() => nextDouble() < 0.5;

  @override
  double nextDouble() {
    if (_doubles.isEmpty) {
      return 0.99;
    }
    final value = _doubles[_dIndex % _doubles.length];
    _dIndex++;
    return value;
  }

  @override
  int nextInt(int max) => 0;
}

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
    ],
  );
}

Map<String, ItemDefinition> _buildItems() {
  return const <String, ItemDefinition>{
    'item_mat_mat_ran': ItemDefinition(
      itemId: 'item_mat_mat_ran',
      name: 'Mật Rắn',
      category: ItemCategory.material,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: null,
      sellPrice: 8,
      description: 'Mật rắn.',
    ),
    'item_wpn_dao_san_cu': ItemDefinition(
      itemId: 'item_wpn_dao_san_cu',
      name: 'Dao Săn Cũ',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.weapon,
      requirements: ItemRequirements(lv: 1, reqStr: 2, reqDex: 2),
      statsBonus: StatsBonus(atk: 2, def: 0, maxHp: 0, spd: 0),
      consumableEffect: null,
      sellPrice: 8,
      description: 'Dao.',
    ),
  };
}

void main() {
  final progression = _buildProgression();
  final itemsById = _buildItems();

  group('CombatEngine', () {
    test('lets player act first on equal spd, enforces min 1 damage, and floors 1.5x crit', () {
      const engine = CombatEngine();
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        bonusStr: 1, // atk = 3
        currentHp: 20,
        currentAp: 4,
      );
      // Enemy has equal spd=2, def=5 (so player atk 3 - 5 => min 1 dmg), hp=1.
      const weakHpTank = EnemyDefinition(
        enemyId: 'enemy_test_tank',
        name: 'Bù Nhìn Sắt',
        lv: 1,
        isBoss: false,
        stats: EnemyStats(maxHp: 1, atk: 99, def: 5, spd: 2, critRate: 0.0),
        silverReward: 5,
        expReward: 10,
        lootTable: <LootDropEntry>[],
      );

      final winEqualSpd = engine.fight(
        state: state,
        enemy: weakHpTank,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.99]),
      );

      expect(winEqualSpd.victory, isTrue);
      expect(winEqualSpd.logs.first.actor, CombatActor.player);
      expect(winEqualSpd.logs.first.damage, 1);
      expect(winEqualSpd.state.currentHp, 20);
      expect(winEqualSpd.state.currentAp, 4);
      expect(winEqualSpd.state.silver, 5);
      expect(winEqualSpd.state.currentExp, 10);

      // Player crit 1.5x floor test: player atk=3, enemy def=0 => base 3 => floor(3*1.5)=4
      const critTarget = EnemyDefinition(
        enemyId: 'enemy_crit_target',
        name: 'Mộc Nhân',
        lv: 1,
        isBoss: false,
        stats: EnemyStats(maxHp: 4, atk: 1, def: 0, spd: 1, critRate: 0.0),
        silverReward: 2,
        expReward: 3,
        lootTable: <LootDropEntry>[],
      );
      final playerCritWin = engine.fight(
        state: state,
        enemy: critTarget,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.0]),
      );
      expect(playerCritWin.victory, isTrue);
      expect(playerCritWin.logs.first.actor, CombatActor.player);
      expect(playerCritWin.logs.first.isCrit, isTrue);
      expect(playerCritWin.logs.first.damage, 4);

      // Enemy crit 1.5x floor test: enemy atk=5, player def=1 => base 4 => crit 6; or atk=4, def=1 => base 3 => floor(3*1.5)=4
      const critEnemy = EnemyDefinition(
        enemyId: 'enemy_crit',
        name: 'Hổ Con',
        lv: 1,
        isBoss: false,
        stats: EnemyStats(maxHp: 100, atk: 4, def: 0, spd: 10, critRate: 1.0),
        silverReward: 1,
        expReward: 1,
        lootTable: <LootDropEntry>[],
      );
      final critLoss = engine.fight(
        state: state, // def = 1, maxHp = 20
        enemy: critEnemy,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.0]),
      );
      expect(critLoss.logs.first.actor, CombatActor.enemy);
      expect(critLoss.logs.first.isCrit, isTrue);
      expect(critLoss.logs.first.damage, 4); // floor((4 - 1) * 1.5) = 4
    });

    test('guarantees loot drop via pity_counters and resets counter when dropped', () {
      const engine = CombatEngine();
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        equippedItems: const <EquipSlot, String?>{
          EquipSlot.weapon: 'item_wpn_dao_san_cu', // atk = 4
          EquipSlot.armor: null,
          EquipSlot.accessory: null,
        },
        pityCounters: const <String, int>{
          'enemy_ran_luc_suoi:item_mat_mat_ran': 3,
        },
      );
      const enemy = EnemyDefinition(
        enemyId: 'enemy_ran_luc_suoi',
        name: 'Rắn Lục',
        lv: 1,
        isBoss: false,
        stats: EnemyStats(maxHp: 4, atk: 1, def: 0, spd: 1, critRate: 0.0),
        silverReward: 8,
        expReward: 12,
        lootTable: <LootDropEntry>[
          LootDropEntry(
            itemId: 'item_mat_mat_ran',
            dropRate: 0.1,
            minQty: 1,
            maxQty: 1,
            pityLimit: 4,
          ),
        ],
      );

      // Random always returns 0.99 (> 0.1), yet pity was 3 => 4th attempt hits pity_limit=4!
      final result = engine.fight(
        state: state,
        enemy: enemy,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.99]),
      );

      expect(result.victory, isTrue);
      expect(result.droppedItems.single.itemId, 'item_mat_mat_ran');
      expect(
        result.state.pityCounters['enemy_ran_luc_suoi:item_mat_mat_ran'],
        0,
      );
    });

    test('recovers ceil(30% max_hp) and preserves silver/inventory/ap on defeat', () {
      const engine = CombatEngine();
      // con = 2 + 1 = 3 => max_hp = 25 => ceil(25 * 0.3) = ceil(7.5) = 8
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        bonusCon: 1,
        currentHp: 25,
        silver: 50,
        currentAp: 3,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_mat',
            itemId: 'item_mat_mat_ran',
            quantity: 2,
          ),
        ],
      );
      const boss = EnemyDefinition(
        enemyId: 'enemy_boss',
        name: 'Sơn Tặc Đầu Lĩnh',
        lv: 5,
        isBoss: true,
        stats: EnemyStats(maxHp: 200, atk: 30, def: 20, spd: 10, critRate: 0.0),
        silverReward: 100,
        expReward: 100,
        lootTable: <LootDropEntry>[],
      );

      final defeat = engine.fight(
        state: state,
        enemy: boss,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.99]),
      );

      expect(defeat.victory, isFalse);
      expect(defeat.enemyId, 'enemy_boss');
      expect(defeat.enemyRemainingHp, 200);
      expect(defeat.playerActedFirst, isFalse);
      expect(defeat.state.currentHp, 8);
      expect(defeat.state.silver, 50);
      expect(defeat.state.currentAp, 3);
      expect(defeat.state.inventory.length, 1);
      expect(defeat.state.inventory.single.quantity, 2);
    });

    test('populates enemyId, enemyRemainingHp, and playerActedFirst on victory', () {
      const engine = CombatEngine();
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        bonusStr: 1, // atk = 3, spd = 2
      );
      const enemy = EnemyDefinition(
        enemyId: 'enemy_fast_weak',
        name: 'Rắn Nhỏ',
        lv: 1,
        isBoss: false,
        stats: EnemyStats(maxHp: 3, atk: 1, def: 0, spd: 2, critRate: 0.0),
        silverReward: 5,
        expReward: 5,
        lootTable: <LootDropEntry>[],
      );

      final result = engine.fight(
        state: state,
        enemy: enemy,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.99]),
      );

      expect(result.victory, isTrue);
      expect(result.enemyId, 'enemy_fast_weak');
      expect(result.enemyRemainingHp, 0);
      expect(result.playerActedFirst, isTrue);
    });

    test('adds enemy.onDefeatFlags only on victory, never on defeat', () {
      const engine = CombatEngine();
      final state = PlayerState.initial(initialDate: '2026-12-28');
      const weakBoss = EnemyDefinition(
        enemyId: 'enemy_flag_boss',
        name: 'Trại Chủ',
        lv: 1,
        isBoss: true,
        stats: EnemyStats(maxHp: 2, atk: 1, def: 0, spd: 1, critRate: 0.0),
        silverReward: 10,
        expReward: 10,
        lootTable: <LootDropEntry>[],
        onDefeatFlags: <String>['flag_boss_down'],
      );
      const strongBoss = EnemyDefinition(
        enemyId: 'enemy_flag_boss_strong',
        name: 'Trại Chủ Mạnh',
        lv: 5,
        isBoss: true,
        stats: EnemyStats(maxHp: 200, atk: 30, def: 20, spd: 10, critRate: 0.0),
        silverReward: 10,
        expReward: 10,
        lootTable: <LootDropEntry>[],
        onDefeatFlags: <String>['flag_boss_down'],
      );

      final win = engine.fight(
        state: state,
        enemy: weakBoss,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.99]),
      );
      expect(win.victory, isTrue);
      expect(win.state.storyFlags, contains('flag_boss_down'));

      final loss = engine.fight(
        state: state,
        enemy: strongBoss,
        progression: progression,
        itemsById: itemsById,
        random: _FixedRandom(const <double>[0.99]),
      );
      expect(loss.victory, isFalse);
      expect(loss.state.storyFlags, isNot(contains('flag_boss_down')));
    });
  });
}
