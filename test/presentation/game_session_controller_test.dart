import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';
import 'package:miles_to_immortality/data/repositories/save_manager.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async {
    final content = _files[key];
    if (content == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(content));
  }
}

class _FakePermissionClient implements ActivityPermissionClient {
  _FakePermissionClient({required this.granted});
  final bool granted;

  @override
  Future<bool> isActivityRecognitionGranted() async => granted;

  @override
  Future<bool> requestActivityRecognition() async => granted;
}

class _FakeHealthClient implements HealthPlatformClient {
  _FakeHealthClient({
    this.available = true,
    this.stepsByDay = const <String, int>{},
    this.stepsGate,
    this.onGetStepsEntered,
  });

  bool available;
  Map<String, int> stepsByDay;
  Completer<void>? stepsGate;
  Completer<void>? onGetStepsEntered;

  @override
  Future<void> configure() async {}

  @override
  Future<bool> isHealthConnectAvailable() async => available;

  @override
  Future<bool> hasStepsPermission() async => true;

  @override
  Future<bool> requestStepsPermission() async => true;

  @override
  Future<int> getTotalStepsInInterval(DateTime start, DateTime end) async {
    final entered = onGetStepsEntered;
    if (entered != null && !entered.isCompleted) {
      entered.complete();
    }
    final gate = stepsGate;
    if (gate != null) {
      await gate.future;
    }
    final key = HealthStepService.formatDateKey(start);
    return stepsByDay[key] ?? 0;
  }
}

class _FixedRandom implements Random {
  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.99;

  @override
  int nextInt(int max) => 0;
}

