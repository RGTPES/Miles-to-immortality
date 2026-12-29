import 'dart:collection';
import 'dart:convert';
import 'dart:io';

// Deterministic generator for Region 1 ("Biên Hoang Chi Địa") hex world map.
// Uses odd-r offset coordinates (col, row) converted to pointy-top axial (q, r):
//   q = col - (row - (row & 1)) ~/ 2
//   r = row
// Outputs: assets/data/world_map.json

const int _cols = 34;
const int _rows = 28;

class _OffsetPos {
  const _OffsetPos(this.col, this.row);
  final int col;
  final int row;

  int get q => col - ((row - (row & 1)) ~/ 2);
  int get r => row;
  String get key => '$q,$r';
}

class _MutableTile {
  _MutableTile({
    required this.col,
    required this.row,
    required this.zoneId,
    required this.terrain,
    required this.walkable,
    List<String>? gateRequiredFlags,
  }) : gateRequiredFlags = gateRequiredFlags ?? <String>[];

  final int col;
  final int row;
  String zoneId;
  String terrain;
  bool walkable;
  String? prop;
  List<String> gateRequiredFlags;

  int get q => col - ((row - (row & 1)) ~/ 2);
  int get r => row;
  String get key => '$q,$r';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'q': q,
        'r': r,
        'zone_id': zoneId,
        'terrain': terrain,
        'walkable': walkable,
        'prop': prop,
        'gate_required_flags': gateRequiredFlags,
      };
}

class _ZoneBox {
  const _ZoneBox({
    required this.zoneId,
    required this.isHub,
    required this.minCol,
    required this.maxCol,
    required this.minRow,
    required this.maxRow,
    required this.baseTerrain,
    required this.spawnCol,
    required this.spawnRow,
    required this.labelCol,
    required this.labelRow,
  });

  final String zoneId;
  final bool isHub;
  final int minCol;
  final int maxCol;
  final int minRow;
  final int maxRow;
  final String baseTerrain;
  final int spawnCol;
  final int spawnRow;
  final int labelCol;
  final int labelRow;

  bool contains(int c, int r) =>
      c >= minCol && c <= maxCol && r >= minRow && r <= maxRow;
}

const List<_ZoneBox> _zoneBoxes = <_ZoneBox>[
  _ZoneBox(
    zoneId: 'node_01_thanh_khe_thon',
    isHub: true,
    minCol: 2,
    maxCol: 9,
    minRow: 2,
    maxRow: 7,
    baseTerrain: 'village_ground',
    spawnCol: 5,
    spawnRow: 5,
    labelCol: 5,
    labelRow: 4,
  ),
  _ZoneBox(
    zoneId: 'node_02_bo_suoi_thanh_khe',
    isHub: false,
    minCol: 12,
    maxCol: 20,
    minRow: 2,
    maxRow: 7,
    baseTerrain: 'grass',
    spawnCol: 13,
    spawnRow: 5,
    labelCol: 16,
    labelRow: 4,
  ),
  _ZoneBox(
    zoneId: 'node_03_rung_sau_ngoai_vi',
    isHub: false,
    minCol: 23,
    maxCol: 31,
    minRow: 2,
    maxRow: 7,
    baseTerrain: 'forest',
    spawnCol: 24,
    spawnRow: 5,
    labelCol: 27,
    labelRow: 4,
  ),
  _ZoneBox(
    zoneId: 'node_04_hac_thach_tran',
    isHub: true,
    minCol: 23,
    maxCol: 31,
    minRow: 10,
    maxRow: 16,
    baseTerrain: 'town_ground',
    spawnCol: 27,
    spawnRow: 11,
    labelCol: 27,
    labelRow: 13,
  ),
  _ZoneBox(
    zoneId: 'node_05_trai_son_tac',
    isHub: false,
    minCol: 12,
    maxCol: 20,
    minRow: 10,
    maxRow: 16,
    baseTerrain: 'stone',
    spawnCol: 19,
    spawnRow: 13,
    labelCol: 16,
    labelRow: 13,
  ),
  _ZoneBox(
    zoneId: 'node_06_lac_nhat_vo_phu',
    isHub: true,
    minCol: 2,
    maxCol: 9,
    minRow: 10,
    maxRow: 16,
    baseTerrain: 'palace_floor',
    spawnCol: 8,
    spawnRow: 13,
    labelCol: 5,
    labelRow: 13,
  ),
  _ZoneBox(
    zoneId: 'node_07_hoang_do_thien_khai',
    isHub: true,
    minCol: 2,
    maxCol: 11,
    minRow: 19,
    maxRow: 25,
    baseTerrain: 'town_ground',
    spawnCol: 6,
    spawnRow: 20,
    labelCol: 6,
    labelRow: 22,
  ),
  _ZoneBox(
    zoneId: 'node_08_hoang_lang_cam_dia',
    isHub: false,
    minCol: 14,
    maxCol: 21,
    minRow: 19,
    maxRow: 25,
    baseTerrain: 'tomb_floor',
    spawnCol: 15,
    spawnRow: 22,
    labelCol: 17,
    labelRow: 22,
  ),
  _ZoneBox(
    zoneId: 'node_09_hoang_that_mat_that',
    isHub: false,
    minCol: 24,
    maxCol: 31,
    minRow: 19,
    maxRow: 25,
    baseTerrain: 'tomb_floor',
    spawnCol: 25,
    spawnRow: 22,
    labelCol: 27,
    labelRow: 22,
  ),
];

