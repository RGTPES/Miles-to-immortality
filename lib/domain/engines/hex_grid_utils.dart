import 'dart:collection';

import 'package:miles_to_immortality/domain/models/models.dart';

/// Visibility state of a hex tile under the 3-layer fog-of-war system.
enum TileFogState {
  revealed,
  shrouded,
  unseen,
}

/// Pure-Dart pointy-top axial hex math, gate checking, and restricted BFS fog-of-war utilities.
class HexGridUtils {
  const HexGridUtils._();

  /// The 6 pointy-top axial neighbor direction vectors.
  static const List<HexCoord> directions = <HexCoord>[
    HexCoord(1, 0),
    HexCoord(1, -1),
    HexCoord(0, -1),
    HexCoord(-1, 0),
    HexCoord(-1, 1),
    HexCoord(0, 1),
  ];

  /// Axial hex grid distance between [a] and [b].
  static int distance(HexCoord a, HexCoord b) {
    final dq = a.q - b.q;
    final dr = a.r - b.r;
    final ds = (a.q + a.r) - (b.q + b.r);
    return (dq.abs() + dr.abs() + ds.abs()) ~/ 2;
  }

  /// Returns the 6 axial neighbors surrounding [coord].
  static List<HexCoord> neighbors(HexCoord coord) {
    return <HexCoord>[
      for (final d in directions) HexCoord(coord.q + d.q, coord.r + d.r),
    ];
  }

  /// Returns true when [tile] has story gate flags not yet satisfied by [storyFlags].
  static bool isGateLocked(HexTile tile, List<String> storyFlags) {
    if (tile.gateRequiredFlags.isEmpty) {
      return false;
    }
    return !tile.gateRequiredFlags.every(storyFlags.contains);
  }

  /// Returns true when vision BFS must stop at [tile] (wall/gate itself is revealed, tiles behind it are not).
  static bool isOpaqueForVision(HexTile tile, List<String> storyFlags) {
    return tile.terrain == HexTerrain.mistWall ||
        isGateLocked(tile, storyFlags);
  }

  /// Computes revealed tile keys using a depth-limited BFS starting at [origin].
  ///
  /// Opaque tiles (`mist_wall` and locked `gate_required_flags`) are added to the
  /// revealed set so players can see the barrier, but neighbors beyond them are not traversed.
  static Set<String> computeRevealedFrom({
    required HexCoord origin,
    required WorldMapDefinition worldMap,
    required List<String> storyFlags,
    int? radius,
  }) {
    final maxDepth = radius ?? worldMap.visionRadius;
    final originTile = worldMap.tilesByKey[origin.key];
    if (originTile == null) {
      return <String>{};
    }

    final revealed = <String>{origin.key};
    if (maxDepth <= 0 || isOpaqueForVision(originTile, storyFlags)) {
      return revealed;
    }

    final queue = Queue<({HexCoord coord, int depth})>()
      ..add((coord: origin, depth: 0));
    final visitedDepth = <String, int>{origin.key: 0};

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      if (current.depth >= maxDepth) {
        continue;
      }
      final currentTile = worldMap.tilesByKey[current.coord.key];
      if (currentTile != null &&
          current.depth > 0 &&
          isOpaqueForVision(currentTile, storyFlags)) {
        continue;
      }

      for (final next in neighbors(current.coord)) {
        final nextTile = worldMap.tilesByKey[next.key];
        if (nextTile == null) {
          continue;
        }
        final nextDepth = current.depth + 1;
        revealed.add(next.key);
        final prevDepth = visitedDepth[next.key];
        if (prevDepth == null || nextDepth < prevDepth) {
          visitedDepth[next.key] = nextDepth;
          if (!isOpaqueForVision(nextTile, storyFlags) &&
              nextDepth < maxDepth) {
            queue.add((coord: next, depth: nextDepth));
          }
        }
      }
    }

    return revealed;
  }

  /// Determines the fog-of-war state of [coord].
  static TileFogState fogStateFor({
    required HexCoord coord,
    required Set<String> revealedKeys,
    required WorldMapDefinition worldMap,
    required List<String> storyFlags,
  }) {
    if (revealedKeys.contains(coord.key)) {
      return TileFogState.revealed;
    }
    for (final n in neighbors(coord)) {
      if (!revealedKeys.contains(n.key)) {
        continue;
      }
      final nTile = worldMap.tilesByKey[n.key];
      if (nTile != null && !isOpaqueForVision(nTile, storyFlags)) {
        return TileFogState.shrouded;
      }
    }
    return TileFogState.unseen;
  }

  /// Computes all `shrouded` border tile keys adjacent to non-opaque `revealed` tiles.
  static Set<String> computeShroudedKeys({
    required Set<String> revealedKeys,
    required WorldMapDefinition worldMap,
    required List<String> storyFlags,
  }) {
    final shrouded = <String>{};
    for (final key in revealedKeys) {
      final tile = worldMap.tilesByKey[key];
      if (tile == null || isOpaqueForVision(tile, storyFlags)) {
        continue;
      }
      for (final n in neighbors(tile.coord)) {
        if (revealedKeys.contains(n.key)) {
          continue;
        }
        if (worldMap.tilesByKey.containsKey(n.key)) {
          shrouded.add(n.key);
        }
      }
    }
    return shrouded;
  }
}
