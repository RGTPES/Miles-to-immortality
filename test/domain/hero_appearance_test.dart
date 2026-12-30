import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  group('HeroAppearance', () {
    test('unarmed and unarmored hero resolves body frames only', () {
      final appearance = HeroAppearance.fromEquipment();

      expect(appearance.bodyAssetForFrame(0), 'assets/images/hero/body_idle_0.png');
      expect(appearance.bodyAssetForFrame(1), 'assets/images/hero/body_idle_1.png');
      expect(appearance.bodyAssetForFrame(2), 'assets/images/hero/body_idle_2.png');
      expect(appearance.bodyAssetForFrame(3), 'assets/images/hero/body_idle_3.png');
      expect(appearance.bodyAssetForFrame(4), 'assets/images/hero/body_idle_0.png');
      expect(appearance.bodyAssetForFrame(-1), 'assets/images/hero/body_idle_3.png');
      expect(appearance.bodyWalkAssetForFrame(0), 'assets/images/hero/body_walk_0.png');
      expect(appearance.bodyWalkAssetForFrame(1), 'assets/images/hero/body_walk_1.png');
      expect(appearance.bodyWalkAssetForFrame(2), 'assets/images/hero/body_walk_2.png');
      expect(appearance.bodyWalkAssetForFrame(3), 'assets/images/hero/body_walk_3.png');
      expect(appearance.bodyWalkAssetForFrame(4), 'assets/images/hero/body_walk_0.png');
      expect(appearance.bodyWalkAssetForFrame(-1), 'assets/images/hero/body_walk_3.png');
      expect(HeroAppearance.portraitAsset, 'assets/images/hero/hero_portrait.png');
      expect(
        HeroAppearance.showcaseIllustrationAsset,
        'assets/images/hero/hero_showcase.png',
      );
      expect(
        HeroAppearance.chibiIdleAssetForFrame(0),
        'assets/images/hero/chibi_idle_0.png',
      );
      expect(
        HeroAppearance.chibiIdleAssetForFrame(1),
        'assets/images/hero/chibi_idle_1.png',
      );
      expect(
        HeroAppearance.chibiIdleAssetForFrame(2),
        'assets/images/hero/chibi_idle_0.png',
      );
      expect(
        HeroAppearance.chibiIdleAssetForFrame(-1),
        'assets/images/hero/chibi_idle_1.png',
      );
      expect(
        HeroAppearance.chibiWalkAssetForFrame(0),
        'assets/images/hero/chibi_walk_0.png',
      );
      expect(
        HeroAppearance.chibiWalkAssetForFrame(3),
        'assets/images/hero/chibi_walk_3.png',
      );
      expect(
        HeroAppearance.chibiWalkAssetForFrame(4),
        'assets/images/hero/chibi_walk_0.png',
      );
      expect(
        HeroAppearance.chibiWalkAssetForFrame(-1),
        'assets/images/hero/chibi_walk_3.png',
      );
      expect(HeroGender.fromJson('female'), HeroGender.female);
      expect(HeroGender.fromJson('male'), HeroGender.male);
      expect(HeroGender.fromJson(null), HeroGender.male);
      expect(HeroGender.fromJson('unknown'), HeroGender.male);
      expect(
        HeroAppearance.portraitAssetFor(HeroGender.male),
        HeroAppearance.portraitAsset,
      );
      expect(
        HeroAppearance.portraitAssetFor(HeroGender.female),
        HeroAppearance.femalePortraitAsset,
      );
      expect(
        HeroAppearance.showcaseIllustrationAssetFor(HeroGender.male),
        HeroAppearance.showcaseIllustrationAsset,
      );
      expect(
        HeroAppearance.showcaseIllustrationAssetFor(HeroGender.female),
        HeroAppearance.femaleShowcaseIllustrationAsset,
      );
      expect(
        HeroAppearance.chibiIdleAssetForFrame(0, gender: HeroGender.female),
        'assets/images/hero/chibi_female_idle_0.png',
      );
      expect(
        HeroAppearance.chibiIdleAssetForFrame(1, gender: HeroGender.female),
        'assets/images/hero/chibi_female_idle_1.png',
      );
      expect(
        HeroAppearance.chibiWalkAssetForFrame(2, gender: HeroGender.female),
        'assets/images/hero/chibi_female_walk_2.png',
      );
      expect(
        HeroAppearance.chibiWalkAssetForFrame(-1, gender: HeroGender.female),
        'assets/images/hero/chibi_female_walk_3.png',
      );
      expect(appearance.armorAssetForFrame(0), isNull);
      expect(appearance.weaponAssetForFrame(0), isNull);
    });

    test('breathing frame mapping aligns armor and weapon f0/f1 with body idle frames', () {
      final appearance = HeroAppearance.fromEquipment(
        armorItemId: 'item_arm_hac_thiet_khai',
        weaponItemId: 'item_wpn_thanh_phong_kiem',
      );

      expect(
        appearance.armorAssetForFrame(0),
        'assets/images/hero/armor_item_arm_hac_thiet_khai_f0.png',
      );
      expect(
        appearance.armorAssetForFrame(1),
        'assets/images/hero/armor_item_arm_hac_thiet_khai_f1.png',
      );
      expect(
        appearance.armorAssetForFrame(2),
        'assets/images/hero/armor_item_arm_hac_thiet_khai_f1.png',
      );
      expect(
        appearance.armorAssetForFrame(3),
        'assets/images/hero/armor_item_arm_hac_thiet_khai_f0.png',
      );
      expect(
        appearance.weaponAssetForFrame(0),
        'assets/images/hero/weapon_item_wpn_thanh_phong_kiem_f0.png',
      );
      expect(
        appearance.weaponAssetForFrame(1),
        'assets/images/hero/weapon_item_wpn_thanh_phong_kiem_f1.png',
      );
      expect(
        appearance.weaponAssetForFrame(2),
        'assets/images/hero/weapon_item_wpn_thanh_phong_kiem_f1.png',
      );
      expect(
        appearance.weaponAssetForFrame(3),
        'assets/images/hero/weapon_item_wpn_thanh_phong_kiem_f0.png',
      );
    });

    test('unknown non-null item IDs safely fall back to real bundled assets', () {
      final appearance = HeroAppearance.fromEquipment(
        armorItemId: 'item_arm_fake_test_id',
        weaponItemId: 'item_wpn_fake_test_id',
      );

      expect(
        appearance.armorAssetForFrame(0),
        'assets/images/hero/armor_${HeroAppearance.fallbackArmorItemId}_f0.png',
      );
      expect(
        appearance.weaponAssetForFrame(1),
        'assets/images/hero/weapon_${HeroAppearance.fallbackWeaponItemId}_f1.png',
      );
      expect(
        HeroAppearance.equipmentIconAsset(
          slot: EquipSlot.armor,
          itemId: 'item_arm_fake_test_id',
        ),
        'assets/images/hero/icons/${HeroAppearance.fallbackArmorItemId}.png',
      );
      expect(
        HeroAppearance.equipmentIconAsset(
          slot: EquipSlot.weapon,
          itemId: 'item_wpn_fake_test_id',
        ),
        'assets/images/hero/icons/${HeroAppearance.fallbackWeaponItemId}.png',
      );
      expect(
        HeroAppearance.equipmentIconAsset(
          slot: EquipSlot.accessory,
          itemId: 'item_acc_fake_test_id',
        ),
        'assets/images/hero/icons/${HeroAppearance.fallbackAccessoryItemId}.png',
      );
    });

    test('equipmentIconAsset resolves empty silhouettes and dedicated icons', () {
      expect(
        HeroAppearance.equipmentIconAsset(slot: EquipSlot.armor, itemId: null),
        'assets/images/hero/icons/empty_armor.png',
      );
      expect(
        HeroAppearance.equipmentIconAsset(slot: EquipSlot.weapon, itemId: null),
        'assets/images/hero/icons/empty_weapon.png',
      );
      expect(
        HeroAppearance.equipmentIconAsset(
          slot: EquipSlot.accessory,
          itemId: null,
        ),
        'assets/images/hero/icons/empty_accessory.png',
      );
      expect(
        HeroAppearance.equipmentIconAsset(
          slot: EquipSlot.accessory,
          itemId: 'item_acc_tong_su_ngoc_boi',
        ),
        'assets/images/hero/icons/item_acc_tong_su_ngoc_boi.png',
      );
    });
  });
}
