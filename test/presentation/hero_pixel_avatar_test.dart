import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_pixel_avatar.dart';

void main() {
  group('HeroPixelAvatar', () {
    testWidgets('unarmed renders body layer only with FilterQuality.none', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: HeroPixelAvatar(
                width: 96,
                height: 144,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bodyImg = tester.widget<Image>(
        find.byKey(const Key('hero_layer_body')),
      );
      expect(bodyImg.filterQuality, FilterQuality.none);
      expect(
        (bodyImg.image as AssetImage).assetName,
        'assets/images/hero/body_idle_0.png',
      );
      expect(find.byKey(const Key('hero_layer_armor')), findsNothing);
      expect(find.byKey(const Key('hero_layer_weapon')), findsNothing);
    });

    testWidgets(
      'equipping armor and weapon stacks layers and advances breathing frames cleanly',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: HeroPixelAvatar(
                  armorItemId: 'item_arm_hac_thiet_khai',
                  weaponItemId: 'item_wpn_thanh_phong_kiem',
                  frameDuration: Duration(milliseconds: 420),
                ),
              ),
            ),
          ),
        );

        String assetOf(String key) =>
            (tester.widget<Image>(find.byKey(Key(key))).image as AssetImage)
                .assetName;

        // Frame 0 (neutral) — all layers crisp with FilterQuality.none
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_idle_0.png');
        expect(
          tester.widget<Image>(find.byKey(const Key('hero_layer_armor')))
              .filterQuality,
          FilterQuality.none,
        );
        expect(
          tester.widget<Image>(find.byKey(const Key('hero_layer_weapon')))
              .filterQuality,
          FilterQuality.none,
        );
        expect(
          assetOf('hero_layer_armor'),
          'assets/images/hero/armor_item_arm_hac_thiet_khai_f0.png',
        );
        expect(
          assetOf('hero_layer_weapon'),
          'assets/images/hero/weapon_item_wpn_thanh_phong_kiem_f0.png',
        );

        // Frame 1 (inhale)
        await tester.pump(const Duration(milliseconds: 420));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_idle_1.png');
        expect(
          assetOf('hero_layer_armor'),
          'assets/images/hero/armor_item_arm_hac_thiet_khai_f1.png',
        );
        expect(
          assetOf('hero_layer_weapon'),
          'assets/images/hero/weapon_item_wpn_thanh_phong_kiem_f1.png',
        );

        // Frame 2 (peak inhale)
        await tester.pump(const Duration(milliseconds: 420));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_idle_2.png');

        // Frame 3 (exhale neutral)
        await tester.pump(const Duration(milliseconds: 420));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_idle_3.png');
        expect(
          assetOf('hero_layer_armor'),
          'assets/images/hero/armor_item_arm_hac_thiet_khai_f0.png',
        );

        // Frame 0 (wrap around)
        await tester.pump(const Duration(milliseconds: 420));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_idle_0.png');

        // pumpAndSettle completes immediately (no AnimationController.repeat hang)
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'walking mode advances through body_walk_0..3 with synced overlays and supports horizontal flip',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: HeroPixelAvatar(
                  armorItemId: 'item_arm_hac_thiet_khai',
                  weaponItemId: 'item_wpn_thanh_phong_kiem',
                  isWalking: true,
                  flipHorizontal: true,
                  frameDuration: Duration(milliseconds: 135),
                ),
              ),
            ),
          ),
        );

        String assetOf(String key) =>
            (tester.widget<Image>(find.byKey(Key(key))).image as AssetImage)
                .assetName;

        expect(find.byType(Transform), findsWidgets);
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_walk_0.png');
        expect(
          assetOf('hero_layer_armor'),
          'assets/images/hero/armor_item_arm_hac_thiet_khai_f0.png',
        );
        await tester.pump(const Duration(milliseconds: 135));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_walk_1.png');
        expect(
          assetOf('hero_layer_armor'),
          'assets/images/hero/armor_item_arm_hac_thiet_khai_f1.png',
        );
        await tester.pump(const Duration(milliseconds: 135));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_walk_2.png');
        await tester.pump(const Duration(milliseconds: 135));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_walk_3.png');
        await tester.pump(const Duration(milliseconds: 135));
        expect(assetOf('hero_layer_body'), 'assets/images/hero/body_walk_0.png');
        await tester.pumpAndSettle();
      },
    );
  });
}
