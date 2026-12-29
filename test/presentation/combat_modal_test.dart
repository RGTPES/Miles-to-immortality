import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/combat_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/hunt_tab.dart';

import 'widget_test_harness.dart';

void main() {
  group('CombatModal', () {
    testWidgets(
      'displays victory with crit logs, Boss cleared notice, and updates live on Rematch (0 AP)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentNodeId: 'node_02_bo_suoi_thanh_khe',
          playerHexQ: 3,
          playerHexR: -1,
          revealedTiles: const <String>['3,-1', '3,0', '4,0'],
          nodeStates: const <String, NodeStatus>{
            'node_01_thanh_khe_thon': NodeStatus.unlocked,
            'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
          },
        );
        final harness = await WidgetTestHarness.create(
          seedPlayer: seed,
          fixedRandomDouble: 0.01, // forces crit
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            Consumer(
              builder: (BuildContext context, WidgetRef ref, _) {
                final session = ref.watch(gameSessionControllerProvider).asData?.value;
                final node = session?.catalog.nodesById['node_02_bo_suoi_thanh_khe'];
                return Scaffold(
                  body: node == null
                      ? const CircularProgressIndicator()
                      : HuntTab(node: node),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('hunt_challenge_enemy_boss_mang_xa')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CombatModal), findsOneWidget);
        expect(find.text(GameMessages.combatVictoryTitle), findsOneWidget);
        expect(find.text(GameMessages.combatCritTag), findsWidgets);
        expect(find.text(GameMessages.combatBossClearedNote), findsOneWidget);
        expect(harness.saveManager.load()?.silver, 15);
        expect(
          harness.saveManager.load()?.nodeStates['node_02_bo_suoi_thanh_khe'],
          NodeStatus.cleared,
        );

        // Rematch (0 AP) updates state live right inside CombatModal
        await tester.tap(find.byKey(const Key('combat_rematch_button')));
        await tester.pumpAndSettle();

        expect(harness.saveManager.load()?.silver, 30);
        expect(find.text(GameMessages.combatVictoryTitle), findsOneWidget);

        await tester.tap(find.byKey(const Key('combat_close_button')));
        await tester.pumpAndSettle();
        expect(find.byType(CombatModal), findsNothing);
      },
    );

    testWidgets(
      'displays defeat notice, preserves progress/silver, and recovers ceil(30% max_hp)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentNodeId: 'node_02_bo_suoi_thanh_khe',
          playerHexQ: 3,
          playerHexR: 1,
          revealedTiles: const <String>['3,1', '3,0'],
          silver: 42,
          currentAp: 3,
          nodeStates: const <String, NodeStatus>{
            'node_01_thanh_khe_thon': NodeStatus.unlocked,
            'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
          },
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            Consumer(
              builder: (BuildContext context, WidgetRef ref, _) {
                final session = ref.watch(gameSessionControllerProvider).asData?.value;
                final node = session?.catalog.nodesById['node_02_bo_suoi_thanh_khe'];
                return Scaffold(
                  body: node == null
                      ? const CircularProgressIndicator()
                      : HuntTab(node: node),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('hunt_challenge_enemy_thu_vuong_bat_bai')),
        );
        await tester.pumpAndSettle();

        expect(find.text(GameMessages.combatDefeatTitle), findsOneWidget);
        expect(
          find.text(GameMessages.combatDefeatRecoveryNote(6)),
          findsOneWidget,
        );
        expect(harness.saveManager.load()?.currentHp, 6);
        expect(harness.saveManager.load()?.silver, 42);
        expect(harness.saveManager.load()?.currentAp, 3);
      },
    );

    testWidgets(
      'shows both spd strike orders accurately and refuses stale combat result for a different enemyId',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          currentNodeId: 'node_02_bo_suoi_thanh_khe',
          playerHexQ: 4,
          playerHexR: 0,
          revealedTiles: const <String>['4,0', '3,-1', '3,0'],
          nodeStates: const <String, NodeStatus>{
            'node_01_thanh_khe_thon': NodeStatus.unlocked,
            'node_02_bo_suoi_thanh_khe': NodeStatus.unlocked,
          },
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            Consumer(
              builder: (BuildContext context, WidgetRef ref, _) {
                final session = ref.watch(gameSessionControllerProvider).asData?.value;
                final node = session?.catalog.nodesById['node_02_bo_suoi_thanh_khe'];
                return Scaffold(
                  body: node == null
                      ? const CircularProgressIndicator()
                      : HuntTab(node: node),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Player spd 2 >= enemy_ran_luc_suoi spd 1 => player acts first (standing on (4,0))
        await tester.tap(
          find.byKey(const Key('hunt_challenge_enemy_ran_luc_suoi')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(GameMessages.combatFirstStrikePlayer(2, 1)),
          findsOneWidget,
        );
        expect(find.text(GameMessages.combatHpRatio(0, 4)), findsOneWidget);
        await tester.tap(find.byKey(const Key('combat_close_button')));
        await tester.pumpAndSettle();

        // Move onto boss tile (3,-1) directly before challenging (hexDistance == 0)
        final container = ProviderScope.containerOf(
          tester.element(find.byType(HuntTab)),
        );
        await container.read(gameSessionControllerProvider.notifier).movePlayerAlongPath(
              const <HexCoord>[HexCoord(3, 0), HexCoord(3, -1)],
            );
        await tester.pumpAndSettle();

        // Enemy boss spd 10 > player spd 2 => enemy acts first
        await tester.tap(
          find.byKey(const Key('hunt_challenge_enemy_boss_mang_xa')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(GameMessages.combatFirstStrikeEnemy(10, 2)),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('combat_close_button')));
        await tester.pumpAndSettle();

        // Mounting CombatModal with mismatched enemyId must show no-result guard
        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(
              body: CombatModal(enemyId: 'enemy_ran_luc_suoi'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(GameMessages.combatNoResultMessage), findsOneWidget);
      },
    );
  });
}
