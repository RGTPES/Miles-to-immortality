import 'dart:math';

import 'package:miles_to_immortality/domain/engines/cultivation_engine.dart';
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
  });

  final bool success;
  final PlayerState state;
  final String message;
  final List<ItemQuantity> droppedItems;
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

/// Pure-Dart engine managing the 9-node map, gathering (1 AP), and secret events (2-3 AP).
class ExplorationEngine {
  const ExplorationEngine();

  static const CultivationEngine _cultivationEngine = CultivationEngine();
  static const InventoryEngine _inventoryEngine = InventoryEngine();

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

  /// Performs a gather activity at [node] (typically 1 AP) and applies pity loot rolling.
  ExplorationResult gather({
    required PlayerState state,
    required NodeDefinition node,
    required String activityId,
    required Map<String, ItemDefinition> itemsById,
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
    if (state.currentAp < activity.apCost) {
      return ExplorationResult(
        success: false,
        state: state,
        message: 'Không đủ Hành Lực để thu thập.',
      );
    }

    final loot = LootRoller.roll(
      sourceId: activity.activityId,
      lootTable: activity.lootTable,
      pityCounters: state.pityCounters,
      random: random ?? Random(),
    );

    var nextState = state.copyWith(
      currentAp: state.currentAp - activity.apCost,
      pityCounters: loot.pityCounters,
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

    return ExplorationResult(
      success: true,
      state: nextState,
      message: loot.droppedItems.isEmpty
          ? 'Chưa thu hoạch được nguyên liệu lần này.'
          : 'Thu thập thành công.',
      droppedItems: loot.droppedItems,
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
