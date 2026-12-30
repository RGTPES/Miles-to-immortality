import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/character_creation_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';

import 'widget_test_harness.dart';

void main() {
  group('SplashPermissionScreen', () {
    testWidgets(
      'syncs Health Connect once on startup and routes new/migrated save to CharacterCreationScreen',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create(
          stepsByDay: const <String, int>{'2026-12-18': 2000},
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();

        expect(harness.healthClient.configureCalls, 1);
        expect(find.text(GameMessages.syncReadyTitle), findsOneWidget);
        expect(
          find.text(GameMessages.healthSynced(2, 80)),
          findsOneWidget,
        );
        expect(find.text(GameMessages.enterDongPhuButton), findsOneWidget);

        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();

        expect(find.byType(CharacterCreationScreen), findsOneWidget);
      },
    );

    testWidgets(
      'routes returning player (hasCreatedCharacter: true) directly to MainNavigationShell',
      (WidgetTester tester) async {
        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          characterName: 'Lâm Thanh Phong',
          gender: HeroGender.male,
          hasCreatedCharacter: true,
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          stepsByDay: const <String, int>{'2026-12-18': 2000},
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();

        expect(find.byType(MainNavigationShell), findsOneWidget);
        expect(find.byType(WorldMapScreen), findsOneWidget);
      },
    );

    testWidgets(
      'falls back smoothly to Offline mode when Health Connect is unavailable',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create(hcAvailable: false);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.syncOfflineTitle), findsOneWidget);
        expect(
          find.text(GameMessages.healthConnectUnavailable),
          findsOneWidget,
        );
        expect(find.text(GameMessages.continueOfflineButton), findsOneWidget);

        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();

        expect(find.byType(CharacterCreationScreen), findsOneWidget);
      },
    );

    testWidgets(
      'falls back smoothly to Offline mode when permission is denied',
      (WidgetTester tester) async {
        final deniedHarness = await WidgetTestHarness.create();
        addTearDown(deniedHarness.dispose);

        await tester.pumpWidget(
          deniedHarness.wrapWithApp(
            const SplashPermissionScreen(),
            activityGranted: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.syncOfflineTitle), findsOneWidget);
        expect(find.text(GameMessages.healthPermissionDenied), findsOneWidget);
      },
    );

    testWidgets(
      'falls back smoothly to Offline mode when Health Connect sync throws an error',
      (WidgetTester tester) async {
        final errorHarness = await WidgetTestHarness.create(
          throwOnConfigure: true,
        );
        addTearDown(errorHarness.dispose);

        await tester.pumpWidget(
          errorHarness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.syncOfflineTitle), findsOneWidget);
        expect(
          find.textContaining(GameMessages.healthSyncGenericError),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'exposes DebugStepSimulatorPanel in debug tests and updates AP/EXP',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create(hcAvailable: false);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('debug_add_1000_steps')),
        );
        await tester.tap(find.byKey(const Key('debug_add_1000_steps')));
        await tester.pumpAndSettle();

        expect(
          find.text(GameMessages.debugSimulatedSteps(1000, 1, 30)),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('debug_add_5000_steps')),
        );
        await tester.tap(find.byKey(const Key('debug_add_5000_steps')));
        await tester.pumpAndSettle();

        expect(
          find.text(GameMessages.debugSimulatedSteps(5000, 5, 50)),
          findsOneWidget,
        );
        expect(harness.saveManager.load()?.currentAp, 6);
      },
    );

    testWidgets(
      'handles stepsPermissionGranted: false and retry button triggers second sync',
      (WidgetTester tester) async {
        final harness = await WidgetTestHarness.create(
          stepsPermissionGranted: false,
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const SplashPermissionScreen()),
        );
        await tester.pumpAndSettle();

        expect(harness.healthClient.configureCalls, 1);
        expect(harness.healthClient.requestPermissionCalls, 0);
        expect(find.text(GameMessages.syncOfflineTitle), findsOneWidget);
        expect(find.text(GameMessages.healthPermissionDenied), findsOneWidget);

        await tester.tap(find.byKey(const Key('splash_retry_sync_button')));
        await tester.pumpAndSettle();
        expect(harness.healthClient.configureCalls, 2);
        expect(harness.healthClient.requestPermissionCalls, 1);
      },
    );

    testWidgets(
      'displays session load error and retry button when catalog loading fails',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith(
                (Ref ref) => Future.error(
                  const DataLoadException('Simulated load failure'),
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const SplashPermissionScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.sessionLoadError), findsOneWidget);
        expect(find.text(GameMessages.retryButton), findsOneWidget);
      },
    );
  });
}
