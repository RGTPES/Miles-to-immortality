import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/presentation/screens/character_creation_screen.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/home_dashboard_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/quests_screen.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';

import 'widget_test_harness.dart';

void main() {
  testWidgets(
    'v2.0 navigation flow: Splash -> WorldMap (default) -> Quests -> Động Phủ -> Character & Breakthrough',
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

      // 1. Enter app -> CharacterCreationScreen -> enter name & confirm -> WorldMapScreen
      await tester.tap(find.byKey(const Key('splash_enter_game_button')));
      await tester.pumpAndSettle();
      expect(find.byType(CharacterCreationScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('character_name_input')),
        'Lâm Thanh Phong',
      );
      await tester.tap(find.byKey(const Key('character_creation_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.byType(MainNavigationShell), findsOneWidget);
      expect(find.byType(WorldMapScreen), findsOneWidget);
      expect(harness.saveManager.load()?.hasCreatedCharacter, isTrue);
      expect(harness.saveManager.load()?.characterName, 'Lâm Thanh Phong');
      expect(harness.saveManager.load()?.currentAp, 5);
      expect(harness.saveManager.load()?.stepBank, 5500);
      expect(harness.saveManager.load()?.currentExp, 80);

      // 2. Switch to Quests tab
      await tester.tap(find.text(GameMessages.tabQuests));
      await tester.pumpAndSettle();
      expect(find.byType(QuestsScreen), findsOneWidget);

      // 3. Switch to Động Phủ -> Secluded cultivation 2 AP (+50 EXP => 130)
      await tester.tap(find.text(GameMessages.tabDongPhu));
      await tester.pumpAndSettle();
      expect(find.byType(HomeDashboardScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('secluded_ap_chip_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_secluded_cultivate_button')));
      await tester.pumpAndSettle();
      expect(harness.saveManager.load()?.currentAp, 3);
      expect(harness.saveManager.load()?.currentExp, 130);

      // 4. Switch to Character & Inventory
      await tester.tap(find.text(GameMessages.tabCharacter));
      await tester.pumpAndSettle();
      expect(find.byType(CharacterInventoryScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
