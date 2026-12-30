import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/hex_pathfinder.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

WorldMapDefinition _buildCorridorMap() {
  final tiles = <HexTile>[
    for (var q = 0; q <= 5; q++)
      HexTile(
        q: q,
        r: 0,
        zoneId: q <= 3 ? 'z1' : 'z2',
        terrain: q == 3 ? HexTerrain.bridge : HexTerrain.path,
        walkable: true,
        gateRequiredFlags: q == 3 ? const <String>['flag_gate'] : const <String>[],
      ),
  ];
  return WorldMapDefinition(
    mapId: 'corridor',
    regionName: 'Corridor',
    visionRadius: 2,
    zones: const <MapZone>[
      MapZone(
        zoneId: 'z1',
        name: 'Z1',
        isHub: true,
        labelQ: 1,
        labelR: 0,
        spawnQ: 0,
        spawnR: 0,
      ),
      MapZone(
        zoneId: 'z2',
        name: 'Z2',
        isHub: false,
        labelQ: 4,
        labelR: 0,
        spawnQ: 4,
        spawnR: 0,
      ),
    ],
    tiles: tiles,
    pois: const <MapPoi>[],
  );
}

void main() {
  group('HexPathfinder', () {
    test('charges 25 steps on revealed tiles and 150 on unrevealed tile with simulated BFS reveal', () {
      final map = _buildCorridorMap();
      final revealed = <String>{'0,0', '1,0'};

      // Move (0,0) -> (1,0) [revealed: 25] -> (2,0) [unrevealed: 150, reveals 3,0 & 4,0]
      final plan = HexPathfinder.findPath(
        start: const HexCoord(0, 0),
        goal: const HexCoord(2, 0),
        worldMap: map,
        revealedKeys: revealed,
        storyFlags: const <String>['flag_gate'],
      );
      expect(plan.reachable, isTrue);
      expect(plan.steps, const <HexCoord>[HexCoord(1, 0), HexCoord(2, 0)]);
      expect(plan.totalStepCost, 175);
      expect(plan.newlyRevealedKeys, containsAll(<String>['2,0', '3,0', '4,0']));
    });

    test('allows open multi-tile path across unrevealed terrain while strictly blocking locked story gates', () {
      final map = _buildCorridorMap();
      final revealed = <String>{'0,0', '1,0'};

      // Multi-tile path crosses unrevealed (2,0) -> unlocked gate (3,0) -> (4,0)
      final openPlan = HexPathfinder.findPath(
        start: const HexCoord(0, 0),
        goal: const HexCoord(4, 0),
        worldMap: map,
        revealedKeys: revealed,
        storyFlags: const <String>['flag_gate'],
      );
      expect(openPlan.reachable, isTrue);
      expect(openPlan.steps.last, const HexCoord(4, 0));
      // (1,0) revealed=25, (2,0) unrevealed=150 (reveals 3,0 & 4,0), (3,0) now revealed=25, (4,0) now revealed=25 => 225
      expect(openPlan.totalStepCost, 225);

      // Without flag_gate, path to (4,0) AND directly to (3,0) MUST be blocked
      final bypassPlan = HexPathfinder.findPath(
        start: const HexCoord(0, 0),
        goal: const HexCoord(4, 0),
        worldMap: map,
        revealedKeys: revealed,
        storyFlags: const <String>[],
      );
      expect(bypassPlan.reachable, isFalse);

      final lockedPlan = HexPathfinder.findPath(
        start: const HexCoord(2, 0),
        goal: const HexCoord(3, 0),
        worldMap: map,
        revealedKeys: const <String>{'2,0', '3,0'},
        storyFlags: const <String>[],
      );
      expect(lockedPlan.reachable, isFalse);
      expect(lockedPlan.blockedReason, isNotNull);
    });

    test('simulatePathCost charges 25 instead of 150 when an earlier step already revealed later tiles', () {
      final map = _buildCorridorMap();
      // Start with only 0,0 revealed.
      // Step 1 -> (1,0) unrevealed: +150, reveals (2,0) & (3,0)
      // Step 2 -> (2,0) NOW revealed: +25 (NOT 150!)
      final sim = HexPathfinder.simulatePathCost(
        path: const <HexCoord>[HexCoord(1, 0), HexCoord(2, 0)],
        worldMap: map,
        initialRevealedKeys: const <String>{'0,0'},
        storyFlags: const <String>['flag_gate'],
      );
      expect(sim.totalStepCost, 175);
    });

    test('findApproachPathToCoord walks directly onto target POI tile (distance == 0)', () {
      final map = _buildCorridorMap();
      final approach = HexPathfinder.findApproachPathToCoord(
        start: const HexCoord(0, 0),
        target: const HexCoord(2, 0),
        worldMap: map,
        revealedKeys: const <String>{'0,0', '1,0', '2,0'},
        storyFlags: const <String>[],
      );
      expect(approach.reachable, isTrue);
      expect(approach.steps, const <HexCoord>[HexCoord(1, 0), HexCoord(2, 0)]);
      expect(approach.steps.last, const HexCoord(2, 0));
      expect(approach.totalStepCost, 50);
    });

    test('findApproachPathToCoord with adjacentOnly stops on nearest walkable land shore for fishing', () {
      final pondMap = WorldMapDefinition(
        mapId: 'pond',
        regionName: 'Pond',
        visionRadius: 2,
        zones: const <MapZone>[
          MapZone(
            zoneId: 'z1',
            name: 'Z1',
            isHub: true,
            labelQ: 0,
            labelR: 0,
            spawnQ: 0,
            spawnR: 0,
          ),
        ],
        tiles: const <HexTile>[
          HexTile(q: 0, r: 0, zoneId: 'z1', terrain: HexTerrain.grass, walkable: true),
          HexTile(q: 1, r: 0, zoneId: 'z1', terrain: HexTerrain.grass, walkable: true),
          HexTile(q: 2, r: 0, zoneId: 'z1', terrain: HexTerrain.water, walkable: false),
          HexTile(q: 3, r: 0, zoneId: 'z1', terrain: HexTerrain.water, walkable: false),
        ],
        pois: const <MapPoi>[
          MapPoi(
            poiId: 'poi_fish',
            type: MapPoiType.gather,
            targetId: 'gather_fish_node_01',
            zoneId: 'z1',
            q: 2,
            r: 0,
          ),
        ],
      );

      final fromFar = HexPathfinder.findApproachPathToCoord(
        start: const HexCoord(0, 0),
        target: const HexCoord(2, 0),
        worldMap: pondMap,
        revealedKeys: const <String>{'0,0', '1,0', '2,0'},
        storyFlags: const <String>[],
        adjacentOnly: true,
      );
      expect(fromFar.reachable, isTrue);
      expect(fromFar.steps, const <HexCoord>[HexCoord(1, 0)]);
      expect(fromFar.totalStepCost, 25);

      final alreadyAtShore = HexPathfinder.findApproachPathToCoord(
        start: const HexCoord(1, 0),
        target: const HexCoord(2, 0),
        worldMap: pondMap,
        revealedKeys: const <String>{'0,0', '1,0', '2,0'},
        storyFlags: const <String>[],
        adjacentOnly: true,
      );
      expect(alreadyAtShore.reachable, isTrue);
      expect(alreadyAtShore.steps, isEmpty);
    });
  });
}
