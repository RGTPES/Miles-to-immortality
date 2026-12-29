import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/hex_grid_utils.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

WorldMapDefinition _buildLineMap() {
  final tiles = <HexTile>[
    for (var q = 0; q <= 6; q++)
      HexTile(
        q: q,
        r: 0,
        zoneId: q < 3 ? 'z1' : 'z2',
        terrain: q == 2
            ? HexTerrain.mistWall
            : (q == 4 ? HexTerrain.bridge : HexTerrain.path),
        walkable: q != 2,
        gateRequiredFlags: q == 4 ? const <String>['flag_open'] : const <String>[],
      ),
  ];
  return WorldMapDefinition(
    mapId: 'test',
    regionName: 'Test',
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
        labelQ: 5,
        labelR: 0,
        spawnQ: 5,
        spawnR: 0,
      ),
    ],
    tiles: tiles,
    pois: const <MapPoi>[],
  );
}

void main() {
  group('HexGridUtils', () {
    test('computes pointy-top axial distance and 6 neighbors accurately', () {
      expect(HexGridUtils.distance(const HexCoord(0, 0), const HexCoord(0, 0)), 0);
      expect(HexGridUtils.distance(const HexCoord(0, 0), const HexCoord(2, -1)), 2);
      expect(HexGridUtils.distance(const HexCoord(-1, 2), const HexCoord(2, -1)), 3);
      expect(HexGridUtils.neighbors(const HexCoord(0, 0)).length, 6);
    });

    test('restricted BFS reveals opaque mist_wall and locked gate itself without leaking past them', () {
      final map = _buildLineMap();

      // From (1,0), (2,0) is mist_wall -> revealed, (3,0) MUST stay hidden
      final fromMist = HexGridUtils.computeRevealedFrom(
        origin: const HexCoord(1, 0),
        worldMap: map,
        storyFlags: const <String>[],
      );
      expect(fromMist, containsAll(<String>['0,0', '1,0', '2,0']));
      expect(fromMist, isNot(contains('3,0')));

      // From (3,0) with gate locked -> (4,0) revealed, (5,0) hidden
      final lockedGate = HexGridUtils.computeRevealedFrom(
        origin: const HexCoord(3, 0),
        worldMap: map,
        storyFlags: const <String>[],
      );
      expect(lockedGate, containsAll(<String>['3,0', '4,0']));
      expect(lockedGate, isNot(contains('5,0')));

      // With flag_open, BFS crosses (4,0) and reveals (5,0)
      final openGate = HexGridUtils.computeRevealedFrom(
        origin: const HexCoord(3, 0),
        worldMap: map,
        storyFlags: const <String>['flag_open'],
      );
      expect(openGate, containsAll(<String>['3,0', '4,0', '5,0']));
    });

    test('fogStateFor marks neighbors of non-opaque revealed tiles as shrouded', () {
      final map = _buildLineMap();
      final revealed = <String>{'3,0', '4,0'};
      expect(
        HexGridUtils.fogStateFor(
          coord: const HexCoord(3, 0),
          revealedKeys: revealed,
          worldMap: map,
          storyFlags: const <String>[],
        ),
        TileFogState.revealed,
      );
      // (5,0) borders locked gate (4,0) -> MUST remain unseen
      expect(
        HexGridUtils.fogStateFor(
          coord: const HexCoord(5, 0),
          revealedKeys: revealed,
          worldMap: map,
          storyFlags: const <String>[],
        ),
        TileFogState.unseen,
      );
      // With flag_open, (5,0) becomes shrouded
      expect(
        HexGridUtils.fogStateFor(
          coord: const HexCoord(5, 0),
          revealedKeys: revealed,
          worldMap: map,
          storyFlags: const <String>['flag_open'],
        ),
        TileFogState.shrouded,
      );
    });
  });
}
