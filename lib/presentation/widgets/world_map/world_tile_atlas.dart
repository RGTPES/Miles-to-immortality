import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Loaded pixel-art `ui.Image` cache for `assets/images/world/*.png`.
///
/// Fails softly (returning `null` entries) when assets are absent in unit/widget tests
/// so [HexWorldPainter] can seamlessly fall back to Thủy Mặc vector hex rendering.
class WorldTileAtlas {
  WorldTileAtlas._({
    required this._terrains,
    required this._props,
    required this._pois,
  });

  const WorldTileAtlas.empty()
      : _terrains = const <HexTerrain, ui.Image>{},
        _props = const <String, ui.Image>{},
        _pois = const <String, ui.Image>{};

  final Map<HexTerrain, ui.Image> _terrains;
  final Map<String, ui.Image> _props;
  final Map<String, ui.Image> _pois;

  static const String _root = 'assets/images/world';

  static const List<String> _propNames = <String>[
    'pine_tree',
    'bamboo_clump',
    'house_thatch',
    'house_tile',
    'lantern',
    'rock',
    'gate_wood',
    'gate_stone',
    'well',
    'tomb_pillar',
    'bridge_rail',
  ];

  static const List<String> _poiNames = <String>[
    'npc',
    'quest_available',
    'quest_ready',
    'gather',
    'enemy',
    'boss',
    'y_quan',
    'tiem_ren',
    'hidden_site',
  ];

  ui.Image? terrainImage(HexTerrain terrain) => _terrains[terrain];

  ui.Image? propImage(String? propName) =>
      propName == null ? null : _props[propName];

  ui.Image? poiImage(String iconKey) => _pois[iconKey];

  /// Loads every world tile PNG from [bundle] (defaults to [rootBundle]).
  static Future<WorldTileAtlas> load({AssetBundle? bundle}) async {
    final activeBundle = bundle ?? rootBundle;
    final terrains = <HexTerrain, ui.Image>{};
    final props = <String, ui.Image>{};
    final pois = <String, ui.Image>{};

    await Future.wait<void>(<Future<void>>[
      for (final terrain in HexTerrain.values)
        _loadOne(activeBundle, '$_root/terrain_${terrain.jsonValue}.png').then(
          (ui.Image? img) {
            if (img != null) {
              terrains[terrain] = img;
            }
          },
        ),
      for (final prop in _propNames)
        _loadOne(activeBundle, '$_root/prop_$prop.png').then(
          (ui.Image? img) {
            if (img != null) {
              props[prop] = img;
            }
          },
        ),
      for (final poi in _poiNames)
        _loadOne(activeBundle, '$_root/poi_$poi.png').then(
          (ui.Image? img) {
            if (img != null) {
              pois[poi] = img;
            }
          },
        ),
    ]);

    return WorldTileAtlas._(terrains: terrains, props: props, pois: pois);
  }

  static Future<ui.Image?> _loadOne(AssetBundle bundle, String path) async {
    try {
      final data = await bundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  /// Releases decoded GPU image handles.
  void dispose() {
    for (final img in _terrains.values) {
      img.dispose();
    }
    for (final img in _props.values) {
      img.dispose();
    }
    for (final img in _pois.values) {
      img.dispose();
    }
  }
}