AssetDataRepository _buildFakeRepository() {
  return AssetDataRepository(
    bundle: _FakeAssetBundle(<String, String>{
      AssetDataRepository.statsProgressionPath: jsonEncode(<String, dynamic>{
        'step_rewards': <String, dynamic>{
          'milestone_1000_exp': 30,
          'milestone_2000_exp': 50,
          'secluded_cultivation_exp_per_ap': 25,
        },
        'levels': <Map<String, dynamic>>[
          <String, dynamic>{
            'lv': 1,
            'realm_name': 'Phàm Nhân',
            'required_exp': 0,
            'required_items': <Map<String, dynamic>>[],
            'base_stats': <String, dynamic>{
              'str': 2,
              'dex': 2,
              'con': 2,
              'spi': 0,
            },
            'free_stat_points': 0,
          },
          <String, dynamic>{
            'lv': 2,
            'realm_name': 'Phàm Thể - Luyện Bì',
            'required_exp': 100,
            'required_items': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_med_thang_duoc_luyen_bi',
                'quantity': 1,
              },
            ],
            'base_stats': <String, dynamic>{
              'str': 3,
              'dex': 3,
              'con': 4,
              'spi': 0,
            },
            'free_stat_points': 1,
          },
        ],
      }),
      AssetDataRepository.nodesPath: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'node_id': 'node_01_thanh_khe_thon',
          'name': 'Thanh Khê Thôn',
          'recommended_lv': 1,
          'unlock_ap_cost': 0,
          'required_flags': <String>[],
          'connected_nodes': <String>['node_02_bo_suoi_thanh_khe'],
          'gather_activities': <Map<String, dynamic>>[
            <String, dynamic>{
              'activity_id': 'gather_herbs_node_01',
              'name': 'Hái cỏ',
              'ap_cost': 1,
              'loot_table': <Map<String, dynamic>>[
                <String, dynamic>{
                  'item_id': 'item_mat_co_chi_huyet',
                  'drop_rate': 1.0,
                  'min_qty': 2,
                  'max_qty': 2,
                  'pity_limit': 1,
                },
              ],
            },
          ],
          'secret_events': <Map<String, dynamic>>[
            <String, dynamic>{
              'event_id': 'event_01',
              'title': 'Bụi Lau Rìa Thôn',
              'ap_cost': 2,
              'required_lv': 1,
              'required_flags': <String>[],
              'forbidden_flags': <String>[],
              'repeatable': false,
              'description': 'Bụi lau.',
              'choices': <Map<String, dynamic>>[
                <String, dynamic>{
                  'choice_id': 'choice_01',
                  'label': 'Tìm kiếm',
                  'required_stat': null,
                  'hp_delta': 0,
                  'outcome_text': 'Nhặt được bạc.',
                  'rewards': <String, dynamic>{
                    'exp': 20,
                    'silver': 10,
                    'items': <Map<String, dynamic>>[],
                    'set_flags': <String>['flag_event_01_done'],
                  },
                },
              ],
            },
          ],
          'enemy_ids': <String>[],
          'npc_ids': <String>['npc_truong_thon'],
          'available_stations': <String>['y_quan', 'tiem_ren'],
          'max_craft_tier': 4,
          'description': 'Làng yên bình.',
        },
        <String, dynamic>{
          'node_id': 'node_02_bo_suoi_thanh_khe',
          'name': 'Bờ Suối Thanh Khê',
          'recommended_lv': 1,
          'unlock_ap_cost': 1,
          'required_flags': <String>['flag_met_truong_thon'],
          'connected_nodes': <String>['node_01_thanh_khe_thon'],
          'gather_activities': <Map<String, dynamic>>[],
          'secret_events': <Map<String, dynamic>>[],
          'enemy_ids': <String>['enemy_boss_mang_xa', 'enemy_khung_long_boss'],
          'npc_ids': <String>[],
          'description': 'Bờ suối.',
        },
      ]),
      AssetDataRepository.questsPath: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'quest_id': 'quest_main_01',
          'title': 'Dọn Rắn Ven Suối',
          'type': 'main',
          'giver_npc_id': 'npc_truong_thon',
          'required_lv': 1,
          'required_flags': <String>['flag_met_truong_thon'],
          'objectives': <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'kill',
              'target_id': 'enemy_boss_mang_xa',
              'required_count': 1,
            },
          ],
          'rewards': <String, dynamic>{
            'exp': 50,
            'silver': 20,
            'items': <Map<String, dynamic>>[],
            'set_flags': <String>['flag_quest_01_done'],
          },
          'description': 'Hạ mãng xà.',
        },
      ]),
      AssetDataRepository.npcsPath: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'npc_id': 'npc_truong_thon',
          'name': 'Trưởng Thôn',
          'node_id': 'node_01_thanh_khe_thon',
          'dialogues': <Map<String, dynamic>>[
            <String, dynamic>{
              'dialogue_id': 'dlg_01',
              'required_flags': <String>[],
              'forbidden_flags': <String>['flag_met_truong_thon'],
              'text': 'Chào mừng.',
              'set_flags': <String>['flag_met_truong_thon'],
            },
          ],
        },
      ]),
      AssetDataRepository.itemsPath: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'item_id': 'item_mat_co_chi_huyet',
          'name': 'Cỏ Chỉ Huyết',
          'category': 'material',
          'equip_slot': null,
          'requirements': null,
          'stats_bonus': null,
          'consumable_effect': null,
          'sell_price': 5,
          'description': 'Thảo dược.',
        },
        <String, dynamic>{
          'item_id': 'item_med_thang_duoc_luyen_bi',
          'name': 'Thang Dược Luyện Bì',
          'category': 'consumable',
          'equip_slot': null,
          'requirements': null,
          'stats_bonus': null,
          'consumable_effect': <String, dynamic>{
            'heal_hp': 10,
            'grant_exp': 0,
            'grant_stat_points': 0,
          },
          'sell_price': 15,
          'description': 'Thuốc rèn bì.',
        },
        <String, dynamic>{
          'item_id': 'item_wpn_dao_san_cu',
          'name': 'Dao Săn Cũ',
          'category': 'equipment',
          'equip_slot': 'weapon',
          'requirements': <String, dynamic>{
            'lv': 1,
            'req_str': 2,
            'req_dex': 2,
          },
          'stats_bonus': <String, dynamic>{
            'atk': 3,
            'def': 0,
            'max_hp': 0,
            'spd': 1,
          },
          'consumable_effect': null,
          'sell_price': 10,
          'description': 'Dao cũ.',
        },
      ]),
      AssetDataRepository.recipesPath: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'recipe_id': 'recipe_thang_duoc',
          'name': 'Sắc Thang Dược Luyện Bì',
          'station': 'y_quan',
          'silver_cost': 10,
          'ingredients': <Map<String, dynamic>>[
            <String, dynamic>{
              'item_id': 'item_mat_co_chi_huyet',
              'quantity': 2,
            },
          ],
          'result_item_id': 'item_med_thang_duoc_luyen_bi',
          'result_quantity': 1,
        },
      ]),
      AssetDataRepository.worldMapPath: jsonEncode(<String, dynamic>{
        'map_id': 'empty_test',
        'region_name': 'Test',
        'vision_radius': 2,
        'zones': const <Map<String, dynamic>>[],
        'tiles': const <Map<String, dynamic>>[],
        'pois': const <Map<String, dynamic>>[],
      }),
      AssetDataRepository.enemiesPath: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'enemy_id': 'enemy_boss_mang_xa',
          'name': 'Mãng Xà Khe Suối',
          'lv': 1,
          'is_boss': true,
          'stats': <String, dynamic>{
            'max_hp': 4,
            'atk': 1,
            'def': 0,
            'spd': 1,
            'crit_rate': 0.0,
          },
          'silver_reward': 15,
          'exp_reward': 25,
          'loot_table': <Map<String, dynamic>>[],
        },
        <String, dynamic>{
          'enemy_id': 'enemy_khung_long_boss',
          'name': 'Thú Vương Bất Bại',
          'lv': 8,
          'is_boss': true,
          'stats': <String, dynamic>{
            'max_hp': 500,
            'atk': 50,
            'def': 20,
            'spd': 20,
            'crit_rate': 0.0,
          },
          'silver_reward': 100,
          'exp_reward': 100,
          'loot_table': <Map<String, dynamic>>[],
        },
      ]),
    }),
  );
}

