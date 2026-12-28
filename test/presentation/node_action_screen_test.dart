import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/node_action_screen.dart';
import 'package:miles_to_immortality/presentation/widgets/combat_modal.dart';

import 'widget_test_harness.dart';

void main() {
  group('NodeActionScreen', () {
    testWidgets(
      'supports NPC dialogue (0 AP), accepting quest, live objectives, and completing quest',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'stack_herb',
              itemId: 'item_mat_co_chi_huyet',
              quantity: 2,
            ),
          ],
          activeQuests: const <String, Map<String, int>>{},
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: NodeActionScreen())),
        );
        await tester.pumpAndSettle();

        // Talk to NPC (0 AP) -> opens dialogue dialog and sets flag_met_truong_thon
        await tester.tap(find.byKey(const Key('npc_talk_npc_truong_thon')));
        await tester.pumpAndSettle();
        expect(find.text('Chào mừng tới Thanh Khê Thôn.'), findsOneWidget);
        await tester.tap(find.byKey(const Key('dialogue_close_button')));
        await tester.pumpAndSettle();

        // Accept quest_main_01 (0 AP)
        await tester.tap(find.byKey(const Key('quest_accept_quest_main_01')));
        await tester.pumpAndSettle();
        expect(
          harness.saveManager.load()?.activeQuests.containsKey('quest_main_01'),
          isTrue,
        );

        // Talk again to satisfy talk objective (gather 2/2, talk 1/1, reach_lv 1/1)
        await tester.tap(find.byKey(const Key('npc_talk_npc_truong_thon')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('dialogue_close_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Cỏ Chỉ Huyết: 2 / 2'), findsOneWidget);
        expect(find.textContaining('Trưởng Thôn: 1 / 1'), findsOneWidget);
        expect(find.textContaining('Mãng Xà Khe Suối: 0 / 1'), findsOneWidget);
        // Future locked quest must NOT leak onto the NPC card with 0/N progress
        expect(find.text('Nhiệm Vụ Tương Lai'), findsNothing);
        expect(find.textContaining('Thú Vương Bất Bại: 0 / 3'), findsNothing);

        final completeBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('quest_complete_quest_main_01')),
        );
        expect(completeBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'completes quest_main_01 and grants EXP, silver, reward item, and story flag',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          storyFlags: const <String>['flag_met_truong_thon'],
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'stack_herb',
              itemId: 'item_mat_co_chi_huyet',
              quantity: 2,
            ),
          ],
          activeQuests: const <String, Map<String, int>>{
            'quest_main_01': <String, int>{
              'kill:enemy_boss_mang_xa': 1,
              'talk:npc_truong_thon': 1,
            },
          },
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: NodeActionScreen())),
        );
        await tester.pumpAndSettle();

        // Single unique key (no duplicate active quest card)
        final completeFinder =
            find.byKey(const Key('quest_complete_quest_main_01'));
        expect(completeFinder, findsOneWidget);

        await tester.tap(completeFinder);
        await tester.pumpAndSettle();

        final saved = harness.saveManager.load()!;
        expect(saved.completedQuestIds, contains('quest_main_01'));
        expect(saved.currentExp, 50);
        expect(saved.silver, 20);
        expect(saved.storyFlags, contains('flag_quest_01_done'));
        expect(
          saved.inventory.any(
            (InventoryEntry e) => e.itemId == 'item_acc_bua_go',
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'supports gather (1 AP), disables gather at 0 AP, and allows 0-AP crafting across Y Quán and Tiệm Rèn',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentAp: 1,
          silver: 30,
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'stack_ore',
              itemId: 'item_mat_sat_tho',
              quantity: 2,
            ),
          ],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(body: NodeActionScreen(initialTabIndex: 1)),
          ),
        );
        await tester.pumpAndSettle();

        // Gather once (1 AP -> 0 AP, +2 herbs)
        await tester.tap(find.byKey(const Key('gather_btn_gather_herbs_node_01')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.currentAp, 0);

        final gatherBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('gather_btn_gather_herbs_node_01')),
        );
        expect(gatherBtn.onPressed, isNull);

        // Switch to Crafting tab (works at 0 AP!)
        await tester.tap(find.text(GameMessages.nodeTabCrafting));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.craftingZeroApBanner), findsOneWidget);

        // Craft Thang Dược Luyện Bì at 0 AP (consumes all herbs)
        await tester.tap(find.byKey(const Key('craft_btn_recipe_thang_duoc')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.currentAp, 0);
        expect(harness.saveManager.load()?.silver, 20);
        expect(
          harness.saveManager.load()?.inventory.any(
                (InventoryEntry e) => e.itemId == 'item_med_thang_duoc_luyen_bi',
              ),
          isTrue,
        );

        // Toggle craftable-only filter -> Thang Dược disappears because herbs are now 0
        await tester.tap(find.byKey(const Key('craft_filter_craftable_only')));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.noCraftableRecipesFiltered), findsOneWidget);
        await tester.tap(find.byKey(const Key('craft_filter_craftable_only')));
        await tester.pumpAndSettle();

        // Switch to Tiệm Rèn and craft Dao Săn Cũ at 0 AP
        await tester.tap(find.byKey(const Key('station_chip_tiem_ren')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('craft_btn_recipe_dao_san')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.silver, 8);
        expect(
          harness.saveManager.load()?.inventory.any(
                (InventoryEntry e) => e.itemId == 'item_wpn_dao_san_cu',
              ),
          isTrue,
        );
      },
    );

    testWidgets(
      'hides Hunt tab on Node 1 (0 enemies) dynamically',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final node1Harness = await WidgetTestHarness.create();
        addTearDown(node1Harness.dispose);

        await tester.pumpWidget(
          node1Harness.wrapWithApp(
            const Scaffold(body: NodeActionScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.nodeTabHunt), findsNothing);
      },
    );

    testWidgets(
      'shows enemies and opens CombatModal on Node 2 Hunt tab',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final node2Seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentNodeId: 'node_02_bo_suoi_thanh_khe',
          nodeStates: const <String, NodeStatus>{
            'node_01_thanh_khe_thon': NodeStatus.unlocked,
            'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
          },
        );
        final node2Harness = await WidgetTestHarness.create(seedPlayer: node2Seed);
        addTearDown(node2Harness.dispose);

        await tester.pumpWidget(
          node2Harness.wrapWithApp(
            const Scaffold(body: NodeActionScreen(initialTabIndex: 1)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.bossBadge), findsWidgets);
        await tester.tap(
          find.byKey(const Key('hunt_challenge_enemy_boss_mang_xa')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CombatModal), findsOneWidget);
        expect(find.text(GameMessages.combatVictoryTitle), findsOneWidget);
      },
    );

    testWidgets(
      'supports secret events (2-3 AP) with stat checks, HP warnings, and outcome dialog',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentAp: 2,
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(body: NodeActionScreen(initialTabIndex: 3)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bụi Lau Rìa Thôn'), findsOneWidget);
        expect(find.text(GameMessages.secretChoiceHpWarning(-4)), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('secret_choice_event_01_choice_con')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy bạc vụn và dược thảo.'), findsOneWidget);
        await tester.tap(find.byKey(const Key('secret_outcome_close_button')));
        await tester.pumpAndSettle();

        expect(harness.saveManager.load()?.currentAp, 0);
        expect(harness.saveManager.load()?.silver, 15);
        expect(find.text(GameMessages.secretEventCompletedBadge), findsOneWidget);
      },
    );

    testWidgets(
      'secret events block low stat choices, block insufficient AP, and report negative hpDelta loss',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentAp: 2,
          currentHp: 20,
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(body: NodeActionScreen(initialTabIndex: 3)),
          ),
        );
        await tester.pumpAndSettle();

        // STR 2 < 5 => choice_hard_str disabled
        final hardStrBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('secret_choice_event_01_choice_hard_str')),
        );
        expect(hardStrBtn.onPressed, isNull);

        // Choose risky option (hpDelta: -4) => shows HP loss notice in dialog & deducts HP
        await tester.tap(
          find.byKey(const Key('secret_choice_event_01_choice_risk')),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.secretOutcomeHpLoss(-4)), findsOneWidget);
        expect(harness.saveManager.load()?.currentHp, 16);
        expect(harness.saveManager.load()?.currentAp, 0);

        await tester.tap(find.byKey(const Key('secret_outcome_close_button')));
        await tester.pumpAndSettle();

        // Insufficient AP (0 < 2) & already completed => choices disabled
        final riskAfter = tester.widget<ElevatedButton>(
          find.byKey(const Key('secret_choice_event_01_choice_risk')),
        );
        expect(riskAfter.onPressed, isNull);
      },
    );
  });
}
