import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';
import 'package:miles_to_immortality/presentation/widgets/combat_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/encounter_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/hunt_tab.dart';

import 'widget_test_harness.dart';

class _RealDiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}

class _FixedRandom implements Random {
  const _FixedRandom([this._value = 0.99]);

  final double _value;

  @override
  bool nextBool() => _value < 0.5;

  @override
  double nextDouble() => _value;

  @override
  int nextInt(int max) => 0;
}

Widget _wrapRealApp({
  required Widget child,
  required InMemorySaveManager saveManager,
  Map<String, int> stepsByDay = const <String, int>{},
  double randomValue = 0.99,
}) {
  final fixedNow = DateTime(2026, 12, 19, 10, 0);
  final repo = AssetDataRepository(bundle: _RealDiskAssetBundle());
  final healthService = HealthStepService(
    healthClient: FakeHealthPlatformClient(stepsByDay: stepsByDay),
    permissionClient: FakeActivityPermissionClient(granted: true),
  );

  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(() => fixedNow),
      randomProvider.overrideWithValue(_FixedRandom(randomValue)),
      assetDataRepositoryProvider.overrideWithValue(repo),
      saveManagerProvider.overrideWith((Ref ref) async => saveManager),
      healthStepServiceProvider.overrideWithValue(healthService),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: child,
    ),
  );
}

