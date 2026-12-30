import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/character_creation_screen.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';

import 'widget_test_harness.dart';

class _RealDiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    return File(key).readAsStringSync();
  }
}

class _FixedRandom implements Random {
  const _FixedRandom([this._value = 0.99]);

  final double _value;

  @override
  bool nextBool() => _value < 0.5;

  @override
  double nextDouble() => _value;

  @override
  int nextInt(int max) => 0;
}

Widget _wrapRealApp({
  required Widget child,
  required InMemorySaveManager saveManager,
  Map<String, int> stepsByDay = const <String, int>{},
  double randomValue = 0.99,
}) {
  final fixedNow = DateTime(2026, 12, 19, 10, 0);
  final repo = AssetDataRepository(bundle: _RealDiskAssetBundle());
  final healthService = HealthStepService(
    healthClient: FakeHealthPlatformClient(stepsByDay: stepsByDay),
    permissionClient: FakeActivityPermissionClient(granted: true),
  );

  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(() => fixedNow),
      randomProvider.overrideWithValue(_FixedRandom(randomValue)),
      assetDataRepositoryProvider.overrideWithValue(repo),
      saveManagerProvider.overrideWith((Ref ref) async => saveManager),
      healthStepServiceProvider.overrideWithValue(healthService),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: child,
    ),
  );
}

void main() {
  group('Real 8-JSON catalog integration tests', () {
    testWidgets(
      'boots full real 8-JSON catalog into WorldMapScreen, populates step_bank, and opens Quests tab cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final saveManager = InMemorySaveManager(
          PlayerState.initial(initialDate: '2026-12-19'),
        );

        await tester.pumpWidget(
          _wrapRealApp(
            child: const SplashPermissionScreen(),
            saveManager: saveManager,
            stepsByDay: const <String, int>{'2026-12-19': 3000},
          ),
        );
        await tester.pumpAndSettle();

        expect(saveManager.load()?.currentAp, 3);
        expect(saveManager.load()?.stepBank, 3500);

        await tester.tap(find.byKey(const Key('splash_enter_game_button')));
        await tester.pumpAndSettle();
        expect(find.byType(CharacterCreationScreen), findsOneWidget);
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

        // Initialized on Thanh Khê Thôn spawn with revealed tiles
        final saved = saveManager.load()!;
        expect(saved.revealedTiles, isNotEmpty);
        expect(saved.currentNodeId, 'node_01_thanh_khe_thon');

        // Overview toggle works cleanly against all 952 real hex tiles
        await tester.tap(find.byKey(const Key('world_map_overview_toggle_button')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text(GameMessages.tabQuests));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Lv 8 -> Lv 9 Tán Công Chuyển Tu unlocks spi=5, auto-unequips Lv 8 gear, and hides spiLockedHint',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final statsRaw = jsonDecode(
          File('assets/data/stats_progression.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        final levels = statsRaw['levels'] as List<dynamic>;
        final lv9 = levels.firstWhere(
          (dynamic e) => (e as Map<String, dynamic>)['lv'] == 9,
        ) as Map<String, dynamic>;
        final lv9RequiredExp = (lv9['required_exp'] as num).toInt();

        final lv8Seed = PlayerState.initial(initialDate: '2026-12-19').copyWith(
          lv: 8,
          currentExp: lv9RequiredExp,
          currentHp: 105,
          equippedItems: const <EquipSlot, String?>{
            EquipSlot.weapon: null,
            EquipSlot.armor: null,
            EquipSlot.accessory: 'item_acc_dai_tong_su_an_boi',
          },
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'quest_co_ngoc',
              itemId: 'item_quest_co_ngoc_dan_linh',
              quantity: 1,
            ),
          ],
        );
        final saveManager = InMemorySaveManager(lv8Seed);

        await tester.pumpWidget(
          _wrapRealApp(
            child: const Scaffold(body: CharacterInventoryScreen()),
            saveManager: saveManager,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('character_panel_stats')));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.spiLockedHint), findsOneWidget);

        await tester.tap(find.byKey(const Key('character_panel_breakthrough')));
        await tester.pumpAndSettle();
        expect(find.text('Đại Tông Sư'), findsOneWidget);
        expect(
          find.text(GameMessages.breakthroughSpiUnlockNotice(0, 5)),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('breakthrough_button')));
        await tester.pumpAndSettle();

        final after = saveManager.load()!;
        expect(after.lv, 9);
        expect(after.equippedItems[EquipSlot.accessory], isNull);
        expect(find.text('Khai Linh Tầng 1'), findsOneWidget);

        await tester.tap(find.byKey(const Key('character_panel_stats')));
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.spiLockedHint), findsNothing);
      },
    );
  });
}
