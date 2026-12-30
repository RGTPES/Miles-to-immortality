import 'package:miles_to_immortality/domain/models/hex_coord.dart';

/// Terrain visual & traversal classification for a hex map tile.
enum HexTerrain {
  grass('grass'),
  path('path'),
  water('water'),
  bridge('bridge'),
  forest('forest'),
  bamboo('bamboo'),
  mountain('mountain'),
  stone('stone'),
  villageGround('village_ground'),
  townGround('town_ground'),
  palaceFloor('palace_floor'),
  tombFloor('tomb_floor'),
  mistWall('mist_wall');

  const HexTerrain(this.jsonValue);
  final String jsonValue;

  static HexTerrain fromJson(String value) {
    return HexTerrain.values.firstWhere(
      (HexTerrain e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown HexTerrain: $value'),
    );
  }
}

/// Interactive Point of Interest category placed on a hex tile.
enum MapPoiType {
  npc('npc'),
  gather('gather'),
  enemy('enemy'),
  station('station'),
  rest('rest'),
  hiddenSite('hidden_site');

  const MapPoiType(this.jsonValue);
  final String jsonValue;

  static MapPoiType fromJson(String value) {
    return MapPoiType.values.firstWhere(
      (MapPoiType e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown MapPoiType: $value'),
    );
  }
}

/// Named sub-region on the hex map corresponding 1-to-1 with a `nodes.json` entry.
class MapZone {
  const MapZone({
    required this.zoneId,
    required this.name,
    required this.isHub,
    required this.labelQ,
    required this.labelR,
    required this.spawnQ,
    required this.spawnR,
    this.restCost = 10,
    this.restName = '',
    this.requiredFlags = const <String>[],
  });

  factory MapZone.fromJson(Map<String, dynamic> json) {
    final rawFlags =
        json['required_flags'] as List<dynamic>? ?? const <dynamic>[];
    return MapZone(
      zoneId: json['zone_id'] as String,
      name: json['name'] as String,
      isHub: json['is_hub'] as bool? ?? false,
      labelQ: (json['label_q'] as num).toInt(),
      labelR: (json['label_r'] as num).toInt(),
      spawnQ: (json['spawn_q'] as num).toInt(),
      spawnR: (json['spawn_r'] as num).toInt(),
      restCost: (json['rest_cost'] as num?)?.toInt() ?? 10,
      restName: json['rest_name'] as String? ?? '',
      requiredFlags: rawFlags.map((dynamic e) => e as String).toList(),
    );
  }

  final String zoneId;
  final String name;
  final bool isHub;
  final int labelQ;
  final int labelR;
  final int spawnQ;
  final int spawnR;
  final int restCost;
  final String restName;
  final List<String> requiredFlags;

  HexCoord get spawn => HexCoord(spawnQ, spawnR);
  HexCoord get labelCoord => HexCoord(labelQ, labelR);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'zone_id': zoneId,
      'name': name,
      'is_hub': isHub,
      'label_q': labelQ,
      'label_r': labelR,
      'spawn_q': spawnQ,
      'spawn_r': spawnR,
      'rest_cost': restCost,
      'rest_name': restName,
      'required_flags': requiredFlags,
    };
  }
}

/// Single hexagonal tile in `assets/data/world_map.json`.
class HexTile {
  const HexTile({
    required this.q,
    required this.r,
    required this.zoneId,
    required this.terrain,
    required this.walkable,
    this.prop,
    this.gateRequiredFlags = const <String>[],
  });

  factory HexTile.fromJson(Map<String, dynamic> json) {
    final rawFlags =
        json['gate_required_flags'] as List<dynamic>? ?? const <dynamic>[];
    return HexTile(
      q: (json['q'] as num).toInt(),
      r: (json['r'] as num).toInt(),
      zoneId: json['zone_id'] as String,
      terrain: HexTerrain.fromJson(json['terrain'] as String),
      walkable: json['walkable'] as bool? ?? true,
      prop: json['prop'] as String?,
      gateRequiredFlags: rawFlags.map((dynamic e) => e as String).toList(),
    );
  }

  final int q;
  final int r;
  final String zoneId;
  final HexTerrain terrain;
  final bool walkable;
  final String? prop;
  final List<String> gateRequiredFlags;

  HexCoord get coord => HexCoord(q, r);
  String get key => '$q,$r';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'q': q,
      'r': r,
      'zone_id': zoneId,
      'terrain': terrain.jsonValue,
      'walkable': walkable,
      'prop': prop,
      'gate_required_flags': gateRequiredFlags,
    };
  }
}

/// Interactive entity anchor on a specific hex tile.
class MapPoi {
  const MapPoi({
    required this.poiId,
    required this.type,
    required this.targetId,
    required this.zoneId,
    required this.q,
    required this.r,
  });

  factory MapPoi.fromJson(Map<String, dynamic> json) {
    return MapPoi(
      poiId: json['poi_id'] as String,
      type: MapPoiType.fromJson(json['type'] as String),
      targetId: json['target_id'] as String,
      zoneId: json['zone_id'] as String,
      q: (json['q'] as num).toInt(),
      r: (json['r'] as num).toInt(),
    );
  }

  final String poiId;
  final MapPoiType type;
  final String targetId;
  final String zoneId;
  final int q;
  final int r;

  HexCoord get coord => HexCoord(q, r);
  String get tileKey => '$q,$r';