void main() {
  group('Real 7-JSON catalog integration tests', () {
    testWidgets(
      'runs early Region 1 loop against real assets/data/*.json (Splash -> Talk -> Gather -> Craft -> Unlock Node 2 -> Fight)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-19').copyWith(
          silver: 20,
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'stack_herb',
              itemId: 'item_mat_co_chi_huyet',
              quantity: 2,
            ),
          ],
        );
        final saveManager = InMemorySaveManager(seed);

        await tester.pumpWidget(
          _wrapRealApp(
            child: const SplashPermissionScreen(),
            saveManager: saveManager,
            stepsByDay: const <String, int>{'2026-12-19': 3000},
          ),
        );
        await tester.pumpAndSettle();

        expect(saveManager.load()?.currentAp, 3);

        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MainNavigationShell), findsOneWidget);

        // Node 1 has NO Hunt tab and only Y Quán (no Tiệm Rèn)
        await tester.tap(find.text(GameMessages.tabNodeAction));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.nodeTabHunt), findsNothing);
        expect(find.text(GameMessages.nodeTabSecretEvents), findsNothing);

        await tester.tap(find.byKey(const Key('npc_talk_npc_tho_san_a_son')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('dialogue_close_button')));
        await tester.pumpAndSettle();
        expect(
          saveManager.load()?.storyFlags,
          contains('flag_met_village_hunter'),
        );

        // Gather real herbs (3 AP -> 2 AP)
        await tester.tap(find.text(GameMessages.nodeTabGather));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('gather_btn_gather_herbs_node_01')));
        await tester.pumpAndSettle();
        expect(saveManager.load()?.currentAp, 2);

        // Craft real recipe at Y Quán (Node 1 has Y Quán only, tier 2 -> 3 recipes)
        await tester.tap(find.text(GameMessages.nodeTabCrafting));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('station_chip_tiem_ren')), findsNothing);
        await tester.tap(find.byKey(const Key('craft_btn_recipe_med_bot_cam_mau')));
        await tester.pumpAndSettle();
        expect(saveManager.load()?.silver, 14);
        expect(saveManager.load()?.currentAp, 2);

        // Unlock real Node 2 (2 AP -> 1 AP)
        await tester.tap(find.text(GameMessages.tabRegionMap));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('region_node_card_node_02_bo_suoi_thanh_khe')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const Key('unlock_node_confirm_node_02_bo_suoi_thanh_khe'),
          ),
        );
        await tester.pumpAndSettle();
        expect(saveManager.load()?.currentNodeId, 'node_02_bo_suoi_thanh_khe');
        expect(saveManager.load()?.currentAp, 1);

        // Node 2 is wilderness: NO Crafting tab, NO fixed Secret Events tab
        expect(find.text(GameMessages.nodeTabCrafting), findsNothing);
        expect(find.text(GameMessages.nodeTabSecretEvents), findsNothing);

        // Fight real enemy Rắn Lục Ven Suối in CombatModal (unarmed Lv 1 wins reliably, 0 AP)
        await tester.tap(find.text(GameMessages.nodeTabHunt));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('hunt_challenge_enemy_ran_luc_suoi')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CombatModal), findsOneWidget);
        expect(find.text(GameMessages.combatVictoryTitle), findsOneWidget);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(MainNavigationShell)),
        );
        final session = container.read(gameSessionControllerProvider).requireValue;
        expect(session.lastCombatResult?.victory, isTrue);
        expect(session.player.currentHp, greaterThan(0));
        expect(session.player.currentAp, 1);
        expect(saveManager.load()!.currentHp, greaterThan(0));
        expect(saveManager.load()!.currentAp, 1);
      },
    );

    testWidgets(
      'Lv 8 -> Lv 9 Tán Công Chuyển Tu unlocks spi=5, auto-unequips Lv 8 gear, and hides spiLockedHint',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final statsRaw = jsonDecode(
          File('assets/data/stats_progression.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        final levels = statsRaw['levels'] as List<dynamic>;
        final lv9 = levels.firstWhere(
          (dynamic e) => (e as Map<String, dynamic>)['lv'] == 9,
        ) as Map<String, dynamic>;
        final lv9RequiredExp = (lv9['required_exp'] as num).toInt();

        final lv8Seed = PlayerState.initial(initialDate: '2026-12-19').copyWith(
          lv: 8,
          currentExp: lv9RequiredExp,
          currentHp: 105,
          equippedItems: const <EquipSlot, String?>{
            EquipSlot.weapon: null,
            EquipSlot.armor: null,
            EquipSlot.accessory: 'item_acc_dai_tong_su_an_boi',
          },
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'quest_co_ngoc',
              itemId: 'item_quest_co_ngoc_dan_linh',
              quantity: 1,
            ),
          ],
        );
        final saveManager = InMemorySaveManager(lv8Seed);

        // Verify JSON fixture still confirms real accessory requires 16/16
        final itemsRaw =
            jsonDecode(File('assets/data/items.json').readAsStringSync())
                as List<dynamic>;
        final anBoi = itemsRaw.firstWhere(
          (dynamic e) =>
              (e as Map<String, dynamic>)['item_id'] ==
              'item_acc_dai_tong_su_an_boi',
        ) as Map<String, dynamic>;
        final req = anBoi['requirements'] as Map<String, dynamic>;
        expect(req['req_str'], 16);
        expect(req['req_dex'], 16);

        await tester.pumpWidget(
          _wrapRealApp(
            child: const Scaffold(body: CharacterInventoryScreen()),
            saveManager: saveManager,
          ),
        );
        await tester.pumpAndSettle();

        // Check spiLockedHint on Stats panel before breakthrough
        await tester.tap(find.byKey(const Key('character_panel_stats')));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.spiLockedHint), findsOneWidget);

        // Switch to Breakthrough panel and break through Lv 8 -> Lv 9
        await tester.tap(find.byKey(const Key('character_panel_breakthrough')));
        await tester.pumpAndSettle();
        expect(find.text('Đại Tông Sư'), findsOneWidget);
        expect(
          find.text(GameMessages.breakthroughSpiUnlockNotice(0, 5)),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('breakthrough_button')));
        await tester.pumpAndSettle();

        final after = saveManager.load()!;
        expect(after.lv, 9);
        expect(after.equippedItems[EquipSlot.accessory], isNull);
        expect(
          after.inventory.any(
            (InventoryEntry e) => e.itemId == 'item_acc_dai_tong_su_an_boi',
          ),
          isTrue,
        );
        expect(find.text('Khai Linh Tầng 1'), findsOneWidget);

        // Switch back to Stats panel -> spiLockedHint hidden after unlocking spi=5
        await tester.tap(find.byKey(const Key('character_panel_stats')));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.spiLockedHint), findsNothing);
      },
    );

    testWidgets(
      'Node 2 random encounter triggers modal on gather with 0 AP choice at 360x800 and 800x360',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final node2Seed = PlayerState.initial(initialDate: '2026-12-19').copyWith(
          currentNodeId: 'node_02_bo_suoi_thanh_khe',
          currentAp: 2,
          nodeStates: const <String, NodeStatus>{
            'node_01_thanh_khe_thon': NodeStatus.unlocked,
            'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
          },
        );
        final saveManager = InMemorySaveManager(node2Seed);

        await tester.pumpWidget(
          _wrapRealApp(
            child: const MainNavigationShell(initialIndex: 2),
            saveManager: saveManager,
            randomValue: 0.01,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(GameMessages.nodeTabGather));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('gather_btn_gather_herbs_node_02')));
        await tester.pumpAndSettle();

        // EncounterModal appears cleanly without overflow at 360x800 and 800x360
        expect(find.byType(EncounterModal), findsOneWidget);
        expect(find.text('Hang Đá Hạ Lưu'), findsOneWidget);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final choiceBtn = find.byKey(
          const Key(
            'encounter_choice_event_02_hang_da_ha_luu_choice_02_be_da_lay_thuoc',
          ),
        );
        await tester.ensureVisible(choiceBtn);
        await tester.pumpAndSettle();
        await tester.tap(choiceBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final closeBtn = find.byKey(const Key('encounter_outcome_close_button'));
        await tester.ensureVisible(closeBtn);
        await tester.pumpAndSettle();
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();
        expect(saveManager.load()?.storyFlags, contains('flag_event_02_done'));
        expect(saveManager.load()?.currentAp, 1);
      },
    );

    testWidgets(
      'Node 5 hides rescued NPC before boss defeat and reveals him after defeating Bandit Boss',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final node5Seed = PlayerState.initial(initialDate: '2026-12-19').copyWith(
          lv: 5,
          currentHp: 120,
          currentNodeId: 'node_05_trai_son_tac',
          nodeStates: const <String, NodeStatus>{
            'node_01_thanh_khe_thon': NodeStatus.unlocked,
            'node_04_hac_thach_tran': NodeStatus.unlocked,
            'node_05_trai_son_tac': NodeStatus.unlocked,
          },
          equippedItems: const <EquipSlot, String?>{
            EquipSlot.weapon: 'item_wpn_hac_dong_pha_son_dao',
            EquipSlot.armor: 'item_arm_hac_dong_ho_tam_giap',
            EquipSlot.accessory: 'item_acc_ho_cot_ho_phu',
          },
        );
        final node5Save = InMemorySaveManager(node5Seed);
        await tester.pumpWidget(
          _wrapRealApp(
            child: const MainNavigationShell(initialIndex: 2),
            saveManager: node5Save,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tiêu Sư Lâm Phong'), findsNothing);
        expect(find.text(GameMessages.noNpcsHere), findsOneWidget);

        final huntTab = find.text(GameMessages.nodeTabHunt);
        await tester.ensureVisible(huntTab);
        await tester.pumpAndSettle();
        await tester.tap(huntTab);
        await tester.pumpAndSettle();
        expect(find.byType(HuntTab), findsOneWidget);
        final bossBtn = find.byKey(
          const Key('hunt_challenge_enemy_boss_hac_phong_trai_chu'),
        );
        await tester.scrollUntilVisible(
          bossBtn,
          200,
          scrollable: find.descendant(
            of: find.byType(HuntTab),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.ensureVisible(bossBtn);
        await tester.pumpAndSettle();
        await tester.tap(bossBtn);
        await tester.pumpAndSettle();
        final closeCombat = find.byKey(const Key('combat_close_button'));
        await tester.ensureVisible(closeCombat);
        await tester.pumpAndSettle();
        await tester.tap(closeCombat);
        await tester.pumpAndSettle();

        expect(
          node5Save.load()?.storyFlags,
          contains('flag_boss_hac_phong_defeated'),
        );
        final npcTab = find.text(GameMessages.nodeTabNpcQuest);
        await tester.ensureVisible(npcTab);
        await tester.pumpAndSettle();
        await tester.tap(npcTab);
        await tester.pumpAndSettle();
        expect(find.text('Tiêu Sư Lâm Phong'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
