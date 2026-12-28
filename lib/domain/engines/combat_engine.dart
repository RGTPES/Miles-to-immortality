import 'dart:math';

import 'package:miles_to_immortality/domain/engines/cultivation_engine.dart';
import 'package:miles_to_immortality/domain/engines/inventory_engine.dart';
import 'package:miles_to_immortality/domain/engines/loot_roller.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Acting side in a combat turn.
enum CombatActor { player, enemy }

/// Single turn entry recorded for combat UI replay/logging.
class CombatTurnLog {
  const CombatTurnLog({
    required this.turn,
    required this.actor,
    required this.damage,
    required this.isCrit,
    required this.targetRemainingHp,
  });

  final int turn;
  final CombatActor actor;
  final int damage;
  final bool isCrit;
  final int targetRemainingHp;
}

/// Final outcome of a turn-based fight (0 AP).
class CombatResult {
  const CombatResult({
    required this.enemyId,
    required this.victory,
    required this.state,
    required this.logs,
    required this.silverGained,
    required this.expGained,
    required this.droppedItems,
    required this.enemyRemainingHp,
    required this.playerActedFirst,
  });

  final String enemyId;
  final bool victory;
  final PlayerState state;
  final List<CombatTurnLog> logs;
  final int silverGained;
  final int expGained;
  final List<ItemQuantity> droppedItems;
  final int enemyRemainingHp;
  final bool playerActedFirst;
}

/// Pure-Dart turn-based combat engine per SRS v1.1 (0 AP cost).
class CombatEngine {
  const CombatEngine();

  static const double playerBaseCritRate = 0.05;
  static const CultivationEngine _cultivationEngine = CultivationEngine();
  static const InventoryEngine _inventoryEngine = InventoryEngine();

  /// Resolves a full turn-based fight against [enemy]. Higher `spd` acts first (player wins ties).
  CombatResult fight({
    required PlayerState state,
    required EnemyDefinition enemy,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
    Random? random,
  }) {
    final rng = random ?? Random();
    final playerStats = _cultivationEngine.computeDerivedStats(
      state: state,
      progression: progression,
      itemsById: itemsById,
    );

    var playerHp = max(1, min(state.currentHp, playerStats.maxHp));
    var enemyHp = enemy.stats.maxHp;
    final playerGoesFirst = playerStats.spd >= enemy.stats.spd;
    final logs = <CombatTurnLog>[];

    var turn = 1;
    const maxTurns = 500;
    while (playerHp > 0 && enemyHp > 0 && turn <= maxTurns) {
      if (playerGoesFirst) {
        enemyHp = _executeAttack(
          turn: turn,
          actor: CombatActor.player,
          atk: playerStats.atk,
          targetDef: enemy.stats.def,
          critRate: playerBaseCritRate,
          targetHp: enemyHp,
          rng: rng,
          logs: logs,
        );
        if (enemyHp <= 0) {
          break;
        }
        playerHp = _executeAttack(
          turn: turn,
          actor: CombatActor.enemy,
          atk: enemy.stats.atk,
          targetDef: playerStats.def,
          critRate: enemy.stats.critRate,
          targetHp: playerHp,
          rng: rng,
          logs: logs,
        );
      } else {
        playerHp = _executeAttack(
          turn: turn,
          actor: CombatActor.enemy,
          atk: enemy.stats.atk,
          targetDef: playerStats.def,
          critRate: enemy.stats.critRate,
          targetHp: playerHp,
          rng: rng,
          logs: logs,
        );
        if (playerHp <= 0) {
          break;
        }
        enemyHp = _executeAttack(
          turn: turn,
          actor: CombatActor.player,
          atk: playerStats.atk,
          targetDef: enemy.stats.def,
          critRate: playerBaseCritRate,
          targetHp: enemyHp,
          rng: rng,
          logs: logs,
        );
      }
      turn++;
    }

    if (enemyHp <= 0) {
      final loot = LootRoller.roll(
        sourceId: enemy.enemyId,
        lootTable: enemy.lootTable,
        pityCounters: state.pityCounters,
        random: rng,
      );

      final nextFlags = List<String>.from(state.storyFlags);
      for (final flag in enemy.onDefeatFlags) {
        if (!nextFlags.contains(flag)) {
          nextFlags.add(flag);
        }
      }

      var nextState = state.copyWith(
        currentHp: playerHp,
        silver: state.silver + enemy.silverReward,
        currentExp: state.currentExp + enemy.expReward,
        pityCounters: loot.pityCounters,
        storyFlags: nextFlags,
      );
      for (final drop in loot.droppedItems) {
        final itemDef = itemsById[drop.itemId];
        if (itemDef != null) {
          nextState = _inventoryEngine.addItem(
            state: nextState,
            item: itemDef,
            quantity: drop.quantity,
          );
        }
      }

      return CombatResult(
        enemyId: enemy.enemyId,
        victory: true,
        state: nextState,
        logs: logs,
        silverGained: enemy.silverReward,
        expGained: enemy.expReward,
        droppedItems: loot.droppedItems,
        enemyRemainingHp: 0,
        playerActedFirst: playerGoesFirst,
      );
    }

    final recoveredHp = max(1, (playerStats.maxHp * 0.3).ceil());
    return CombatResult(
      enemyId: enemy.enemyId,
      victory: false,
      state: state.copyWith(currentHp: recoveredHp),
      logs: logs,
      silverGained: 0,
      expGained: 0,
      droppedItems: const <ItemQuantity>[],
      enemyRemainingHp: max(0, enemyHp),
      playerActedFirst: playerGoesFirst,
    );
  }

  int _executeAttack({
    required int turn,
    required CombatActor actor,
    required int atk,
    required int targetDef,
    required double critRate,
    required int targetHp,
    required Random rng,
    required List<CombatTurnLog> logs,
  }) {
    final baseDamage = max(1, atk - targetDef);
    final isCrit = rng.nextDouble() < critRate;
    final damage = isCrit ? (baseDamage * 1.5).floor() : baseDamage;
    final remaining = max(0, targetHp - damage);
    logs.add(
      CombatTurnLog(
        turn: turn,
        actor: actor,
        damage: damage,
        isCrit: isCrit,
        targetRemainingHp: remaining,
      ),
    );
    return remaining;
  }
}
