import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/node_action_screen.dart';
import 'package:miles_to_immortality/presentation/screens/region_map_screen.dart';

import 'widget_test_harness.dart';

void main() {
  group('RegionMapScreen', () {
    testWidgets(
      'renders all 9 Region 1 nodes with locked, unlocked, and cleared states',
      (WidgetTester tester) async {
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          nodeStates: <String, NodeStatus>{
            for (var i = 0; i < region1NodeIds.length; i++)
              region1NodeIds[i]: i == 0
                  ? NodeStatus.cleared
                  : (i == 1 ? NodeStatus.unlocked : NodeStatus.locked),
          },
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            Scaffold(
              body: RegionMapScreen(onEnterNode: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.regionProgressLabel(2, 9)), findsOneWidget);
        expect(find.text('Điểm Nút 1'), findsOneWidget);
        expect(find.text(GameMessages.nodeStatusCleared), findsOneWidget);
        expect(find.text(GameMessages.nodeStatusUnlocked), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(Key('region_node_card_${region1NodeIds.last}')),
          300,
        );
        expect(find.text('Điểm Nút 9'), findsOneWidget);
        expect(find.text(GameMessages.nodeStatusLocked), findsWidgets);
      },
    );

    testWidgets(
      'unlocks adjacent locked node when requirements met, updates currentNodeId, closes sheet, and switches to Tab 2',
      (WidgetTester tester) async {
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentAp: 2,
          storyFlags: const <String>['flag_met_truong_thon'],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 1)),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('region_node_card_node_02_bo_suoi_thanh_khe')),
        );
        await tester.pumpAndSettle();

        final confirmBtn = find.byKey(
          const Key('unlock_node_confirm_node_02_bo_suoi_thanh_khe'),
        );
        expect(confirmBtn, findsOneWidget);

        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        // Bottom sheet closed and Tab 2 (NodeActionScreen) is now visible
        expect(confirmBtn, findsNothing);
        expect(find.byType(NodeActionScreen), findsOneWidget);
        expect(find.text('Điểm Nút 2'), findsWidgets);
        expect(
          harness.saveManager.load()?.currentNodeId,
          'node_02_bo_suoi_thanh_khe',
        );
        expect(harness.saveManager.load()?.currentAp, 1);
      },
    );

    testWidgets(
      'disables unlock button when story flag or AP is missing and travels at 0 AP on unlocked node',
      (WidgetTester tester) async {
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentAp: 0,
          nodeStates: <String, NodeStatus>{
            for (var i = 0; i < region1NodeIds.length; i++)
              region1NodeIds[i]:
                  i <= 1 ? NodeStatus.unlocked : NodeStatus.locked,
          },
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 1)),
        );
        await tester.pumpAndSettle();

        // Tapping locked node 3 disables confirm button
        final mapScrollable = find.descendant(
          of: find.byType(RegionMapScreen),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('region_node_card_node_03_rung_sau_ngoai_vi')),
          200,
          scrollable: mapScrollable,
        );
        await tester.drag(mapScrollable, const Offset(0, -80));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('region_node_card_node_03_rung_sau_ngoai_vi')),
        );
        await tester.pumpAndSettle();

        final lockedConfirm = tester.widget<ElevatedButton>(
          find.byKey(
            const Key('unlock_node_confirm_node_03_rung_sau_ngoai_vi'),
          ),
        );
        expect(lockedConfirm.onPressed, isNull);
        expect(find.textContaining(GameMessages.nodeLockedReasonStory), findsOneWidget);

        await tester.tap(find.text(GameMessages.closeButton));
        await tester.pumpAndSettle();

        // Tapping unlocked node 2 travels at 0 AP and switches to Tab 2
        await tester.scrollUntilVisible(
          find.byKey(const Key('region_node_card_node_02_bo_suoi_thanh_khe')),
          -200,
          scrollable: mapScrollable,
        );
        await tester.drag(mapScrollable, const Offset(0, 80));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('region_node_card_node_02_bo_suoi_thanh_khe')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NodeActionScreen), findsOneWidget);
        expect(find.text('Điểm Nút 2'), findsWidgets);
        expect(
          harness.saveManager.load()?.currentNodeId,
          'node_02_bo_suoi_thanh_khe',
        );
        expect(harness.saveManager.load()?.currentAp, 0);
      },
    );

    testWidgets(
      'keeps bottom sheet open and does not switch tab if unlockNode fails after tapping confirm',
      (WidgetTester tester) async {
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentAp: 1,
          storyFlags: const <String>['flag_met_truong_thon'],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 1)),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('region_node_card_node_02_bo_suoi_thanh_khe')),
        );
        await tester.pumpAndSettle();

        final confirmBtn = find.byKey(
          const Key('unlock_node_confirm_node_02_bo_suoi_thanh_khe'),
        );
        expect(
          tester.widget<ElevatedButton>(confirmBtn).onPressed,
          isNotNull,
        );

        // Drain AP right before confirming so unlockNode fails at execution time
        final container = ProviderScope.containerOf(
          tester.element(find.byType(MainNavigationShell)),
        );
        await container
            .read(gameSessionControllerProvider.notifier)
            .secludedCultivation(1);
        await tester.pumpAndSettle();

        expect(
          tester.widget<ElevatedButton>(confirmBtn).onPressed,
          isNull,
        );
        expect(
          harness.saveManager.load()?.currentNodeId,
          'node_01_thanh_khe_thon',
        );
        expect(find.byType(NodeActionScreen), findsNothing);
      },
    );
  });
}
