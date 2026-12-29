/// Pure-Dart asset path resolver for Region 1 gatherable resource 2D pixel sprites (`32×32`).
class ResourceAppearance {
  const ResourceAppearance._();

  static const String assetRoot = 'assets/images/resources';
  static const String fallbackAsset = '$assetRoot/resource_default.png';

  /// Canonical set of all 20 gatherable Region 1 materials (7 herbs, 5 ores, 4 fish, 4 woods).
  static const Set<String> dedicatedResourceItemIds = <String>{
    // Herbs (7)
    'item_mat_co_chi_huyet',
    'item_mat_re_hoang_tinh',
    'item_mat_xich_huyet_hoa',
    'item_mat_nhan_sam_rung',
    'item_mat_ho_cot_thao',
    'item_mat_ha_thu_o',
    'item_mat_that_diep_lau',
    // Ores (5)
    'item_mat_sat_tho',
    'item_mat_hac_thiet',
    'item_mat_dong_den',
    'item_mat_tinh_thiet',
    'item_mat_huyen_cuong',
    // Fish (4)
    'item_mat_ca_suoi',
    'item_mat_luon_dam',
    'item_mat_ngan_ngu',
    'item_mat_huyet_ly_ngu',
    // Tiered Mortal-Realm Woods (4)
    'item_mat_go_thong',
    'item_mat_go_lim',
    'item_mat_go_thiet_moc',
    'item_mat_go_huyen_moc',
  };

  /// Returns the bundled pixel PNG asset path for [itemId] (safe fallback if unknown).
  static String assetFor(String itemId) {
    if (dedicatedResourceItemIds.contains(itemId)) {
      return '$assetRoot/$itemId.png';
    }
    return fallbackAsset;
  }

  /// Every resource PNG asset path expected on disk (20 resources + default fallback).
  static List<String> allManifestAssetPaths() {
    return <String>[
      for (final id in dedicatedResourceItemIds) '$assetRoot/$id.png',
      fallbackAsset,
    ];
  }
}