void main() {
  late Directory tempDir;
  late Box<String> box;
  late SaveManager saveManager;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mti_provider_test_');
    Hive.init(tempDir.path);
    box = await Hive.openBox<String>('test_provider_save_box');
    saveManager = SaveManager.fromBox(box);
  });

  tearDown(() async {
    await box.close();
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  ProviderContainer createContainer({
    bool hcAvailable = true,
    bool permissionGranted = true,
    Map<String, int> stepsByDay = const <String, int>{},
    DateTime Function()? clock,
    _FakeHealthClient? healthClient,
  }) {
    final fixedNow = DateTime(2026, 12, 17, 10, 0);
    final client = healthClient ??
        _FakeHealthClient(
          available: hcAvailable,
          stepsByDay: stepsByDay,
        );
    return ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(clock ?? () => fixedNow),
        randomProvider.overrideWithValue(_FixedRandom()),
        assetDataRepositoryProvider.overrideWithValue(_buildFakeRepository()),
        saveManagerProvider.overrideWith((Ref ref) async => saveManager),
        healthStepServiceProvider.overrideWithValue(
          HealthStepService(
            healthClient: client,
            permissionClient: _FakePermissionClient(granted: permissionGranted),
          ),
        ),
      ],
    );
  }

  group('GameSessionController', () {
    test('initializes catalog & default PlayerState, syncs Health Connect and DebugStepSimulator with auto-save', () async {
      final container = createContainer(
        stepsByDay: const <String, int>{'2026-12-17': 2000},
      );
      addTearDown(container.dispose);

      final initial = await container.read(gameSessionControllerProvider.future);
      expect(initial.player.lv, 1);
      expect(initial.derivedStats.maxHp, 20);

      final controller = container.read(gameSessionControllerProvider.notifier);
      await controller.syncHealthSteps();

      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentAp, 2);
      expect(current.player.currentExp, 80);
      expect(current.lastSyncStatus, HealthSyncStatus.synced);
      expect(saveManager.load()?.currentAp, 2);

      await controller.simulateDebugSteps(1000);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentAp, 3);
      expect(saveManager.load()?.currentAp, 3);
    });

    test('handles Health Connect unavailable and permission denied defensively with proper error messages', () async {
      final unavailableContainer = createContainer(hcAvailable: false);
      addTearDown(unavailableContainer.dispose);

      await unavailableContainer.read(gameSessionControllerProvider.future);
      final unavailableCtrl =
          unavailableContainer.read(gameSessionControllerProvider.notifier);
      await unavailableCtrl.syncHealthSteps();

      final unavailableState =
          unavailableContainer.read(gameSessionControllerProvider).requireValue;
      expect(
        unavailableState.lastSyncStatus,
        HealthSyncStatus.healthConnectUnavailable,
      );
      expect(unavailableState.lastMessage, GameMessages.healthConnectUnavailable);
      expect(unavailableState.lastMessage, isNot(contains('+0 AP')));
      expect(unavailableState.player.currentAp, 0);

      final deniedContainer = createContainer(permissionGranted: false);
      addTearDown(deniedContainer.dispose);

      await deniedContainer.read(gameSessionControllerProvider.future);
      final deniedCtrl =
          deniedContainer.read(gameSessionControllerProvider.notifier);
      await deniedCtrl.syncHealthSteps();

      final deniedState =
          deniedContainer.read(gameSessionControllerProvider).requireValue;
      expect(deniedState.lastSyncStatus, HealthSyncStatus.permissionDenied);
      expect(deniedState.lastMessage, GameMessages.healthPermissionDenied);
      expect(deniedState.lastMessage, isNot(contains('+0 AP')));
    });

    test('blocks fighting enemies and talking to NPCs not located at current_node_id', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      // Player starts at node_01; enemy_boss_mang_xa is at node_02
      await controller.fightEnemy('enemy_boss_mang_xa');
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.lastMessage, GameMessages.enemyNotAtCurrentNode);
      expect(current.lastCombatResult, isNull);
      expect(current.player.silver, 0);
      expect(saveManager.load(), isNull);

      // Move player to node_02, then try talking to node_01 NPC
      await controller.simulateDebugSteps(2000);
      await controller.talkToNpc('npc_truong_thon');
      await controller.unlockNode('node_02_bo_suoi_thanh_khe');
      final beforeTalkFlags = List<String>.from(
        container.read(gameSessionControllerProvider).requireValue.player.storyFlags,
      );
      await controller.talkToNpc('npc_truong_thon');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.lastMessage, GameMessages.npcNotAtCurrentNode);
      expect(current.player.storyFlags, equals(beforeTalkFlags));
    });

    test('victory against boss updates kill quest, marks node cleared, and auto-saves; defeat preserves progress & recovers 30% maxHp', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      await controller.simulateDebugSteps(2000); // 2 AP, 80 EXP
      await controller.talkToNpc('npc_truong_thon');
      await controller.acceptQuest('quest_main_01');
      await controller.unlockNode('node_02_bo_suoi_thanh_khe');

      // Win against node_02 boss
      await controller.fightEnemy('enemy_boss_mang_xa');
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.lastCombatResult?.victory, isTrue);
      expect(
        current.player.nodeStates['node_02_bo_suoi_thanh_khe'],
        NodeStatus.cleared,
      );
      expect(
        current.player.activeQuests['quest_main_01']?['kill:enemy_boss_mang_xa'],
        1,
      );
      expect(saveManager.load()?.silver, 15);

      await controller.completeQuest('quest_main_01');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.completedQuestIds, contains('quest_main_01'));
      expect(current.player.silver, 35);

      // Defeat against impossible boss preserves silver/ap/quests and sets HP = ceil(20 * 0.3) = 6
      await controller.fightEnemy('enemy_khung_long_boss');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.lastCombatResult?.victory, isFalse);
      expect(current.player.currentHp, 6);
      expect(current.player.silver, 35);
      expect(current.player.currentAp, 1);
      expect(saveManager.load()?.currentHp, 6);
    });

    test('supports gather, secret event, 0-AP crafting, inventory equip/sell, secluded cultivation, and breakthrough with auto-save', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      await controller.simulateDebugSteps(5000); // 5 AP, 80 EXP
      await controller.gather('gather_herbs_node_01'); // 4 AP, +2 herbs
      var gatherState = container.read(gameSessionControllerProvider).requireValue;
      expect(gatherState.lastMessage, contains('Thu thập được: Cỏ Chỉ Huyết x2'));
      expect(gatherState.lastGatherDrops.single.itemId, 'item_mat_co_chi_huyet');
      expect(gatherState.lastGatherSequence, 1);
      await controller.triggerSecretEvent('event_01', 'choice_01'); // 2 AP, +20 EXP, +10 silver

      // Secluded cultivation 2 AP => 0 AP left, +50 EXP (total 150 EXP)
      await controller.secludedCultivation(2);
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentAp, 0);
      expect(current.player.currentExp, 150);

      // Crafting works at 0 AP!
      await controller.craftRecipe('recipe_thang_duoc');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentAp, 0);
      expect(current.player.silver, 0);
      expect(
        current.player.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_med_thang_duoc_luyen_bi',
        ),
        isTrue,
      );

      // Breakthrough Lv 1 -> Lv 2
      await controller.attemptBreakthrough();
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.lv, 2);
      expect(current.player.unspentStatPoints, 1);
      expect(current.derivedStats.maxHp, 30); // con=4 => 10 + 20

      await controller.allocateStatPoint(AllocatableAttribute.str);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.bonusStr, 1);
      expect(current.player.unspentStatPoints, 0);
      expect(saveManager.load()?.lv, 2);
      expect(saveManager.load()?.bonusStr, 1);
    });

    test('covers travelToNode, equip/unequip, useConsumable, and sellItem with auto-save', () async {
      final initialSeed = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        currentHp: 12,
        nodeStates: <String, NodeStatus>{
          'node_01_thanh_khe_thon': NodeStatus.unlocked,
          'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
        },
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'eq_dao_1',
            itemId: 'item_wpn_dao_san_cu',
            quantity: 1,
          ),
          InventoryEntry(
            instanceId: 'stack_med',
            itemId: 'item_med_thang_duoc_luyen_bi',
            quantity: 1,
          ),
          InventoryEntry(
            instanceId: 'stack_herb',
            itemId: 'item_mat_co_chi_huyet',
            quantity: 2,
          ),
        ],
      );
      await saveManager.save(initialSeed);

      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      await controller.travelToNode('node_02_bo_suoi_thanh_khe');
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentNodeId, 'node_02_bo_suoi_thanh_khe');

      await controller.equipItem('eq_dao_1');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.equippedItems[EquipSlot.weapon], 'item_wpn_dao_san_cu');
      expect(current.derivedStats.atk, 5);

      await controller.unequipItem(EquipSlot.weapon);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.equippedItems[EquipSlot.weapon], isNull);
      expect(current.derivedStats.atk, 2);

      await controller.useConsumable('stack_med');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentHp, 20); // 12 + 10 clamped to 20

      await controller.sellItem('stack_herb', quantity: 2);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.silver, 10);
      expect(saveManager.load()?.silver, 10);
      expect(saveManager.load()?.currentNodeId, 'node_02_bo_suoi_thanh_khe');
    });

    test('increments actionSequence on every commit and suppresses snackbar for modal actions', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      final initial = await container.read(gameSessionControllerProvider.future);
      expect(initial.actionSequence, 0);
      expect(initial.shouldShowSnackbar, isFalse);

      final controller = container.read(gameSessionControllerProvider.notifier);

      // Consecutive identical error messages still increment actionSequence
      await controller.fightEnemy('enemy_boss_mang_xa');
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 1);
      expect(current.shouldShowSnackbar, isTrue);
      expect(current.lastMessage, GameMessages.enemyNotAtCurrentNode);

      await controller.fightEnemy('enemy_boss_mang_xa');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 2);
      expect(current.shouldShowSnackbar, isTrue);

      // Dialogue suppresses snackbar
      await controller.talkToNpc('npc_truong_thon');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 3);
      expect(current.shouldShowSnackbar, isFalse);

      // Debug steps + secret event success suppresses snackbar, failure shows snackbar
      await controller.simulateDebugSteps(2000);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 4);
      expect(current.shouldShowSnackbar, isTrue);

      await controller.triggerSecretEvent('event_01', 'choice_01');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 5);
      expect(current.shouldShowSnackbar, isFalse);

      // Insufficient AP secret event failure shows snackbar
      await controller.triggerSecretEvent('event_01', 'choice_01');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 6);
      expect(current.shouldShowSnackbar, isTrue);

      // Resolved combat suppresses snackbar
      await controller.simulateDebugSteps(1000);
      await controller.unlockNode('node_02_bo_suoi_thanh_khe');
      await controller.fightEnemy('enemy_boss_mang_xa');
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.actionSequence, 9);
      expect(current.shouldShowSnackbar, isFalse);
    });

    test('refreshForCurrentDay updates activeDateKey silently offline without overwriting lastSyncedDate, preserving 14-day backfill', () async {
      var now = DateTime(2026, 12, 17, 10, 0);
      final healthClient = _FakeHealthClient(available: false);
      final container = createContainer(
        clock: () => now,
        healthClient: healthClient,
      );
      addTearDown(container.dispose);

      final initial = await container.read(gameSessionControllerProvider.future);
      expect(initial.activeDateKey, '2026-12-17');

      final controller = container.read(gameSessionControllerProvider.notifier);
      await controller.simulateDebugSteps(5000);
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.activeDateKey, '2026-12-17');
      expect(current.player.lastSyncedDate, '2026-12-17');
      expect(current.player.dailyApEarnedToday, 5);
      expect(current.player.syncedStepsToday, 5000);
      final expBeforeRollover = current.player.currentExp;
      final apBeforeRollover = current.player.currentAp;

      // Advance day while Health Connect is still unavailable
      now = DateTime(2026, 12, 18, 8, 0);
      await controller.refreshForCurrentDay();
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.activeDateKey, '2026-12-18');
      expect(current.player.lastSyncedDate, '2026-12-17');
      expect(current.shouldShowSnackbar, isFalse);
      expect(saveManager.load()?.lastSyncedDate, '2026-12-17');

      // Re-enable Health Connect on day 19 with steps on both 18 & 19 -> both backfilled
      now = DateTime(2026, 12, 19, 9, 0);
      healthClient
        ..available = true
        ..stepsByDay = const <String, int>{
          '2026-12-18': 2000,
          '2026-12-19': 2000,
        };
      await controller.syncHealthSteps();
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.activeDateKey, '2026-12-19');
      expect(current.player.lastSyncedDate, '2026-12-19');
      expect(current.player.currentAp, apBeforeRollover + 4);
      expect(current.player.currentExp, expBeforeRollover + 160);
    });

    test('setDebugIgnoreDailyApCap toggles 12 AP/day bypass for simulateDebugSteps in debug mode', () async {
      final container = createContainer(hcAvailable: false);
      addTearDown(container.dispose);

      final initial = await container.read(gameSessionControllerProvider.future);
      expect(initial.debugIgnoreDailyApCap, isFalse);

      final controller = container.read(gameSessionControllerProvider.notifier);

      // Default (false) caps at 12 AP/day
      await controller.simulateDebugSteps(5000);
      await controller.simulateDebugSteps(5000);
      await controller.simulateDebugSteps(5000);
      var current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentAp, 12);
      expect(current.player.dailyApEarnedToday, 12);

      // Enable debug bypass -> additional +5000 adds 5 AP immediately
      controller.setDebugIgnoreDailyApCap(true);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.debugIgnoreDailyApCap, isTrue);

      await controller.simulateDebugSteps(5000);
      current = container.read(gameSessionControllerProvider).requireValue;
      expect(current.player.currentAp, 17);
      expect(current.player.dailyApEarnedToday, 17);
      expect(saveManager.load()?.currentAp, 17);
    });

    test('syncHealthSteps preserves concurrent secludedCultivation performed while Health Connect is awaiting', () async {
      await saveManager.save(
        PlayerState.initial(initialDate: '2026-12-17').copyWith(currentAp: 2),
      );
      final entered = Completer<void>();
      final gate = Completer<void>();
      final healthClient = _FakeHealthClient(
        available: true,
        stepsByDay: const <String, int>{'2026-12-17': 3000},
        onGetStepsEntered: entered,
        stepsGate: gate,
      );
      final container = createContainer(healthClient: healthClient);
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      final syncFuture = controller.syncHealthSteps();
      await entered.future;

      // Player performs secluded cultivation while Health Connect call is still in flight
      await controller.secludedCultivation(1);
      final midState = container.read(gameSessionControllerProvider).requireValue;
      expect(midState.player.currentAp, 1);
      expect(midState.player.currentExp, 25);

      gate.complete();
      await syncFuture;

      final afterState =
          container.read(gameSessionControllerProvider).requireValue;
      expect(afterState.lastSyncStatus, HealthSyncStatus.synced);
      expect(afterState.player.currentAp, 4); // 2 - 1 (seclusion) + 3 (steps)
      expect(afterState.player.currentExp, 105); // 25 (seclusion) + 80 (1k/2k)
      expect(saveManager.load()?.currentAp, 4);
      expect(saveManager.load()?.currentExp, 105);
    });

    test('refreshForCurrentDay reads clock after await and does not roll activeDateKey back across midnight', () async {
      var now = DateTime(2026, 12, 17, 23, 59, 59);
      final entered = Completer<void>();
      final gate = Completer<void>();
      final healthClient = _FakeHealthClient(
        available: true,
        stepsByDay: const <String, int>{'2026-12-17': 0},
        onGetStepsEntered: entered,
        stepsGate: gate,
      );
      final container = createContainer(
        clock: () => now,
        healthClient: healthClient,
      );
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      final refreshFuture = controller.refreshForCurrentDay();
      await entered.future;

      // Clock crosses midnight while background sync is awaiting
      now = DateTime(2026, 12, 18, 0, 0, 1);
      gate.complete();
      await refreshFuture;

      final afterState =
          container.read(gameSessionControllerProvider).requireValue;
      expect(afterState.activeDateKey, '2026-12-18');
    });

    test('enforces hexDistance == 0 on NPC quest accept/complete and supports restAtCurrentZone', () async {
      final mapRepo = AssetDataRepository(
        bundle: _FakeAssetBundle(<String, String>{
          AssetDataRepository.statsProgressionPath: jsonEncode(<String, dynamic>{
            'step_rewards': <String, dynamic>{
              'milestone_1000_exp': 30,
              'milestone_2000_exp': 50,
              'secluded_cultivation_exp_per_ap': 25,
            },
            'levels': <Map<String, dynamic>>[
              <String, dynamic>{
                'lv': 1,
                'realm_name': 'Phàm Nhân',
                'required_exp': 0,
                'required_items': const <Map<String, dynamic>>[],
                'base_stats': <String, dynamic>{'str': 2, 'dex': 2, 'con': 2, 'spi': 0},
                'free_stat_points': 0,
              },
            ],
          }),
          AssetDataRepository.nodesPath: jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'node_id': 'node_01_thanh_khe_thon',
              'name': 'Thanh Khê Thôn',
              'recommended_lv': 1,
              'unlock_ap_cost': 0,
              'required_flags': const <String>[],
              'connected_nodes': const <String>[],
              'gather_activities': const <Map<String, dynamic>>[],
              'secret_events': const <Map<String, dynamic>>[],
              'enemy_ids': const <String>[],
              'npc_ids': const <String>['npc_truong_thon'],
              'description': 'Làng.',
            },
          ]),
          AssetDataRepository.npcsPath: jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'npc_id': 'npc_truong_thon',
              'name': 'Trưởng Thôn',
              'node_id': 'node_01_thanh_khe_thon',
              'dialogues': const <Map<String, dynamic>>[],
            },
          ]),
          AssetDataRepository.questsPath: jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'quest_id': 'q_test',
              'title': 'Test Q',
              'type': 'main',
              'giver_npc_id': 'npc_truong_thon',
              'required_lv': 1,
              'required_flags': const <String>[],
              'objectives': const <Map<String, dynamic>>[
                <String, dynamic>{'type': 'reach_lv', 'target_id': '1', 'required_count': 1},
              ],
              'rewards': const <String, dynamic>{
                'exp': 10,
                'silver': 5,
                'items': <Map<String, dynamic>>[],
                'set_flags': <String>[],
              },
              'description': 'Test.',
            },
          ]),
          AssetDataRepository.itemsPath: '[]',
          AssetDataRepository.recipesPath: '[]',
          AssetDataRepository.enemiesPath: '[]',
          AssetDataRepository.worldMapPath: jsonEncode(<String, dynamic>{
            'map_id': 'prox_test',
            'region_name': 'Test',
            'vision_radius': 2,
            'zones': const <Map<String, dynamic>>[
              <String, dynamic>{
                'zone_id': 'node_01_thanh_khe_thon',
                'name': 'Thanh Khê Thôn',
                'is_hub': true,
                'label_q': 0,
                'label_r': 0,
                'spawn_q': 0,
                'spawn_r': 0,
                'rest_cost': 6,
                'rest_name': 'Nhà Nghỉ Thanh Khê',
                'required_flags': <String>[],
              },
            ],
            'tiles': const <Map<String, dynamic>>[
              <String, dynamic>{'q': 0, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'path', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
              <String, dynamic>{'q': 1, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'path', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
              <String, dynamic>{'q': 2, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'path', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
              <String, dynamic>{'q': 3, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'path', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
            ],
            'pois': const <Map<String, dynamic>>[
              <String, dynamic>{'poi_id': 'p_npc', 'type': 'npc', 'target_id': 'npc_truong_thon', 'zone_id': 'node_01_thanh_khe_thon', 'q': 2, 'r': 0},
              <String, dynamic>{'poi_id': 'p_rest', 'type': 'rest', 'target_id': 'node_01_thanh_khe_thon', 'zone_id': 'node_01_thanh_khe_thon', 'q': 3, 'r': 0},
            ],
          }),
        }),
      );

      final container = ProviderContainer(
        overrides: [
          assetDataRepositoryProvider.overrideWithValue(mapRepo),
          saveManagerProvider.overrideWith((Ref ref) async => saveManager),
        ],
      );
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      // Player at (0,0), NPC at (2,0) -> distance 2 -> rejected
      await controller.acceptQuest('q_test');
      var session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.player.activeQuests, isEmpty);
      expect(session.lastMessage, GameMessages.tooFarToInteract);

      // Move to (1,0) [distance 1] -> STILL rejected because hexDistance == 0 required!
      final moved = await controller.movePlayerAlongPath(const <HexCoord>[HexCoord(1, 0)]);
      expect(moved, isTrue);
      session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.player.stepBank, 475);

      await controller.acceptQuest('q_test');
      session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.player.activeQuests, isEmpty);
      expect(session.lastMessage, GameMessages.tooFarToInteract);

      // Move directly onto NPC tile (2,0) [distance 0] -> accept & complete succeed!
      final movedOnNpc = await controller.movePlayerAlongPath(const <HexCoord>[HexCoord(2, 0)]);
      expect(movedOnNpc, isTrue);
      await controller.acceptQuest('q_test');
      await controller.completeQuest('q_test');
      session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.player.completedQuestIds, contains('q_test'));

      // Rest House at (3,0): distance 1 rejected; standing on (3,0) heals full HP (20) & deducts 6 silver (0 AP)
      await controller.restAtCurrentZone();
      session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.lastMessage, GameMessages.tooFarToInteract);

      // Damage player via save seed reload isn't needed: silver=5 from quest, restCost=6 -> insufficient silver!
      await controller.movePlayerAlongPath(const <HexCoord>[HexCoord(3, 0)]);
      await controller.restAtCurrentZone();
      session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.player.silver, 5); // unchanged since full HP & silver < 6
    });

    test('enforces exact per-enemy tile combat (no random pool): standing on enemy_a fights enemy_a and rejects enemy_b', () async {
      final repo = AssetDataRepository(
        bundle: _FakeAssetBundle(<String, String>{
          AssetDataRepository.statsProgressionPath: jsonEncode(<String, dynamic>{
            'step_rewards': <String, dynamic>{
              'milestone_1000_exp': 30,
              'milestone_2000_exp': 50,
              'secluded_cultivation_exp_per_ap': 25,
            },
            'levels': <Map<String, dynamic>>[
              <String, dynamic>{
                'lv': 1,
                'realm_name': 'Phàm Nhân',
                'required_exp': 0,
                'required_items': const <Map<String, dynamic>>[],
                'base_stats': <String, dynamic>{'str': 2, 'dex': 2, 'con': 2, 'spi': 0},
                'free_stat_points': 0,
              },
            ],
          }),
          AssetDataRepository.nodesPath: jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'node_id': 'node_01_thanh_khe_thon',
              'name': 'Thanh Khê Thôn',
              'recommended_lv': 1,
              'unlock_ap_cost': 0,
              'required_flags': const <String>[],
              'connected_nodes': const <String>[],
              'gather_activities': const <Map<String, dynamic>>[],
              'secret_events': const <Map<String, dynamic>>[],
              'enemy_ids': const <String>['enemy_creep_a', 'enemy_creep_b'],
              'npc_ids': const <String>[],
              'description': 'Test.',
            },
          ]),
          AssetDataRepository.npcsPath: '[]',
          AssetDataRepository.questsPath: '[]',
          AssetDataRepository.itemsPath: '[]',
          AssetDataRepository.recipesPath: '[]',
          AssetDataRepository.enemiesPath: jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'enemy_id': 'enemy_creep_a',
              'name': 'Rắn Nhỏ',
              'lv': 1,
              'is_boss': false,
              'stats': <String, dynamic>{'max_hp': 4, 'atk': 1, 'def': 0, 'spd': 1, 'crit_rate': 0.0},
              'silver_reward': 5,
              'exp_reward': 2,
              'loot_table': const <Map<String, dynamic>>[],
            },
            <String, dynamic>{
              'enemy_id': 'enemy_creep_b',
              'name': 'Sói Hoang',
              'lv': 1,
              'is_boss': false,
              'stats': <String, dynamic>{'max_hp': 6, 'atk': 2, 'def': 0, 'spd': 1, 'crit_rate': 0.0},
              'silver_reward': 8,
              'exp_reward': 4,
              'loot_table': const <Map<String, dynamic>>[],
            },
          ]),
          AssetDataRepository.worldMapPath: jsonEncode(<String, dynamic>{
            'map_id': 'exact_enemy_test',
            'region_name': 'Test',
            'vision_radius': 2,
            'zones': const <Map<String, dynamic>>[
              <String, dynamic>{
                'zone_id': 'node_01_thanh_khe_thon',
                'name': 'Thanh Khê Thôn',
                'is_hub': true,
                'label_q': 0,
                'label_r': 0,
                'spawn_q': 0,
                'spawn_r': 0,
                'required_flags': <String>[],
              },
            ],
            'tiles': const <Map<String, dynamic>>[
              <String, dynamic>{'q': 0, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'grass', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
              <String, dynamic>{'q': 1, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'grass', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
              <String, dynamic>{'q': 2, 'r': 0, 'zone_id': 'node_01_thanh_khe_thon', 'terrain': 'grass', 'walkable': true, 'prop': null, 'gate_required_flags': <String>[]},
            ],
            'pois': const <Map<String, dynamic>>[
              <String, dynamic>{'poi_id': 'p_a', 'type': 'enemy', 'target_id': 'enemy_creep_a', 'zone_id': 'node_01_thanh_khe_thon', 'q': 1, 'r': 0},
              <String, dynamic>{'poi_id': 'p_b', 'type': 'enemy', 'target_id': 'enemy_creep_b', 'zone_id': 'node_01_thanh_khe_thon', 'q': 2, 'r': 0},
            ],
          }),
        }),
      );

      final container = ProviderContainer(
        overrides: [
          assetDataRepositoryProvider.overrideWithValue(repo),
          saveManagerProvider.overrideWith((Ref ref) async => saveManager),
        ],
      );
      addTearDown(container.dispose);

      await container.read(gameSessionControllerProvider.future);
      final controller = container.read(gameSessionControllerProvider.notifier);

      // Move directly onto enemy_creep_a at (1,0)
      await controller.movePlayerAlongPath(const <HexCoord>[HexCoord(1, 0)]);

      // Fighting enemy_creep_b from (1,0) MUST be rejected
      await controller.fightEnemy('enemy_creep_b');
      var session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.lastCombatResult, isNull);
      expect(session.lastMessage, GameMessages.tooFarToInteract);

      // Fighting enemy_creep_a on its exact tile succeeds!
      await controller.fightEnemy('enemy_creep_a');
      session = container.read(gameSessionControllerProvider).requireValue;
      expect(session.lastCombatResult?.enemyId, 'enemy_creep_a');
      expect(session.lastCombatResult?.victory, isTrue);
    });
  });
}
