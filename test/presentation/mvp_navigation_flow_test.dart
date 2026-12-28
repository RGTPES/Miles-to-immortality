import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/node_action_screen.dart';
import 'package:miles_to_immortality/presentation/screens/region_map_screen.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';
import 'package:miles_to_immortality/presentation/widgets/combat_modal.dart';

import 'widget_test_harness.dart';

void main() {
  testWidgets(
    'MVP end-to-end flow: Splash -> Home -> Map -> Node Action -> CombatModal -> Character & Inventory',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = await WidgetTestHarness.create(
        stepsByDay: const <String, int>{'2026-12-18': 5000},
      );
      addTearDown(harness.dispose);

      await tester.pumpWidget(
        harness.wrapWithApp(const SplashPermissionScreen()),
      );
      await tester.pumpAndSettle();

      // 1. Enter Động Phủ
      await tester.tap(find.byKey(const Key('splash_enter_game_button')));
      await tester.pumpAndSettle();
      expect(find.byType(MainNavigationShell), findsOneWidget);
      expect(harness.saveManager.load()?.currentAp, 5);
      expect(harness.saveManager.load()?.currentExp, 80);

      // 2. Switch to Khu Vực -> talk to NPC, gather herbs, craft at 0-AP after secluded cultivation
      await tester.tap(find.text(GameMessages.tabNodeAction));
      await tester.pumpAndSettle();
      expect(find.byType(NodeActionScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('npc_talk_npc_truong_thon')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dialogue_close_button')));
      await tester.pumpAndSettle();

      // Gather herbs (5 AP -> 4 AP)
      await tester.tap(find.text(GameMessages.nodeTabGather));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gather_btn_gather_herbs_node_01')));
      await tester.pumpAndSettle();

      // 3. Open Region Map -> unlock Node 2 (4 AP -> 3 AP) and enter Node 2
      await tester.tap(find.text(GameMessages.tabRegionMap));
      await tester.pumpAndSettle();
      expect(find.byType(RegionMapScreen), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('region_node_card_node_02_bo_suoi_thanh_khe')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('unlock_node_confirm_node_02_bo_suoi_thanh_khe')),
      );
      await tester.pumpAndSettle();
      expect(
        harness.saveManager.load()?.currentNodeId,
        'node_02_bo_suoi_thanh_khe',
      );

      // 4. Fight Node 2 Boss in CombatModal (+15 silver, +25 EXP, node cleared)
      await tester.tap(find.text(GameMessages.nodeTabHunt));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('hunt_challenge_enemy_boss_mang_xa')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CombatModal), findsOneWidget);
      expect(find.text(GameMessages.combatVictoryTitle), findsOneWidget);
      await tester.tap(find.byKey(const Key('combat_close_button')));
      await tester.pumpAndSettle();
      expect(
        harness.saveManager.load()?.nodeStates['node_02_bo_suoi_thanh_khe'],
        NodeStatus.cleared,
      );

      // 5. Craft Thang Dược Luyện Bì at Y Quán (silver 15 -> 5, 2 herbs -> 0)
      await tester.tap(find.text(GameMessages.nodeTabCrafting));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('craft_btn_recipe_thang_duoc')));
      await tester.pumpAndSettle();

      // 6. Secluded cultivation 2 AP (+50 EXP => 80+25+50 = 155 EXP >= 150)
      await tester.tap(find.text(GameMessages.tabDongPhu));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('secluded_ap_chip_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_secluded_cultivate_button')));
      await tester.pumpAndSettle();

      // 7. Character & Inventory -> Breakthrough Lv 1 -> Lv 2 and allocate STR
      await tester.tap(find.text(GameMessages.tabCharacter));
      await tester.pumpAndSettle();
      expect(find.byType(CharacterInventoryScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('character_panel_breakthrough')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('breakthrough_button')));
      await tester.pumpAndSettle();
      expect(harness.saveManager.load()?.lv, 2);
      expect(harness.saveManager.load()?.unspentStatPoints, 1);

      await tester.tap(find.byKey(const Key('character_panel_stats')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('allocate_stat_str')));
      await tester.pumpAndSettle();
      expect(harness.saveManager.load()?.bonusStr, 1);
      expect(harness.saveManager.load()?.unspentStatPoints, 0);
    },
  );
}
