import 'dart:collection';
import 'dart:convert';
import 'dart:io';

// Deterministic generator for Region 1 ("Biên Hoang Chi Địa") v2.1 hex world map.
// Expanded 38x30 open landscape with spacious clearings, 2-tile wide bridges/gates,
// dedicated Boss POIs (`type: "enemy"`), and random creep hunting spots (`type: "hunt_pool"`).
// Odd-r offset (col, row) -> pointy-top axial (q, r):
//   q = col - (row - (row & 1)) ~/ 2, r = row

const int _cols = 38;
const int _rows = 30;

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
    required this.restCost,
    required this.restName,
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
  final int restCost;
  final String restName;

  bool contains(int c, int r) =>
      c >= minCol && c <= maxCol && r >= minRow && r <= maxRow;
}

const List<_ZoneBox> _zoneBoxes = <_ZoneBox>[
  _ZoneBox(
    zoneId: 'node_01_thanh_khe_thon',
    isHub: true,
    minCol: 1,
    maxCol: 10,
    minRow: 2,
    maxRow: 8,
    baseTerrain: 'village_ground',
    spawnCol: 5,
    spawnRow: 5,
    labelCol: 5,
    labelRow: 4,
    restCost: 5,
    restName: 'Nhà Nghỉ Thanh Khê',
  ),
  _ZoneBox(
    zoneId: 'node_02_bo_suoi_thanh_khe',
    isHub: false,
    minCol: 13,
    maxCol: 22,
    minRow: 2,
    maxRow: 8,
    baseTerrain: 'grass',
    spawnCol: 14,
    spawnRow: 5,
    labelCol: 17,
    labelRow: 4,
    restCost: 8,
    restName: 'Lều Nghỉ Ven Suối',
  ),
  _ZoneBox(
    zoneId: 'node_03_rung_sau_ngoai_vi',
    isHub: false,
    minCol: 25,
    maxCol: 35,
    minRow: 2,
    maxRow: 8,
    baseTerrain: 'forest',
    spawnCol: 26,
    spawnRow: 5,
    labelCol: 30,
    labelRow: 4,
    restCost: 12,
    restName: 'Trạm Nghỉ Tiều Phu',
  ),
  _ZoneBox(
    zoneId: 'node_04_hac_thach_tran',
    isHub: true,
    minCol: 25,
    maxCol: 35,
    minRow: 11,
    maxRow: 18,
    baseTerrain: 'town_ground',
    spawnCol: 30,
    spawnRow: 12,
    labelCol: 30,
    labelRow: 14,
    restCost: 18,
    restName: 'Hắc Thạch Khách Điếm',
  ),
  _ZoneBox(
    zoneId: 'node_05_trai_son_tac',
    isHub: false,
    minCol: 13,
    maxCol: 22,
    minRow: 11,
    maxRow: 18,
    baseTerrain: 'stone',
    spawnCol: 21,
    spawnRow: 14,
    labelCol: 17,
    labelRow: 14,
    restCost: 25,
    restName: 'Lán Trại Tạm Nghỉ',
  ),
  _ZoneBox(
    zoneId: 'node_06_lac_nhat_vo_phu',
    isHub: true,
    minCol: 1,
    maxCol: 10,
    minRow: 11,
    maxRow: 18,
    baseTerrain: 'palace_floor',
    spawnCol: 9,
    spawnRow: 14,
    labelCol: 5,
    labelRow: 14,
    restCost: 35,
    restName: 'Sương Phòng Lạc Nhật',
  ),
  _ZoneBox(
    zoneId: 'node_07_hoang_do_thien_khai',
    isHub: true,
    minCol: 1,
    maxCol: 12,
    minRow: 21,
    maxRow: 28,
    baseTerrain: 'town_ground',
    spawnCol: 6,
    spawnRow: 22,
    labelCol: 6,
    labelRow: 24,
    restCost: 45,
    restName: 'Thiên Khải Tửu Lâu',
  ),
  _ZoneBox(
    zoneId: 'node_08_hoang_lang_cam_dia',
    isHub: false,
    minCol: 15,
    maxCol: 24,
    minRow: 21,
    maxRow: 28,
    baseTerrain: 'tomb_floor',
    spawnCol: 16,
    spawnRow: 24,
    labelCol: 19,
    labelRow: 24,
    restCost: 60,
    restName: 'Thạch Thất Thủ Lăng',
  ),
  _ZoneBox(
    zoneId: 'node_09_hoang_that_mat_that',
    isHub: false,
    minCol: 27,
    maxCol: 35,
    minRow: 21,
    maxRow: 28,
    baseTerrain: 'tomb_floor',
    spawnCol: 28,
    spawnRow: 24,
    labelCol: 31,
    labelRow: 24,
    restCost: 75,
    restName: 'Tĩnh Thất Cổ Lăng',
  ),
];