class _GateSpec {
  const _GateSpec({
    required this.targetZoneId,
    required this.tiles,
    required this.terrain,
    required this.prop,
  });

  final String targetZoneId;
  final List<_OffsetPos> tiles;
  final String terrain;
  final String prop;
}

const List<_GateSpec> _gates = <_GateSpec>[
  _GateSpec(
    targetZoneId: 'node_02_bo_suoi_thanh_khe',
    tiles: <_OffsetPos>[_OffsetPos(10, 5), _OffsetPos(11, 5)],
    terrain: 'bridge',
    prop: 'bridge_rail',
  ),
  _GateSpec(
    targetZoneId: 'node_03_rung_sau_ngoai_vi',
    tiles: <_OffsetPos>[_OffsetPos(21, 5), _OffsetPos(22, 5)],
    terrain: 'path',
    prop: 'gate_wood',
  ),
  _GateSpec(
    targetZoneId: 'node_04_hac_thach_tran',
    tiles: <_OffsetPos>[_OffsetPos(27, 8), _OffsetPos(27, 9)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    targetZoneId: 'node_05_trai_son_tac',
    tiles: <_OffsetPos>[_OffsetPos(21, 13), _OffsetPos(22, 13)],
    terrain: 'path',
    prop: 'gate_wood',
  ),
  _GateSpec(
    targetZoneId: 'node_06_lac_nhat_vo_phu',
    tiles: <_OffsetPos>[_OffsetPos(10, 13), _OffsetPos(11, 13)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    targetZoneId: 'node_07_hoang_do_thien_khai',
    tiles: <_OffsetPos>[_OffsetPos(6, 17), _OffsetPos(6, 18)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    targetZoneId: 'node_08_hoang_lang_cam_dia',
    tiles: <_OffsetPos>[_OffsetPos(12, 22), _OffsetPos(13, 22)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    targetZoneId: 'node_09_hoang_that_mat_that',
    tiles: <_OffsetPos>[_OffsetPos(22, 22), _OffsetPos(23, 22)],
    terrain: 'stone',
    prop: 'gate_stone',
  ),
];

void main() {
  final nodesFile = File('assets/data/nodes.json');
  final npcsFile = File('assets/data/npcs.json');
  if (!nodesFile.existsSync() || !npcsFile.existsSync()) {
    stderr.writeln('Run this script from the repository root.');
    exit(1);
  }

  final rawNodes = (jsonDecode(nodesFile.readAsStringSync()) as List<dynamic>)
      .cast<Map<String, dynamic>>();
  final rawNpcs = (jsonDecode(npcsFile.readAsStringSync()) as List<dynamic>)
      .cast<Map<String, dynamic>>();

  final nodesById = <String, Map<String, dynamic>>{
    for (final n in rawNodes) n['node_id'] as String: n,
  };
  final npcsByZone = <String, List<Map<String, dynamic>>>{};
  for (final npc in rawNpcs) {
    final zoneId = npc['node_id'] as String;
    npcsByZone.putIfAbsent(zoneId, () => <Map<String, dynamic>>[]).add(npc);
  }

  final grid = List<List<_MutableTile>>.generate(
    _rows,
    (int r) => List<_MutableTile>.generate(
      _cols,
      (int c) {
        final zone = _nearestZoneId(c, r);
        final hash = (c * 73 + r * 151) & 0xFF;
        final isWaterBorder = r >= 1 && r <= 8 && c >= 10 && c <= 11;
        final isMistNorth = r <= 1 && c <= 10;
        final terrain = isMistNorth
            ? 'mist_wall'
            : (isWaterBorder
                ? 'water'
                : (hash % 11 == 0 ? 'water' : 'mountain'));
        return _MutableTile(
          col: c,
          row: r,
          zoneId: zone,
          terrain: terrain,
          walkable: false,
        );
      },
    ),
  );

  _MutableTile at(int c, int r) => grid[r][c];

  // Carve each zone with natural rounded corners & themed eastern terrain
  for (final box in _zoneBoxes) {
    for (var r = box.minRow; r <= box.maxRow; r++) {
      for (var c = box.minCol; c <= box.maxCol; c++) {
        final isCorner = (c == box.minCol || c == box.maxCol) &&
            (r == box.minRow || r == box.maxRow);
        final tile = at(c, r);
        tile.zoneId = box.zoneId;
        if (isCorner && box.zoneId != 'node_07_hoang_do_thien_khai') {
          tile.terrain = box.zoneId == 'node_02_bo_suoi_thanh_khe'
              ? 'water'
              : (box.zoneId == 'node_01_thanh_khe_thon'
                  ? 'grass'
                  : 'mountain');
          tile.walkable = box.zoneId == 'node_01_thanh_khe_thon';
          if (tile.terrain == 'grass') {
            tile.prop = 'bamboo_clump';
          }
          continue;
        }
        tile.terrain = box.baseTerrain;
        tile.walkable = true;
      }
    }
  }

  // Seal north wall of Thanh Khê Thôn with continuous mist_wall
  for (var c = 1; c <= 10; c++) {
    final t = at(c, 1);
    t.zoneId = 'node_01_thanh_khe_thon';
    t.terrain = 'mist_wall';
    t.walkable = false;
    t.prop = null;
  }

  // Add Thanh Khê river meanders inside node_02
  for (final pos in const <_OffsetPos>[
    _OffsetPos(15, 2),
    _OffsetPos(16, 2),
    _OffsetPos(16, 3),
    _OffsetPos(17, 6),
    _OffsetPos(17, 7),
    _OffsetPos(18, 7),
  ]) {
    final t = at(pos.col, pos.row);
    t.terrain = 'water';
    t.walkable = false;
    t.prop = null;
  }

  // Scenic terrain patches inside wild zones
  for (var c = 23; c <= 31; c++) {
    for (var r = 2; r <= 7; r++) {
      final t = at(c, r);
      if (!t.walkable) continue;
      if ((c + r) % 3 == 0) {
        t.terrain = 'bamboo';
      } else if ((c * 3 + r) % 5 == 0) {
        t.terrain = 'grass';
      }
    }
  }
  // Mountain lake corner in Lạc Nhật Võ Phủ
  for (final pos in const <_OffsetPos>[
    _OffsetPos(2, 15),
    _OffsetPos(3, 15),
    _OffsetPos(3, 16),
  ]) {
    final t = at(pos.col, pos.row);
    t.terrain = 'water';
    t.walkable = false;
  }
  // Imperial moat strip on west edge of Hoàng Đô
  for (final pos in const <_OffsetPos>[
    _OffsetPos(2, 23),
    _OffsetPos(2, 24),
    _OffsetPos(2, 25),
  ]) {
    final t = at(pos.col, pos.row);
    t.terrain = 'water';
    t.walkable = false;
  }
  // Stone courtyard highlights in Hoàng Đô & Hắc Thạch Trấn & Lạc Nhật
  for (final pos in const <_OffsetPos>[
    _OffsetPos(26, 13),
    _OffsetPos(27, 13),
    _OffsetPos(28, 13),
    _OffsetPos(5, 13),
    _OffsetPos(6, 13),
    _OffsetPos(5, 22),
    _OffsetPos(6, 22),
    _OffsetPos(7, 22),
    _OffsetPos(8, 22),
    _OffsetPos(27, 22),
    _OffsetPos(28, 22),
  ]) {
    final t = at(pos.col, pos.row);
    if (t.walkable) t.terrain = 'palace_floor';
  }

  // Paint main road trails connecting every zone spawn cleanly
  final roadPaths = <List<_OffsetPos>>[
    _line(5, 5, 9, 5), // node_01 -> gate 1
    _line(12, 5, 20, 5), // node_02 -> gate 2
    _line(23, 5, 27, 5), // node_03 east
    _line(27, 5, 27, 7), // node_03 south to gate 3
    _line(27, 10, 27, 13), // node_04 north entrance
    _line(23, 13, 27, 13), // node_04 west to gate 4
    _line(12, 13, 20, 13), // node_05 east-west trail
    _line(6, 13, 9, 13), // node_06 east entrance
    _line(6, 13, 6, 16), // node_06 south to gate 6
    _line(6, 19, 6, 22), // node_07 north entrance
    _line(6, 22, 11, 22), // node_07 east to gate 7
    _line(14, 22, 21, 22), // node_08 east-west corridor
    _line(24, 22, 28, 22), // node_09 sanctum aisle
  ];
  for (final path in roadPaths) {
    for (final p in path) {
      final t = at(p.col, p.row);
      t.walkable = true;
      t.terrain = t.zoneId == 'node_09_hoang_that_mat_that' ? 'stone' : 'path';
      t.prop = null;
    }
  }

  // Carve & flag story gates (only passable links between consecutive zones)
  for (final gate in _gates) {
    final targetNode = nodesById[gate.targetZoneId]!;
    final reqFlags = (targetNode['required_flags'] as List<dynamic>)
        .map((dynamic e) => e as String)
        .toList();
    for (var i = 0; i < gate.tiles.length; i++) {
      final p = gate.tiles[i];
      final t = at(p.col, p.row);
      t.zoneId = i == 0 ? t.zoneId : gate.targetZoneId;
      t.terrain = gate.terrain;
      t.walkable = true;
      t.prop = gate.prop;
      t.gateRequiredFlags = i == 0 ? reqFlags : <String>[];
    }
  }

  // Ensure exact gate zone ownership on boundary row/col
  at(10, 5).zoneId = 'node_01_thanh_khe_thon';
  at(11, 5).zoneId = 'node_02_bo_suoi_thanh_khe';
  at(21, 5).zoneId = 'node_02_bo_suoi_thanh_khe';
  at(22, 5).zoneId = 'node_03_rung_sau_ngoai_vi';
  at(27, 8).zoneId = 'node_03_rung_sau_ngoai_vi';
  at(27, 9).zoneId = 'node_04_hac_thach_tran';
  at(22, 13).zoneId = 'node_04_hac_thach_tran';
  at(21, 13).zoneId = 'node_05_trai_son_tac';
  // Fix flag direction for east->west gates (gate encountered first when entering from previous zone)
  at(22, 13).gateRequiredFlags =
      (nodesById['node_05_trai_son_tac']!['required_flags'] as List<dynamic>)
          .cast<String>();
  at(21, 13).gateRequiredFlags = <String>[];
  at(11, 13).zoneId = 'node_05_trai_son_tac';
  at(10, 13).zoneId = 'node_06_lac_nhat_vo_phu';
  at(11, 13).gateRequiredFlags =
      (nodesById['node_06_lac_nhat_vo_phu']!['required_flags'] as List<dynamic>)
          .cast<String>();
  at(10, 13).gateRequiredFlags = <String>[];
  at(6, 17).zoneId = 'node_06_lac_nhat_vo_phu';
  at(6, 18).zoneId = 'node_07_hoang_do_thien_khai';
  at(12, 22).zoneId = 'node_07_hoang_do_thien_khai';
  at(13, 22).zoneId = 'node_08_hoang_lang_cam_dia';
  at(22, 22).zoneId = 'node_08_hoang_lang_cam_dia';
  at(23, 22).zoneId = 'node_09_hoang_that_mat_that';

  // Reserve spawns & gates so POIs never block them
  final reserved = <String>{
    for (final box in _zoneBoxes) _OffsetPos(box.spawnCol, box.spawnRow).key,
    for (final gate in _gates)
      for (final gp in gate.tiles) gp.key,
  };

  // Place exact 1 POI per NPC, gather, enemy, station, and hidden_site
  final pois = <Map<String, dynamic>>[];
  final usedPoiTiles = <String>{};

  Map<String, dynamic> placePoi({
    required _ZoneBox box,
    required String poiId,
    required String type,
    required String targetId,
    required List<_OffsetPos> preferred,
  }) {
    _MutableTile? chosen;
    for (final p in preferred) {
      if (!box.contains(p.col, p.row)) continue;
      final t = at(p.col, p.row);
      if (t.walkable &&
          t.gateRequiredFlags.isEmpty &&
          !reserved.contains(t.key) &&
          !usedPoiTiles.contains(t.key)) {
        chosen = t;
        break;
      }
    }
    if (chosen == null) {
      for (var r = box.minRow; r <= box.maxRow && chosen == null; r++) {
        for (var c = box.minCol; c <= box.maxCol && chosen == null; c++) {
          final t = at(c, r);
          if (t.walkable &&
              t.gateRequiredFlags.isEmpty &&
              !reserved.contains(t.key) &&
              !usedPoiTiles.contains(t.key)) {
            chosen = t;
          }
        }
      }
    }
    if (chosen == null) {
      throw StateError('No free walkable tile for POI $poiId in ${box.zoneId}');
    }
    usedPoiTiles.add(chosen.key);
    return <String, dynamic>{
      'poi_id': poiId,
      'type': type,
      'target_id': targetId,
      'zone_id': box.zoneId,
      'q': chosen.q,
      'r': chosen.r,
    };
  }

  for (final box in _zoneBoxes) {
    final node = nodesById[box.zoneId]!;
    final zoneNpcs = npcsByZone[box.zoneId] ?? const <Map<String, dynamic>>[];
    final stations =
        (node['available_stations'] as List<dynamic>? ?? const <dynamic>[])
            .cast<String>();
    final gathers =
        (node['gather_activities'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    final enemies = (node['enemy_ids'] as List<dynamic>? ?? const <dynamic>[])
        .cast<String>();
    final hiddenSites = (node['secret_events'] as List<dynamic>? ??
            const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .where(
          (Map<String, dynamic> ev) =>
              (ev['trigger_mode'] as String? ?? 'hidden_site') == 'hidden_site',
        )
        .toList();

    final npcSpots = _spiralOffsets(box, topOffset: 1, leftSide: true);
    final stationSpots = _spiralOffsets(box, topOffset: 2, leftSide: true);
    final gatherSpots = _spiralOffsets(box, topOffset: 1, leftSide: false);
    final enemySpots = _spiralOffsets(box, topOffset: 4, leftSide: false);
    final hiddenSpots = _spiralOffsets(box, topOffset: 0, leftSide: true);

    for (final npc in zoneNpcs) {
      final id = npc['npc_id'] as String;
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_npc_$id',
          type: 'npc',
          targetId: id,
          preferred: npcSpots,
        ),
      );
    }

    for (final station in stations) {
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_station_${box.zoneId}_$station',
          type: 'station',
          targetId: station,
          preferred: stationSpots,
        ),
      );
    }

    for (final g in gathers) {
      final id = g['activity_id'] as String;
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_gather_$id',
          type: 'gather',
          targetId: id,
          preferred: gatherSpots,
        ),
      );
    }

    for (final enemyId in enemies) {
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_enemy_${box.zoneId}_$enemyId',
          type: 'enemy',
          targetId: enemyId,
          preferred: enemySpots,
        ),
      );
    }

    for (final ev in hiddenSites) {
      final id = ev['event_id'] as String;
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_hidden_$id',
          type: 'hidden_site',
          targetId: id,
          preferred: hiddenSpots,
        ),
      );
    }
  }

  // Decorate empty walkable tiles with scenic Eastern props (never blocking POIs or roads)
  for (final box in _zoneBoxes) {
    for (var r = box.minRow; r <= box.maxRow; r++) {
      for (var c = box.minCol; c <= box.maxCol; c++) {
        final t = at(c, r);
        if (!t.walkable ||
            t.terrain == 'path' ||
            t.terrain == 'bridge' ||
            t.prop != null ||
            reserved.contains(t.key) ||
            usedPoiTiles.contains(t.key)) {
          continue;
        }
        final h = (c * 37 + r * 91) % 13;
        if (box.zoneId == 'node_01_thanh_khe_thon') {
          if (h == 1 || h == 7) t.prop = 'house_thatch';
          if (h == 3) t.prop = 'well';
          if (h == 5 || h == 10) t.prop = 'bamboo_clump';
          if (h == 9) t.prop = 'lantern';
        } else if (box.isHub) {
          if (h == 1 || h == 6) t.prop = 'house_tile';
          if (h == 4 || h == 11) t.prop = 'lantern';
          if (h == 8) t.prop = 'well';
        } else if (box.zoneId == 'node_02_bo_suoi_thanh_khe') {
          if (h == 2 || h == 9) t.prop = 'bamboo_clump';
          if (h == 5) t.prop = 'rock';
          if (h == 11) t.prop = 'pine_tree';
        } else if (box.zoneId == 'node_03_rung_sau_ngoai_vi') {
          if (h == 1 || h == 5 || h == 9) t.prop = 'pine_tree';
          if (h == 3 || h == 10) t.prop = 'bamboo_clump';
          if (h == 7) t.prop = 'rock';
        } else if (box.zoneId == 'node_05_trai_son_tac') {
          if (h == 2 || h == 8) t.prop = 'house_thatch';
          if (h == 4 || h == 10) t.prop = 'rock';
          if (h == 6) t.prop = 'lantern';
        } else {
          if (h == 2 || h == 7) t.prop = 'tomb_pillar';
          if (h == 4 || h == 10) t.prop = 'lantern';
          if (h == 12) t.prop = 'rock';
        }
      }
    }
  }

  final tilesJson = <Map<String, dynamic>>[
    for (var r = 0; r < _rows; r++)
      for (var c = 0; c < _cols; c++) grid[r][c].toJson(),
  ];

  final zonesJson = <Map<String, dynamic>>[
    for (final box in _zoneBoxes)
      <String, dynamic>{
        'zone_id': box.zoneId,
        'name': nodesById[box.zoneId]!['name'] as String,
        'is_hub': box.isHub,
        'label_q': _OffsetPos(box.labelCol, box.labelRow).q,
        'label_r': _OffsetPos(box.labelCol, box.labelRow).r,
        'spawn_q': _OffsetPos(box.spawnCol, box.spawnRow).q,
        'spawn_r': _OffsetPos(box.spawnCol, box.spawnRow).r,
        'required_flags':
            (nodesById[box.zoneId]!['required_flags'] as List<dynamic>)
                .cast<String>(),
      },
  ];

  final output = <String, dynamic>{
    'map_id': 'region_01_bien_hoang',
    'region_name': 'Biên Hoang Chi Địa',
    'vision_radius': 2,
    'zones': zonesJson,
    'tiles': tilesJson,
    'pois': pois,
  };

  _verifyTopology(output, rawNodes);

  final outFile = File('assets/data/world_map.json');
  outFile.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(output)}\n',
  );

  final walkableCount =
      tilesJson.where((Map<String, dynamic> t) => t['walkable'] == true).length;
  stdout.writeln(
    'Generated assets/data/world_map.json: '
    '${zonesJson.length} zones, ${tilesJson.length} tiles '
    '($walkableCount walkable), ${pois.length} POIs.',
  );
}

