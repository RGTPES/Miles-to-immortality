import 'package:miles_to_immortality/domain/engines/hex_grid_utils.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Planned path along walkable hex tiles with exact simulated fog-reveal step cost.
class HexPathPlan {
  const HexPathPlan({
    required this.steps,
    required this.totalStepCost,
    required this.newlyRevealedKeys,
    required this.reachable,
    this.blockedReason,
  });

  const HexPathPlan.unreachable(this.blockedReason)
      : steps = const <HexCoord>[],
        totalStepCost = 0,
        newlyRevealedKeys = const <String>{},
        reachable = false;

  const HexPathPlan.empty()
      : steps = const <HexCoord>[],
        totalStepCost = 0,
        newlyRevealedKeys = const <String>{},
        reachable = true,
        blockedReason = null;

  final List<HexCoord> steps;
  final int totalStepCost;
  final Set<String> newlyRevealedKeys;
  final bool reachable;
  final String? blockedReason;
}

/// Pure-Dart A* pathfinder and multi-step fog-reveal cost simulator for Cách 1B.
class HexPathfinder {
  const HexPathfinder._();

  static const int revealedStepCost = 25;
  static const int unrevealedStepCost = 150;

  /// Finds the shortest walkable path from [start] to [goal] across any walkable tile not blocked by locked story gates.
  ///
  /// Simulates BFS fog reveal step-by-step along the resulting path so preview cost matches
  /// the exact Step Bank deduction when executing the move (`150` unrevealed / `25` revealed).
  static HexPathPlan findPath({
    required HexCoord start,
    required HexCoord goal,
    required WorldMapDefinition worldMap,
    required Set<String> revealedKeys,
    required List<String> storyFlags,
  }) {
    if (start == goal) {
      return const HexPathPlan.empty();
    }

    final goalTile = worldMap.tilesByKey[goal.key];
    if (goalTile == null) {
      return const HexPathPlan.unreachable('Ô đích không tồn tại.');
    }
    if (HexGridUtils.isGateLocked(goalTile, storyFlags)) {
      return const HexPathPlan.unreachable(
        'Lối đi đang bị phong tỏa. Hãy hoàn thành nhiệm vụ liên quan để mở cổng.',
      );
    }
    if (!goalTile.walkable) {
      return const HexPathPlan.unreachable('Không thể đi vào địa hình này.');
    }

    // A* search across all walkable, unlocked tiles (players can plot multi-tile routes into unrevealed terrain).
    final openSet = <String>{start.key};
    final cameFrom = <String, HexCoord>{};
    final gScore = <String, int>{start.key: 0};
    final fScore = <String, int>{
      start.key: HexGridUtils.distance(start, goal) * revealedStepCost,
    };

    while (openSet.isNotEmpty) {
      String? currentKey;
      var bestF = 1 << 30;
      for (final key in openSet) {
        final f = fScore[key] ?? (1 << 30);
        if (f < bestF) {
          bestF = f;
          currentKey = key;
        }
      }
      if (currentKey == null) {
        break;
      }

      final current = HexCoord.fromKey(currentKey);
      if (current == goal) {
        final rawPath = _reconstructPath(cameFrom, current);
        return simulatePathCost(
          path: rawPath,
          worldMap: worldMap,
          initialRevealedKeys: revealedKeys,
          storyFlags: storyFlags,
        );
      }

      openSet.remove(currentKey);
      final currentG = gScore[currentKey] ?? (1 << 30);

      for (final next in HexGridUtils.neighbors(current)) {
        final nextTile = worldMap.tilesByKey[next.key];
        if (nextTile == null ||
            !nextTile.walkable ||
            HexGridUtils.isGateLocked(nextTile, storyFlags)) {
          continue;
        }
        final stepCost = revealedKeys.contains(next.key)
            ? revealedStepCost
            : unrevealedStepCost;
        final tentativeG = currentG + stepCost;
        if (tentativeG < (gScore[next.key] ?? (1 << 30))) {
          cameFrom[next.key] = current;
          gScore[next.key] = tentativeG;
          fScore[next.key] =
              tentativeG + HexGridUtils.distance(next, goal) * revealedStepCost;
          openSet.add(next.key);
        }
      }
    }

    return const HexPathPlan.unreachable(
      'Lối đi tới khu vực này đang bị chặn bởi cổng cốt truyện hoặc địa hình.',
    );
  }

