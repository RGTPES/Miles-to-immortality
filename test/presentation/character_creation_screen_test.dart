import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/screens/character_creation_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';

import 'widget_test_harness.dart';

void main() {
  group('CharacterCreationScreen', () {
    testWidgets(
      'switches Male/Female previews, suggests names, validates length, preserves progress, and enters WorldMap',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(420, 880);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = PlayerState.initial(initialDate: '2026-12-18').copyWith(
          silver: 77,
          stepBank: 1200,
          hasCreatedCharacter: false,
          inventory: const <InventoryEntry>[
            InventoryEntry(
              instanceId: 'herb_1',
              itemId: 'item_mat_co_chi_huyet',
              quantity: 2,
            ),
          ],
        );
        final harness = await WidgetTestHarness.create(seedPlayer: seed);
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          harness.wrapWithApp(const CharacterCreationScreen()),
        );
        await tester.pumpAndSettle();

        String showcaseAsset() => (tester
                .widget<Image>(find.byKey(const Key('hero_showcase_image')))
                .image as AssetImage)
            .assetName;
        String walkerAsset() => (tester
                .widget<Image>(find.byKey(const Key('hero_walker_sprite')))
                .image as AssetImage)
            .assetName;

        // Defaults to Male assets
        expect(showcaseAsset(), HeroAppearance.showcaseIllustrationAsset);
        expect(walkerAsset(), startsWith('assets/images/hero/chibi_walk_'));

        // Switch to Female -> both HD showcase and Chibi preview swap instantly
        await tester.ensureVisible(find.byKey(const Key('select_gender_female')));
        await tester.tap(find.byKey(const Key('select_gender_female')));
        await tester.pumpAndSettle();
        expect(showcaseAsset(), HeroAppearance.femaleShowcaseIllustrationAsset);
        expect(
          walkerAsset(),
          startsWith('assets/images/hero/chibi_female_walk_'),
        );
        expect(
          find.text(GameMessages.characterCreationFemalePreviewNote),
          findsOneWidget,
        );

        // Suggest female name
        await tester.ensureVisible(
          find.byKey(const Key('character_random_name_button')),
        );
        await tester.tap(find.byKey(const Key('character_random_name_button')));
        await tester.pumpAndSettle();
        final textField = tester.widget<TextField>(
          find.byKey(const Key('character_name_input')),
        );
        expect(
          GameMessages.femaleSuggestedNames,
          contains(textField.controller?.text),
        );

        // Invalid 1-char name shows error and blocks transition
        await tester.enterText(
          find.byKey(const Key('character_name_input')),
          'A',
        );
        await tester.ensureVisible(
          find.byKey(const Key('character_creation_confirm_button')),
        );
        await tester.tap(find.byKey(const Key('character_creation_confirm_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('character_name_error')), findsOneWidget);
        expect(find.byType(MainNavigationShell), findsNothing);

        // Enter valid custom name and confirm
        await tester.enterText(
          find.byKey(const Key('character_name_input')),
          '  Tô  Thanh Y  ',
        );
        await tester.ensureVisible(
          find.byKey(const Key('character_creation_confirm_button')),
        );
        await tester.tap(find.byKey(const Key('character_creation_confirm_button')));
        await tester.pumpAndSettle();

        final saved = harness.saveManager.load();
        expect(saved, isNotNull);
        expect(saved!.hasCreatedCharacter, isTrue);
        expect(saved.gender, HeroGender.female);
        expect(saved.characterName, 'Tô Thanh Y');
        // Existing progress preserved untouched
        expect(saved.silver, 77);
        expect(saved.stepBank, 1200);
        expect(saved.inventory.length, 1);

        expect(find.byType(MainNavigationShell), findsOneWidget);
        expect(find.byType(WorldMapScreen), findsOneWidget);
      },
    );
  });
}
