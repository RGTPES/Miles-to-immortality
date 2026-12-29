/// Pure-Dart asset path resolver for Region 1 enemy & Boss 2D pixel sprites (`32×32`).
class EnemyAppearance {
  const EnemyAppearance._();

  static const String assetRoot = 'assets/images/enemies';
  static const String fallbackAsset = '$assetRoot/enemy_default.png';

  /// Canonical list of all 18 Region 1 enemy/Boss IDs with dedicated pixel sprites.
  static const Set<String> dedicatedEnemyIds = <String>{
    'enemy_ran_luc_suoi',
    'enemy_soi_hoang_ven_suoi',
    'enemy_boss_mang_xa_suoi',
    'enemy_lon_rung_doc_nha',
    'enemy_bao_rung_ngoai_vi',
    'enemy_boss_huyet_lang_vuong',
    'enemy_thiet_sa_bang_do',
    'enemy_boss_thiet_sa_dau_muc',
    'enemy_son_tac_dao_thu',
    'enemy_manh_ho_son_trai',
    'enemy_boss_hac_phong_trai_chu',
    'enemy_lac_nhat_ho_ve',
    'enemy_boss_lac_nhat_phu_chu',
    'enemy_cam_ve_hoang_do',
    'enemy_boss_thien_khai_tong_su',
    'enemy_thu_lang_co_ve',
    'enemy_boss_hoang_lang_dai_tong_su',
    'enemy_boss_ho_gioi_co_vo_gia',
  };

  /// Returns the bundled pixel PNG asset path for [enemyId] (safe fallback if unknown).
  static String assetFor(String enemyId) {
    if (dedicatedEnemyIds.contains(enemyId)) {
      return '$assetRoot/$enemyId.png';
    }
    return fallbackAsset;
  }

  /// Every enemy PNG asset path expected on disk (18 enemies + default fallback).
  static List<String> allManifestAssetPaths() {
    return <String>[
      for (final id in dedicatedEnemyIds) '$assetRoot/$id.png',
      fallbackAsset,
    ];
  }
}