  /// Finds the cheapest path from [start] to interact with [target]:
  /// - When [adjacentOnly] is `false` (default), walks directly onto [target] (`hexDistance == 0`).
  /// - When [adjacentOnly] is `true` (fishing spots on water), walks to the cheapest reachable
  ///   adjacent walkable non-water tile (`hexDistance == 1`).
  static HexPathPlan findApproachPathToCoord({
    required HexCoord start,
    required HexCoord target,
    required WorldMapDefinition worldMap,
    required Set<String> revealedKeys,
    required List<String> storyFlags,
    bool adjacentOnly = false,
  }) {
    if (!adjacentOnly) {
      if (start == target) {
        return const HexPathPlan.empty();
      }
      return findPath(
        start: start,
        goal: target,
        worldMap: worldMap,
        revealedKeys: revealedKeys,
        storyFlags: storyFlags,
      );
    }

    final startTile = worldMap.tilesByKey[start.key];
    if (startTile != null &&
        startTile.walkable &&
        startTile.terrain != HexTerrain.water &&
        HexGridUtils.distance(start, target) == 1) {
      return const HexPathPlan.empty();
    }

    HexPathPlan? bestPlan;
    for (final neighbor in HexGridUtils.neighbors(target)) {
      final neighborTile = worldMap.tilesByKey[neighbor.key];
      if (neighborTile == null ||
          !neighborTile.walkable ||
          neighborTile.terrain == HexTerrain.water ||
          HexGridUtils.isGateLocked(neighborTile, storyFlags)) {
        continue;
      }
      final candidate = findPath(
        start: start,
        goal: neighbor,
        worldMap: worldMap,
        revealedKeys: revealedKeys,
        storyFlags: storyFlags,
      );
      if (!candidate.reachable) {
        continue;
      }
      if (bestPlan == null ||
          candidate.totalStepCost < bestPlan.totalStepCost ||
          (candidate.totalStepCost == bestPlan.totalStepCost &&
              candidate.steps.length < bestPlan.steps.length)) {
        bestPlan = candidate;
      }
    }

    return bestPlan ??
        const HexPathPlan.unreachable(
          'Không có lối đi tới bờ đất liền kề để câu cá.',
        );
  }

  /// Simulates sequential step cost along [path] expanding fog-of-war via restricted BFS after each newly revealed tile.
  static HexPathPlan simulatePathCost({
    required List<HexCoord> path,
    required WorldMapDefinition worldMap,
    required Set<String> initialRevealedKeys,
    required List<String> storyFlags,
  }) {
    final simRevealed = Set<String>.from(initialRevealedKeys);
    var totalCost = 0;
    for (final step in path) {
      if (simRevealed.contains(step.key)) {
        totalCost += revealedStepCost;
      } else {
        totalCost += unrevealedStepCost;
        simRevealed.addAll(
          HexGridUtils.computeRevealedFrom(
            origin: step,
            worldMap: worldMap,
            storyFlags: storyFlags,
          ),
        );
      }
    }
    return HexPathPlan(
      steps: List<HexCoord>.unmodifiable(path),
      totalStepCost: totalCost,
      newlyRevealedKeys: simRevealed.difference(initialRevealedKeys),
      reachable: true,
    );
  }

  static List<HexCoord> _reconstructPath(
    Map<String, HexCoord> cameFrom,
    HexCoord current,
  ) {
    final path = <HexCoord>[current];
    var cursor = current;
    while (cameFrom.containsKey(cursor.key)) {
      cursor = cameFrom[cursor.key]!;
      path.add(cursor);
    }
    // Remove starting tile so returned steps begin at the first movement destination.
    return path.reversed.skip(1).toList();
  }
}
