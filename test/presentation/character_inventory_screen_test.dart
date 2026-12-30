import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';

import 'widget_test_harness.dart';

void main() {
  group('CharacterInventoryScreen', () {
    testWidgets(
      'allocates stat points (str/dex/con only), performs deterministic breakthrough, and shows data-driven SPI unlock notice',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          lv: 1,
          currentExp: 150,
          unspentStatPoints: 1,
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'stack_med',
              itemId: 'item_med_thang_duoc_luyen_bi',
              quantity: 1,
            ),
          ],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(body: CharacterInventoryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Stats panel -> SPI has no allocate button & Gather Skills card renders
        await tester.tap(find.byKey(const Key('character_panel_stats')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('allocate_stat_spi')), findsNothing);
        expect(find.text(GameMessages.spiLockedHint), findsOneWidget);
        expect(find.byKey(const Key('character_gather_skills_card')), findsOneWidget);

        // Allocate 1 point to STR
        await tester.tap(find.byKey(const Key('allocate_stat_str')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.bonusStr, 1);
        expect(harness.saveManager.load()?.unspentStatPoints, 0);

        // Switch to Breakthrough panel -> Lv 1 -> Lv 2 (SPI stays 0, next Lv 2 -> Lv 3 unlocks SPI 0 -> 5)
        await tester.tap(find.byKey(const Key('character_panel_breakthrough')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('breakthrough_button')));
        await tester.pumpAndSettle();

        expect(harness.saveManager.load()?.lv, 2);
        expect(find.text('1. Luyện Bì'), findsOneWidget);
        expect(
          find.text(GameMessages.breakthroughSpiUnlockNotice(0, 5)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'supports 3 equip slots, requirement blocking, consumable use, quantity sell, and locks quest_item selling',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          lv: 1,
          currentHp: 12,
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'eq_dao',
              itemId: 'item_wpn_dao_san_cu',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'eq_heavy',
              itemId: 'item_wpn_trong_kiem',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'eq_armor',
              itemId: 'item_arm_ao_vai',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'eq_acc',
              itemId: 'item_acc_bua_go',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'stack_med',
              itemId: 'item_med_thang_duoc_luyen_bi',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'stack_herb',
              itemId: 'item_mat_co_chi_huyet',
              quantity: 3,
            ),
            InventoryEntry(
              instanceId: 'quest_scroll',
              itemId: 'item_quest_huyet_thu',
              quantity: 1,
            ),
          ],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(body: CharacterInventoryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Hero showcase renders approved HD standing illustration
        expect(find.byKey(const Key('character_hero_avatar')), findsOneWidget);
        final showcaseImg = tester.widget<Image>(
          find.byKey(const Key('hero_showcase_image')),
        );
        expect(
          (showcaseImg.image as AssetImage).assetName,
          HeroAppearance.showcaseIllustrationAsset,
        );

        // Tapping empty armor slot switches inventory filter to equipment
        await tester.tap(find.byKey(const Key('equip_slot_tile_armor')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('equip_item_eq_dao')), findsOneWidget);

        // Reset filter to All
        await tester.tap(find.byKey(const Key('inventory_filter_all')));
        await tester.pumpAndSettle();

        // Heavy sword does not meet reqs (lv 2, str 6, dex 3) -> button disabled
        final heavyBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('equip_item_eq_heavy')),
        );
        expect(heavyBtn.onPressed, isNull);

        // Equip weapon, armor, and accessory -> persisted and shown on stage slot tiles
        await tester.tap(find.byKey(const Key('equip_item_eq_dao')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('equip_item_eq_armor')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('equip_item_eq_acc')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('unequip_slot_weapon')), findsOneWidget);
        expect(find.byKey(const Key('unequip_slot_armor')), findsOneWidget);
        expect(
          harness.saveManager.load()?.equippedItems[EquipSlot.weapon],
          'item_wpn_dao_san_cu',
        );
        expect(
          harness.saveManager.load()?.equippedItems[EquipSlot.armor],
          'item_arm_ao_vai',
        );
        expect(
          harness.saveManager.load()?.equippedItems[EquipSlot.accessory],
          'item_acc_bua_go',
        );

        // Unequip weapon -> unequip button clears immediately
        await tester.tap(find.byKey(const Key('unequip_slot_weapon')));
        await tester.pumpAndSettle();
        expect(
          harness.saveManager.load()?.equippedItems[EquipSlot.weapon],
          isNull,
        );
        expect(find.byKey(const Key('unequip_slot_weapon')), findsNothing);

        // Use consumable (+10 HP clamped to 25 maxHp with armor, +20 EXP, +1 stat point)
        await tester.tap(find.byKey(const Key('use_item_stack_med')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.currentHp, 22);
        expect(harness.saveManager.load()?.currentExp, 20);
        expect(harness.saveManager.load()?.unspentStatPoints, 1);

        // Sell stacked material with quantity dialog (sell 2 of 3 => +10 silver)
        await tester.tap(find.byKey(const Key('sell_item_stack_herb')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sell_qty_inc')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sell_qty_confirm')));
        await tester.pumpAndSettle();
        expect(harness.saveManager.load()?.silver, 10);

        // Filter to quest items -> sell button MUST NOT exist, locked badge shown
        await tester.tap(find.byKey(const Key('inventory_filter_quest_item')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sell_item_quest_scroll')), findsNothing);
        expect(
          find.text(GameMessages.questItemSellLockedLabel),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'swaps equipment returning previous piece to bag, sells qty 1 without dialog, and stacks non-equipment vs separates equipment',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          lv: 2,
          bonusStr: 3, // str = 3 + 3 = 6
          bonusDex: 0, // dex = 3
          equippedItems: const <EquipSlot, String?>{
            EquipSlot.weapon: 'item_wpn_dao_san_cu',
            EquipSlot.armor: null,
            EquipSlot.accessory: null,
          },
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'eq_heavy',
              itemId: 'item_wpn_trong_kiem',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'eq_dao_extra',
              itemId: 'item_wpn_dao_san_cu',
              quantity: 1,
            ),
            InventoryEntry(
              instanceId: 'single_ore',
              itemId: 'item_mat_sat_tho',
              quantity: 1,
            ),
          ],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(
            const Scaffold(body: CharacterInventoryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Equip heavy sword onto occupied weapon slot -> Dao Săn Cũ returns to bag (2 separate instances!)
        await tester.tap(find.byKey(const Key('equip_item_eq_heavy')));
        await tester.pumpAndSettle();

        final afterSwap = harness.saveManager.load()!;
        expect(
          afterSwap.equippedItems[EquipSlot.weapon],
          'item_wpn_trong_kiem',
        );
        final daoInstances = afterSwap.inventory
            .where((InventoryEntry e) => e.itemId == 'item_wpn_dao_san_cu')
            .toList();
        expect(daoInstances.length, 2);

        // Selling quantity 1 skips quantity dialog and credits silver immediately
        await tester.tap(find.byKey(const Key('sell_item_single_ore')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sell_qty_confirm')), findsNothing);
        expect(harness.saveManager.load()?.silver, 6);
      },
    );
  });
}