String _nearestZoneId(int c, int r) {
  var best = _zoneBoxes.first;
  var bestDist = 1 << 30;
  for (final box in _zoneBoxes) {
    final cx = (box.minCol + box.maxCol) / 2.0;
    final cy = (box.minRow + box.maxRow) / 2.0;
    final d = ((c - cx) * (c - cx) + (r - cy) * (r - cy)).round();
    if (d < bestDist) {
      bestDist = d;
      best = box;
    }
  }
  return best.zoneId;
}

List<_OffsetPos> _line(int c0, int r0, int c1, int r1) {
  final result = <_OffsetPos>[];
  var c = c0;
  var r = r0;
  result.add(_OffsetPos(c, r));
  while (c != c1 || r != r1) {
    if (c < c1) {
      c++;
    } else if (c > c1) {
      c--;
    } else if (r < r1) {
      r++;
    } else if (r > r1) {
      r--;
    }
    result.add(_OffsetPos(c, r));
  }
  return result;
}

List<_OffsetPos> _spiralOffsets(
  _ZoneBox box, {
  required int topOffset,
  required bool leftSide,
}) {
  final result = <_OffsetPos>[];
  final startR = (box.minRow + topOffset).clamp(box.minRow, box.maxRow);
  final colOrder = leftSide
      ? List<int>.generate(
          box.maxCol - box.minCol + 1,
          (int i) => box.minCol + i,
        )
      : List<int>.generate(
          box.maxCol - box.minCol + 1,
          (int i) => box.maxCol - i,
        );
  for (var dr = 0; dr <= box.maxRow - box.minRow; dr++) {
    final r = box.minRow + ((startR - box.minRow + dr) % (box.maxRow - box.minRow + 1));
    for (final c in colOrder) {
      result.add(_OffsetPos(c, r));
    }
  }
  return result;
}

