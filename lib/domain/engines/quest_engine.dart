import 'dart:math';

import 'package:miles_to_immortality/domain/engines/inventory_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Result of talking to an NPC (0 AP).
class DialogueResult {
  const DialogueResult({
    required this.state,
    required this.dialogue,
  });

  final PlayerState state;
  final NpcDialogue? dialogue;
}

/// Result of accepting or completing a quest (0 AP).
class QuestResult {
  const QuestResult({
    required this.success,
    required this.state,
    required this.message,
  });

  final bool success;
  final PlayerState state;
  final String message;
}

/// Pure-Dart engine managing branching NPC dialogues and all 4 quest objective types (0 AP).
class QuestEngine {
  const QuestEngine();

  static const InventoryEngine _inventoryEngine = InventoryEngine();

  /// Returns true when [npc] is currently visible based on `required_flags` and `forbidden_flags`.
  bool isNpcVisible({
    required PlayerState state,
    required NpcDefinition npc,
  }) {
    final hasAllRequired = npc.requiredFlags.every(state.storyFlags.contains);
    final hasAnyForbidden = npc.forbiddenFlags.any(state.storyFlags.contains);
    return hasAllRequired && !hasAnyForbidden;
  }

  /// Finds the highest-priority dialogue entry matching current `story_flags`.
  NpcDialogue? selectDialogue({
    required PlayerState state,
    required NpcDefinition npc,
  }) {
    for (final dialogue in npc.dialogues) {
      final hasAllRequired = dialogue.requiredFlags.every(
        (String flag) => state.storyFlags.contains(flag),
      );
      final hasAnyForbidden = dialogue.forbiddenFlags.any(
        (String flag) => state.storyFlags.contains(flag),
      );
      if (hasAllRequired && !hasAnyForbidden) {
        return dialogue;
      }
    }
    return null;
  }

  /// Talks to [npc] for 0 AP, sets dialogue flags, and updates `talk` objectives.
  DialogueResult talkToNpc({
    required PlayerState state,
    required NpcDefinition npc,
  }) {
    final dialogue = selectDialogue(state: state, npc: npc);
    final nextFlags = List<String>.from(state.storyFlags);
    if (dialogue != null) {
      for (final flag in dialogue.setFlags) {
        if (!nextFlags.contains(flag)) {
          nextFlags.add(flag);
        }
      }
    }

    final nextActive = _incrementObjectiveProgress(
      activeQuests: state.activeQuests,
      key: _objectiveKey(QuestObjectiveType.talk, npc.npcId),
      delta: 1,
    );

    return DialogueResult(
      state: state.copyWith(
        storyFlags: nextFlags,
        activeQuests: nextActive,
      ),
      dialogue: dialogue,
    );
  }

  /// Returns true when the player can accept [quest].
  bool canAcceptQuest({
    required PlayerState state,
    required QuestDefinition quest,
  }) {
    if (state.completedQuestIds.contains(quest.questId) ||
        state.activeQuests.containsKey(quest.questId)) {
      return false;
    }
    if (state.lv < quest.requiredLv) {
      return false;
    }
    return quest.requiredFlags.every(
      (String flag) => state.storyFlags.contains(flag),
    );
  }

  /// Accepts [quest] for 0 AP and initializes progress tracking.
  QuestResult acceptQuest({
    required PlayerState state,
    required QuestDefinition quest,
  }) {
    if (!canAcceptQuest(state: state, quest: quest)) {
      return QuestResult(
        success: false,
        state: state,
        message: 'Chưa đủ điều kiện nhận nhiệm vụ ${quest.title}.',
      );
    }

    final initialProgress = <String, int>{
      for (final obj in quest.objectives)
        if (obj.type == QuestObjectiveType.kill ||
            obj.type == QuestObjectiveType.talk)
          _objectiveKey(obj.type, obj.targetId): 0,
    };

    return QuestResult(
      success: true,
      state: state.copyWith(
        activeQuests: <String, Map<String, int>>{
          ...state.activeQuests,
          quest.questId: initialProgress,
        },
      ),
      message: 'Đã nhận nhiệm vụ ${quest.title}.',
    );
  }

