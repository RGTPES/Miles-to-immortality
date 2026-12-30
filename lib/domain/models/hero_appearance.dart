import 'item_definition.dart';

/// Selectable protagonist gender (`male` / `female`) persisted in [PlayerState].
enum HeroGender {
  male('male'),
  female('female');

  const HeroGender(this.jsonValue);
  final String jsonValue;

  static HeroGender fromJson(String? value) {
    return value == 'female' ? HeroGender.female : HeroGender.male;
  }
}

/// Pure-Dart resolver mapping equipped weapon/armor/accessory item IDs and
/// protagonist [HeroGender] to bundled 2D art paths (`assets/images/hero/`).
///
/// Appearance changes strictly by equipped `armor` and `weapon` — never by
/// realm level or `accessory`. Unknown non-null IDs fall back safely to real
/// bundled placeholder assets so rendering never crashes.
class HeroAppearance {
  const HeroAppearance._({
    required this.resolvedArmorItemId,
    required this.resolvedWeaponItemId,
  });

  factory HeroAppearance.fromEquipment({
    String? weaponItemId,
    String? armorItemId,
  }) {
    final resolvedArmor = armorItemId == null
        ? null
        : (dedicatedArmorItemIds.contains(armorItemId)
            ? armorItemId
            : fallbackArmorItemId);
    final resolvedWeapon = weaponItemId == null
        ? null
        : (dedicatedWeaponItemIds.contains(weaponItemId)
            ? weaponItemId
            : fallbackWeaponItemId);
    return HeroAppearance._(
      resolvedArmorItemId: resolvedArmor,
      resolvedWeaponItemId: resolvedWeapon,
    );
  }

  static const String heroAssetRoot = 'assets/images/hero';
  static const String iconAssetRoot = '$heroAssetRoot/icons';
  static const String stageBackdropAsset = '$heroAssetRoot/stage_backdrop.png';
  static const String portraitAsset = '$heroAssetRoot/hero_portrait.png';
  static const String showcaseIllustrationAsset =
      '$heroAssetRoot/hero_showcase.png';
  static const String femalePortraitAsset =
      '$heroAssetRoot/hero_female_portrait.png';
  static const String femaleShowcaseIllustrationAsset =
      '$heroAssetRoot/hero_female_showcase.png';

  static const int idleFrameCount = 4;
  static const int walkFrameCount = 4;
  static const int chibiIdleFrameCount = 2;
  static const int chibiWalkFrameCount = 4;

  static const List<String> chibiIdleFrameAssets = <String>[
    '$heroAssetRoot/chibi_idle_0.png',
    '$heroAssetRoot/chibi_idle_1.png',
  ];

  static const List<String> chibiWalkFrameAssets = <String>[
    '$heroAssetRoot/chibi_walk_0.png',
    '$heroAssetRoot/chibi_walk_1.png',
    '$heroAssetRoot/chibi_walk_2.png',
    '$heroAssetRoot/chibi_walk_3.png',
  ];

  static const List<String> femaleChibiIdleFrameAssets = <String>[
    '$heroAssetRoot/chibi_female_idle_0.png',
    '$heroAssetRoot/chibi_female_idle_1.png',
  ];

  static const List<String> femaleChibiWalkFrameAssets = <String>[
    '$heroAssetRoot/chibi_female_walk_0.png',
    '$heroAssetRoot/chibi_female_walk_1.png',
    '$heroAssetRoot/chibi_female_walk_2.png',
    '$heroAssetRoot/chibi_female_walk_3.png',
  ];

  static const List<String> bodyIdleFrameAssets = <String>[
    '$heroAssetRoot/body_idle_0.png',
    '$heroAssetRoot/body_idle_1.png',
    '$heroAssetRoot/body_idle_2.png',
    '$heroAssetRoot/body_idle_3.png',
  ];

