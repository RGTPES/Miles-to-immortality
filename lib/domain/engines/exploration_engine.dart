import 'dart:math';

import 'package:miles_to_immortality/domain/engines/cultivation_engine.dart';
import 'package:miles_to_immortality/domain/engines/hex_grid_utils.dart';
import 'package:miles_to_immortality/domain/engines/hex_pathfinder.dart';
import 'package:miles_to_immortality/domain/engines/inventory_engine.dart';
import 'package:miles_to_immortality/domain/engines/loot_roller.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Result of unlocking, travelling, or gathering at a node.
class ExplorationResult {
  const ExplorationResult({
    required this.success,
    required this.state,
    required this.message,
    this.droppedItems = const <ItemQuantity>[],
    this.skillExpGained = 0,
    this.skillLeveledUp = false,
    this.newSkillLv = 0,
  });

  final bool success;
  final PlayerState state;
  final String message;
  final List<ItemQuantity> droppedItems;
  final int skillExpGained;
  final bool skillLeveledUp;
  final int newSkillLv;
}

/// Result of resolving a secret event choice.
class SecretEventResult {
  const SecretEventResult({
    required this.success,
    required this.state,
    required this.message,
    this.outcomeText = '',
    this.grantedItems = const <ItemQuantity>[],
  });

  final bool success;
  final PlayerState state;
  final String message;
  final String outcomeText;
  final List<ItemQuantity> grantedItems;
}

/// Result of rolling random encounter opportunities after gather or combat.
class EncounterRollResult {
  const EncounterRollResult({
    required this.state,
    this.triggeredEvent,
  });

  final PlayerState state;
  final SecretEventDefinition? triggeredEvent;
}

/// Reason why a locked map node cannot currently be unlocked.
enum NodeLockReason {
  notAdjacent,
  missingStoryFlags,
  insufficientAp,
}

/// Pure-Dart engine managing the hex world map, Step Bank movement, gathering (1 AP), and secret events (2-3 AP).
class ExplorationEngine {
  const ExplorationEngine();

  static const CultivationEngine _cultivationEngine = CultivationEngine();
  static const InventoryEngine _inventoryEngine = InventoryEngine();

  /// Ensures [state] has a valid hex position and initial revealed fog set on [worldMap].
  ///
  /// For migrated v1.2 saves with multiple unlocked/cleared zones (or `currentNodeId`
  /// beyond `node_01`), reveals every tile inside those unlocked/cleared zones so A*
  /// backtracking works seamlessly. For brand-new Lv 1 saves, reveals radius 2 around spawn.
  PlayerState ensureInitializedOnWorldMap({
    required PlayerState state,
    required WorldMapDefinition worldMap,
  }) {
    if (worldMap.tiles.isEmpty) {
      return state;
    }
    if (state.revealedTiles.isNotEmpty &&
        worldMap.tilesByKey.containsKey(state.playerHex.key)) {
      return state;
    }

    final zone = worldMap.zonesById[state.currentNodeId] ?? worldMap.zones.first;
    final revealed = <String>{};

    final isLegacyMigration = state.currentNodeId != region1NodeIds.first ||
        state.nodeStates.entries.any(
          (MapEntry<String, NodeStatus> entry) =>
              entry.key != region1NodeIds.first &&
              entry.value != NodeStatus.locked,
        );

    if (isLegacyMigration) {
      for (final entry in state.nodeStates.entries) {
        if (entry.value == NodeStatus.locked) {
          continue;
        }
        final zoneTiles = worldMap.tilesByZoneId[entry.key];
        if (zoneTiles == null) {
          continue;
        }
        for (final tile in zoneTiles) {
          revealed.add(tile.key);
        }
      }
    }

    revealed.addAll(
      HexGridUtils.computeRevealedFrom(
        origin: zone.spawn,
        worldMap: worldMap,
        storyFlags: state.storyFlags,
      ),
    );

    final sortedRevealed = revealed.toList()..sort();
    return state.copyWith(
      playerHexQ: zone.spawnQ,
      playerHexR: zone.spawnR,
      revealedTiles: sortedRevealed,
    );
  }

