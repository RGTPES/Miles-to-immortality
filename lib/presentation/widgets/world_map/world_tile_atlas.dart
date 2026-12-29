import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Loaded pixel-art `ui.Image` cache for `assets/images/world/*.png`,
/// `assets/images/resources/*.png`, and `assets/images/enemies/*.png`.
///
/// Fails softly (returning `null` entries) when assets are absent in unit/widget tests
/// so [HexWorldPainter] can seamlessly fall back to Thủy Mặc vector hex rendering.
class WorldTileAtlas {
  WorldTileAtlas._({
    required this._terrains,
    required this._props,
    required this._pois,
    required this._resources,
    required this._enemies,
  });

  const WorldTileAtlas.empty()
      : _terrains = const <HexTerrain, ui.Image>{},
        _props = const <String, ui.Image>{},
        _pois = const <String, ui.Image>{},
        _resources = const <String, ui.Image>{},
        _enemies = const <String, ui.Image>{};

  final Map<HexTerrain, ui.Image> _terrains;
  final Map<String, ui.Image> _props;
  final Map<String, ui.Image> _pois;
  final Map<String, ui.Image> _resources;
  final Map<String, ui.Image> _enemies;

  static const String _worldRoot = 'assets/images/world';
  static const String _defaultKey = 'default';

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

  static const List<String> _poiSpriteFiles = <String>[
    'poi_rest_house',
    'poi_station_y_quan',
    'poi_station_tiem_ren',
    'poi_hidden_shrine',
    'poi_npc_villager',
    'poi_npc_martial',
    'poi_npc_scholar',
    'badge_quest_available',
    'badge_quest_ready',
    'badge_boss_crown',
  ];

  ui.Image? terrainImage(HexTerrain terrain) => _terrains[terrain];

  ui.Image? propImage(String? propName) =>
      propName == null ? null : _props[propName];

  /// Looks up a POI building/NPC/badge sprite by exact key (e.g. `poi_rest_house`, `badge_quest_ready`).
  ui.Image? poiImage(String key) => _pois[key];

  /// Looks up a gatherable resource sprite by [itemId], falling back to `resource_default`.
  ui.Image? resourceImage(String itemId) =>
      _resources[itemId] ?? _resources[_defaultKey];

  /// Looks up an enemy/Boss sprite by [enemyId], falling back to `enemy_default`.
  ui.Image? enemyImage(String enemyId) =>
      _enemies[enemyId] ?? _enemies[_defaultKey];

  /// Loads every world, resource, and enemy PNG from [bundle] (defaults to [rootBundle]).
  static Future<WorldTileAtlas> load({AssetBundle? bundle}) async {
    final activeBundle = bundle ?? rootBundle;
    final terrains = <HexTerrain, ui.Image>{};
    final props = <String, ui.Image>{};
    final pois = <String, ui.Image>{};
    final resources = <String, ui.Image>{};
    final enemies = <String, ui.Image>{};

    await Future.wait<void>(<Future<void>>[
      for (final terrain in HexTerrain.values)
        _loadOne(activeBundle, '$_worldRoot/terrain_${terrain.jsonValue}.png')
            .then((ui.Image? img) {
          if (img != null) {
            terrains[terrain] = img;
          }
        }),
      for (final prop in _propNames)
        _loadOne(activeBundle, '$_worldRoot/prop_$prop.png').then(
          (ui.Image? img) {
            if (img != null) {
              props[prop] = img;
            }
          },
        ),
      for (final fileName in _poiSpriteFiles)
        _loadOne(activeBundle, '$_worldRoot/$fileName.png').then(
          (ui.Image? img) {
            if (img != null) {
              pois[fileName] = img;
            }
          },
        ),
      for (final itemId in ResourceAppearance.dedicatedResourceItemIds)
        _loadOne(activeBundle, ResourceAppearance.assetFor(itemId)).then(
          (ui.Image? img) {
            if (img != null) {
              resources[itemId] = img;
            }
          },
        ),
      _loadOne(activeBundle, ResourceAppearance.fallbackAsset).then(
        (ui.Image? img) {
          if (img != null) {
            resources[_defaultKey] = img;
          }
        },
      ),
      for (final enemyId in EnemyAppearance.dedicatedEnemyIds)
        _loadOne(activeBundle, EnemyAppearance.assetFor(enemyId)).then(
          (ui.Image? img) {
            if (img != null) {
              enemies[enemyId] = img;
            }
          },
        ),
      _loadOne(activeBundle, EnemyAppearance.fallbackAsset).then(
        (ui.Image? img) {
          if (img != null) {
            enemies[_defaultKey] = img;
          }
        },
      ),
    ]);

    return WorldTileAtlas._(
      terrains: terrains,
      props: props,
      pois: pois,
      resources: resources,
      enemies: enemies,
    );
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
    for (final img in _resources.values) {
      img.dispose();
    }
    for (final img in _enemies.values) {
      img.dispose();
    }
  }
}