  static const List<String> bodyWalkFrameAssets = <String>[
    '$heroAssetRoot/body_walk_0.png',
    '$heroAssetRoot/body_walk_1.png',
    '$heroAssetRoot/body_walk_2.png',
    '$heroAssetRoot/body_walk_3.png',
  ];

  static const String fallbackArmorItemId = 'item_arm_ao_vai_tho';
  static const String fallbackWeaponItemId = 'item_wpn_dao_san_cu';
  static const String fallbackAccessoryItemId = 'item_acc_bua_go_binh_an';

  static const Set<String> dedicatedArmorItemIds = <String>{
    'item_arm_ao_vai_tho',
    'item_arm_bi_giap_soi',
    'item_arm_da_hanh_y',
    'item_arm_hac_thiet_khai',
    'item_arm_bao_bi_trang',
    'item_arm_lan_bi_giap',
    'item_arm_khinh_y_hac_thach',
    'item_arm_hac_dong_ho_tam_giap',
    'item_arm_ho_bi_chien_y',
    'item_arm_tinh_thiet_minh_quang',
    'item_arm_lac_nhat_vo_bao',
    'item_arm_huyen_cuong_tong_su_khai',
    'item_arm_thien_khai_vo_bao',
    'item_arm_kim_ti_huyen_giap',
    'item_arm_dai_tong_su_chien_y',
  };

  static const Set<String> dedicatedWeaponItemIds = <String>{
    'item_wpn_dao_san_cu',
    'item_wpn_thiet_con',
    'item_wpn_doan_dao_thanh_khe',
    'item_wpn_hac_thiet_kiem',
    'item_wpn_thanh_phong_kiem',
    'item_wpn_hac_thach_trong_dao',
    'item_wpn_hac_thiet_song_chuy',
    'item_wpn_hac_dong_pha_son_dao',
    'item_wpn_ho_nha_khinh_kiem',
    'item_wpn_tinh_thiet_trong_kich',
    'item_wpn_lac_nhat_te_kiem',
    'item_wpn_huyen_cuong_ba_dao',
    'item_wpn_thien_khai_luu_van_kiem',
    'item_wpn_hoang_lang_huyen_dao',
    'item_wpn_tuyet_anh_huyen_kiem',
  };

  static const Set<String> dedicatedAccessoryItemIds = <String>{
    'item_acc_bua_go_binh_an',
    'item_acc_ho_uyen_da_thu',
    'item_acc_vong_nanh_thu',
    'item_acc_bo_phap_tan_quyen',
    'item_acc_ho_cot_ho_phu',
    'item_acc_ngung_khi_tam_quyen',
    'item_acc_tong_su_ngoc_boi',
    'item_acc_dai_tong_su_an_boi',
  };

  final String? resolvedArmorItemId;
  final String? resolvedWeaponItemId;

  static int _normalizeFrame(int frameIndex) {
    final mod = frameIndex % idleFrameCount;
    return mod < 0 ? mod + idleFrameCount : mod;
  }

  static int _normalizeWalkFrame(int frameIndex) {
    final mod = frameIndex % walkFrameCount;
    return mod < 0 ? mod + walkFrameCount : mod;
  }

  static bool _isInhaleFrame(int frameIndex, {bool walking = false}) {
    final f = walking ? _normalizeWalkFrame(frameIndex) : _normalizeFrame(frameIndex);
    return walking ? (f == 1 || f == 3) : (f == 1 || f == 2);
  }

  String bodyAssetForFrame(int frameIndex) {
    return bodyIdleFrameAssets[_normalizeFrame(frameIndex)];
  }

  String bodyWalkAssetForFrame(int frameIndex) {
    return bodyWalkFrameAssets[_normalizeWalkFrame(frameIndex)];
  }

  static String portraitAssetFor(HeroGender gender) {
    return gender == HeroGender.female ? femalePortraitAsset : portraitAsset;
  }

