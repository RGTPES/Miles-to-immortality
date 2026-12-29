import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Pure geometry helpers converting between pointy-top axial [HexCoord] and canvas [Offset].
class HexLayout {
  const HexLayout._();

  /// Outer circumradius of each pointy-top hex tile in logical world pixels.
  static const double hexRadius = 36.0;

  /// Horizontal center-to-center spacing between adjacent columns.
  static final double hexWidth = math.sqrt(3.0) * hexRadius;

  /// Vertical row-to-row center spacing (3/4 of hex height).
  static const double rowHeight = 1.5 * hexRadius;

  /// Converts axial [coord] to its logical canvas center position relative to [origin].
  static Offset hexToPixel(HexCoord coord, {Offset origin = Offset.zero}) {
    final x = origin.dx + hexRadius * math.sqrt(3.0) * (coord.q + coord.r / 2.0);
    final y = origin.dy + hexRadius * 1.5 * coord.r;
    return Offset(x, y);
  }

  /// Converts a logical canvas [point] to the nearest pointy-top axial [HexCoord].
  static HexCoord pixelToHex(Offset point, {Offset origin = Offset.zero}) {
    final dx = point.dx - origin.dx;
    final dy = point.dy - origin.dy;
    final qFrac = (math.sqrt(3.0) / 3.0 * dx - 1.0 / 3.0 * dy) / hexRadius;
    final rFrac = (2.0 / 3.0 * dy) / hexRadius;
    return _cubeRound(qFrac, rFrac, -qFrac - rFrac);
  }

  /// Returns the 6 vertices of a pointy-top hexagon centered at [center].
  static List<Offset> hexCorners(Offset center, {double radius = hexRadius}) {
    return List<Offset>.generate(6, (int i) {
      final angleRad = (60.0 * i - 30.0) * math.pi / 180.0;
      return Offset(
        center.dx + radius * math.cos(angleRad),
        center.dy + radius * math.sin(angleRad),
      );
    });
  }

  /// Computes a padded world bounding rectangle covering every tile in [worldMap].
  static Rect computeWorldBounds(
    WorldMapDefinition worldMap, {
    double padding = 120.0,
  }) {
    if (worldMap.tiles.isEmpty) {
      return const Rect.fromLTWH(0, 0, 400, 400);
    }
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    for (final tile in worldMap.tiles) {
      final p = hexToPixel(tile.coord);
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    return Rect.fromLTRB(
      minX - hexWidth / 2 - padding,
      minY - hexRadius - padding,
      maxX + hexWidth / 2 + padding,
      maxY + hexRadius + padding,
    );
  }

  static HexCoord _cubeRound(double qf, double rf, double sf) {
    var q = qf.round();
    var r = rf.round();
    final s = sf.round();

    final qDiff = (q - qf).abs();
    final rDiff = (r - rf).abs();
    final sDiff = (s - sf).abs();

    if (qDiff > rDiff && qDiff > sDiff) {
      q = -r - s;
    } else if (rDiff > sDiff) {
      r = -q - s;
    }
    return HexCoord(q, r);
  }
}
