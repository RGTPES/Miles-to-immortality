import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/quests_screen.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';

import 'widget_test_harness.dart';

void main() {
  group('QuestsScreen', () {
    testWidgets(
      'supports 3 filters, exposes ZERO accept/complete buttons, shows red ! badge on nav bar, and locates NPC on map',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          storyFlags: const <String>['flag_met_truong_thon'],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 0)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(QuestsScreen), findsOneWidget);
        // Red ! badge appears because main quest is available to accept
        expect(find.byKey(const Key('quests_nav_badge')), findsOneWidget);

        // Zero remote accept or complete buttons allowed inside QuestsScreen
        expect(find.text(GameMessages.acceptQuestButton), findsNothing);
        expect(find.text(GameMessages.completeQuestButton), findsNothing);

        // Switch to "Có thể nhận"
        await tester.tap(find.byKey(const Key('quests_filter_available')));
        await tester.pumpAndSettle();
        expect(find.text('Dọn Rắn Ven Suối'), findsOneWidget);
        expect(find.text(GameMessages.acceptQuestButton), findsNothing);

        // Tap "Định vị trên Bản Đồ" -> switches cleanly to WorldMapScreen
        await tester.tap(find.byKey(const Key('quest_locate_quest_main_01')));
        await tester.pumpAndSettle();
        expect(find.byType(WorldMapScreen), findsOneWidget);

        // Switch back to QuestsScreen and check "Đã xong" filter
        await tester.tap(find.text(GameMessages.tabQuests));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('quests_filter_completed')));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.questsEmptyCompleted), findsOneWidget);
      },
    );
  });
}
