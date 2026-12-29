import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/game_dependencies_providers.dart';
import 'package:miles_to_immortality/presentation/providers/game_session_state.dart';

/// Main Riverpod AsyncNotifier coordinating domain engines, catalog, and Hive auto-save.
final AsyncNotifierProvider<GameSessionController, GameSessionState>
    gameSessionControllerProvider =
    AsyncNotifierProvider<GameSessionController, GameSessionState>(
  GameSessionController.new,
);

/// Orchestrates all MVP Phase 1 player actions and persists every state change via [SaveManager].
class GameSessionController extends AsyncNotifier<GameSessionState> {
  bool _isRefreshingDay = false;

  @override
  FutureOr<GameSessionState> build() async {
    final catalog = await ref.watch(gameCatalogProvider.future);
    final saveManager = await ref.watch(saveManagerProvider.future);
    final now = ref.read(clockProvider)();
    final initialDate = HealthStepService.formatDateKey(now);
    final rawPlayer = saveManager.loadOrCreateDefault(initialDate: initialDate);
    final player = ref.read(explorationEngineProvider).ensureInitializedOnWorldMap(
          state: rawPlayer,
          worldMap: catalog.worldMap,
        );
    if (!identical(player, rawPlayer)) {
      await saveManager.save(player);
    }
    final derived = ref.read(cultivationEngineProvider).computeDerivedStats(
          state: player,
          progression: catalog.statsProgression,
          itemsById: catalog.itemsById,
        );

    return GameSessionState(
      catalog: catalog,
      player: player,
      derivedStats: derived,
      activeDateKey: initialDate,
    );
  }

  /// Synchronizes up to 14 days of step counts from Health Connect and auto-saves.
  Future<void> syncHealthSteps({
    bool requestPermissionsIfNeeded = true,
    bool silent = false,
  }) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final startedSequence = current.actionSequence;
    final service = ref.read(healthStepServiceProvider);
    final now = ref.read(clockProvider)();
    final outcome = await service.syncSteps(
      state: current.player,
      rewardsConfig: current.catalog.statsProgression.stepRewards,
      requestPermissionsIfNeeded: requestPermissionsIfNeeded,
      now: now,
    );

    final latest = state.asData?.value ?? current;
    final postSyncTodayKey =
        HealthStepService.formatDateKey(ref.read(clockProvider)());
    final effectiveActiveDateKey =
        postSyncTodayKey.compareTo(latest.activeDateKey) > 0
            ? postSyncTodayKey
            : latest.activeDateKey;

    var resolvedOutcome = outcome;
    if (outcome.status == HealthSyncStatus.synced &&
        latest.actionSequence != startedSequence) {
      final recalc = ref.read(healthStepCalculatorProvider).syncDailySteps(
            state: latest.player,
            dailyRecords: outcome.dailyRecords,
            todayDateKey: postSyncTodayKey,
            rewardsConfig: latest.catalog.statsProgression.stepRewards,
          );
      resolvedOutcome = HealthSyncOutcome(
        status: HealthSyncStatus.synced,
        state: recalc.state,
        apGained: recalc.apGained,
        expGained: recalc.expGained,
        dailyRecords: outcome.dailyRecords,
      );
    }

    final nextPlayer = resolvedOutcome.status == HealthSyncStatus.synced
        ? resolvedOutcome.state
        : latest.player;

    if (silent) {
      if (resolvedOutcome.status == HealthSyncStatus.synced) {
        await _commitPlayerState(
          current: latest,
          nextPlayer: nextPlayer,
          activeDateKey: effectiveActiveDateKey,
          message: GameMessages.syncOutcome(resolvedOutcome),
          syncStatus: resolvedOutcome.status,
          persist: true,
          showSnackbar: false,
        );
      } else if (postSyncTodayKey.compareTo(latest.activeDateKey) > 0) {
        state = AsyncData<GameSessionState>(
          latest.copyWith(
            activeDateKey: postSyncTodayKey,
            shouldShowSnackbar: false,
          ),
        );
      }
      return;
    }