  /// True for fishing POIs (`gather_fish_*`) on water tiles interacted from adjacent shore (`hexDistance == 1`).
  bool get isAdjacentWaterInteraction =>
      type == MapPoiType.gather && targetId.startsWith('gather_fish_');

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'poi_id': poiId,
      'type': type.jsonValue,
      'target_id': targetId,
      'zone_id': zoneId,
      'q': q,
      'r': r,
    };
  }
}

/// Complete static hex world map dataset loaded from `assets/data/world_map.json`.
class WorldMapDefinition {
  WorldMapDefinition({
    required this.mapId,
    required this.regionName,
    required this.visionRadius,
    required List<MapZone> zones,
    required List<HexTile> tiles,
    required List<MapPoi> pois,
  })  : zones = List<MapZone>.unmodifiable(zones),
        tiles = List<HexTile>.unmodifiable(tiles),
        pois = List<MapPoi>.unmodifiable(pois),
        zonesById = Map<String, MapZone>.unmodifiable(<String, MapZone>{
          for (final z in zones) z.zoneId: z,
        }),
        tilesByKey = Map<String, HexTile>.unmodifiable(<String, HexTile>{
          for (final t in tiles) t.key: t,
        }),
        poisById = Map<String, MapPoi>.unmodifiable(<String, MapPoi>{
          for (final p in pois) p.poiId: p,
        }),
        poisByTileKey = _indexPoisByTile(pois),
        tilesByZoneId = _indexTilesByZone(tiles);

  const WorldMapDefinition._empty()
      : mapId = '',
        regionName = '',
        visionRadius = 2,
        zones = const <MapZone>[],
        tiles = const <HexTile>[],
        pois = const <MapPoi>[],
        zonesById = const <String, MapZone>{},
        tilesByKey = const <String, HexTile>{},
        poisById = const <String, MapPoi>{},
        poisByTileKey = const <String, List<MapPoi>>{},
        tilesByZoneId = const <String, List<HexTile>>{};

  factory WorldMapDefinition.fromJson(Map<String, dynamic> json) {
    final rawZones = json['zones'] as List<dynamic>? ?? const <dynamic>[];
    final rawTiles = json['tiles'] as List<dynamic>? ?? const <dynamic>[];
    final rawPois = json['pois'] as List<dynamic>? ?? const <dynamic>[];
    return WorldMapDefinition(
      mapId: json['map_id'] as String,
      regionName: json['region_name'] as String,
      visionRadius: (json['vision_radius'] as num?)?.toInt() ?? 2,
      zones: rawZones
          .map((dynamic e) => MapZone.fromJson(e as Map<String, dynamic>))
          .toList(),
      tiles: rawTiles
          .map((dynamic e) => HexTile.fromJson(e as Map<String, dynamic>))
          .toList(),
      pois: rawPois
          .map((dynamic e) => MapPoi.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static const WorldMapDefinition empty = WorldMapDefinition._empty();

  final String mapId;
  final String regionName;
  final int visionRadius;
  final List<MapZone> zones;
  final List<HexTile> tiles;
  final List<MapPoi> pois;

  final Map<String, MapZone> zonesById;
  final Map<String, HexTile> tilesByKey;
  final Map<String, MapPoi> poisById;
  final Map<String, List<MapPoi>> poisByTileKey;
  final Map<String, List<HexTile>> tilesByZoneId;

  static Map<String, List<MapPoi>> _indexPoisByTile(List<MapPoi> pois) {
    final grouped = <String, List<MapPoi>>{};
    for (final poi in pois) {
      grouped.putIfAbsent(poi.tileKey, () => <MapPoi>[]).add(poi);
    }
    return Map<String, List<MapPoi>>.unmodifiable(<String, List<MapPoi>>{
      for (final entry in grouped.entries)
        entry.key: List<MapPoi>.unmodifiable(entry.value),
    });
  }

  static Map<String, List<HexTile>> _indexTilesByZone(List<HexTile> tiles) {
    final grouped = <String, List<HexTile>>{};
    for (final tile in tiles) {
      grouped.putIfAbsent(tile.zoneId, () => <HexTile>[]).add(tile);
    }
    return Map<String, List<HexTile>>.unmodifiable(<String, List<HexTile>>{
      for (final entry in grouped.entries)
        entry.key: List<HexTile>.unmodifiable(entry.value),
    });
  }

  /// Finds all POIs matching [type] and optional [targetId] / [zoneId].
  List<MapPoi> findPois({
    required MapPoiType type,
    String? targetId,
    String? zoneId,
  }) {
    return pois
        .where(
          (MapPoi poi) =>
              poi.type == type &&
              (targetId == null || poi.targetId == targetId) &&
              (zoneId == null || poi.zoneId == zoneId),
        )
        .toList();
  }

  /// Finds the first POI matching [type] and [targetId] (optionally scoped to [zoneId]).
  MapPoi? findPoi({
    required MapPoiType type,
    required String targetId,
    String? zoneId,
  }) {
    for (final poi in pois) {
      if (poi.type == type &&
          poi.targetId == targetId &&
          (zoneId == null || poi.zoneId == zoneId)) {
        return poi;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'map_id': mapId,
      'region_name': regionName,
      'vision_radius': visionRadius,
      'zones': zones.map((MapZone e) => e.toJson()).toList(),
      'tiles': tiles.map((HexTile e) => e.toJson()).toList(),
      'pois': pois.map((MapPoi e) => e.toJson()).toList(),
    };
  }
}
