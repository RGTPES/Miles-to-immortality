import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/character_creation_screen.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/quests_screen.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/rest_house_tab.dart';

import 'widget_test_harness.dart';

void main() {
  group('Mobile 360x800 and 800x360 viewport overflow safety', () {
    testWidgets(
      'Splash, WorldMap (Detail & Overview), Quests, Home Dashboard, and Character screens render cleanly at 360x800 and 800x360',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentExp: 100,
          currentAp: 12,
          stepBank: 4200,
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
          ],
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          hcAvailable: false,
        );
        addTearDown(harness.dispose);

        // 1. Splash at 360x800
        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(
          find.byKey(const Key('splash_enter_game_button')),
        );
        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();
        expect(find.byType(CharacterCreationScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 1b. CharacterCreationScreen at 360x800 & 800x360 (both Male & Female)
        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('select_gender_female')));
        await tester.tap(find.byKey(const Key('select_gender_female')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('select_gender_male')));
        await tester.tap(find.byKey(const Key('select_gender_male')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('character_random_name_button')),
        );
        await tester.tap(find.byKey(const Key('character_random_name_button')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('character_creation_confirm_button')),
        );
        await tester.tap(find.byKey(const Key('character_creation_confirm_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MainNavigationShell), findsOneWidget);
        expect(find.byType(WorldMapScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. WorldMap Overview toggle at 360x800 & 800x360
        await tester.tap(find.byKey(const Key('world_map_overview_toggle_button')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('world_map_overview_toggle_button')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();

        // 2b. WorldMap with active TileInspectCard (adjacent NPC + route seal + CTA buttons) at 360x800 & 800x360
        await tester.tap(find.byKey(const Key('world_map_recenter_button')));
        await tester.pumpAndSettle();
        final surfaceRect =
            tester.getRect(find.byKey(const Key('world_map_tap_surface')));
        // Hero is centered at (0,0); adjacent NPC Trưởng Thôn is directly West at (-1,0) (-62.35px)
        await tester.tapAt(surfaceRect.center + const Offset(-62, 0));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tile_inspect_card')), findsOneWidget);
        expect(find.byKey(const Key('world_map_confirm_move_button')), findsOneWidget);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('world_map_cancel_move_button')));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();

        // 3. QuestsScreen at 360x800 & 800x360
        await tester.tap(find.text(GameMessages.tabQuests));
        await tester.pumpAndSettle();
        expect(find.byType(QuestsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();

        // 4. Home Dashboard (Động Phủ)
        await tester.tap(find.text(GameMessages.tabDongPhu));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 5. Character & Inventory screen (all 3 panels)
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

        // 6. RestHouseTab at 360x800 & 800x360
        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(
              body: RestHouseTab(
                zone: MapZone(
                  zoneId: 'node_01_thanh_khe_thon',
                  name: 'Thanh Khê Thôn',
                  isHub: true,
                  labelQ: 0,
                  labelR: 0,
                  spawnQ: 0,
                  spawnR: 0,
                  restCost: 5,
                  restName: 'Nhà Nghỉ Thanh Khê',
                ),
              ),
            ),
          ),
        );
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(800, 360);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