  static String showcaseIllustrationAssetFor(HeroGender gender) {
    return gender == HeroGender.female
        ? femaleShowcaseIllustrationAsset
        : showcaseIllustrationAsset;
  }

  static String chibiIdleAssetForFrame(
    int frameIndex, {
    HeroGender gender = HeroGender.male,
  }) {
    final frames = gender == HeroGender.female
        ? femaleChibiIdleFrameAssets
        : chibiIdleFrameAssets;
    final mod = frameIndex % chibiIdleFrameCount;
    return frames[mod < 0 ? mod + chibiIdleFrameCount : mod];
  }

  static String chibiWalkAssetForFrame(
    int frameIndex, {
    HeroGender gender = HeroGender.male,
  }) {
    final frames = gender == HeroGender.female
        ? femaleChibiWalkFrameAssets
        : chibiWalkFrameAssets;
    final mod = frameIndex % chibiWalkFrameCount;
    return frames[mod < 0 ? mod + chibiWalkFrameCount : mod];
  }

  String? armorAssetForFrame(int frameIndex, {bool walking = false}) {
    final id = resolvedArmorItemId;
    if (id == null) {
      return null;
    }
    final suffix = _isInhaleFrame(frameIndex, walking: walking) ? 'f1' : 'f0';
    return '$heroAssetRoot/armor_${id}_$suffix.png';
  }

  String? weaponAssetForFrame(int frameIndex, {bool walking = false}) {
    final id = resolvedWeaponItemId;
    if (id == null) {
      return null;
    }
    final suffix = _isInhaleFrame(frameIndex, walking: walking) ? 'f1' : 'f0';
    return '$heroAssetRoot/weapon_${id}_$suffix.png';
  }

  static String emptySlotIconAsset(EquipSlot slot) {
    return '$iconAssetRoot/empty_${slot.jsonValue}.png';
  }

  static String equipmentIconAsset({
    required EquipSlot slot,
    String? itemId,
  }) {
    if (itemId == null) {
      return emptySlotIconAsset(slot);
    }
    switch (slot) {
      case EquipSlot.weapon:
        final resolved = dedicatedWeaponItemIds.contains(itemId)
            ? itemId
            : fallbackWeaponItemId;
        return '$iconAssetRoot/$resolved.png';
      case EquipSlot.armor:
        final resolved = dedicatedArmorItemIds.contains(itemId)
            ? itemId
            : fallbackArmorItemId;
        return '$iconAssetRoot/$resolved.png';
      case EquipSlot.accessory:
        final resolved = dedicatedAccessoryItemIds.contains(itemId)
            ? itemId
            : fallbackAccessoryItemId;
        return '$iconAssetRoot/$resolved.png';
    }
  }

  /// Complete manifest of all bundled PNG assets for disk/integrity checks.
  static List<String> allManifestAssetPaths() {
    return <String>[
      ...bodyIdleFrameAssets,
      ...bodyWalkFrameAssets,
      stageBackdropAsset,
      portraitAsset,
      showcaseIllustrationAsset,
      ...chibiIdleFrameAssets,
      ...chibiWalkFrameAssets,
      femalePortraitAsset,
      femaleShowcaseIllustrationAsset,
      ...femaleChibiIdleFrameAssets,
      ...femaleChibiWalkFrameAssets,
      for (final slot in EquipSlot.values) emptySlotIconAsset(slot),
      for (final id in dedicatedArmorItemIds) ...<String>[
        '$heroAssetRoot/armor_${id}_f0.png',
        '$heroAssetRoot/armor_${id}_f1.png',
        '$iconAssetRoot/$id.png',
      ],
      for (final id in dedicatedWeaponItemIds) ...<String>[
        '$heroAssetRoot/weapon_${id}_f0.png',
        '$heroAssetRoot/weapon_${id}_f1.png',
        '$iconAssetRoot/$id.png',
      ],
      for (final id in dedicatedAccessoryItemIds) '$iconAssetRoot/$id.png',
    ];
  }
}