class _GateSpec {
  const _GateSpec({
    required this.fromZoneId,
    required this.targetZoneId,
    required this.lockedTiles,
    required this.openTiles,
    required this.terrain,
    required this.prop,
  });

  final String fromZoneId;
  final String targetZoneId;
  final List<_OffsetPos> lockedTiles;
  final List<_OffsetPos> openTiles;
  final String terrain;
  final String prop;
}

// Wide 2-tile bridges/gates between consecutive zones — all boundary crossing tiles carry gate_required_flags.
const List<_GateSpec> _gates = <_GateSpec>[
  _GateSpec(
    fromZoneId: 'node_01_thanh_khe_thon',
    targetZoneId: 'node_02_bo_suoi_thanh_khe',
    lockedTiles: <_OffsetPos>[_OffsetPos(11, 5), _OffsetPos(11, 6)],
    openTiles: <_OffsetPos>[_OffsetPos(12, 5), _OffsetPos(12, 6)],
    terrain: 'bridge',
    prop: 'bridge_rail',
  ),
  _GateSpec(
    fromZoneId: 'node_02_bo_suoi_thanh_khe',
    targetZoneId: 'node_03_rung_sau_ngoai_vi',
    lockedTiles: <_OffsetPos>[_OffsetPos(23, 5), _OffsetPos(23, 6)],
    openTiles: <_OffsetPos>[_OffsetPos(24, 5), _OffsetPos(24, 6)],
    terrain: 'path',
    prop: 'gate_wood',
  ),
  _GateSpec(
    fromZoneId: 'node_03_rung_sau_ngoai_vi',
    targetZoneId: 'node_04_hac_thach_tran',
    lockedTiles: <_OffsetPos>[_OffsetPos(30, 9), _OffsetPos(31, 9)],
    openTiles: <_OffsetPos>[_OffsetPos(30, 10), _OffsetPos(31, 10)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    fromZoneId: 'node_04_hac_thach_tran',
    targetZoneId: 'node_05_trai_son_tac',
    lockedTiles: <_OffsetPos>[_OffsetPos(24, 14), _OffsetPos(24, 15)],
    openTiles: <_OffsetPos>[_OffsetPos(23, 14), _OffsetPos(23, 15)],
    terrain: 'path',
    prop: 'gate_wood',
  ),
  _GateSpec(
    fromZoneId: 'node_05_trai_son_tac',
    targetZoneId: 'node_06_lac_nhat_vo_phu',
    lockedTiles: <_OffsetPos>[_OffsetPos(12, 14), _OffsetPos(12, 15)],
    openTiles: <_OffsetPos>[_OffsetPos(11, 14), _OffsetPos(11, 15)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    fromZoneId: 'node_06_lac_nhat_vo_phu',
    targetZoneId: 'node_07_hoang_do_thien_khai',
    lockedTiles: <_OffsetPos>[_OffsetPos(6, 19), _OffsetPos(7, 19)],
    openTiles: <_OffsetPos>[_OffsetPos(6, 20), _OffsetPos(7, 20)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    fromZoneId: 'node_07_hoang_do_thien_khai',
    targetZoneId: 'node_08_hoang_lang_cam_dia',
    lockedTiles: <_OffsetPos>[_OffsetPos(13, 24), _OffsetPos(13, 25)],
    openTiles: <_OffsetPos>[_OffsetPos(14, 24), _OffsetPos(14, 25)],
    terrain: 'path',
    prop: 'gate_stone',
  ),
  _GateSpec(
    fromZoneId: 'node_08_hoang_lang_cam_dia',
    targetZoneId: 'node_09_hoang_that_mat_that',
    lockedTiles: <_OffsetPos>[_OffsetPos(25, 24), _OffsetPos(25, 25)],
    openTiles: <_OffsetPos>[_OffsetPos(26, 24), _OffsetPos(26, 25)],
    terrain: 'stone',
    prop: 'gate_stone',
  ),
];

void main() {
  final nodesFile = File('assets/data/nodes.json');
  final npcsFile = File('assets/data/npcs.json');
  final enemiesFile = File('assets/data/enemies.json');
  if (!nodesFile.existsSync() || !npcsFile.existsSync() || !enemiesFile.existsSync()) {
    stderr.writeln('Run this script from the repository root.');
    exit(1);
  }

  final rawNodes = (jsonDecode(nodesFile.readAsStringSync()) as List<dynamic>)
      .cast<Map<String, dynamic>>();
  final rawNpcs = (jsonDecode(npcsFile.readAsStringSync()) as List<dynamic>)
      .cast<Map<String, dynamic>>();
  final rawEnemies = (jsonDecode(enemiesFile.readAsStringSync()) as List<dynamic>)
      .cast<Map<String, dynamic>>();

  final nodesById = <String, Map<String, dynamic>>{
    for (final n in rawNodes) n['node_id'] as String: n,
  };
  final enemiesById = <String, Map<String, dynamic>>{
    for (final e in rawEnemies) e['enemy_id'] as String: e,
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
        final isRiverDivide = r >= 1 && r <= 9 && c >= 11 && c <= 12;
        final isMistNorth = r <= 1 && c <= 11;
        final terrain = isMistNorth
            ? 'mist_wall'
            : (isRiverDivide
                ? 'water'
                : (hash % 9 == 0 ? 'water' : 'mountain'));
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

  // Carve wide organic clearings for each zone
  for (final box in _zoneBoxes) {
    for (var r = box.minRow; r <= box.maxRow; r++) {
      for (var c = box.minCol; c <= box.maxCol; c++) {
        final isCorner = (c == box.minCol || c == box.maxCol) &&
            (r == box.minRow || r == box.maxRow);
        final tile = at(c, r);
        tile.zoneId = box.zoneId;
        if (isCorner && box.zoneId != 'node_07_hoang_do_thien_khai' && box.zoneId != 'node_01_thanh_khe_thon') {
          tile.terrain = box.zoneId == 'node_02_bo_suoi_thanh_khe'
              ? 'water'
              : 'mountain';
          tile.walkable = false;
          continue;
        }
        tile.terrain = box.baseTerrain;
        tile.walkable = true;
      }
    }
  }

  // Seal north wall of Thanh Khê Thôn with continuous mist_wall
  for (var c = 0; c <= 11; c++) {
    final t = at(c, 1);
    t.zoneId = 'node_01_thanh_khe_thon';
    t.terrain = 'mist_wall';
    t.walkable = false;
    t.prop = null;
  }

  // Scenic river bends inside Bờ Suối Thanh Khê
  for (final pos in const <_OffsetPos>[
    _OffsetPos(17, 2),
    _OffsetPos(18, 2),
    _OffsetPos(18, 3),
    _OffsetPos(19, 7),
    _OffsetPos(19, 8),
    _OffsetPos(20, 8),
  ]) {
    final t = at(pos.col, pos.row);
    t.terrain = 'water';
    t.walkable = false;
    t.prop = null;
  }

  // Scenic terrain patches inside wild zones
  for (var c = 25; c <= 35; c++) {
    for (var r = 2; r <= 8; r++) {
      final t = at(c, r);
      if (!t.walkable) continue;
      if ((c + r) % 3 == 0) {
        t.terrain = 'bamboo';
      } else if ((c * 3 + r) % 5 == 0) {
        t.terrain = 'grass';
      }
    }
  }
  for (final pos in const <_OffsetPos>[
    _OffsetPos(2, 16),
    _OffsetPos(3, 16),
    _OffsetPos(2, 17),
    _OffsetPos(3, 17),
  ]) {
    final t = at(pos.col, pos.row);
    t.terrain = 'water';
    t.walkable = false;
  }
  for (final pos in const <_OffsetPos>[
    _OffsetPos(1, 25),
    _OffsetPos(1, 26),
    _OffsetPos(1, 27),
  ]) {
    final t = at(pos.col, pos.row);
    t.terrain = 'water';
    t.walkable = false;
  }

  // Broad courtyards & imperial plazas
  for (final pos in const <_OffsetPos>[
    _OffsetPos(29, 14),
    _OffsetPos(30, 14),
    _OffsetPos(31, 14),
    _OffsetPos(5, 14),
    _OffsetPos(6, 14),
    _OffsetPos(5, 24),
    _OffsetPos(6, 24),
    _OffsetPos(7, 24),
    _OffsetPos(8, 24),
    _OffsetPos(30, 24),
    _OffsetPos(31, 24),
    _OffsetPos(32, 24),
  ]) {
    final t = at(pos.col, pos.row);
    if (t.walkable) t.terrain = 'palace_floor';
  }

  // Main walkable roads across all 9 zones
  final roadPaths = <List<_OffsetPos>>[
    _line(3, 5, 10, 5),
    _line(3, 6, 10, 6),
    _line(13, 5, 22, 5),
    _line(13, 6, 22, 6),
    _line(25, 5, 30, 5),
    _line(25, 6, 30, 6),
    _line(30, 5, 30, 8),
    _line(31, 5, 31, 8),
    _line(30, 11, 30, 14),
    _line(31, 11, 31, 14),
    _line(25, 14, 30, 14),
    _line(25, 15, 30, 15),
    _line(13, 14, 22, 14),
    _line(13, 15, 22, 15),
    _line(6, 14, 10, 14),
    _line(6, 15, 10, 15),
    _line(6, 14, 6, 18),
    _line(7, 14, 7, 18),
    _line(6, 21, 6, 24),
    _line(7, 21, 7, 24),
    _line(6, 24, 12, 24),
    _line(6, 25, 12, 25),
    _line(15, 24, 24, 24),
    _line(15, 25, 24, 25),
    _line(27, 24, 32, 24),
    _line(27, 25, 32, 25),
  ];
  for (final path in roadPaths) {
    for (final p in path) {
      final t = at(p.col, p.row);
      t.walkable = true;
      t.terrain = t.zoneId == 'node_09_hoang_that_mat_that' ? 'stone' : 'path';
      t.prop = null;
    }
  }

  // Stamp wide 2-tile story gates
  for (final gate in _gates) {
    final targetNode = nodesById[gate.targetZoneId]!;
    final reqFlags = (targetNode['required_flags'] as List<dynamic>)
        .map((dynamic e) => e as String)
        .toList();
    for (final p in gate.lockedTiles) {
      final t = at(p.col, p.row);
      t.zoneId = gate.fromZoneId;
      t.terrain = gate.terrain;
      t.walkable = true;
      t.prop = gate.prop;
      t.gateRequiredFlags = reqFlags;
    }
    for (final p in gate.openTiles) {
      final t = at(p.col, p.row);
      t.zoneId = gate.targetZoneId;
      t.terrain = gate.terrain;
      t.walkable = true;
      t.prop = gate.prop;
      t.gateRequiredFlags = <String>[];
    }
  }

  // Reserve spawns & gates
  final reserved = <String>{
    for (final box in _zoneBoxes) _OffsetPos(box.spawnCol, box.spawnRow).key,
    for (final gate in _gates) ...<String>[
      for (final p in gate.lockedTiles) p.key,
      for (final p in gate.openTiles) p.key,
    ],
  };

  final pois = <Map<String, dynamic>>[];
  final usedPoiTiles = <String>{};

  Map<String, dynamic> placePoi({
    required _ZoneBox box,
    required String poiId,
    required String type,
    required String targetId,
    required List<_OffsetPos> preferred,
    int minSpacing = 1,
  }) {
    _MutableTile? chosen;
    bool wellSpaced(_MutableTile cand) {
      if (minSpacing <= 1) return true;
      for (final existing in pois) {
        if (existing['zone_id'] != box.zoneId) continue;
        final eq = existing['q'] as int;
        final er = existing['r'] as int;
        final dist = ((cand.q - eq).abs() +
                (cand.q + cand.r - eq - er).abs() +
                (cand.r - er).abs()) ~/
            2;
        if (dist < minSpacing) return false;
      }
      return true;
    }

    for (final p in preferred) {
      if (!box.contains(p.col, p.row)) continue;
      final t = at(p.col, p.row);
      if (t.walkable &&
          t.gateRequiredFlags.isEmpty &&
          !reserved.contains(t.key) &&
          !usedPoiTiles.contains(t.key) &&
          wellSpaced(t)) {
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
    final restSpots = _spiralOffsets(box, topOffset: 3, leftSide: true);
    final stationSpots = _spiralOffsets(box, topOffset: 2, leftSide: true);
    final gatherSpots = _spiralOffsets(box, topOffset: 1, leftSide: false);
    final enemySpots = _spiralOffsets(box, topOffset: 4, leftSide: false);
    final bossSpots = _spiralOffsets(box, topOffset: 5, leftSide: false);
    final hiddenSpots = _spiralOffsets(box, topOffset: 0, leftSide: true);

    // Every zone has exactly 1 Rest House / Inn POI
    pois.add(
      placePoi(
        box: box,
        poiId: 'poi_rest_${box.zoneId}',
        type: 'rest',
        targetId: box.zoneId,
        preferred: restSpots,
        minSpacing: 2,
      ),
    );

    for (final npc in zoneNpcs) {
      final id = npc['npc_id'] as String;
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_npc_$id',
          type: 'npc',
          targetId: id,
          preferred: npcSpots,
          minSpacing: 2,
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
          minSpacing: 2,
        ),
      );
    }

    for (final g in gathers) {
      final id = g['activity_id'] as String;
      final isFish = id.startsWith('gather_fish_');
      final isHerb = id.startsWith('gather_herbs_');
      final isWood = id.startsWith('gather_wood_');
      final isOre = id.startsWith('gather_ore_');

      // Prefer tiles away from main roads for natural look when placing gather nodes
      final naturalCandidates = gatherSpots.where((_OffsetPos p) {
        if (!box.contains(p.col, p.row)) return false;
        final t = at(p.col, p.row);
        return t.walkable &&
            t.terrain != 'path' &&
            t.terrain != 'bridge' &&
            t.gateRequiredFlags.isEmpty &&
            !reserved.contains(t.key) &&
            !usedPoiTiles.contains(t.key);
      }).toList();

      final placed = placePoi(
        box: box,
        poiId: 'poi_gather_$id',
        type: 'gather',
        targetId: id,
        preferred: naturalCandidates.isNotEmpty ? naturalCandidates : gatherSpots,
        minSpacing: 2,
      );
      pois.add(placed);

      // Stamp matching natural terrain directly beneath the gather POI (and adjacent pond for fish)
      _MutableTile? poiTile;
      for (var r = box.minRow; r <= box.maxRow && poiTile == null; r++) {
        for (var c = box.minCol; c <= box.maxCol && poiTile == null; c++) {
          final cand = at(c, r);
          if (cand.q == placed['q'] && cand.r == placed['r']) {
            poiTile = cand;
          }
        }
      }
      if (poiTile != null) {
        poiTile.prop = null;
        if (isFish) {
          poiTile.terrain = 'water';
          // Players fish from an adjacent walkable land tile (hexDistance == 1), never standing on water.
          poiTile.walkable = false;
          const axialDirs = <List<int>>[
            <int>[1, 0],
            <int>[1, -1],
            <int>[0, -1],
            <int>[-1, 0],
            <int>[-1, 1],
            <int>[0, 1],
          ];
          final axialByKey = <String, _MutableTile>{
            for (var rr = box.minRow; rr <= box.maxRow; rr++)
              for (var cc = box.minCol; cc <= box.maxCol; cc++)
                at(cc, rr).key: at(cc, rr),
          };
          int countLandNeighbors() {
            var count = 0;
            for (final d in axialDirs) {
              final nb = axialByKey['${poiTile!.q + d[0]},${poiTile.r + d[1]}'];
              if (nb != null &&
                  nb.walkable &&
                  nb.terrain != 'water' &&
                  nb.gateRequiredFlags.isEmpty) {
                count++;
              }
            }
            return count;
          }

          // Carve 1 adjacent non-walkable deep-water tile if none exists yet and >= 2 land shore tiles remain
          final hasWaterNeighbor = axialDirs.any((List<int> d) {
            final nb = axialByKey['${poiTile!.q + d[0]},${poiTile.r + d[1]}'];
            return nb != null && nb.terrain == 'water';
          });
          if (!hasWaterNeighbor && countLandNeighbors() >= 2) {
            for (final d in axialDirs) {
              final nt = axialByKey['${poiTile.q + d[0]},${poiTile.r + d[1]}'];
              if (nt == null) continue;
              if (nt.walkable &&
                  nt.terrain != 'path' &&
                  nt.terrain != 'bridge' &&
                  nt.gateRequiredFlags.isEmpty &&
                  !reserved.contains(nt.key) &&
                  !usedPoiTiles.contains(nt.key)) {
                nt.terrain = 'water';
                nt.walkable = false;
                nt.prop = null;
                break;
              }
            }
          }
          if (countLandNeighbors() == 0) {
            throw StateError(
              'Fishing POI $id at (${poiTile.q},${poiTile.r}) in ${box.zoneId} has no adjacent walkable land tile!',
            );
          }
        } else if (isHerb) {
          if (!const <String>{'grass', 'village_ground', 'forest', 'bamboo'}
              .contains(poiTile.terrain)) {
            poiTile.terrain = 'grass';
          }
        } else if (isWood) {
          if (!const <String>{'forest', 'bamboo', 'grass', 'village_ground'}
              .contains(poiTile.terrain)) {
            poiTile.terrain = 'forest';
          }
        } else if (isOre) {
          if (!const <String>{'stone', 'town_ground', 'tomb_floor', 'path'}
              .contains(poiTile.terrain)) {
            poiTile.terrain = 'stone';
          }
        }
      }
    }

    // Exact 1-to-1 dedicated POI for EVERY enemy (both normal creeps and Bosses; NO random hunt_pool)
    for (final enemyId in enemies) {
      final isBoss = enemiesById[enemyId]?['is_boss'] == true;
      pois.add(
        placePoi(
          box: box,
          poiId: 'poi_enemy_${box.zoneId}_$enemyId',
          type: 'enemy',
          targetId: enemyId,
          preferred: isBoss ? bossSpots : enemySpots,
          minSpacing: 2,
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
          minSpacing: 2,
        ),
      );
    }
  }

  // Decorate empty walkable tiles with scenic Eastern props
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
        final h = (c * 37 + r * 91) % 15;
        if (box.zoneId == 'node_01_thanh_khe_thon') {
          if (h == 1 || h == 8) t.prop = 'house_thatch';
          if (h == 4) t.prop = 'well';
          if (h == 6 || h == 12) t.prop = 'bamboo_clump';
          if (h == 10) t.prop = 'lantern';
        } else if (box.isHub) {
          if (h == 1 || h == 7) t.prop = 'house_tile';
          if (h == 4 || h == 12) t.prop = 'lantern';
          if (h == 9) t.prop = 'well';
        } else if (box.zoneId == 'node_02_bo_suoi_thanh_khe') {
          if (h == 2 || h == 10) t.prop = 'bamboo_clump';
          if (h == 5) t.prop = 'rock';
          if (h == 13) t.prop = 'pine_tree';
        } else if (box.zoneId == 'node_03_rung_sau_ngoai_vi') {
          if (h == 1 || h == 6 || h == 11) t.prop = 'pine_tree';
          if (h == 3 || h == 12) t.prop = 'bamboo_clump';
          if (h == 8) t.prop = 'rock';
        } else if (box.zoneId == 'node_05_trai_son_tac') {
          if (h == 2 || h == 9) t.prop = 'house_thatch';
          if (h == 5 || h == 12) t.prop = 'rock';
          if (h == 7) t.prop = 'lantern';
        } else {
          if (h == 2 || h == 8) t.prop = 'tomb_pillar';
          if (h == 5 || h == 11) t.prop = 'lantern';
          if (h == 14) t.prop = 'rock';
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
        'rest_cost': box.restCost,
        'rest_name': box.restName,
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

  File('assets/data/world_map.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(output)}\n',
  );

  final walkableCount =
      tilesJson.where((Map<String, dynamic> t) => t['walkable'] == true).length;
  stdout.writeln(
    'Generated v2.1 assets/data/world_map.json: '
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
      ? List<int>.generate(box.maxCol - box.minCol + 1, (int i) => box.minCol + i)
      : List<int>.generate(box.maxCol - box.minCol + 1, (int i) => box.maxCol - i);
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
  final pois = (mapJson['pois'] as List<dynamic>).cast<Map<String, dynamic>>();
  for (final p in pois) {
    final type = p['type'] as String;
    if (type == 'hunt_pool') {
      throw StateError('Forbidden hunt_pool POI detected: ${p['poi_id']}');
    }
    final pk = '${p['q']},${p['r']}';
    final tile = tilesByKey[pk];
    if (tile == null) {
      throw StateError('POI ${p['poi_id']} tile ($pk) does not exist!');
    }
    final isFish = type == 'gather' && (p['target_id'] as String).startsWith('gather_fish_');
    if (isFish) {
      if (tile['terrain'] != 'water' || tile['walkable'] == true) {
        throw StateError('Fishing POI ${p['poi_id']} ($pk) must sit on non-walkable water!');
      }
      final pq = p['q'] as int;
      final pr = p['r'] as int;
      final hasReachableShore = dirs.any((List<int> d) {
        final nk = '${pq + d[0]},${pr + d[1]}';
        final nt = tilesByKey[nk];
        return nt != null &&
            nt['zone_id'] == p['zone_id'] &&
            nt['walkable'] == true &&
            nt['terrain'] != 'water' &&
            fullReach.contains(nk);
      });
      if (!hasReachableShore) {
        throw StateError('Fishing POI ${p['poi_id']} ($pk) lacks a reachable same-zone land shore tile!');
      }
    } else if (tile['walkable'] != true || !fullReach.contains(pk)) {
      throw StateError('POI ${p['poi_id']} tile ($pk) is not walkable/reachable directly!');
    }
    if (type == 'gather') {
      final id = p['target_id'] as String;
      final terrain = tile['terrain'] as String;
      if (id.startsWith('gather_fish_') && terrain != 'water') {
        throw StateError('Fishing POI $id must sit on water, found $terrain');
      }
      if (id.startsWith('gather_herbs_') &&
          !const <String>{'grass', 'village_ground', 'forest', 'bamboo'}.contains(terrain)) {
        throw StateError('Herb POI $id must sit on earth/grass/forest, found $terrain');
      }
      if (id.startsWith('gather_wood_') &&
          !const <String>{'forest', 'bamboo', 'grass', 'village_ground'}.contains(terrain)) {
        throw StateError('Wood POI $id must sit on forest/grass/earth, found $terrain');
      }
      if (id.startsWith('gather_ore_') &&
          !const <String>{'stone', 'town_ground', 'tomb_floor', 'path'}.contains(terrain)) {
        throw StateError('Ore POI $id must sit on stone/rocky ground, found $terrain');
      }
    }
  }
}