    await _commitPlayerState(
      current: latest,
      nextPlayer: nextPlayer,
      activeDateKey: effectiveActiveDateKey,
      message: GameMessages.syncOutcome(resolvedOutcome),
      syncStatus: resolvedOutcome.status,
      persist: resolvedOutcome.status == HealthSyncStatus.synced,
    );
  }

  /// Silently checks if the calendar day changed, attempts a background Health Connect sync,
  /// and always updates [GameSessionState.activeDateKey] without overwriting `player.lastSyncedDate`
  /// when offline so the 14-day backfill history remains intact.
  Future<void> refreshForCurrentDay() async {
    if (_isRefreshingDay) {
      return;
    }
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    _isRefreshingDay = true;
    try {
      await syncHealthSteps(
        requestPermissionsIfNeeded: false,
        silent: true,
      );
      final latest = state.asData?.value;
      final postSyncTodayKey =
          HealthStepService.formatDateKey(ref.read(clockProvider)());
      if (latest != null && postSyncTodayKey.compareTo(latest.activeDateKey) > 0) {
        state = AsyncData<GameSessionState>(
          latest.copyWith(
            activeDateKey: postSyncTodayKey,
            shouldShowSnackbar: false,
          ),
        );
      }
    } finally {
      _isRefreshingDay = false;
    }
  }

  /// Enables or disables the QA 12 AP/day cap bypass in debug builds only (`kDebugMode`).
  void setDebugIgnoreDailyApCap(bool enabled) {
    if (!kDebugMode) {
      return;
    }
    final current = state.asData?.value;
    if (current == null || current.debugIgnoreDailyApCap == enabled) {
      return;
    }
    state = AsyncData<GameSessionState>(
      current.copyWith(
        debugIgnoreDailyApCap: enabled,
        shouldShowSnackbar: false,
      ),
    );
  }

  /// Adds simulated steps in debug builds only (`kDebugMode`) and auto-saves.
  Future<void> simulateDebugSteps(int steps) async {
    if (!kDebugMode) {
      return;
    }
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final simulator = ref.read(debugStepSimulatorProvider);
    final now = ref.read(clockProvider)();
    final todayKey = HealthStepService.formatDateKey(now);
    final result = simulator.simulateSteps(
      state: current.player,
      steps: steps,
      rewardsConfig: current.catalog.statsProgression.stepRewards,
      now: now,
      ignoreDailyApCap: kDebugMode && current.debugIgnoreDailyApCap,
    );
    if (result == null) {
      return;
    }

    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      activeDateKey: todayKey,
      message: GameMessages.debugSimulatedSteps(
        steps,
        result.apGained,
        result.expGained,
      ),
    );
  }

  /// Moves the player along a validated hex path using `stepBank` (`150` unrevealed / `25` revealed) and auto-saves.
  Future<bool> movePlayerAlongPath(List<HexCoord> path) async {
    final current = state.asData?.value;
    if (current == null) {
      return false;
    }
    final result = ref.read(explorationEngineProvider).moveAlongPath(
          state: current.player,
          path: path,
          worldMap: current.catalog.worldMap,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      clearPendingEncounter: result.success && path.isNotEmpty,
      persist: result.success && path.isNotEmpty,
      showSnackbar: !result.success,
    );
    return result.success;
  }

  /// Requests `WorldMapScreen` to focus a target coordinate/zone (e.g. from `QuestsScreen`).
  void requestMapFocus({
    required String zoneId,
    required String label,
    HexCoord? coord,
    bool forceOverview = false,
  }) {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final nextSeq = (current.mapFocusTarget?.sequence ?? 0) + 1;
    state = AsyncData<GameSessionState>(
      current.copyWith(
        mapFocusTarget: MapFocusTarget(
          sequence: nextSeq,
          zoneId: zoneId,
          label: label,
          coord: coord,
          forceOverview: forceOverview,
        ),
        shouldShowSnackbar: false,
      ),
    );
  }

  /// Clears any active camera focus pin on `WorldMapScreen`.
  void clearMapFocus() {
    final current = state.asData?.value;
    if (current == null || current.mapFocusTarget == null) {
      return;
    }
    state = AsyncData<GameSessionState>(
      current.copyWith(
        clearMapFocusTarget: true,
        shouldShowSnackbar: false,
      ),
    );
  }

  bool _isPoiNearby({
    required GameSessionState current,
    required MapPoiType type,
    required String targetId,
    String? zoneId,
  }) {
    final worldMap = current.catalog.worldMap;
    if (worldMap.tiles.isEmpty) {
      return true;
    }
    final poi = worldMap.findPoi(
      type: type,
      targetId: targetId,
      zoneId: zoneId ?? current.player.currentNodeId,
    );
    if (poi == null) {
      return false;
    }
    return ref.read(explorationEngineProvider).isWithinInteractionRange(
          state: current.player,
          poi: poi,
          worldMap: worldMap,
        );
  }

  /// Unlocks a connected node (1-2 AP) — legacy API retained for engine tests; v2.0 UI uses hex movement.
  Future<void> unlockNode(String targetNodeId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(explorationEngineProvider).unlockNode(
          state: current.player,
          targetNodeId: targetNodeId,
          nodesById: current.catalog.nodesById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      clearPendingEncounter: result.success,
      persist: result.success,
    );
  }

  /// Travels between already-unlocked nodes (0 AP) and auto-saves.
  Future<void> travelToNode(String targetNodeId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(explorationEngineProvider).travelToNode(
          state: current.player,
          targetNodeId: targetNodeId,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      clearPendingEncounter: result.success,
      persist: result.success,
    );
  }

  /// Gathers resources at the current node (1 AP) and auto-saves.
  Future<void> gather(String activityId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final node = current.catalog.nodesById[current.player.currentNodeId];
    if (node == null) {
      return;
    }
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.gather,
      targetId: activityId,
      zoneId: node.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final explorationEngine = ref.read(explorationEngineProvider);
    final result = explorationEngine.gather(
      state: current.player,
      node: node,
      activityId: activityId,
      itemsById: current.catalog.itemsById,
      random: ref.read(randomProvider),
    );
    var nextPlayer = result.state;
    SecretEventDefinition? encounter;
    if (result.success) {
      final roll = explorationEngine.rollRandomEncounter(
        state: nextPlayer,
        node: node,
        source: 'gather',
        random: ref.read(randomProvider),
      );
      nextPlayer = roll.state;
      encounter = roll.triggeredEvent;
    }
    await _commitPlayerState(
      current: current,
      nextPlayer: nextPlayer,
      message: result.message,
      gatherDrops: result.success ? result.droppedItems : null,
      incrementGatherSequence: result.success,
      pendingEncounter: encounter,
      clearPendingEncounter: encounter == null,
      persist: result.success,
      showSnackbar: encounter == null,
    );
  }

  /// Rests at the current zone's Rest House / Inn (`0 AP`), paying `rest_cost` Silver to restore full `maxHp`.
  Future<void> restAtCurrentZone() async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final zoneId = current.player.currentNodeId;
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.rest,
      targetId: zoneId,
      zoneId: zoneId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final silverCost =
        current.catalog.worldMap.zonesById[zoneId]?.restCost ?? 10;
    final result = ref.read(explorationEngineProvider).restAtInn(
          state: current.player,
          silverCost: silverCost,
          derived: current.derivedStats,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Dismisses the currently displayed random encounter modal without penalty.
  void dismissPendingEncounter() {
    final current = state.asData?.value;
    if (current == null || current.pendingEncounter == null) {
      return;
    }
    state = AsyncData<GameSessionState>(
      current.copyWith(
        clearPendingEncounter: true,
        shouldShowSnackbar: false,
      ),
    );
  }

  /// Resolves a choice on the active random encounter modal and auto-saves on success.
  Future<void> resolvePendingEncounter(String choiceId) async {
    final current = state.asData?.value;
    final encounter = current?.pendingEncounter;
    if (current == null || encounter == null) {
      return;
    }
    final node = current.catalog.nodesById[current.player.currentNodeId];
    if (node == null) {
      return;
    }

    final result = ref.read(explorationEngineProvider).triggerSecretEvent(
          state: current.player,
          node: node,
          eventId: encounter.eventId,
          choiceId: choiceId,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      secretEventResult: result,
      clearPendingEncounter: result.success,
      persist: result.success,
      showSnackbar: !result.success,
    );
  }

  /// Triggers a secret event choice at the current node (2-3 AP) and auto-saves.
  Future<void> triggerSecretEvent(String eventId, String choiceId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final node = current.catalog.nodesById[current.player.currentNodeId];
    if (node == null) {
      return;
    }
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.hiddenSite,
      targetId: eventId,
      zoneId: node.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final result = ref.read(explorationEngineProvider).triggerSecretEvent(
          state: current.player,
          node: node,
          eventId: eventId,
          choiceId: choiceId,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      secretEventResult: result,
      persist: result.success,
      showSnackbar: !result.success,
    );
  }

  /// Challenges a random normal (non-boss) enemy from the current zone when near a `hunt_pool` POI (0 AP).
  ///
  /// Returns the chosen `enemyId` on execution, or `null` if rejected (e.g., too far or no normal enemies).
  Future<String?> fightRandomNormalEnemy() async {
    final current = state.asData?.value;
    if (current == null) {
      return null;
    }
    final currentNode = current.catalog.nodesById[current.player.currentNodeId];
    if (currentNode == null) {
      return null;
    }
    final normalEnemies = currentNode.enemyIds
        .map((String id) => current.catalog.enemiesById[id])
        .whereType<EnemyDefinition>()
        .where((EnemyDefinition e) => !e.isBoss)
        .toList();
    if (normalEnemies.isEmpty) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.enemyNotAtCurrentNode,
        persist: false,
      );
      return null;
    }
    if (!_isEnemyInteractableNearby(
      current: current,
      enemy: normalEnemies.first,
      zoneId: currentNode.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return null;
    }
    final rng = ref.read(randomProvider);
    final chosen = normalEnemies[rng.nextInt(normalEnemies.length)];
    await fightEnemy(chosen.enemyId);
    return chosen.enemyId;
  }

  bool _isEnemyInteractableNearby({
    required GameSessionState current,
    required EnemyDefinition enemy,
    required String zoneId,
  }) {
    final worldMap = current.catalog.worldMap;
    if (worldMap.tiles.isEmpty) {
      return true;
    }
    final explorationEngine = ref.read(explorationEngineProvider);
    final directPoi = worldMap.findPoi(
      type: MapPoiType.enemy,
      targetId: enemy.enemyId,
      zoneId: zoneId,
    );
    if (directPoi != null &&
        explorationEngine.isWithinInteractionRange(
          state: current.player,
          poi: directPoi,
          worldMap: worldMap,
        )) {
      return true;
    }
    if (!enemy.isBoss) {
      final pools = worldMap.findPois(
        type: MapPoiType.huntPool,
        zoneId: zoneId,
      );
      if (pools.any(
        (MapPoi p) => explorationEngine.isWithinInteractionRange(
          state: current.player,
          poi: p,
          worldMap: worldMap,
        ),
      )) {
        return true;
      }
    }
    return false;
  }

  /// Fights an enemy (0 AP), updates kill quests & clears node on boss victory, and auto-saves.
  Future<void> fightEnemy(String enemyId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final currentNode = current.catalog.nodesById[current.player.currentNodeId];
    if (currentNode == null || !currentNode.enemyIds.contains(enemyId)) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.enemyNotAtCurrentNode,
        persist: false,
      );
      return;
    }
    final enemy = current.catalog.enemiesById[enemyId];
    if (enemy == null) {
      return;
    }
    if (!_isEnemyInteractableNearby(
      current: current,
      enemy: enemy,
      zoneId: currentNode.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final combatResult = ref.read(combatEngineProvider).fight(
          state: current.player,
          enemy: enemy,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
          random: ref.read(randomProvider),
        );

    var nextPlayer = combatResult.state;
    SecretEventDefinition? encounter;
    if (combatResult.victory) {
      nextPlayer = ref.read(questEngineProvider).recordKill(
            state: nextPlayer,
            enemyId: enemy.enemyId,
          );
      final explorationEngine = ref.read(explorationEngineProvider);
      if (enemy.isBoss) {
        nextPlayer = explorationEngine.markNodeCleared(
          state: nextPlayer,
          nodeId: nextPlayer.currentNodeId,
        );
      }
      final roll = explorationEngine.rollRandomEncounter(
        state: nextPlayer,
        node: currentNode,
        source: 'combat',
        random: ref.read(randomProvider),
      );
      nextPlayer = roll.state;
      encounter = roll.triggeredEvent;
    }

    final resolvedCombat = CombatResult(
      enemyId: combatResult.enemyId,
      victory: combatResult.victory,
      state: nextPlayer,
      logs: combatResult.logs,
      silverGained: combatResult.silverGained,
      expGained: combatResult.expGained,
      droppedItems: combatResult.droppedItems,
      enemyRemainingHp: combatResult.enemyRemainingHp,
      playerActedFirst: combatResult.playerActedFirst,
    );

    await _commitPlayerState(
      current: current,
      nextPlayer: nextPlayer,
      message: combatResult.victory
          ? GameMessages.combatVictory(
              enemy.name,
              combatResult.silverGained,
              combatResult.expGained,
            )
          : GameMessages.combatDefeat(enemy.name, nextPlayer.currentHp),
      combatResult: resolvedCombat,
      pendingEncounter: encounter,
      clearPendingEncounter: encounter == null,
      showSnackbar: false,
    );
  }

  /// Crafts a recipe at Y Quán / Tiệm Rèn available at the current node (0 AP) and auto-saves.
  Future<void> craftRecipe(String recipeId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final recipe = current.catalog.recipesById[recipeId];
    if (recipe == null) {
      return;
    }
    final currentNode = current.catalog.nodesById[current.player.currentNodeId];
    if (currentNode == null) {
      return;
    }
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.station,
      targetId: recipe.station.jsonValue,
      zoneId: currentNode.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final result = ref.read(craftingEngineProvider).craftAtNode(
          state: current.player,
          node: currentNode,
          recipe: recipe,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Uses a consumable item out of combat and auto-saves.
  Future<void> useConsumable(String instanceId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(inventoryEngineProvider).useConsumable(
          state: current.player,
          instanceId: instanceId,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Sells an item (excluding quest items) and auto-saves.
  Future<void> sellItem(String instanceId, {int quantity = 1}) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(inventoryEngineProvider).sellItem(
          state: current.player,
          instanceId: instanceId,
          quantity: quantity,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Equips an item if attribute/level requirements are met and auto-saves.
  Future<void> equipItem(String instanceId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(inventoryEngineProvider).equipItem(
          state: current.player,
          instanceId: instanceId,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Unequips an item from [slot] back into inventory and auto-saves.
  Future<void> unequipItem(EquipSlot slot) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(inventoryEngineProvider).unequipItem(
          state: current.player,
          slot: slot,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Allocates 1 unspent stat point (`str`, `dex`, `con`) and auto-saves.
  Future<void> allocateStatPoint(AllocatableAttribute attribute) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(cultivationEngineProvider).allocateStatPoint(
          state: current.player,
          attribute: attribute,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Performs secluded cultivation (1-5 AP -> EXP) and auto-saves.
  Future<void> secludedCultivation(int apToSpend) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(cultivationEngineProvider).secludedCultivation(
          state: current.player,
          apToSpend: apToSpend,
          progression: current.catalog.statsProgression,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Attempts deterministic realm breakthrough and auto-saves.
  Future<void> attemptBreakthrough() async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }

    final result = ref.read(cultivationEngineProvider).attemptBreakthrough(
          state: current.player,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Talks to an NPC (0 AP), updates story flags & `talk` objectives, and auto-saves.
  Future<void> talkToNpc(String npcId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final npc = current.catalog.npcsById[npcId];
    final questEngine = ref.read(questEngineProvider);
    if (npc == null ||
        npc.nodeId != current.player.currentNodeId ||
        !questEngine.isNpcVisible(state: current.player, npc: npc)) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.npcNotAtCurrentNode,
        persist: false,
      );
      return;
    }
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.npc,
      targetId: npcId,
      zoneId: npc.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final result = questEngine.talkToNpc(
      state: current.player,
      npc: npc,
    );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.dialogue?.text ?? GameMessages.noAvailableDialogue,
      dialogueResult: result,
      showSnackbar: false,
    );
  }

  /// Accepts a quest (0 AP) and auto-saves.
  Future<void> acceptQuest(String questId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final quest = current.catalog.questsById[questId];
    if (quest == null) {
      return;
    }
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.npc,
      targetId: quest.giverNpcId,
      zoneId: current.catalog.npcsById[quest.giverNpcId]?.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final result = ref.read(questEngineProvider).acceptQuest(
          state: current.player,
          quest: quest,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  /// Completes an active quest (0 AP) and auto-saves.
  Future<void> completeQuest(String questId) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final quest = current.catalog.questsById[questId];
    if (quest == null) {
      return;
    }
    if (!_isPoiNearby(
      current: current,
      type: MapPoiType.npc,
      targetId: quest.giverNpcId,
      zoneId: current.catalog.npcsById[quest.giverNpcId]?.nodeId,
    )) {
      await _commitPlayerState(
        current: current,
        nextPlayer: current.player,
        message: GameMessages.tooFarToInteract,
        persist: false,
      );
      return;
    }

    final result = ref.read(questEngineProvider).completeQuest(
          state: current.player,
          quest: quest,
          itemsById: current.catalog.itemsById,
        );
    await _commitPlayerState(
      current: current,
      nextPlayer: result.state,
      message: result.message,
      persist: result.success,
    );
  }

  Future<void> _commitPlayerState({
    required GameSessionState current,
    required PlayerState nextPlayer,
    required String message,
    String? activeDateKey,
    HealthSyncStatus? syncStatus,
    CombatResult? combatResult,
    DialogueResult? dialogueResult,
    SecretEventResult? secretEventResult,
    List<ItemQuantity>? gatherDrops,
    bool incrementGatherSequence = false,
    SecretEventDefinition? pendingEncounter,
    bool clearPendingEncounter = false,
    bool persist = true,
    bool showSnackbar = true,
  }) async {
    if (persist) {
      final saveManager = await ref.read(saveManagerProvider.future);
      await saveManager.save(nextPlayer);
    }

    final derived = ref.read(cultivationEngineProvider).computeDerivedStats(
          state: nextPlayer,
          progression: current.catalog.statsProgression,
          itemsById: current.catalog.itemsById,
        );

    state = AsyncData<GameSessionState>(
      current.copyWith(
        player: nextPlayer,
        derivedStats: derived,
        activeDateKey: activeDateKey,
        lastMessage: message,
        lastSyncStatus: syncStatus,
        lastCombatResult: combatResult,
        lastDialogueResult: dialogueResult,
        lastSecretEventResult: secretEventResult,
        lastGatherDrops: gatherDrops,
        lastGatherSequence: incrementGatherSequence
            ? current.lastGatherSequence + 1
            : current.lastGatherSequence,
        pendingEncounter: pendingEncounter,
        clearPendingEncounter: clearPendingEncounter,
        actionSequence: current.actionSequence + 1,
        shouldShowSnackbar: showSnackbar,
      ),
    );
  }
}
