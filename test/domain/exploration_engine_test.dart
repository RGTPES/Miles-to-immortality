import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/exploration_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

class _FixedRandom implements Random {
  _FixedRandom(this._value);
  final double _value;

  @override
  bool nextBool() => _value < 0.5;

  @override
  double nextDouble() => _value;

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
      LevelProgression(
        lv: 2,
        realmName: 'Luyện Bì',
        requiredExp: 150,
        requiredItems: <ItemQuantity>[],
        baseStats: BaseStats(str: 3, dex: 3, con: 4, spi: 0),
        freeStatPoints: 1,
      ),
    ],
  );
}

Map<String, ItemDefinition> _buildItems() {
  return const <String, ItemDefinition>{
    'item_mat_co_chi_huyet': ItemDefinition(
      itemId: 'item_mat_co_chi_huyet',
      name: 'Cỏ Chỉ Huyết',
      category: ItemCategory.material,
      equipSlot: null,
      requirements: null,
      statsBonus: null,
      consumableEffect: null,
      sellPrice: 4,
      description: 'Cỏ.',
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
  };
}

Map<String, NodeDefinition> _buildNodes() {
  return const <String, NodeDefinition>{
    'node_01_thanh_khe_thon': NodeDefinition(
      nodeId: 'node_01_thanh_khe_thon',
      name: 'Thanh Khê Thôn',
      recommendedLv: 1,
      unlockApCost: 0,
      requiredFlags: <String>[],
      connectedNodes: <String>['node_02_bo_suoi_thanh_khe'],
      gatherActivities: <GatherActivity>[],
      secretEvents: <SecretEventDefinition>[],
      enemyIds: <String>[],
      npcIds: <String>[],
      description: 'Làng.',
    ),
    'node_02_bo_suoi_thanh_khe': NodeDefinition(
      nodeId: 'node_02_bo_suoi_thanh_khe',
      name: 'Bờ Suối Thanh Khê',
      recommendedLv: 1,
      unlockApCost: 1,
      requiredFlags: <String>['flag_met_village_hunter'],
      connectedNodes: <String>['node_01_thanh_khe_thon', 'node_03_rung_sau_ngoai_vi'],
      gatherActivities: <GatherActivity>[
        GatherActivity(
          activityId: 'gather_herbs_node_02',
          name: 'Hái cỏ',
          apCost: 1,
          lootTable: <LootDropEntry>[
            LootDropEntry(
              itemId: 'item_mat_co_chi_huyet',
              dropRate: 0.5,
              minQty: 1,
              maxQty: 1,
              pityLimit: 2,
            ),
          ],
        ),
      ],
      secretEvents: <SecretEventDefinition>[
        SecretEventDefinition(
          eventId: 'event_suoi_02',
          title: 'Khe Đá Ven Suối',
          apCost: 2,
          requiredLv: 2,
          requiredFlags: <String>['flag_met_ngu_phu'],
          forbiddenFlags: <String>['flag_event_suoi_02_done'],
          repeatable: false,
          description: 'Khe đá.',
          choices: <SecretEventChoice>[
            SecretEventChoice(
              choiceId: 'choice_check',
              label: 'Kiểm tra',
              requiredStat: StatRequirement(stat: 'dex', minValue: 3),
              hpDelta: -5,
              outcomeText: 'Nhặt được thuốc.',
              rewards: QuestRewards(
                exp: 25,
                silver: 10,
                items: <ItemQuantity>[
                  ItemQuantity(itemId: 'item_med_thang_duoc', quantity: 1),
                ],
                setFlags: <String>['flag_event_suoi_02_done'],
              ),
            ),
          ],
        ),
      ],
      enemyIds: <String>[],
      npcIds: <String>[],
      description: 'Suối.',
    ),
    'node_03_rung_sau_ngoai_vi': NodeDefinition(
      nodeId: 'node_03_rung_sau_ngoai_vi',
      name: 'Rừng Sâu Ngoại Vi',
      recommendedLv: 2,
      unlockApCost: 2,
      requiredFlags: <String>[],
      connectedNodes: <String>['node_02_bo_suoi_thanh_khe'],
      gatherActivities: <GatherActivity>[],
      secretEvents: <SecretEventDefinition>[],
      enemyIds: <String>[],
      npcIds: <String>[],
      description: 'Rừng.',
    ),
  };
}

void main() {
  final progression = _buildProgression();
  final itemsById = _buildItems();
  final nodesById = _buildNodes();
  const engine = ExplorationEngine();

  group('ExplorationEngine', () {
    test('unlocks connected node only when required flags and AP are satisfied, and travels for 0 AP', () {
      final state = PlayerState.initial(initialDate: '2026-12-17')
          .copyWith(currentAp: 2);

      // Missing required flag
      final missingFlag = engine.unlockNode(
        state: state,
        targetNodeId: 'node_02_bo_suoi_thanh_khe',
        nodesById: nodesById,
      );
      expect(missingFlag.success, isFalse);

      // Not connected to any unlocked node (node_03 only connects to locked node_02)
      final notConnected = engine.unlockNode(
        state: state.copyWith(storyFlags: const <String>['flag_met_village_hunter']),
        targetNodeId: 'node_03_rung_sau_ngoai_vi',
        nodesById: nodesById,
      );
      expect(notConnected.success, isFalse);

      // Valid unlock
      final unlocked = engine.unlockNode(
        state: state.copyWith(storyFlags: const <String>['flag_met_village_hunter']),
        targetNodeId: 'node_02_bo_suoi_thanh_khe',
        nodesById: nodesById,
      );
      expect(unlocked.success, isTrue);
      expect(unlocked.state.currentAp, 1);
      expect(
        unlocked.state.nodeStates['node_02_bo_suoi_thanh_khe'],
        NodeStatus.unlocked,
      );
      expect(unlocked.state.currentNodeId, 'node_02_bo_suoi_thanh_khe');

      // Travel to locked node is blocked
      final lockedTravel = engine.travelToNode(
        state: state,
        targetNodeId: 'node_02_bo_suoi_thanh_khe',
      );
      expect(lockedTravel.success, isFalse);

      // Travel back to node_01 costs 0 AP
      final traveled = engine.travelToNode(
        state: unlocked.state,
        targetNodeId: 'node_01_thanh_khe_thon',
      );
      expect(traveled.success, isTrue);
      expect(traveled.state.currentAp, 1);
      expect(traveled.state.currentNodeId, 'node_01_thanh_khe_thon');
    });

    test('gathers resources for 1 AP with pity protection', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentNodeId: 'node_02_bo_suoi_thanh_khe',
        currentAp: 2,
      );

      final miss = engine.gather(
        state: state,
        node: nodesById['node_02_bo_suoi_thanh_khe']!,
        activityId: 'gather_herbs_node_02',
        itemsById: itemsById,
        random: _FixedRandom(0.99),
      );
      expect(miss.success, isTrue);
      expect(miss.state.currentAp, 1);
      expect(miss.droppedItems, isEmpty);
      expect(
        miss.state.pityCounters['gather_herbs_node_02:item_mat_co_chi_huyet'],
        1,
      );

      final pityHit = engine.gather(
        state: miss.state,
        node: nodesById['node_02_bo_suoi_thanh_khe']!,
        activityId: 'gather_herbs_node_02',
        itemsById: itemsById,
        random: _FixedRandom(0.99),
      );
      expect(pityHit.success, isTrue);
      expect(pityHit.state.currentAp, 0);
      expect(pityHit.droppedItems.single.itemId, 'item_mat_co_chi_huyet');
      expect(pityHit.message, contains('Thu thập được: Cỏ Chỉ Huyết x1'));
      expect(pityHit.message, contains('+15 KN Hái Lượm'));
      expect(pityHit.skillExpGained, 15);
      expect(pityHit.skillLeveledUp, isTrue);
      expect(pityHit.newSkillLv, 2);
      expect(pityHit.state.gatherSkillLevel(GatherSkillType.herbalism), 2);
      expect(
        pityHit.state.pityCounters['gather_herbs_node_02:item_mat_co_chi_huyet'],
        0,
      );
    });

    test('triggers non-repeatable secret event once and enforces stat/flag/AP checks', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        lv: 2,
        currentHp: 30,
        currentAp: 3,
        currentNodeId: 'node_02_bo_suoi_thanh_khe',
        storyFlags: const <String>['flag_met_ngu_phu'],
      );

      final triggered = engine.triggerSecretEvent(
        state: state,
        node: nodesById['node_02_bo_suoi_thanh_khe']!,
        eventId: 'event_suoi_02',
        choiceId: 'choice_check',
        progression: progression,
        itemsById: itemsById,
      );
      expect(triggered.success, isTrue);
      expect(triggered.state.currentAp, 1);
      expect(triggered.state.currentHp, 25);
      expect(triggered.state.currentExp, 25);
      expect(triggered.state.silver, 10);
      expect(
        triggered.state.storyFlags,
        contains('flag_event_suoi_02_done'),
      );
      expect(
        triggered.state.storyFlags.contains('flag_event_event_suoi_02_done'),
        isFalse,
      );

      // Cannot repeat when forbidden_flags contains flag_event_suoi_02_done
      final repeat = engine.triggerSecretEvent(
        state: triggered.state.copyWith(currentAp: 5),
        node: nodesById['node_02_bo_suoi_thanh_khe']!,
        eventId: 'event_suoi_02',
        choiceId: 'choice_check',
        progression: progression,
        itemsById: itemsById,
      );
      expect(repeat.success, isFalse);

      // Rejects choice failing required_stat and clamps negative hp_delta to >= 1 HP
      final lowDex = state.copyWith(lv: 1, currentHp: 2);
      final nodeWithLowLvEvent = const NodeDefinition(
        nodeId: 'node_test_trap',
        name: 'Bẫy Đá',
        recommendedLv: 1,
        unlockApCost: 1,
        requiredFlags: <String>[],
        connectedNodes: <String>[],
        gatherActivities: <GatherActivity>[],
        secretEvents: <SecretEventDefinition>[
          SecretEventDefinition(
            eventId: 'event_trap',
            title: 'Bẫy Cổ',
            apCost: 2,
            requiredLv: 1,
            requiredFlags: <String>[],
            forbiddenFlags: <String>[],
            repeatable: false,
            description: 'Bẫy.',
            choices: <SecretEventChoice>[
              SecretEventChoice(
                choiceId: 'choice_dex_hard',
                label: 'Né tránh',
                requiredStat: StatRequirement(stat: 'dex', minValue: 5),
                hpDelta: 0,
                outcomeText: 'Né được.',
                rewards: QuestRewards.empty,
              ),
              SecretEventChoice(
                choiceId: 'choice_take_hit',
                label: 'Chịu đòn',
                requiredStat: null,
                hpDelta: -50,
                outcomeText: 'Bị thương nặng.',
                rewards: QuestRewards.empty,
              ),
            ],
          ),
        ],
        enemyIds: <String>[],
        npcIds: <String>[],
        description: 'Bẫy.',
      );

      final statFailed = engine.triggerSecretEvent(
        state: lowDex,
        node: nodeWithLowLvEvent,
        eventId: 'event_trap',
        choiceId: 'choice_dex_hard',
        progression: progression,
        itemsById: itemsById,
      );
      expect(statFailed.success, isFalse);

      final clamped = engine.triggerSecretEvent(
        state: lowDex,
        node: nodeWithLowLvEvent,
        eventId: 'event_trap',
        choiceId: 'choice_take_hit',
        progression: progression,
        itemsById: itemsById,
      );
      expect(clamped.success, isTrue);
      expect(clamped.state.currentHp, 1);
      expect(clamped.state.storyFlags, contains('flag_event_trap_done'));
    });

    test('reports node lock reasons accurately via getNodeLockReasons', () {
      final base = PlayerState.initial(initialDate: '2026-12-17');
      expect(
        engine.getNodeLockReasons(
          state: base,
          targetNodeId: 'node_01_thanh_khe_thon',
          nodesById: nodesById,
        ),
        isEmpty,
      );
      expect(
        engine.getNodeLockReasons(
          state: base,
          targetNodeId: 'node_02_bo_suoi_thanh_khe',
          nodesById: nodesById,
        ),
        <NodeLockReason>[
          NodeLockReason.missingStoryFlags,
          NodeLockReason.insufficientAp,
        ],
      );
      expect(
        engine.getNodeLockReasons(
          state: base.copyWith(currentAp: 5),
          targetNodeId: 'node_03_rung_sau_ngoai_vi',
          nodesById: nodesById,
        ),
        <NodeLockReason>[NodeLockReason.notAdjacent],
      );
    });

    test('distinguishes secret event completion from exclusive forbiddenFlags and checks choice stats', () {
      const exclusiveEvent = SecretEventDefinition(
        eventId: 'event_branch',
        title: 'Ngã Rẽ',
        apCost: 2,
        requiredLv: 1,
        requiredFlags: <String>[],
        forbiddenFlags: <String>['flag_other_branch_locked', 'flag_branch_done'],
        repeatable: false,
        description: 'Nhánh loại trừ.',
        choices: <SecretEventChoice>[
          SecretEventChoice(
            choiceId: 'c1',
            label: 'Chọn',
            requiredStat: StatRequirement(stat: 'str', minValue: 5),
            hpDelta: 0,
            outcomeText: 'Xong.',
            rewards: QuestRewards(
              exp: 10,
              silver: 5,
              items: <ItemQuantity>[],
              setFlags: <String>['flag_branch_done'],
            ),
          ),
        ],
      );

      final blockedByOther = PlayerState.initial(initialDate: '2026-12-17')
          .copyWith(storyFlags: const <String>['flag_other_branch_locked']);
      expect(
        engine.isSecretEventCompleted(
          state: blockedByOther,
          event: exclusiveEvent,
        ),
        isFalse,
      );
      expect(
        engine.canTriggerSecretEvent(
          state: blockedByOther.copyWith(currentAp: 5),
          event: exclusiveEvent,
        ),
        isFalse,
      );

      final completed = PlayerState.initial(initialDate: '2026-12-17')
          .copyWith(storyFlags: const <String>['flag_branch_done']);
      expect(
        engine.isSecretEventCompleted(
          state: completed,
          event: exclusiveEvent,
        ),
        isTrue,
      );

      const weakDerived = DerivedStats(
        str: 3,
        dex: 2,
        con: 2,
        spi: 0,
        maxHp: 20,
        atk: 3,
        def: 1,
        spd: 2,
      );
      const strongDerived = DerivedStats(
        str: 5,
        dex: 2,
        con: 2,
        spi: 0,
        maxHp: 20,
        atk: 5,
        def: 1,
        spd: 2,
      );
      expect(engine.getStatValue(weakDerived, 'str'), 3);
      expect(
        engine.meetsChoiceStatRequirement(
          derived: weakDerived,
          choice: exclusiveEvent.choices.first,
        ),
        isFalse,
      );
      expect(
        engine.meetsChoiceStatRequirement(
          derived: strongDerived,
          choice: exclusiveEvent.choices.first,
        ),
        isTrue,
      );
    });

    test('rollRandomEncounter enforces source filtering, pity limit, reset, and choice.apCost', () {
      const encounterNode = NodeDefinition(
        nodeId: 'node_02_bo_suoi_thanh_khe',
        name: 'Bờ Suối',
        recommendedLv: 1,
        unlockApCost: 1,
        requiredFlags: <String>[],
        connectedNodes: <String>[],
        gatherActivities: <GatherActivity>[],
        secretEvents: <SecretEventDefinition>[
          SecretEventDefinition(
            eventId: 'enc_suoi',
            title: 'Hang Đá Bất Ngờ',
            triggerMode: SecretEventTriggerMode.encounter,
            triggerSources: <String>['gather'],
            triggerChance: 0.25,
            pityLimit: 2,
            apCost: 0,
            requiredLv: 1,
            requiredFlags: <String>[],
            forbiddenFlags: <String>['flag_enc_suoi_done'],
            repeatable: false,
            description: 'Kỳ ngộ ngẫu nhiên.',
            choices: <SecretEventChoice>[
              SecretEventChoice(
                choiceId: 'choice_free',
                label: 'Nhặt ngoài cửa',
                apCost: 0,
                requiredStat: null,
                hpDelta: 0,
                outcomeText: 'Nhặt được bạc.',
                rewards: QuestRewards(
                  exp: 10,
                  silver: 5,
                  items: <ItemQuantity>[],
                  setFlags: <String>['flag_enc_suoi_done'],
                ),
              ),
              SecretEventChoice(
                choiceId: 'choice_deep',
                label: 'Đi sâu',
                apCost: 2,
                requiredStat: null,
                hpDelta: 0,
                outcomeText: 'Nhặt được thuốc.',
                rewards: QuestRewards(
                  exp: 30,
                  silver: 15,
                  items: <ItemQuantity>[],
                  setFlags: <String>['flag_enc_suoi_done'],
                ),
              ),
            ],
          ),
        ],
        enemyIds: <String>[],
        npcIds: <String>[],
        description: 'Suối.',
      );

      final baseState = PlayerState.initial(initialDate: '2026-12-28').copyWith(
        currentAp: 1,
      );

      // Wrong source ('combat') never triggers or increments pity
      final wrongSource = engine.rollRandomEncounter(
        state: baseState,
        node: encounterNode,
        source: 'combat',
        random: _FixedRandom(0.01),
      );
      expect(wrongSource.triggeredEvent, isNull);
      expect(wrongSource.state.pityCounters, isEmpty);

      // First miss increments pity counter to 1
      final miss = engine.rollRandomEncounter(
        state: baseState,
        node: encounterNode,
        source: 'gather',
        random: _FixedRandom(0.99),
      );
      expect(miss.triggeredEvent, isNull);
      expect(miss.state.pityCounters['encounter:enc_suoi'], 1);

      // Second roll hits pityLimit (2) even with 0.99 and resets counter to 0
      final pityHit = engine.rollRandomEncounter(
        state: miss.state,
        node: encounterNode,
        source: 'gather',
        random: _FixedRandom(0.99),
      );
      expect(pityHit.triggeredEvent?.eventId, 'enc_suoi');
      expect(pityHit.state.pityCounters['encounter:enc_suoi'], 0);

      // Deep choice costs 2 AP -> rejected at 1 AP
      final deepFail = engine.triggerSecretEvent(
        state: pityHit.state,
        node: encounterNode,
        eventId: 'enc_suoi',
        choiceId: 'choice_deep',
        progression: progression,
        itemsById: itemsById,
      );
      expect(deepFail.success, isFalse);

      // Safe choice costs 0 AP -> succeeds and marks completed
      final freeOk = engine.triggerSecretEvent(
        state: pityHit.state,
        node: encounterNode,
        eventId: 'enc_suoi',
        choiceId: 'choice_free',
        progression: progression,
        itemsById: itemsById,
      );
      expect(freeOk.success, isTrue);
      expect(freeOk.state.currentAp, 1);
      expect(freeOk.state.storyFlags, contains('flag_enc_suoi_done'));

      // Completed encounter no longer rolls
      final afterDone = engine.rollRandomEncounter(
        state: freeOk.state,
        node: encounterNode,
        source: 'gather',
        random: _FixedRandom(0.01),
      );
      expect(afterDone.triggeredEvent, isNull);

      // visibleHiddenEvents hides encounter events and locked hidden sites
      expect(
        engine.visibleHiddenEvents(state: baseState, node: encounterNode),
        isEmpty,
      );
    });

    test('hex movement charges 150/25 steps, expands BFS fog, updates currentNodeId, and blocks locked gates', () {
      final map = WorldMapDefinition(
        mapId: 'mini',
        regionName: 'Mini',
        visionRadius: 2,
        zones: const <MapZone>[
          MapZone(
            zoneId: 'node_01_thanh_khe_thon',
            name: 'Thanh Khê Thôn',
            isHub: true,
            labelQ: 0,
            labelR: 0,
            spawnQ: 0,
            spawnR: 0,
          ),
          MapZone(
            zoneId: 'node_02_bo_suoi_thanh_khe',
            name: 'Bờ Suối Thanh Khê',
            isHub: false,
            labelQ: 2,
            labelR: 0,
            spawnQ: 2,
            spawnR: 0,
          ),
        ],
        tiles: const <HexTile>[
          HexTile(q: 0, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.path, walkable: true),
          HexTile(q: 1, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.bridge, walkable: true, gateRequiredFlags: <String>['flag_open']),
          HexTile(q: 2, r: 0, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
          HexTile(q: 3, r: 0, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
        ],
        pois: const <MapPoi>[
          MapPoi(poiId: 'p1', type: MapPoiType.npc, targetId: 'npc_1', zoneId: 'node_01_thanh_khe_thon', q: 0, r: 0),
          MapPoi(poiId: 'p2', type: MapPoiType.npc, targetId: 'npc_2', zoneId: 'node_02_bo_suoi_thanh_khe', q: 3, r: 0),
        ],
      );

      final fresh = engine.ensureInitializedOnWorldMap(
        state: PlayerState.initial(initialDate: '2026-12-17'),
        worldMap: map,
      );
      expect(fresh.playerHex, const HexCoord(0, 0));
      expect(fresh.revealedTiles, containsAll(<String>['0,0', '1,0']));
      expect(fresh.revealedTiles, isNot(contains('2,0')));

      // Locked gate rejects move
      final blocked = engine.moveAlongPath(
        state: fresh,
        path: const <HexCoord>[HexCoord(1, 0)],
        worldMap: map,
      );
      expect(blocked.success, isFalse);

      // Unlock flag -> move into revealed bridge (25) -> move into shrouded grass (150)
      final withFlag = fresh.copyWith(
        storyFlags: const <String>['flag_open'],
        stepBank: 200,
      );
      final moved = engine.moveAlongPath(
        state: withFlag,
        path: const <HexCoord>[HexCoord(1, 0), HexCoord(2, 0)],
        worldMap: map,
      );
      expect(moved.success, isTrue);
      expect(moved.state.stepBank, 25); // 200 - 25 - 150
      expect(moved.state.currentNodeId, 'node_02_bo_suoi_thanh_khe');
      expect(moved.state.nodeStates['node_02_bo_suoi_thanh_khe'], NodeStatus.unlocked);
      expect(moved.state.revealedTiles, contains('3,0'));

      // Exact-tile proximity check (distance == 0 required; distance 1 is false!)
      expect(
        engine.isWithinInteractionRange(state: moved.state, poi: map.pois[1], worldMap: map),
        isFalse,
      );
      expect(
        engine.isWithinInteractionRange(
          state: moved.state.copyWith(playerHexQ: 3, playerHexR: 0),
          poi: map.pois[1],
          worldMap: map,
        ),
        isTrue,
      );
      expect(
        engine.isWithinInteractionRange(state: moved.state, poi: map.pois[0], worldMap: map),
        isFalse,
      );

      // Legacy v1.2 migration reveals entire unlocked/cleared zones
      final legacy = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentNodeId: 'node_02_bo_suoi_thanh_khe',
        nodeStates: const <String, NodeStatus>{
          'node_01_thanh_khe_thon': NodeStatus.cleared,
          'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
        },
        revealedTiles: const <String>[],
      );
      final migrated = engine.ensureInitializedOnWorldMap(state: legacy, worldMap: map);
      expect(migrated.playerHex, const HexCoord(2, 0));
      expect(migrated.revealedTiles, containsAll(<String>['0,0', '1,0', '2,0', '3,0']));
    });

    test('isWithinInteractionRange allows fishing POIs from adjacent walkable land (distance == 1) and rejects water or distance >= 2', () {
      const engine = ExplorationEngine();
      final map = WorldMapDefinition(
        mapId: 'fishing_test',
        regionName: 'Test',
        visionRadius: 2,
        zones: const <MapZone>[
          MapZone(
            zoneId: 'node_01_thanh_khe_thon',
            name: 'Thanh Khê Thôn',
            isHub: true,
            labelQ: 0,
            labelR: 0,
            spawnQ: 0,
            spawnR: 0,
          ),
        ],
        tiles: const <HexTile>[
          HexTile(q: 0, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.grass, walkable: true),
          HexTile(q: 1, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.grass, walkable: true),
          HexTile(q: 2, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.water, walkable: false),
          HexTile(q: 3, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.water, walkable: true),
        ],
        pois: const <MapPoi>[
          MapPoi(
            poiId: 'poi_fish',
            type: MapPoiType.gather,
            targetId: 'gather_fish_node_01',
            zoneId: 'node_01_thanh_khe_thon',
            q: 2,
            r: 0,
          ),
          MapPoi(
            poiId: 'poi_herb',
            type: MapPoiType.gather,
            targetId: 'gather_herbs_node_01',
            zoneId: 'node_01_thanh_khe_thon',
            q: 1,
            r: 0,
          ),
        ],
      );
      final fishPoi = map.pois[0];
      final herbPoi = map.pois[1];
      final base = PlayerState.initial(initialDate: '2026-12-30');

      // Distance 2 -> false
      expect(engine.isWithinInteractionRange(state: base.copyWith(playerHexQ: 0, playerHexR: 0), poi: fishPoi, worldMap: map), isFalse);
      // Distance 1 on walkable land -> TRUE for fishing, FALSE for land herb
      expect(engine.isWithinInteractionRange(state: base.copyWith(playerHexQ: 1, playerHexR: 0), poi: fishPoi, worldMap: map), isTrue);
      expect(engine.isWithinInteractionRange(state: base.copyWith(playerHexQ: 0, playerHexR: 0), poi: herbPoi, worldMap: map), isFalse);
      expect(engine.isWithinInteractionRange(state: base.copyWith(playerHexQ: 1, playerHexR: 0), poi: herbPoi, worldMap: map), isTrue);
      // Standing on water at distance 1 -> FALSE for fishing
      expect(engine.isWithinInteractionRange(state: base.copyWith(playerHexQ: 3, playerHexR: 0), poi: fishPoi, worldMap: map), isFalse);
    });

    test('restAtInn restores full HP for silver at 0 AP and rejects full HP or insufficient silver', () {
      const derived = DerivedStats(
        str: 2,
        dex: 2,
        con: 2,
        spi: 0,
        maxHp: 20,
        atk: 2,
        def: 1,
        spd: 2,
      );

      final fullHp = PlayerState.initial(initialDate: '2026-12-29').copyWith(
        currentHp: 20,
        silver: 50,
        currentAp: 3,
      );
      final rejectFull = engine.restAtInn(
        state: fullHp,
        silverCost: 5,
        derived: derived,
      );
      expect(rejectFull.success, isFalse);
      expect(rejectFull.state.silver, 50);

      final poor = fullHp.copyWith(currentHp: 8, silver: 4);
      final rejectPoor = engine.restAtInn(
        state: poor,
        silverCost: 5,
        derived: derived,
      );
      expect(rejectPoor.success, isFalse);
      expect(rejectPoor.state.currentHp, 8);
      expect(rejectPoor.state.silver, 4);

      final hurt = fullHp.copyWith(currentHp: 8, silver: 12);
      final ok = engine.restAtInn(
        state: hurt,
        silverCost: 5,
        derived: derived,
      );
      expect(ok.success, isTrue);
      expect(ok.state.currentHp, 20);
      expect(ok.state.silver, 7);
      expect(ok.state.currentAp, 3);
      expect(ok.message, contains('20'));
      expect(ok.message, contains('5'));
    });

    test('enforces max gather charges (2-3x), depletes cleanly, respawns on walking 150 steps or Inn rest, and checks gather skill levels & +1 bonus yield', () {
      const node = NodeDefinition(
        nodeId: 'node_test_gather',
        name: 'Rừng Thử Nghiệm',
        recommendedLv: 1,
        unlockApCost: 0,
        requiredFlags: <String>[],
        connectedNodes: <String>[],
        gatherActivities: <GatherActivity>[
          GatherActivity(
            activityId: 'gather_wood_test',
            name: 'Chặt cây thử',
            apCost: 1,
            skillType: GatherSkillType.woodcutting,
            requiredSkillLv: 1,
            maxCharges: 2,
            lootTable: <LootDropEntry>[
              LootDropEntry(
                itemId: 'item_mat_co_chi_huyet',
                dropRate: 1.0,
                minQty: 1,
                maxQty: 1,
                pityLimit: 1,
              ),
            ],
          ),
          GatherActivity(
            activityId: 'gather_wood_high',
            name: 'Chặt cây bậc cao',
            apCost: 1,
            skillType: GatherSkillType.woodcutting,
            requiredSkillLv: 2,
            maxCharges: 2,
            lootTable: <LootDropEntry>[
              LootDropEntry(
                itemId: 'item_mat_co_chi_huyet',
                dropRate: 1.0,
                minQty: 1,
                maxQty: 1,
                pityLimit: 1,
              ),
            ],
          ),
        ],
        secretEvents: <SecretEventDefinition>[],
        enemyIds: <String>[],
        npcIds: <String>[],
        description: 'Test.',
      );

      final map = WorldMapDefinition(
        mapId: 'respawn_map',
        regionName: 'Test',
        visionRadius: 2,
        zones: const <MapZone>[
          MapZone(
            zoneId: 'node_test_gather',
            name: 'Test',
            isHub: true,
            labelQ: 0,
            labelR: 0,
            spawnQ: 0,
            spawnR: 0,
          ),
        ],
        tiles: const <HexTile>[
          HexTile(q: 0, r: 0, zoneId: 'node_test_gather', terrain: HexTerrain.grass, walkable: true),
          HexTile(q: 1, r: 0, zoneId: 'node_test_gather', terrain: HexTerrain.grass, walkable: true),
        ],
        pois: const <MapPoi>[],
      );

      var state = PlayerState.initial(initialDate: '2026-12-29').copyWith(
        currentAp: 10,
        silver: 50,
        currentHp: 10,
        stepBank: 500,
        revealedTiles: const <String>['0,0'], // (1,0) unrevealed => 150 steps
      );

      // Skill Lv 1 cannot gather Lv 2 wood node
      final locked = engine.gather(
        state: state,
        node: node,
        activityId: 'gather_wood_high',
        itemsById: itemsById,
        random: _FixedRandom(0.0),
      );
      expect(locked.success, isFalse);
      expect(locked.state.currentAp, 10);

      // Gather 2 times -> depletes after 2nd charge, also levels woodcutting 1 -> 2 (15+15=30 EXP)
      final g1 = engine.gather(
        state: state,
        node: node,
        activityId: 'gather_wood_test',
        itemsById: itemsById,
        random: _FixedRandom(0.0),
      );
      expect(g1.success, isTrue);
      expect(engine.remainingGatherCharges(state: g1.state, activity: node.gatherActivities.first), 1);

      final g2 = engine.gather(
        state: g1.state,
        node: node,
        activityId: 'gather_wood_test',
        itemsById: itemsById,
        random: _FixedRandom(0.0),
      );
      expect(g2.success, isTrue);
      expect(g2.skillLeveledUp, isTrue);
      expect(g2.state.gatherSkillLevel(GatherSkillType.woodcutting), 2);
      expect(engine.remainingGatherCharges(state: g2.state, activity: node.gatherActivities.first), 0);
      expect(g2.state.gatherRemainingRespawnSteps('gather_wood_test'), 150);

      // 3rd attempt rejected without consuming AP
      final depleted = engine.gather(
        state: g2.state,
        node: node,
        activityId: 'gather_wood_test',
        itemsById: itemsById,
        random: _FixedRandom(0.0),
      );
      expect(depleted.success, isFalse);
      expect(depleted.state.currentAp, g2.state.currentAp);

      // Walking 150 steps (stepping onto unrevealed (1,0)) replenishes the node!
      final walked = engine.moveAlongPath(
        state: g2.state,
        path: const <HexCoord>[HexCoord(1, 0)],
        worldMap: map,
      );
      expect(walked.success, isTrue);
      expect(
        engine.remainingGatherCharges(state: walked.state, activity: node.gatherActivities.first),
        2,
      );

      // Skill Lv 3 (+2 above req Lv 1) grants +1 bonus yield!
      final lv3 = walked.state.copyWith(
        gatherSkillLevels: const <String, int>{'woodcutting': 3},
        gatherChargesUsed: const <String, int>{'gather_wood_test': 2},
        gatherRespawnSteps: const <String, int>{'gather_wood_test': 120},
      );
      final rested = engine.restAtInn(
        state: lv3,
        silverCost: 5,
        derived: const DerivedStats(str: 2, dex: 2, con: 2, spi: 0, maxHp: 20, atk: 2, def: 1, spd: 2),
      );
      expect(rested.success, isTrue);
      expect(rested.state.gatherChargesUsed, isEmpty);
      expect(rested.state.gatherRespawnSteps, isEmpty);

      final bonusGather = engine.gather(
        state: rested.state,
        node: node,
        activityId: 'gather_wood_test',
        itemsById: itemsById,
        random: _FixedRandom(0.0),
      );
      expect(bonusGather.success, isTrue);
      expect(bonusGather.droppedItems.single.quantity, 2); // base 1 + 1 bonus!
    });
  });
}
