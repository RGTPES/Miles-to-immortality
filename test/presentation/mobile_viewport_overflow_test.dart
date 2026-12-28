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
  group('Mobile 360x800 viewport overflow safety', () {
    testWidgets(
      'all 6 screens, locked node sheet, and CombatModal render cleanly at 360x800 without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentExp: 100,
          currentAp: 12,
          dailyApEarnedToday: 12,
          savedRemainderSteps: 850,
          syncedStepsToday: 12850,
          silver: 99,
          unspentStatPoints: 2,
          storyFlags: const <String>['flag_met_truong_thon'],
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'eq_dao',
              itemId: 'item_wpn_dao_san_cu',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'stack_herb',
              itemId: 'item_mat_co_chi_huyet',
              quantity: 5,
            ),
            InventoryEntry(
              instanceId: 'quest_scroll',
              itemId: 'item_quest_huyet_thu',
              quantity: 1,
            ),
          ],
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          hcAvailable: false,
        );
        addTearDown(harness.dispose);

        // 1. Splash screen at 360x800
        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 2. MainNavigationShell -> Home Dashboard
        await tester.ensureVisible(
          find.byKey(const Key('splash_enter_game_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MainNavigationShell), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. Region Map + Locked Node Bottom Sheet
        await tester.tap(find.text(GameMessages.tabRegionMap));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final node2Card = find.byKey(
          const Key('region_node_card_node_02_bo_suoi_thanh_khe'),
        );
        final mapScrollable = find.descendant(
          of: find.byType(RegionMapScreen),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          node2Card,
          200,
          scrollable: mapScrollable,
        );
        await tester.ensureVisible(node2Card);
        await tester.pumpAndSettle();
        await tester.tap(node2Card);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final unlockBtn = find.byKey(
          const Key('unlock_node_confirm_node_02_bo_suoi_thanh_khe'),
        );
        await tester.ensureVisible(unlockBtn);
        await tester.pumpAndSettle();
        await tester.tap(unlockBtn);
        await tester.pumpAndSettle();
        expect(find.byType(NodeActionScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 4. Node Action dynamic tabs on Node 2 (NPC, Hunt, Crafting)
        for (final tabLabel in const <String>[
          GameMessages.nodeTabNpcQuest,
          GameMessages.nodeTabHunt,
          GameMessages.nodeTabCrafting,
        ]) {
          final tabFinder = find.text(tabLabel);
          await tester.ensureVisible(tabFinder);
          await tester.pumpAndSettle();
          await tester.tap(tabFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // 5. CombatModal at 360x800 (Boss + loot)
        final huntTab = find.text(GameMessages.nodeTabHunt);
        await tester.ensureVisible(huntTab);
        await tester.pumpAndSettle();
        await tester.tap(huntTab);
        await tester.pumpAndSettle();
        final challengeBoss = find.byKey(
          const Key('hunt_challenge_enemy_boss_mang_xa'),
        );
        await tester.ensureVisible(challengeBoss);
        await tester.pumpAndSettle();
        await tester.tap(challengeBoss);
        await tester.pumpAndSettle();
        expect(find.byType(CombatModal), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Landscape check for CombatModal (800x360)
        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();

        final closeCombat = find.byKey(const Key('combat_close_button'));
        await tester.ensureVisible(closeCombat);
        await tester.pumpAndSettle();
        await tester.tap(closeCombat);
        await tester.pumpAndSettle();

        // 6. Character & Inventory screen (all 3 panels) at 360x800 and 800x360
        await tester.tap(find.text(GameMessages.tabCharacter));
        await tester.pumpAndSettle();
        expect(find.byType(CharacterInventoryScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        for (final panelKey in const <String>[
          'character_panel_stats',
          'character_panel_breakthrough',
          'character_panel_inventory',
        ]) {
          await tester.tap(find.byKey(Key(panelKey)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Landscape check for CharacterInventoryScreen (all 3 panels at 800x360)
        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final charScrollable = find
            .descendant(
              of: find.byType(CharacterInventoryScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final panelKey in const <String>[
          'character_panel_stats',
          'character_panel_breakthrough',
          'character_panel_inventory',
        ]) {
          final panelFinder = find.byKey(Key(panelKey));
          await tester.scrollUntilVisible(
            panelFinder,
            120,
            scrollable: charScrollable,
          );
          await tester.ensureVisible(panelFinder);
          await tester.pumpAndSettle();
          await tester.tap(panelFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