void _verifyTopology(
  Map<String, dynamic> mapJson,
  List<Map<String, dynamic>> rawNodes,
) {
  final tiles = (mapJson['tiles'] as List<dynamic>).cast<Map<String, dynamic>>();
  final tilesByKey = <String, Map<String, dynamic>>{
    for (final t in tiles) '${t['q']},${t['r']}': t,
  };
  final zones = (mapJson['zones'] as List<dynamic>).cast<Map<String, dynamic>>();
  final allFlags = <String>{
    for (final n in rawNodes)
      ...(n['required_flags'] as List<dynamic>).cast<String>(),
  };

  const dirs = <List<int>>[
    <int>[1, 0],
    <int>[1, -1],
    <int>[0, -1],
    <int>[-1, 0],
    <int>[-1, 1],
    <int>[0, 1],
  ];

  Set<String> bfs(String startKey, Set<String> flags) {
    final visited = <String>{startKey};
    final q = Queue<String>()..add(startKey);
    while (q.isNotEmpty) {
      final curKey = q.removeFirst();
      final parts = curKey.split(',');
      final cq = int.parse(parts[0]);
      final cr = int.parse(parts[1]);
      for (final d in dirs) {
        final nk = '${cq + d[0]},${cr + d[1]}';
        if (visited.contains(nk)) continue;
        final tile = tilesByKey[nk];
        if (tile == null || tile['walkable'] != true) continue;
        final gateFlags =
            (tile['gate_required_flags'] as List<dynamic>).cast<String>();
        if (gateFlags.any((String f) => !flags.contains(f))) continue;
        visited.add(nk);
        q.add(nk);
      }
    }
    return visited;
  }

  final startSpawn = zones.first;
  final startKey = '${startSpawn['spawn_q']},${startSpawn['spawn_r']}';

  final lockedReach = bfs(startKey, <String>{});
  for (final z in zones.skip(1)) {
    final sk = '${z['spawn_q']},${z['spawn_r']}';
    if (lockedReach.contains(sk)) {
      throw StateError('Gate bypass detected: ${z['zone_id']} reachable without flags!');
    }
  }

  final fullReach = bfs(startKey, allFlags);
  for (final z in zones) {
    final sk = '${z['spawn_q']},${z['spawn_r']}';
    if (!fullReach.contains(sk)) {
      throw StateError('Zone spawn unreachable even with all flags: ${z['zone_id']}');
    }
  }
}