  /// Moves the player sequentially along [path], deducting `stepBank` (`150` unrevealed / `25` revealed)
  /// with restricted BFS fog-of-war expansion at every newly entered tile.
  ExplorationResult moveAlongPath({
    required PlayerState state,
    required List<HexCoord> path,
    required WorldMapDefinition worldMap,
  }) {
    if (path.isEmpty) {
      return ExplorationResult(
        success: true,
        state: state,
        message: 'Đã ở vị trí đích.',
      );
    }

    final simRevealed = Set<String>.from(state.revealedTiles);
    var cursor = state.playerHex;
    var totalCost = 0;

    final nextNodeStates = Map<String, NodeStatus>.from(state.nodeStates);
    var lastZoneId = state.currentNodeId;

    for (final step in path) {
      if (HexGridUtils.distance(cursor, step) != 1) {
        return ExplorationResult(
          success: false,
          state: state,
          message: 'Lộ trình di chuyển không liên tiếp.',
        );
      }
      final tile = worldMap.tilesByKey[step.key];
      if (tile == null || !tile.walkable) {
        return ExplorationResult(
          success: false,
          state: state,
          message: 'Không thể đi vào địa hình này.',
        );
      }
      if (HexGridUtils.isGateLocked(tile, state.storyFlags)) {
        return ExplorationResult(
          success: false,
          state: state,
          message: 'Lối đi đang bị phong tỏa bởi điều kiện cốt truyện.',
        );
      }

      if (simRevealed.contains(step.key)) {
        totalCost += HexPathfinder.revealedStepCost;
      } else {
        totalCost += HexPathfinder.unrevealedStepCost;
        simRevealed.addAll(
          HexGridUtils.computeRevealedFrom(
            origin: step,
            worldMap: worldMap,
            storyFlags: state.storyFlags,
          ),
        );
      }

      cursor = step;
      lastZoneId = tile.zoneId;
      final zoneStatus = nextNodeStates[tile.zoneId] ?? NodeStatus.locked;
      if (zoneStatus == NodeStatus.locked) {
        nextNodeStates[tile.zoneId] = NodeStatus.unlocked;
      }
    }

    if (state.stepBank < totalCost) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Không đủ bước chân (cần $totalCost, hiện có ${state.stepBank}).',
      );
    }

    final nextChargesUsed = Map<String, int>.from(state.gatherChargesUsed);
    final nextRespawnSteps = Map<String, int>.from(state.gatherRespawnSteps);
    if (totalCost > 0 && nextRespawnSteps.isNotEmpty) {
      final readyIds = <String>[];
      for (final entry in nextRespawnSteps.entries) {
        final left = entry.value - totalCost;
        if (left <= 0) {
          readyIds.add(entry.key);
        } else {
          nextRespawnSteps[entry.key] = left;
        }
      }
      for (final id in readyIds) {
        nextRespawnSteps.remove(id);
        nextChargesUsed.remove(id);
      }
    }

    final sortedRevealed = simRevealed.toList()..sort();
    final destinationZoneName = worldMap.zonesById[lastZoneId]?.name ?? lastZoneId;
    return ExplorationResult(
      success: true,
      state: state.copyWith(
        stepBank: state.stepBank - totalCost,
        playerHexQ: cursor.q,
        playerHexR: cursor.r,
        revealedTiles: sortedRevealed,
        currentNodeId: lastZoneId,
        nodeStates: nextNodeStates,
        gatherChargesUsed: nextChargesUsed,
        gatherRespawnSteps: nextRespawnSteps,
      ),
      message: 'Đã di chuyển tới $destinationZoneName (-$totalCost bước).',
    );
  }

  /// True when [poi] is a fishing spot on water interacted from an adjacent walkable land tile (`hexDistance == 1`).
  static bool requiresAdjacentInteraction({
    required MapPoi poi,
    required WorldMapDefinition worldMap,
  }) {
    if (poi.isAdjacentWaterInteraction) {
      return true;
    }
    return poi.type == MapPoiType.gather &&
        worldMap.tilesByKey[poi.tileKey]?.terrain == HexTerrain.water;
  }

  /// Returns true when [state.playerHex] is in interaction range of [poi]:
  /// - `hexDistance == 1` on a walkable non-water tile for fishing spots (`gather_fish_*` / water gather).
  /// - `hexDistance == 0` for all other POIs.
  bool isWithinInteractionRange({
    required PlayerState state,
    required MapPoi poi,
    required WorldMapDefinition worldMap,
  }) {
    if (worldMap.tiles.isEmpty) {
      return true;
    }
    if (requiresAdjacentInteraction(poi: poi, worldMap: worldMap)) {
      final playerTile = worldMap.tilesByKey[state.playerHex.key];
      return playerTile != null &&
          playerTile.walkable &&
          playerTile.terrain != HexTerrain.water &&
          HexGridUtils.distance(state.playerHex, poi.coord) == 1;
    }
    return HexGridUtils.distance(state.playerHex, poi.coord) == 0;
  }

  /// Rests at a zone's Rest House / Inn (`0 AP`), paying [silverCost] to restore full `maxHp`.
  ExplorationResult restAtInn({
    required PlayerState state,
    required int silverCost,
    required DerivedStats derived,
  }) {
    if (state.currentHp >= derived.maxHp) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Sinh Lực đã đầy, không cần nghỉ ngơi.',
      );
    }
    if (silverCost < 0 || state.silver < silverCost) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Không đủ Bạc để nghỉ ngơi (cần $silverCost Bạc).',
      );
    }
    return ExplorationResult(
      success: true,
      state: state.copyWith(
        silver: state.silver - silverCost,
        currentHp: derived.maxHp,
        gatherChargesUsed: const <String, int>{},
        gatherRespawnSteps: const <String, int>{},
      ),
      message: 'Đã nghỉ ngơi hồi đầy ${derived.maxHp} Sinh Lực (-$silverCost Bạc).',
    );
  }

  /// Returns all reasons preventing [targetNodeId] from being unlocked right now.
  List<NodeLockReason> getNodeLockReasons({
    required PlayerState state,
    required String targetNodeId,
    required Map<String, NodeDefinition> nodesById,
  }) {
    final target = nodesById[targetNodeId];
    if (target == null) {
      return const <NodeLockReason>[];
    }
    final status = state.nodeStates[targetNodeId] ?? NodeStatus.locked;
    if (status != NodeStatus.locked) {
      return const <NodeLockReason>[];
    }
    final reasons = <NodeLockReason>[];
    if (!_isAdjacentToUnlocked(
      state: state,
      target: target,
      nodesById: nodesById,
    )) {
      reasons.add(NodeLockReason.notAdjacent);
    }
    if (!target.requiredFlags.every(state.storyFlags.contains)) {
      reasons.add(NodeLockReason.missingStoryFlags);
    }
    if (state.currentAp < target.unlockApCost) {
      reasons.add(NodeLockReason.insufficientAp);
    }
    return reasons;
  }

  /// Checks whether [targetNodeId] can be unlocked from an already-unlocked connected node.
  bool canUnlockNode({
    required PlayerState state,
    required String targetNodeId,
    required Map<String, NodeDefinition> nodesById,
  }) {
    final target = nodesById[targetNodeId];
    if (target == null) {
      return false;
    }
    final status = state.nodeStates[targetNodeId] ?? NodeStatus.locked;
    if (status != NodeStatus.locked) {
      return false;
    }
    return getNodeLockReasons(
      state: state,
      targetNodeId: targetNodeId,
      nodesById: nodesById,
    ).isEmpty;
  }

  /// Unlocks a connected locked node by spending `unlock_ap_cost` (1-2 AP).
  ExplorationResult unlockNode({
    required PlayerState state,
    required String targetNodeId,
    required Map<String, NodeDefinition> nodesById,
  }) {
    final target = nodesById[targetNodeId];
    if (target == null) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Không tìm thấy điểm nút.',
      );
    }
    final status = state.nodeStates[targetNodeId] ?? NodeStatus.locked;
    if (status != NodeStatus.locked) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Khu vực này đã được mở khóa.',
      );
    }
    if (!_isAdjacentToUnlocked(
      state: state,
      target: target,
      nodesById: nodesById,
    )) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Chưa khai thông khu vực liền kề.',
      );
    }
    for (final flag in target.requiredFlags) {
      if (!state.storyFlags.contains(flag)) {
        return ExplorationResult(
          success: false,
          state: state,
          message: 'Chưa đáp ứng điều kiện cốt truyện để tiến vào.',
        );
      }
    }
    if (state.currentAp < target.unlockApCost) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Không đủ Hành Lực để mở sương mù.',
      );
    }

    final nextNodes = <String, NodeStatus>{
      ...state.nodeStates,
      targetNodeId: NodeStatus.unlocked,
    };

    return ExplorationResult(
      success: true,
      state: state.copyWith(
        currentAp: state.currentAp - target.unlockApCost,
        currentNodeId: targetNodeId,
        nodeStates: nextNodes,
      ),
      message: 'Đã mở khóa ${target.name}.',
    );
  }

  /// Moves between already-unlocked/cleared nodes for 0 AP.
  ExplorationResult travelToNode({
    required PlayerState state,
    required String targetNodeId,
  }) {
    final status = state.nodeStates[targetNodeId] ?? NodeStatus.locked;
    if (status == NodeStatus.locked) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Điểm nút vẫn còn bị sương mù bao phủ.',
      );
    }
    return ExplorationResult(
      success: true,
      state: state.copyWith(currentNodeId: targetNodeId),
      message: 'Đã di chuyển tới điểm nút.',
    );
  }

  /// Marks an unlocked node as cleared.
  PlayerState markNodeCleared({
    required PlayerState state,
    required String nodeId,
  }) {
    final current = state.nodeStates[nodeId];
    if (current == null || current == NodeStatus.locked) {
      return state;
    }
    return state.copyWith(
      nodeStates: <String, NodeStatus>{
        ...state.nodeStates,
        nodeId: NodeStatus.cleared,
      },
    );
  }

  /// Remaining harvest charges before [activity] depletes until respawn.
  int remainingGatherCharges({
    required PlayerState state,
    required GatherActivity activity,
  }) {
    return max(0, activity.maxCharges - state.gatherUsedCharges(activity.activityId));
  }

  /// Vietnamese display label for a [GatherSkillType] used in pure-Dart feedback strings.
  static String skillDisplayName(GatherSkillType skill) {
    switch (skill) {
      case GatherSkillType.herbalism:
        return 'Hái Lượm';
      case GatherSkillType.mining:
        return 'Đào Quặng';
      case GatherSkillType.woodcutting:
        return 'Chặt Gỗ';
      case GatherSkillType.fishing:
        return 'Câu Cá';
    }
  }

  /// Performs a gather activity at [node] (typically 1 AP) with harvest charges,
  /// gather skill level checks/EXP/level-ups, and pity-protected loot rolling.
  ExplorationResult gather({
    required PlayerState state,
    required NodeDefinition node,
    required String activityId,
    required Map<String, ItemDefinition> itemsById,
    GatherSkillsConfig gatherSkillsConfig = GatherSkillsConfig.defaults,
    Random? random,
  }) {
    GatherActivity? activity;
    for (final candidate in node.gatherActivities) {
      if (candidate.activityId == activityId) {
        activity = candidate;
        break;
      }
    }
    if (activity == null) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Hoạt động thu thập không tồn tại tại đây.',
      );
    }

    final remaining = remainingGatherCharges(state: state, activity: activity);
    if (remaining <= 0) {
      final remSteps = state.gatherRemainingRespawnSteps(activity.activityId);
      final stepsHint = remSteps > 0 ? remSteps : gatherSkillsConfig.respawnSteps;
      return ExplorationResult(
        success: false,
        state: state,
        message:
            'Điểm thu thập đã cạn. Đi bộ thêm $stepsHint bước, nghỉ tại Nhà Nghỉ hoặc sang ngày mới để hồi lại.',
      );
    }

    final skillType = activity.effectiveSkillType;
    final skillName = skillDisplayName(skillType);
    final playerSkillLv = state.gatherSkillLevel(skillType);
    if (playerSkillLv < activity.requiredSkillLv) {
      return ExplorationResult(
        success: false,
        state: state,
        message:
            'Cần $skillName Lv ${activity.requiredSkillLv} (hiện Lv $playerSkillLv).',
      );
    }

    if (state.currentAp < activity.apCost) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Không đủ Hành Lực để thu thập.',
      );
    }

    final dropRateBonus =
        max(0, playerSkillLv - 1) * gatherSkillsConfig.dropRateBonusPerLv;
    final bonusQty =
        playerSkillLv >= activity.requiredSkillLv + gatherSkillsConfig.bonusQtyLvAdvantage
            ? 1
            : 0;

    final loot = LootRoller.roll(
      sourceId: activity.activityId,
      lootTable: activity.lootTable,
      pityCounters: state.pityCounters,
      random: random ?? Random(),
      dropRateBonus: dropRateBonus,
      bonusQty: bonusQty,
    );

    // Update gather skill EXP and handle multi-level rollovers
    final expGain = gatherSkillsConfig.expPerGatherBase +
        max(0, activity.requiredSkillLv - 1) * gatherSkillsConfig.expPerTierBonus;
    var nextLv = playerSkillLv;
    var nextExp = state.gatherSkillExpFor(skillType) + expGain;
    var leveledUp = false;
    while (nextLv < gatherSkillsConfig.maxLv) {
      final needed = gatherSkillsConfig.expNeededForNextLevel(nextLv);
      if (needed <= 0 || nextExp < needed) {
        break;
      }
      nextExp -= needed;
      nextLv++;
      leveledUp = true;
    }

    final nextSkillLevels = Map<String, int>.from(state.gatherSkillLevels)
      ..[skillType.jsonValue] = nextLv;
    final nextSkillExp = Map<String, int>.from(state.gatherSkillExp)
      ..[skillType.jsonValue] = nextExp;

    // Increment charge counter and arm respawn timer when depleted
    final nextChargesUsed = Map<String, int>.from(state.gatherChargesUsed);
    final nextRespawnSteps = Map<String, int>.from(state.gatherRespawnSteps);
    final usedCount = state.gatherUsedCharges(activity.activityId) + 1;
    nextChargesUsed[activity.activityId] = usedCount;
    if (usedCount >= activity.maxCharges) {
      nextRespawnSteps[activity.activityId] = gatherSkillsConfig.respawnSteps;
    }

    var nextState = state.copyWith(
      currentAp: state.currentAp - activity.apCost,
      pityCounters: loot.pityCounters,
      gatherSkillLevels: nextSkillLevels,
      gatherSkillExp: nextSkillExp,
      gatherChargesUsed: nextChargesUsed,
      gatherRespawnSteps: nextRespawnSteps,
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

    final dropTotals = <String, int>{};
    for (final drop in loot.droppedItems) {
      dropTotals[drop.itemId] = (dropTotals[drop.itemId] ?? 0) + drop.quantity;
    }
    final baseMessage = dropTotals.isEmpty
        ? 'Chưa thu hoạch được nguyên liệu lần này (+$expGain KN $skillName).'
        : 'Thu thập được: ${dropTotals.entries.map((MapEntry<String, int> e) => '${itemsById[e.key]?.name ?? e.key} x${e.value}').join(', ')} (+$expGain KN $skillName).';
    final detailMessage =
        leveledUp ? '$baseMessage Lên cấp $skillName Lv $nextLv!' : baseMessage;

    return ExplorationResult(
      success: true,
      state: nextState,
      message: detailMessage,
      droppedItems: loot.droppedItems,
      skillExpGained: expGain,
      skillLeveledUp: leveledUp,
      newSkillLv: nextLv,
    );
  }

  /// Returns the integer value of a stat key (`str`, `dex`, `con`, `spi`) from [derived].
  int getStatValue(DerivedStats derived, String statKey) {
    return switch (statKey) {
      'str' => derived.str,
      'dex' => derived.dex,
      'con' => derived.con,
      'spi' => derived.spi,
      _ => 0,
    };
  }

  /// Checks whether [derived] satisfies the optional stat requirement on [choice].
  bool meetsChoiceStatRequirement({
    required DerivedStats derived,
    required SecretEventChoice choice,
  }) {
    final reqStat = choice.requiredStat;
    if (reqStat == null) {
      return true;
    }
    return getStatValue(derived, reqStat.stat) >= reqStat.minValue;
  }

  /// Returns true when a non-repeatable secret event has already been completed by one of its choices.
  /// Distinguishes genuine completion from events merely blocked by exclusive `forbiddenFlags`.
  bool isSecretEventCompleted({
    required PlayerState state,
    required SecretEventDefinition event,
  }) {
    if (event.repeatable) {
      return false;
    }
    final completionFlags = <String>{
      for (final choice in event.choices) ...choice.rewards.setFlags,
      if (event.forbiddenFlags.isEmpty) 'flag_${event.eventId}_done',
    };
    return completionFlags.any(state.storyFlags.contains);
  }

  /// Returns hidden site events that should currently be visible on [node]'s tab.
  /// Encounter events are never shown here; locked hidden sites remain hidden until eligible.
  List<SecretEventDefinition> visibleHiddenEvents({
    required PlayerState state,
    required NodeDefinition node,
  }) {
    return node.secretEvents.where((SecretEventDefinition event) {
      if (event.triggerMode != SecretEventTriggerMode.hiddenSite) {
        return false;
      }
      if (isSecretEventCompleted(state: state, event: event)) {
        return true;
      }
      if (state.lv < event.requiredLv) {
        return false;
      }
      if (!event.requiredFlags.every(state.storyFlags.contains)) {
        return false;
      }
      if (event.forbiddenFlags.any(state.storyFlags.contains)) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Returns true when an encounter [event] can roll from [source] (`gather` or `combat`).
  bool isEncounterEligible({
    required PlayerState state,
    required SecretEventDefinition event,
    required String source,
  }) {
    if (event.triggerMode != SecretEventTriggerMode.encounter) {
      return false;
    }
    if (!event.triggerSources.contains(source)) {
      return false;
    }
    if (!event.repeatable && isSecretEventCompleted(state: state, event: event)) {
      return false;
    }
    if (state.lv < event.requiredLv) {
      return false;
    }
    if (!event.requiredFlags.every(state.storyFlags.contains)) {
      return false;
    }
    if (event.forbiddenFlags.any(state.storyFlags.contains)) {
      return false;
    }
    return true;
  }

  /// Rolls eligible encounter events on [node] for [source] with pity protection.
  /// Triggers at most one encounter per call and persists pity counter updates in [state.pityCounters].
  EncounterRollResult rollRandomEncounter({
    required PlayerState state,
    required NodeDefinition node,
    required String source,
    Random? random,
  }) {
    final rng = random ?? Random();
    final nextPity = Map<String, int>.from(state.pityCounters);
    SecretEventDefinition? triggered;

    for (final event in node.secretEvents) {
      if (!isEncounterEligible(state: state, event: event, source: source)) {
        continue;
      }
      final pityKey = 'encounter:${event.eventId}';
      final misses = nextPity[pityKey] ?? 0;
      final hitByPity = event.pityLimit > 0 && (misses + 1) >= event.pityLimit;
      final hitByChance = rng.nextDouble() < event.triggerChance;
      if (hitByPity || hitByChance) {
        nextPity[pityKey] = 0;
        triggered = event;
        break;
      }
      nextPity[pityKey] = misses + 1;
    }

    return EncounterRollResult(
      state: state.copyWith(pityCounters: nextPity),
      triggeredEvent: triggered,
    );
  }

  /// Returns true when [event] is currently eligible to trigger (ignoring choice-level AP cost).
  bool canTriggerSecretEvent({
    required PlayerState state,
    required SecretEventDefinition event,
  }) {
    if (state.lv < event.requiredLv || state.currentAp < event.apCost) {
      return false;
    }
    for (final flag in event.requiredFlags) {
      if (!state.storyFlags.contains(flag)) {
        return false;
      }
    }
    for (final flag in event.forbiddenFlags) {
      if (state.storyFlags.contains(flag)) {
        return false;
      }
    }
    if (!event.repeatable &&
        event.forbiddenFlags.isEmpty &&
        state.storyFlags.contains('flag_${event.eventId}_done')) {
      return false;
    }
    return true;
  }

  /// Returns the total AP cost required to resolve [choice] inside [event].
  int choiceTotalApCost({
    required SecretEventDefinition event,
    required SecretEventChoice choice,
  }) {
    return event.apCost + choice.apCost;
  }

  /// Triggers a secret event or encounter choice, deducting `event.apCost + choice.apCost`
  /// and applying rewards/HP delta.
  SecretEventResult triggerSecretEvent({
    required PlayerState state,
    required NodeDefinition node,
    required String eventId,
    required String choiceId,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
  }) {
    SecretEventDefinition? event;
    for (final candidate in node.secretEvents) {
      if (candidate.eventId == eventId) {
        event = candidate;
        break;
      }
    }
    if (event == null) {
      return SecretEventResult(
        success: false,
        state: state,
        message: 'Không tìm thấy bí cảnh / kỳ ngộ.',
      );
    }
    if (!canTriggerSecretEvent(state: state, event: event)) {
      return SecretEventResult(
        success: false,
        state: state,
        message: 'Chưa đủ điều kiện hoặc Hành Lực để khám phá kỳ ngộ.',
      );
    }

    SecretEventChoice? choice;
    for (final c in event.choices) {
      if (c.choiceId == choiceId) {
        choice = c;
        break;
      }
    }
    if (choice == null) {
      return SecretEventResult(
        success: false,
        state: state,
        message: 'Lựa chọn không hợp lệ.',
      );
    }

    final totalApCost = choiceTotalApCost(event: event, choice: choice);
    if (state.currentAp < totalApCost) {
      return SecretEventResult(
        success: false,
        state: state,
        message: 'Không đủ Hành Lực cho lựa chọn này.',
      );
    }

    final derived = _cultivationEngine.computeDerivedStats(
      state: state,
      progression: progression,
      itemsById: itemsById,
    );
    if (!meetsChoiceStatRequirement(derived: derived, choice: choice)) {
      return SecretEventResult(
        success: false,
        state: state,
        message: 'Thuộc tính chưa đạt mức yêu cầu.',
      );
    }

    final nextFlags = List<String>.from(state.storyFlags);
    for (final flag in choice.rewards.setFlags) {
      if (!nextFlags.contains(flag)) {
        nextFlags.add(flag);
      }
    }
    if (!event.repeatable && event.forbiddenFlags.isEmpty) {
      final doneFlag = 'flag_${event.eventId}_done';
      if (!nextFlags.contains(doneFlag)) {
        nextFlags.add(doneFlag);
      }
    }

    final clampedHp = max(
      1,
      min(derived.maxHp, state.currentHp + choice.hpDelta),
    );

    var nextState = state.copyWith(
      currentAp: state.currentAp - totalApCost,
      currentHp: clampedHp,
      currentExp: state.currentExp + choice.rewards.exp,
      silver: state.silver + choice.rewards.silver,
      storyFlags: nextFlags,
    );

    for (final rewardItem in choice.rewards.items) {
      final itemDef = itemsById[rewardItem.itemId];
      if (itemDef != null) {
        nextState = _inventoryEngine.addItem(
          state: nextState,
          item: itemDef,
          quantity: rewardItem.quantity,
        );
      }
    }

    return SecretEventResult(
      success: true,
      state: nextState,
      message: 'Hoàn thành kỳ ngộ ${event.title}.',
      outcomeText: choice.outcomeText,
      grantedItems: choice.rewards.items,
    );
  }

  bool _isAdjacentToUnlocked({
    required PlayerState state,
    required NodeDefinition target,
    required Map<String, NodeDefinition> nodesById,
  }) {
    for (final neighborId in target.connectedNodes) {
      final neighborStatus = state.nodeStates[neighborId] ?? NodeStatus.locked;
      if (neighborStatus != NodeStatus.locked) {
        return true;
      }
    }
    for (final entry in state.nodeStates.entries) {
      if (entry.value == NodeStatus.locked) {
        continue;
      }
      final neighbor = nodesById[entry.key];
      if (neighbor != null && neighbor.connectedNodes.contains(target.nodeId)) {
        return true;
      }
    }
    return false;
  }
}
