import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/carved_bronze_frame.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hero_map_token.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hero_map_walker.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hex_layout.dart';

import 'widget_test_harness.dart';

void main() {
  group('WorldMapScreen', () {
    testWidgets(
      'renders Detail Mode with HeroMapWalker on map & HeroMapToken in HUD, toggles Overview Mode, and exposes debug +1k QA button in kDebugMode',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(420, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final harness = await WidgetTestHarness.create();
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: WorldMapScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('world_map_hero_avatar')), findsOneWidget);
        expect(
          tester.widget<HeroMapWalker>(
            find.byKey(const Key('world_map_hero_avatar')),
          ),
          isA<HeroMapWalker>(),
        );
        expect(find.byType(HeroMapToken), findsOneWidget); // HUD portrait medallion
        expect(find.byType(CarvedBronzeFrame), findsAtLeastNWidgets(2)); // top pill + bottom dock
        expect(find.byKey(const Key('world_map_vignette')), findsOneWidget);
        expect(find.byKey(const Key('world_map_overview_toggle_button')), findsOneWidget);
        expect(find.byKey(const Key('world_map_recenter_button')), findsOneWidget);
        expect(find.byKey(const Key('world_map_sync_button')), findsOneWidget);
        expect(
          find.byKey(const Key('world_map_debug_add_1k_button')),
          kDebugMode ? findsOneWidget : findsNothing,
        );

        // Toggle to Overview Mode -> HeroMapToken hides on macro view
        await tester.tap(find.byKey(const Key('world_map_overview_toggle_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('world_map_hero_avatar')), findsNothing);
        expect(find.text(GameMessages.worldMapOverviewHeader(1)), findsOneWidget);

        // Toggle back to Detail Mode
        await tester.tap(find.byKey(const Key('world_map_overview_toggle_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('world_map_hero_avatar')), findsOneWidget);
        expect(
          tester.widget<HeroMapWalker>(
            find.byKey(const Key('world_map_hero_avatar')),
          ),
          isA<HeroMapWalker>(),
        );
        expect(find.byType(HeroMapToken), findsOneWidget); // HUD portrait medallion
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'requires standing directly on POI tile (distance == 0): tapping adjacent NPC previews path, confirming walks onto it and opens sheet; Rest House heals full HP for silver',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentHp: 8,
          silver: 20,
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: WorldMapScreen())),
        );
        await tester.pumpAndSettle();

        final viewer = tester.widget<InteractiveViewer>(
          find.byKey(const Key('world_map_interactive_viewer')),
        );
        final transform = viewer.transformationController!.value;
        final worldMap = WorldMapDefinition(
          mapId: 'x',
          regionName: 'y',
          visionRadius: 2,
          zones: const <MapZone>[],
          tiles: const <HexTile>[
            HexTile(q: -1, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: -1, r: 1, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: 0, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: 1, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: 0, r: -1, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: 0, r: 1, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: 1, r: -1, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.villageGround, walkable: true),
            HexTile(q: 2, r: 0, zoneId: 'node_01_thanh_khe_thon', terrain: HexTerrain.bridge, walkable: true),
            HexTile(q: 3, r: 0, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
            HexTile(q: 4, r: 0, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
            HexTile(q: 3, r: -1, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
            HexTile(q: 3, r: 1, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
            HexTile(q: 2, r: 1, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
            HexTile(q: 4, r: -1, zoneId: 'node_02_bo_suoi_thanh_khe', terrain: HexTerrain.grass, walkable: true),
            HexTile(q: 6, r: 0, zoneId: 'node_03_rung_sau_ngoai_vi', terrain: HexTerrain.stone, walkable: true),
            HexTile(q: 9, r: 0, zoneId: 'node_04_hac_thach_tran', terrain: HexTerrain.stone, walkable: true),
            HexTile(q: 12, r: 0, zoneId: 'node_05_trai_son_tac', terrain: HexTerrain.stone, walkable: true),
            HexTile(q: 15, r: 0, zoneId: 'node_06_lac_nhat_vo_phu', terrain: HexTerrain.stone, walkable: true),
            HexTile(q: 18, r: 0, zoneId: 'node_07_hoang_do_thien_khai', terrain: HexTerrain.stone, walkable: true),
            HexTile(q: 21, r: 0, zoneId: 'node_08_hoang_lang_cam_dia', terrain: HexTerrain.stone, walkable: true),
            HexTile(q: 24, r: 0, zoneId: 'node_09_hoang_that_mat_that', terrain: HexTerrain.stone, walkable: true),
          ],
          pois: const <MapPoi>[],
        );
        final bounds = HexLayout.computeWorldBounds(worldMap);
        final origin = Offset(-bounds.left, -bounds.top);
        final surfaceOrigin =
            tester.getTopLeft(find.byKey(const Key('world_map_tap_surface')));

        // 1. Tap locked gate at (2, 0) -> shows rich TileInspectCard explaining locked gate
        final gateScreen = surfaceOrigin +
            MatrixUtils.transformPoint(
              transform,
              HexLayout.hexToPixel(const HexCoord(2, 0), origin: origin),
            );
        await tester.tapAt(gateScreen);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tile_inspect_card')), findsOneWidget);
        expect(find.text(GameMessages.worldMapGateLockedNotice), findsOneWidget);
        expect(find.text(GameMessages.terrainDisplayName(HexTerrain.bridge)), findsOneWidget);

        // 2. Tap adjacent NPC Trưởng Thôn at (-1, 0) -> MUST NOT open sheet yet (distance 1 != 0)
        final npcScreen = surfaceOrigin +
            MatrixUtils.transformPoint(
              transform,
              HexLayout.hexToPixel(const HexCoord(-1, 0), origin: origin),
            );
        await tester.tapAt(npcScreen);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('npc_talk_npc_truong_thon')), findsNothing);
        expect(find.byKey(const Key('world_map_confirm_move_button')), findsOneWidget);

        // Confirm walk onto (-1, 0) -> arrives & opens NPC sheet!
        await tester.tap(find.byKey(const Key('world_map_confirm_move_button')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.playerHex, const HexCoord(-1, 0));
        expect(find.byKey(const Key('npc_talk_npc_truong_thon')), findsOneWidget);

        await tester.tap(find.byKey(const Key('poi_sheet_close_button')));
        await tester.pumpAndSettle();

        // 3. Tap Rest House at (-1, 1) -> walk onto it -> open RestHouseTab -> heal full HP for 5 silver
        final restScreen = surfaceOrigin +
            MatrixUtils.transformPoint(
              transform,
              HexLayout.hexToPixel(const HexCoord(-1, 1), origin: origin),
            );
        await tester.tapAt(restScreen);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('world_map_confirm_move_button')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.playerHex, const HexCoord(-1, 1));
        expect(find.byKey(const Key('rest_house_confirm_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('rest_house_confirm_button')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.currentHp, 20);
        expect(harness.saveManager.load()?.silver, 15);
        expect(find.byKey(const Key('rest_house_feedback_banner')), findsOneWidget);

        await tester.tap(find.byKey(const Key('poi_sheet_close_button')));
        await tester.pumpAndSettle();

        // 4. Tap empty walkable village tile at (0, 0) -> shows terrain info in TileInspectCard
        final selfScreen = surfaceOrigin +
            MatrixUtils.transformPoint(
              transform,
              HexLayout.hexToPixel(const HexCoord(0, 0), origin: origin),
            );
        await tester.tapAt(selfScreen);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tile_inspect_card')), findsOneWidget);
        expect(
          find.text(GameMessages.terrainDisplayName(HexTerrain.villageGround)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'debug +1k QA button increases stepBank and AP when tapped in debug mode',
      (WidgetTester tester) async {
        if (!kDebugMode) {
          return;
        }
        tester.view.physicalSize = const Size(420, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final harness = await WidgetTestHarness.create();
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: WorldMapScreen())),
        );
        await tester.pumpAndSettle();

        expect(harness.saveManager.loadOrCreateDefault(initialDate: '2026-12-18').stepBank, 500);
        await tester.tap(find.byKey(const Key('world_map_debug_add_1k_button')));
        await tester.pumpAndSettle();

        expect(harness.saveManager.load()?.stepBank, 1500);
        expect(harness.saveManager.load()?.currentAp, 1);
      },
    );
  });
}
