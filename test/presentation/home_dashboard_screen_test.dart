import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/home_dashboard_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';

import 'widget_test_harness.dart';

void main() {
  group('HomeDashboardScreen & MainNavigationShell', () {
    testWidgets(
      'displays realm, step economy, 1k/2k milestones, AP/100, 12 AP/day cap, and remainder steps',
      (WidgetTester tester) async {
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentExp: 45,
          silver: 30,
          currentAp: 4,
          dailyApEarnedToday: 4,
          savedRemainderSteps: 450,
          syncedStepsToday: 2450,
          claimedDailyMilestones: const <String>[
            '2026-12-18_1000',
            '2026-12-18_2000',
          ],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: HomeDashboardScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.text('Phàm Nhân'), findsOneWidget);
        expect(find.text(GameMessages.levelBadge(1)), findsOneWidget);
        expect(find.text(GameMessages.expBarLabel(45, 150)), findsOneWidget);
        expect(find.text(GameMessages.apTankLabel(4, 100)), findsWidgets);
        expect(find.text(GameMessages.silverBadge(30)), findsOneWidget);
        expect(find.text(GameMessages.stepsTodayLabel(2450)), findsOneWidget);
        expect(find.text(GameMessages.dailyApCapLabel(4, 12)), findsOneWidget);
        expect(
          find.text(GameMessages.remainderStepsLabel(450, 1000)),
          findsOneWidget,
        );
        expect(find.text(GameMessages.milestoneClaimedLabel), findsNWidgets(2));
      },
    );

    testWidgets(
      'sync button and secluded cultivation (1-5 AP) update AP and EXP with SnackBar via actionSequence',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create(
          stepsByDay: const <String, int>{'2026-12-18': 3500},
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 2)),
        );
        await tester.pumpAndSettle();

        // Sync steps => +3 AP, +80 EXP, remainder 500
        await tester.drag(
          find.descendant(
            of: find.byType(HomeDashboardScreen),
            matching: find.byType(ListView),
          ),
          const Offset(0, -260),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home_sync_steps_button')));
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.apTankLabel(3, 100)), findsWidgets);
        expect(find.text(GameMessages.expBarLabel(80, 150)), findsOneWidget);
        expect(find.text(GameMessages.healthSynced(3, 80)), findsOneWidget);

        // Select 2 AP for Secluded Cultivation => -2 AP, +50 EXP (total 130 EXP)
        await tester.drag(
          find.descendant(
            of: find.byType(HomeDashboardScreen),
            matching: find.byType(ListView),
          ),
          const Offset(0, -240),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('secluded_ap_chip_2')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('home_secluded_cultivate_button')),
        );
        await tester.pumpAndSettle();

        expect(harness.saveManager.load()?.currentAp, 1);
        expect(harness.saveManager.load()?.currentExp, 130);

        await tester.drag(
          find.descendant(
            of: find.byType(HomeDashboardScreen),
            matching: find.byType(ListView),
          ),
          const Offset(0, 500),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.apTankLabel(1, 100)), findsWidgets);
        expect(find.text(GameMessages.expBarLabel(130, 150)), findsOneWidget);
      },
    );

    testWidgets(
      'shows SnackBar on consecutive identical messages and suppresses SnackBar for dialogue/modal actions',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create();
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 2)),
        );
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(MainNavigationShell));
        final container = ProviderScope.containerOf(element);
        final controller =
            container.read(gameSessionControllerProvider.notifier);

        // Consecutive identical error messages should still trigger SnackBar via actionSequence
        await controller.secludedCultivation(1);
        await tester.pump();
        expect(find.byType(SnackBar), findsOneWidget);

        await controller.secludedCultivation(1);
        await tester.pump();
        expect(find.byType(SnackBar), findsOneWidget);

        // Dismiss SnackBar, then run talkToNpc (shouldShowSnackbar == false)
        ScaffoldMessenger.of(element).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);

        // Step directly onto NPC Trưởng Thôn at (-1, 0) so dialogue succeeds and suppresses SnackBar
        await controller.movePlayerAlongPath(const <HexCoord>[HexCoord(-1, 0)]);
        await controller.talkToNpc('npc_truong_thon');
        await tester.pump();
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'syncs 14-day offline backfill and respects 12 AP/day and 100 AP tank caps',
      (WidgetTester tester) async {
        final stepsByDay = <String, int>{
          for (var day = 1; day <= 18; day++)
            '2026-12-${day.toString().padLeft(2, '0')}': 15000,
        };
        final seed = PlayerState.initial(initialDate: '2026-12-01').copyWith(
          currentAp: 95,
          dailyApEarnedToday: 0,
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          stepsByDay: stepsByDay,
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: HomeDashboardScreen())),
        );
        await tester.pumpAndSettle();

        await tester.drag(
          find.descendant(
            of: find.byType(HomeDashboardScreen),
            matching: find.byType(ListView),
          ),
          const Offset(0, -260),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home_sync_steps_button')));
        await tester.pumpAndSettle();

        final saved = harness.saveManager.load()!;
        expect(saved.currentAp, 100);
        // 14 recent days: Dec 5..Dec 18 (each 80 EXP from 1k + 2k milestones)
        expect(saved.currentExp, 14 * 80);
        expect(
          saved.claimedDailyMilestones.contains('2026-12-04_1000'),
          isFalse,
        );
        expect(
          saved.claimedDailyMilestones.contains('2026-12-05_1000'),
          isTrue,
        );
        expect(saved.dailyApEarnedToday, lessThanOrEqualTo(12));
      },
    );

    testWidgets(
      'MainNavigationShell auto-resets daily step/AP display on resume and midnight timer without overwriting lastSyncedDate',
      (WidgetTester tester) async {
        var now = DateTime(2026, 12, 18, 23, 59, 59);
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentExp: 80,
          currentAp: 4,
          dailyApEarnedToday: 4,
          syncedStepsToday: 2450,
          claimedDailyMilestones: const <String>[
            '2026-12-18_1000',
            '2026-12-18_2000',
          ],
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          hcAvailable: false,
          clock: () => now,
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 2)),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.stepsTodayLabel(2450)), findsOneWidget);
        expect(find.text(GameMessages.dailyApCapLabel(4, 12)), findsOneWidget);
        expect(find.text(GameMessages.milestoneClaimedLabel), findsNWidgets(2));

        // 1. Midnight timer rollover
        now = DateTime(2026, 12, 19, 0, 0, 2);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.stepsTodayLabel(0)), findsOneWidget);
        expect(find.text(GameMessages.dailyApCapLabel(0, 12)), findsOneWidget);
        expect(find.text(GameMessages.milestonePendingLabel), findsNWidgets(2));
        expect(find.byType(SnackBar), findsNothing);
        expect(harness.saveManager.load()?.lastSyncedDate, '2026-12-18');

        // 2. App resume rollover to next day
        now = DateTime(2026, 12, 20, 8, 0);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(MainNavigationShell));
        final container = ProviderScope.containerOf(element);
        final session = container.read(gameSessionControllerProvider).requireValue;
        expect(session.activeDateKey, '2026-12-20');
        expect(session.player.lastSyncedDate, '2026-12-18');
        expect(find.text(GameMessages.stepsTodayLabel(0)), findsOneWidget);
        expect(find.text(GameMessages.dailyApCapLabel(0, 12)), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'DebugStepSimulatorPanel toggle bypasses 12 AP/day cap and grants 15 AP from three +5000 batches in debug mode',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create(hcAvailable: false);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const Scaffold(body: HomeDashboardScreen())),
        );
        await tester.pumpAndSettle();

        final scrollable = find.descendant(
          of: find.byType(HomeDashboardScreen),
          matching: find.byType(Scrollable),
        );
        final toggle = find.byKey(const Key('debug_ignore_daily_ap_cap_switch'));
        await tester.scrollUntilVisible(toggle, 300, scrollable: scrollable);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        final add5k = find.byKey(const Key('debug_add_5000_steps'));
        await tester.ensureVisible(add5k);
        await tester.pumpAndSettle();
        for (var i = 0; i < 3; i++) {
          await tester.tap(add5k);
          await tester.pumpAndSettle();
        }

        final saved = harness.saveManager.load()!;
        expect(saved.currentAp, 15);
        expect(saved.dailyApEarnedToday, 15);
        expect(saved.syncedStepsToday, 15000);

        await tester.drag(scrollable, const Offset(0, 1000));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.apTankLabel(15, 100)), findsWidgets);
      },
    );

    testWidgets(
      'returning from Region Map tab to Động Phủ tab after midnight auto-resets daily step/AP display',
      (WidgetTester tester) async {
        var now = DateTime(2026, 12, 18, 22, 0);
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentExp: 80,
          currentAp: 4,
          dailyApEarnedToday: 4,
          syncedStepsToday: 2450,
          claimedDailyMilestones: const <String>[
            '2026-12-18_1000',
            '2026-12-18_2000',
          ],
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          hcAvailable: false,
          clock: () => now,
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const MainNavigationShell(initialIndex: 2)),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.stepsTodayLabel(2450)), findsOneWidget);
        expect(find.text(GameMessages.dailyApCapLabel(4, 12)), findsOneWidget);

        // Leave Động Phủ for Region Map
        await tester.tap(find.text(GameMessages.tabRegionMap));
        await tester.pumpAndSettle();

        // Advance calendar day and return to Động Phủ (Tab 0)
        now = DateTime(2026, 12, 19, 8, 0);
        await tester.tap(find.text(GameMessages.tabDongPhu));
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(MainNavigationShell));
        final container = ProviderScope.containerOf(element);
        final session =
            container.read(gameSessionControllerProvider).requireValue;
        expect(session.activeDateKey, '2026-12-19');
        expect(session.player.lastSyncedDate, '2026-12-18');
        expect(find.text(GameMessages.stepsTodayLabel(0)), findsOneWidget);
        expect(find.text(GameMessages.dailyApCapLabel(0, 12)), findsOneWidget);
        expect(find.text(GameMessages.milestonePendingLabel), findsNWidgets(2));
        expect(find.byType(SnackBar), findsNothing);
      },
    );
  });
}