  /// Increments `kill` progress for active quests tracking [enemyId].
  PlayerState recordKill({
    required PlayerState state,
    required String enemyId,
  }) {
    final nextActive = _incrementObjectiveProgress(
      activeQuests: state.activeQuests,
      key: _objectiveKey(QuestObjectiveType.kill, enemyId),
      delta: 1,
    );
    return state.copyWith(activeQuests: nextActive);
  }

  /// Returns current progress value for [objective] in [questId].
  int getObjectiveProgress({
    required PlayerState state,
    required String questId,
    required QuestObjective objective,
  }) {
    switch (objective.type) {
      case QuestObjectiveType.gather:
        return _inventoryEngine.countItem(state, objective.targetId);
      case QuestObjectiveType.reachLv:
        return state.lv;
      case QuestObjectiveType.kill:
      case QuestObjectiveType.talk:
        final questMap = state.activeQuests[questId];
        if (questMap == null) {
          return 0;
        }
        return questMap[_objectiveKey(objective.type, objective.targetId)] ?? 0;
    }
  }

  /// Returns true if [quest] is active and all of its objectives are satisfied.
  bool canCompleteQuest({
    required PlayerState state,
    required QuestDefinition quest,
  }) {
    if (!state.activeQuests.containsKey(quest.questId)) {
      return false;
    }
    for (final objective in quest.objectives) {
      final current = getObjectiveProgress(
        state: state,
        questId: quest.questId,
        objective: objective,
      );
      if (current < objective.requiredCount) {
        return false;
      }
    }
    return true;
  }

  /// Completes [quest] for 0 AP, deducts `gather` objective items, grants rewards, and sets flags.
  QuestResult completeQuest({
    required PlayerState state,
    required QuestDefinition quest,
    required Map<String, ItemDefinition> itemsById,
  }) {
    if (!canCompleteQuest(state: state, quest: quest)) {
      return QuestResult(
        success: false,
        state: state,
        message: 'Chưa hoàn thành toàn bộ mục tiêu nhiệm vụ.',
      );
    }

    var workingState = state;
    for (final objective in quest.objectives) {
      if (objective.type == QuestObjectiveType.gather) {
        final deducted = _inventoryEngine.removeItemById(
          state: workingState,
          itemId: objective.targetId,
          quantity: objective.requiredCount,
        );
        if (deducted == null) {
          return QuestResult(
            success: false,
            state: state,
            message: 'Thiếu vật phẩm nhiệm vụ cần giao.',
          );
        }
        workingState = deducted;
      }
    }

    final nextActive = Map<String, Map<String, int>>.from(
      workingState.activeQuests,
    )..remove(quest.questId);

    final nextCompleted = List<String>.from(workingState.completedQuestIds);
    if (!nextCompleted.contains(quest.questId)) {
      nextCompleted.add(quest.questId);
    }

    final nextFlags = List<String>.from(workingState.storyFlags);
    for (final flag in quest.rewards.setFlags) {
      if (!nextFlags.contains(flag)) {
        nextFlags.add(flag);
      }
    }

    workingState = workingState.copyWith(
      currentExp: workingState.currentExp + quest.rewards.exp,
      silver: workingState.silver + quest.rewards.silver,
      activeQuests: nextActive,
      completedQuestIds: nextCompleted,
      storyFlags: nextFlags,
    );

    for (final rewardItem in quest.rewards.items) {
      final itemDef = itemsById[rewardItem.itemId];
      if (itemDef != null) {
        workingState = _inventoryEngine.addItem(
          state: workingState,
          item: itemDef,
          quantity: rewardItem.quantity,
        );
      }
    }

    return QuestResult(
      success: true,
      state: workingState,
      message: 'Hoàn thành nhiệm vụ ${quest.title}.',
    );
  }

  String _objectiveKey(QuestObjectiveType type, String targetId) {
    return '${type.jsonValue}:$targetId';
  }

  Map<String, Map<String, int>> _incrementObjectiveProgress({
    required Map<String, Map<String, int>> activeQuests,
    required String key,
    required int delta,
  }) {
    final next = <String, Map<String, int>>{};
    for (final entry in activeQuests.entries) {
      final progress = Map<String, int>.from(entry.value);
      if (progress.containsKey(key)) {
        progress[key] = max(0, (progress[key] ?? 0) + delta);
      }
      next[entry.key] = progress;
    }
    return next;
  }
}
