import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hex_layout.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/world_tile_atlas.dart';

/// Paints both Semantic Zoom modes of the Region 1 Pointy-Top Axial Hex World Map:
/// - **Detail Mode** (`!isOverview`): seamless 2.5D pixel hex tiles (`64×88`), winding roads, shoreline foam,
///   cool twilight fog with luminous frontier, dotted glowing path preview with floating cost pill, on-tile sprites.
/// - **Overview Mode** (`isOverview`): flat muted terrain, bronze zone borders, Hub `──◆──` and wild uppercase labels.
class HexWorldPainter extends CustomPainter {
  HexWorldPainter({
    required this.worldMap,
    required this.origin,
    required this.catalog,
    required this.player,
    required this.atlas,
    required this.revealedKeys,
    required this.shroudedKeys,
    required this.isOverview,
    required this.questEngine,
    required this.explorationEngine,
    required this.previewPath,
    required this.selectedCoord,
    required this.playerRenderPosition,
    required this.pulseValue,
    this.previewStepCost,
    this.canAffordPreview = true,
    this.isSelectedBlocked = false,
    this.focusTarget,
  });

  final WorldMapDefinition worldMap;
  final Offset origin;
  final GameCatalog catalog;
  final PlayerState player;
  final WorldTileAtlas atlas;
  final Set<String> revealedKeys;
  final Set<String> shroudedKeys;
  final bool isOverview;
  final QuestEngine questEngine;
  final ExplorationEngine explorationEngine;
  final List<HexCoord> previewPath;
  final HexCoord? selectedCoord;
  final Offset playerRenderPosition;
  final double pulseValue;
  final int? previewStepCost;
  final bool canAffordPreview;
  final bool isSelectedBlocked;
  final MapFocusTarget? focusTarget;

  static const Color _fogShrouded = Color(0x640D1920);
  static const Color _fogUnseen = Color(0xA8091218);
  static const Color _goldHighlight = Color(0xFFE9C46A);
  static const Color _lanternAmber = Color(0xFFC87D32);
  static const Color _bronzeBorderLight = Color(0xFFC2A36B);
  static const Color _roadBorder = Color(0xFF786342);
  static const Color _roadCore = Color(0xFFD6C39A);
  static const Color _waterFoam = Color(0xB8C7F5F4);
  static const Color _waterShimmer = Color(0x61DDF8F7);

  static const List<HexCoord> _hexEdgeDirs = <HexCoord>[
    HexCoord(1, 0), // edge 0 -> 1 (E)
    HexCoord(0, 1), // edge 1 -> 2 (SE)
    HexCoord(-1, 1), // edge 2 -> 3 (SW)
    HexCoord(-1, 0), // edge 3 -> 4 (W)
    HexCoord(0, -1), // edge 4 -> 5 (NW)
    HexCoord(1, -1), // edge 5 -> 0 (NE)
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.inkBackground,
    );

    if (worldMap.tiles.isEmpty) {
      return;
    }

    if (isOverview) {
      _paintOverview(canvas);
    } else {
      _paintDetail(canvas);
    }

    _paintFocusPin(canvas);
  }

  void _paintDetail(Canvas canvas) {
    final sortedTiles = List<HexTile>.from(worldMap.tiles)
      ..sort((HexTile a, HexTile b) {
        final cmpR = a.r.compareTo(b.r);
        return cmpR != 0 ? cmpR : a.q.compareTo(b.q);
      });

    final pixelPaint = Paint()..filterQuality = FilterQuality.none;
    final fogShroudPaint = Paint()..color = _fogShrouded;
    final fogUnseenPaint = Paint()..color = _fogUnseen;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.inkBackground.withValues(alpha: 0.45);

    // 1. Base seamless 2.5D hex tiles (back-to-front by row)
    for (final tile in sortedTiles) {
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final terrainImg = atlas.terrainImage(tile.terrain);
      if (terrainImg != null) {
        // Source is 64x88 matching HexLayout.hexRadius = 36.0 with top hex centered at (32, 37)
        const dstW = 64.0;
        const dstH = 88.0;
        final dstRect = Rect.fromLTWH(
          center.dx - dstW / 2.0,
          center.dy - 37.0,
          dstW,
          dstH,
        );
        final srcRect = Rect.fromLTWH(
          0,
          0,
          terrainImg.width.toDouble(),
          terrainImg.height.toDouble(),
        );
        canvas.drawImageRect(terrainImg, srcRect, dstRect, pixelPaint);
      } else {
        final hexPath = _buildHexPath(center, HexLayout.hexRadius);
        canvas.drawPath(
          hexPath,
          Paint()..color = _terrainFallbackColor(tile.terrain),
        );
        canvas.drawPath(hexPath, strokePaint);
      }

      // Subtle shoreline foam highlight along water edges bordering land + animated shimmer
      if (tile.terrain == HexTerrain.water) {
        final foamCenter = Offset(center.dx, center.dy + 5.0);
        final insetCorners = HexLayout.hexCorners(
          foamCenter,
          radius: HexLayout.hexRadius - 1.8,
        );
        final foamPaint = Paint()
          ..color = _waterFoam
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 6; i++) {
          final d = _hexEdgeDirs[i];
          final nb = worldMap.tilesByKey['${tile.q + d.q},${tile.r + d.r}'];
          if (nb != null && nb.terrain != HexTerrain.water) {
            canvas.drawLine(insetCorners[i], insetCorners[(i + 1) % 6], foamPaint);
          }
        }
        if (revealedKeys.contains(tile.key)) {
          final phase = ((tile.q * 7 + tile.r * 13) % 10) / 10.0;
          final drift = math.sin((pulseValue + phase) * math.pi * 2) * 4.5;
          final shimmerPaint = Paint()
            ..color = _waterShimmer
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset(foamCenter.dx - 9 + drift, foamCenter.dy - 7),
            Offset(foamCenter.dx - 2 + drift, foamCenter.dy - 7),
            shimmerPaint,
          );
          canvas.drawLine(
            Offset(foamCenter.dx + 1 - drift * 0.7, foamCenter.dy + 6),
            Offset(foamCenter.dx + 9 - drift * 0.7, foamCenter.dy + 6),
            shimmerPaint,
          );
        }
      }
    }

    // 1b. Connected winding dirt roads across path/bridge/hub-spawn tiles
    _paintWindingRoads(canvas, sortedTiles);

    // 1b2. Grounded warm oil-lantern glow pools around revealed Hub buildings & lanterns
    _paintHubLanternGlows(canvas, sortedTiles);

    // 1c. Decorative props, locked gate seals & cool twilight fog-of-war
    for (final tile in sortedTiles) {
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final isRevealed = revealedKeys.contains(tile.key);
      final isShrouded = !isRevealed && shroudedKeys.contains(tile.key);

      if (tile.prop != null) {
        final propImg = atlas.propImage(tile.prop);
        if (propImg != null) {
          const propW = 46.0;
          const propH = 46.0;
          canvas.drawImageRect(
            propImg,
            Rect.fromLTWH(
              0,
              0,
              propImg.width.toDouble(),
              propImg.height.toDouble(),
            ),
            Rect.fromLTWH(
              center.dx - propW / 2.0,
              center.dy - propH + 14.0,
              propW,
              propH,
            ),
            pixelPaint,
          );
        }
      }

      if (HexGridUtils.isGateLocked(tile, player.storyFlags)) {
        final sealPath = _buildHexPath(center, HexLayout.hexRadius - 2);
        canvas.drawPath(
          sealPath,
          Paint()
            ..color = AppColors.cinnabarAccent.withValues(alpha: 0.25)
            ..style = PaintingStyle.fill,
        );
        canvas.drawPath(
          sealPath,
          Paint()
            ..color = AppColors.cinnabarAccent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      if (!isRevealed && tile.terrain != HexTerrain.mistWall) {
        canvas.drawPath(
          _buildHexPath(center, HexLayout.hexRadius + 0.6),
          isShrouded ? fogShroudPaint : fogUnseenPaint,
        );
      }
    }

    // 1d. Two-pass luminous warm-gold frontier border around revealed area
    final frontierGlowPaint = Paint()
      ..color = _goldHighlight.withValues(alpha: 0.14)
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    final frontierPaint = Paint()
      ..color = _goldHighlight.withValues(alpha: 0.38)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (final tile in sortedTiles) {
      if (!revealedKeys.contains(tile.key)) {
        continue;
      }
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final corners = HexLayout.hexCorners(center, radius: HexLayout.hexRadius);
      for (var i = 0; i < 6; i++) {
        final d = _hexEdgeDirs[i];
        final nb = worldMap.tilesByKey['${tile.q + d.q},${tile.r + d.r}'];
        if (nb != null &&
            nb.terrain != HexTerrain.mistWall &&
            !revealedKeys.contains(nb.key)) {
          canvas.drawLine(corners[i], corners[(i + 1) % 6], frontierGlowPaint);
          canvas.drawLine(corners[i], corners[(i + 1) % 6], frontierPaint);
        }
      }
    }

    // 2. Upgraded route tint, dotted glowing breadcrumb trail, destination beacon & floating cost pill
    _paintSelectionAndPath(canvas);

    // 3. Draw dedicated on-tile pixel sprites directly on revealed POI hex tiles (no circular icon bubbles)
    for (final poi in worldMap.pois) {
      if (!revealedKeys.contains(poi.tileKey)) {
        continue;
      }
      _drawPoiOnTile(canvas, poi, pixelPaint);
    }
  }

  void _paintHubLanternGlows(Canvas canvas, List<HexTile> sortedTiles) {
    final breathe = math.sin(pulseValue * math.pi * 2) * 0.025;
    final warmPoints = <(Offset, double, double)>[];

    for (final tile in sortedTiles) {
      if (!revealedKeys.contains(tile.key)) {
        continue;
      }
      if (tile.prop == 'lantern') {
        warmPoints.add((
          HexLayout.hexToPixel(tile.coord, origin: origin),
          44.0,
          0.20 + breathe,
        ));
      } else if (tile.prop == 'house_thatch' || tile.prop == 'house_tile') {
        warmPoints.add((
          HexLayout.hexToPixel(tile.coord, origin: origin),
          48.0,
          0.14 + breathe * 0.7,
        ));
      }
    }

    for (final poi in worldMap.pois) {
      if (!revealedKeys.contains(poi.tileKey)) {
        continue;
      }
      if (poi.type == MapPoiType.rest || poi.type == MapPoiType.station) {
        warmPoints.add((
          HexLayout.hexToPixel(poi.coord, origin: origin),
          56.0,
          0.19 + breathe,
        ));
      }
    }

    for (final item in warmPoints) {
      final center = item.$1;
      final radius = item.$2;
      final alpha = item.$3.clamp(0.05, 0.28);
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              _goldHighlight.withValues(alpha: alpha),
              _lanternAmber.withValues(alpha: alpha * 0.36),
              _lanternAmber.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.52, 1.0],
          ).createShader(rect),
      );
    }
  }

  void _paintWindingRoads(Canvas canvas, List<HexTile> sortedTiles) {
    final roadKeys = <String>{};
    for (final tile in sortedTiles) {
      if (tile.terrain == HexTerrain.path || tile.terrain == HexTerrain.bridge) {
        roadKeys.add(tile.key);
      }
    }
    for (final zone in worldMap.zones) {
      if (zone.isHub) {
        roadKeys.add(zone.spawn.key);
      }
    }
    if (roadKeys.isEmpty) {
      return;
    }

    final borderPaint = Paint()
      ..color = _roadBorder.withValues(alpha: 0.48)
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final corePaint = Paint()
      ..color = _roadCore.withValues(alpha: 0.68)
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Draw organic road segments, suppressing diagonal truss-bridge triangles on double-wide paths
    final segments = <(Offset, Offset)>[];
    for (final key in roadKeys) {
      final tile = worldMap.tilesByKey[key];
      if (tile == null) continue;
      final isBridge = tile.terrain == HexTerrain.bridge;
      final c = HexLayout.hexToPixel(tile.coord, origin: origin);
      for (final d in _hexEdgeDirs) {
        final nbKey = '${tile.q + d.q},${tile.r + d.r}';
        if (!roadKeys.contains(nbKey) || nbKey.compareTo(key) <= 0) {
          continue;
        }
        final nbTile = worldMap.tilesByKey[nbKey];
        if (nbTile == null) continue;
        if (isBridge && nbTile.terrain == HexTerrain.bridge) {
          continue;
        }

        // Suppress zig-zag diagonal cross-chords when 3 adjacent road tiles form a triangle
        final isHorizontal = d.r == 0;
        if (!isHorizontal) {
          var formsTriangle = false;
          for (final cd in _hexEdgeDirs) {
            final commonKey = '${tile.q + cd.q},${tile.r + cd.r}';
            if (!roadKeys.contains(commonKey) ||
                commonKey == key ||
                commonKey == nbKey) {
              continue;
            }
            if (HexGridUtils.distance(
                  HexCoord(tile.q + cd.q, tile.r + cd.r),
                  nbTile.coord,
                ) ==
                1) {
              formsTriangle = true;
              break;
            }
          }
          if (formsTriangle) {
            // Keep one clean vertical/SE connector only at the western end of wide lanes
            final upperTile = tile.r < nbTile.r ? tile : nbTile;
            final lowerTile = tile.r < nbTile.r ? nbTile : tile;
            final isSeConnector =
                lowerTile.q == upperTile.q && lowerTile.r == upperTile.r + 1;
            final hasWestUpper =
                roadKeys.contains('${upperTile.q - 1},${upperTile.r}');
            if (!isSeConnector || hasWestUpper) {
              continue;
            }
          }
        }

        final nc = HexLayout.hexToPixel(nbTile.coord, origin: origin);
        segments.add((c, nc));
      }
    }

    for (final seg in segments) {
      canvas.drawLine(seg.$1, seg.$2, borderPaint);
    }
    for (final seg in segments) {
      canvas.drawLine(seg.$1, seg.$2, corePaint);
    }
  }

  void _paintSelectionAndPath(Canvas canvas) {
    final accent = (isSelectedBlocked || !canAffordPreview)
        ? AppColors.cinnabarAccent
        : _goldHighlight;

    if (previewPath.isNotEmpty) {
      // Soft route tile highlight
      final tileTint = Paint()
        ..color = accent.withValues(alpha: 0.16)
        ..style = PaintingStyle.fill;
      for (final step in previewPath) {
        final c = HexLayout.hexToPixel(step, origin: origin);
        canvas.drawPath(_buildHexPath(c, HexLayout.hexRadius - 2.0), tileTint);
      }

      // Glowing dotted breadcrumb line connecting hero -> every waypoint
      final haloPaint = Paint()..color = AppColors.inkBackground.withValues(alpha: 0.75);
      final dotPaint = Paint()..color = accent;
      var prev = playerRenderPosition;
      for (var s = 0; s < previewPath.length; s++) {
        final next = HexLayout.hexToPixel(previewPath[s], origin: origin);
        final delta = next - prev;
        final dist = delta.distance;
        if (dist > 4.0) {
          final dir = delta / dist;
          const spacing = 11.0;
          final animOffset = (pulseValue * spacing) % spacing;
          for (var t = animOffset; t < dist - 5.0; t += spacing) {
            final pt = prev + dir * t;
            canvas.drawCircle(pt, 3.0, haloPaint);
            canvas.drawCircle(pt, 1.8, dotPaint);
          }
        }
        // Stepping-stone waypoint dot
        canvas.drawCircle(next, 5.5, haloPaint);
        canvas.drawCircle(next, 3.5, dotPaint);
        canvas.drawCircle(next, 1.4, Paint()..color = AppColors.parchmentText);

        // Directional arrowhead pointing into destination hex
        if (s == previewPath.length - 1 && dist > 12.0) {
          final dir = delta / dist;
          final perp = Offset(-dir.dy, dir.dx);
          final tip = next - dir * 8.0;
          final arrow = Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(tip.dx - dir.dx * 8 + perp.dx * 5.5, tip.dy - dir.dy * 8 + perp.dy * 5.5)
            ..lineTo(tip.dx - dir.dx * 8 - perp.dx * 5.5, tip.dy - dir.dy * 8 - perp.dy * 5.5)
            ..close();
          canvas.drawPath(arrow, haloPaint);
          canvas.drawPath(arrow, dotPaint);
        }
        prev = next;
      }
    }

    if (selectedCoord != null) {
      final selCenter = HexLayout.hexToPixel(selectedCoord!, origin: origin);
      final selPath = _buildHexPath(selCenter, HexLayout.hexRadius - 2.0);
      final pulseAlpha = 0.14 + math.sin(pulseValue * math.pi * 2).abs() * 0.12;
      canvas.drawPath(
        selPath,
        Paint()
          ..color = accent.withValues(alpha: pulseAlpha)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        selPath,
        Paint()
          ..color = AppColors.inkBackground.withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6,
      );
      canvas.drawPath(
        selPath,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );

      // Floating step-cost pill directly above the destination hex
      if (previewPath.isNotEmpty &&
          previewStepCost != null &&
          previewStepCost! > 0) {
        final label = GameMessages.worldMapFloatingStepCost(previewStepCost!);
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: canAffordPreview ? accent : AppColors.parchmentText,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final pillW = tp.width + 14.0;
        final pillH = tp.height + 6.0;
        final pillRect = Rect.fromCenter(
          center: Offset(selCenter.dx, selCenter.dy - HexLayout.hexRadius - 10.0),
          width: pillW,
          height: pillH,
        );
        final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(10));
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = canAffordPreview
                ? AppColors.woodCard.withValues(alpha: 0.96)
                : AppColors.cinnabarAccent.withValues(alpha: 0.94),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        tp.paint(
          canvas,
          Offset(pillRect.left + 7.0, pillRect.top + 3.0),
        );
        tp.dispose();
      }
    }
  }

  void _drawShadow(Canvas canvas, Offset center, {double rx = 14, double ry = 5}) {
    final shadowCenter = Offset(center.dx, center.dy + 6);
    canvas.drawOval(
      Rect.fromCenter(center: shadowCenter, width: rx * 2.35, height: ry * 2.45),
      Paint()..color = AppColors.inkBackground.withValues(alpha: 0.24),
    );
    canvas.drawOval(
      Rect.fromCenter(center: shadowCenter, width: rx * 1.85, height: ry * 1.85),
      Paint()..color = AppColors.inkBackground.withValues(alpha: 0.44),
    );
  }

  void _drawSprite(
    Canvas canvas,
    ui.Image img, {
    required Offset anchor,
    required double width,
    required double height,
    required Paint paint,
  }) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(anchor.dx - width / 2.0, anchor.dy - height, width, height),
      paint,
    );
  }

  void _drawPoiOnTile(Canvas canvas, MapPoi poi, Paint pixelPaint) {
    final center = HexLayout.hexToPixel(poi.coord, origin: origin);
    final bob = math.sin(pulseValue * math.pi * 2) * 1.4;

    switch (poi.type) {
      case MapPoiType.gather:
        final node = catalog.nodesById[poi.zoneId];
        GatherActivity? activity;
        String? primaryItemId;
        if (node != null) {
          for (final a in node.gatherActivities) {
            if (a.activityId == poi.targetId) {
              activity = a;
              if (a.lootTable.isNotEmpty) {
                primaryItemId = a.lootTable.first.itemId;
              }
              break;
            }
          }
        }
        final isDepleted = activity != null &&
            explorationEngine.remainingGatherCharges(
                  state: player,
                  activity: activity,
                ) <=
                0;
        final gatherPaint = isDepleted
            ? (Paint()
              ..filterQuality = FilterQuality.none
              ..color = const Color.fromRGBO(255, 255, 255, 0.35))
            : pixelPaint;
        _drawShadow(canvas, center, rx: 13, ry: 4.5);
        final img = atlas.resourceImage(primaryItemId ?? '');
        if (img != null) {
          _drawSprite(
            canvas,
            img,
            anchor: Offset(center.dx, center.dy + 10),
            width: 34,
            height: 34,
            paint: gatherPaint,
          );
        } else {
          canvas.drawCircle(
            Offset(center.dx, center.dy - 4),
            8,
            Paint()
              ..color = isDepleted
                  ? AppColors.bronzeBorder.withValues(alpha: 0.45)
                  : AppColors.jadeAccent,
          );
        }

      case MapPoiType.enemy:
        final enemy = catalog.enemiesById[poi.targetId];
        if (enemy == null) {
          return;
        }
        final isBoss = enemy.isBoss;
        if (isBoss) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(center.dx, center.dy + 6),
              width: 36,
              height: 14,
            ),
            Paint()
              ..color = AppColors.cinnabarAccent.withValues(alpha: 0.72)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0,
          );
        } else {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(center.dx, center.dy + 6),
              width: 30,
              height: 11,
            ),
            Paint()
              ..color = AppColors.bronzeBorder.withValues(alpha: 0.75)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
        }
        _drawShadow(canvas, center, rx: isBoss ? 15 : 12, ry: 5);
        final img = atlas.enemyImage(enemy.enemyId);
        if (img != null) {
          final size = isBoss ? 44.0 : 36.0;
          _drawSprite(
            canvas,
            img,
            anchor: Offset(center.dx, center.dy + 9 + (isBoss ? 0 : bob * 0.4)),
            width: size,
            height: size,
            paint: pixelPaint,
          );
          if (isBoss) {
            final crown = atlas.poiImage('badge_boss_crown');
            if (crown != null) {
              _drawSprite(
                canvas,
                crown,
                anchor: Offset(center.dx, center.dy - 32 + bob),
                width: 18,
                height: 12,
                paint: pixelPaint,
              );
            }
          }
        } else {
          canvas.drawCircle(
            Offset(center.dx, center.dy - 8),
            isBoss ? 11 : 8,
            Paint()..color = AppColors.cinnabarAccent,
          );
        }

      case MapPoiType.rest:
        _drawShadow(canvas, center, rx: 18, ry: 6);
        final img = atlas.poiImage('poi_rest_house');
        if (img != null) {
          _drawSprite(
            canvas,
            img,
            anchor: Offset(center.dx, center.dy + 13),
            width: 48,
            height: 48,
            paint: pixelPaint,
          );
        } else {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(center.dx, center.dy - 6), width: 20, height: 18),
            Paint()..color = _goldHighlight,
          );
        }

      case MapPoiType.station:
        final isForge = poi.targetId == CraftStation.tiemRen.jsonValue;
        _drawShadow(canvas, center, rx: 18, ry: 6);
        final img = atlas.poiImage(
          isForge ? 'poi_station_tiem_ren' : 'poi_station_y_quan',
        );
        if (img != null) {
          _drawSprite(
            canvas,
            img,
            anchor: Offset(center.dx, center.dy + 13),
            width: 48,
            height: 48,
            paint: pixelPaint,
          );
        } else {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(center.dx, center.dy - 6), width: 20, height: 18),
            Paint()..color = isForge ? AppColors.bronzeBorder : AppColors.jadeAccent,
          );
        }

      case MapPoiType.hiddenSite:
        final node = catalog.nodesById[poi.zoneId];
        if (node == null) {
          return;
        }
        final visible = explorationEngine.visibleHiddenEvents(
          state: player,
          node: node,
        );
        if (!visible.any((SecretEventDefinition e) => e.eventId == poi.targetId)) {
          return;
        }
        _drawShadow(canvas, center, rx: 14, ry: 5);
        final img = atlas.poiImage('poi_hidden_shrine');
        if (img != null) {
          _drawSprite(
            canvas,
            img,
            anchor: Offset(center.dx, center.dy + 12),
            width: 42,
            height: 42,
            paint: pixelPaint,
          );
        } else {
          canvas.drawCircle(
            Offset(center.dx, center.dy - 8),
            9,
            Paint()..color = AppColors.jadeAccent,
          );
        }

      case MapPoiType.npc:
        final npc = catalog.npcsById[poi.targetId];
        if (npc == null || !questEngine.isNpcVisible(state: player, npc: npc)) {
          return;
        }
        _drawShadow(canvas, center, rx: 10, ry: 4);
        final spriteKey = _resolveNpcSpriteKey(npc.npcId);
        final img = atlas.poiImage(spriteKey);
        if (img != null) {
          _drawSprite(
            canvas,
            img,
            anchor: Offset(center.dx, center.dy + 10),
            width: 32,
            height: 40,
            paint: pixelPaint,
          );
        } else {
          canvas.drawCircle(
            Offset(center.dx, center.dy - 10),
            8,
            Paint()..color = AppColors.parchmentText,
          );
        }

        final hasReady = catalog.quests.any(
          (QuestDefinition q) =>
              q.giverNpcId == npc.npcId &&
              questEngine.canCompleteQuest(state: player, quest: q),
        );
        final hasAvailable = !hasReady &&
            catalog.quests.any(
              (QuestDefinition q) =>
                  q.giverNpcId == npc.npcId &&
                  questEngine.canAcceptQuest(state: player, quest: q),
            );
        if (hasReady || hasAvailable) {
          final badge = atlas.poiImage(
            hasReady ? 'badge_quest_ready' : 'badge_quest_available',
          );
          if (badge != null) {
            _drawSprite(
              canvas,
              badge,
              anchor: Offset(center.dx, center.dy - 29 + bob),
              width: 16,
              height: 16,
              paint: pixelPaint,
            );
          }
        }
    }
  }

  String _resolveNpcSpriteKey(String npcId) {
    if (npcId.contains('vo_su') ||
        npcId.contains('tho_san') ||
        npcId.contains('tho_ren') ||
        npcId.contains('phu_chu') ||
        npcId.contains('mat_tham') ||
        npcId.contains('tieu_su')) {
      return 'poi_npc_martial';
    }
    if (npcId.contains('lang_trung') ||
        npcId.contains('thuong_nhan') ||
        npcId.contains('truong_lao') ||
        npcId.contains('chu_tra') ||
        npcId.contains('bia_huyet')) {
      return 'poi_npc_scholar';
    }
    return 'poi_npc_villager';
  }

  void _paintOverview(Canvas canvas) {
    // 1. Flat muted hex fills (dimmed unrevealed terrain remains faintly readable in Overview too)
    for (final tile in worldMap.tiles) {
      final isRevealed = revealedKeys.contains(tile.key);
      final isShrouded = !isRevealed && shroudedKeys.contains(tile.key);
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final base = _terrainFallbackColor(tile.terrain);
      final color = isRevealed
          ? Color.lerp(base, AppColors.inkBackground, 0.2)!
          : (isShrouded
              ? Color.lerp(base, AppColors.inkBackground, 0.55)!
              : Color.lerp(base, AppColors.inkBackground, 0.78)!);
      canvas.drawPath(
        _buildHexPath(center, HexLayout.hexRadius + 0.8),
        Paint()..color = color,
      );
    }

    // 2. Bronze border segments along zone boundaries
    final borderPaint = Paint()
      ..color = _bronzeBorderLight.withValues(alpha: 0.9)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    // Neighbor direction index matched to pointy-top hex edges (vertices (i, (i+1)%6))
    const edgeDirs = <HexCoord>[
      HexCoord(1, 0), // edge 0 -> 1 (E/SE)
      HexCoord(0, 1), // edge 1 -> 2 (SE/S)
      HexCoord(-1, 1), // edge 2 -> 3 (SW)
      HexCoord(-1, 0), // edge 3 -> 4 (W)
      HexCoord(0, -1), // edge 4 -> 5 (NW)
      HexCoord(1, -1), // edge 5 -> 0 (NE)
    ];

    for (final tile in worldMap.tiles) {
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final corners = HexLayout.hexCorners(center, radius: HexLayout.hexRadius);
      for (var i = 0; i < 6; i++) {
        final d = edgeDirs[i];
        final neighborKey = '${tile.q + d.q},${tile.r + d.r}';
        final neighbor = worldMap.tilesByKey[neighborKey];
        if (neighbor == null || neighbor.zoneId == tile.zoneId) {
          continue;
        }
        final v1 = corners[i];
        final v2 = corners[(i + 1) % 6];
        canvas.drawLine(v1, v2, borderPaint);
      }
    }

    // 2b. Subtle dashed bronze caravan routes linking Hub settlements
    final hubs = worldMap.zones.where((MapZone z) => z.isHub).toList();
    final routePaint = Paint()
      ..color = _bronzeBorderLight.withValues(alpha: 0.36)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    for (var h = 0; h < hubs.length - 1; h++) {
      final p1 = HexLayout.hexToPixel(hubs[h].labelCoord, origin: origin);
      final p2 = HexLayout.hexToPixel(hubs[h + 1].labelCoord, origin: origin);
      final delta = p2 - p1;
      final dist = delta.distance;
      if (dist < 10.0) continue;
      final dir = delta / dist;
      for (var t = 14.0; t < dist - 14.0; t += 18.0) {
        final segEnd = math.min(t + 8.0, dist - 14.0);
        canvas.drawLine(p1 + dir * t, p1 + dir * segEnd, routePaint);
      }
    }

    // 3. Player glowing marker
    final pulseRadius = 11.0 + pulseValue * 5.0;
    canvas.drawCircle(
      playerRenderPosition,
      pulseRadius,
      Paint()..color = _goldHighlight.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      playerRenderPosition,
      8.0,
      Paint()..color = AppColors.parchmentText,
    );
    canvas.drawCircle(
      playerRenderPosition,
      8.0,
      Paint()
        ..color = AppColors.bronzeBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 4. Zone labels (all 9 regions readable in Overview so player understands the world layout)
    for (final zone in worldMap.zones) {
      final pos = HexLayout.hexToPixel(zone.labelCoord, origin: origin);
      if (zone.isHub) {
        _drawHubLabel(canvas, pos, zone.name);
      } else {
        _drawWildLabel(canvas, pos, zone.name);
      }
    }
  }

  void _drawHubLabel(Canvas canvas, Offset center, String name) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: name,
        style: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          shadows: <Shadow>[
            Shadow(color: AppColors.inkBackground, blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final textOffset = Offset(
      center.dx - textPainter.width / 2,
      center.dy - textPainter.height / 2 - 6,
    );
    textPainter.paint(canvas, textOffset);

    // Decorative bronze underline with diamond ──◆──
    final lineY = textOffset.dy + textPainter.height + 5;
    final halfW = math.max(46.0, textPainter.width * 0.48);
    textPainter.dispose();
    final linePaint = Paint()
      ..color = _bronzeBorderLight
      ..strokeWidth = 2.2;
    canvas.drawLine(
      Offset(center.dx - halfW, lineY),
      Offset(center.dx - 7, lineY),
      linePaint,
    );
    canvas.drawLine(
      Offset(center.dx + 7, lineY),
      Offset(center.dx + halfW, lineY),
      linePaint,
    );
    final diamond = Path()
      ..moveTo(center.dx, lineY - 5)
      ..lineTo(center.dx + 5, lineY)
      ..lineTo(center.dx, lineY + 5)
      ..lineTo(center.dx - 5, lineY)
      ..close();
    canvas.drawPath(diamond, Paint()..color = _goldHighlight);
  }

  void _drawWildLabel(Canvas canvas, Offset center, String name) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: name.toUpperCase(),
        style: const TextStyle(
          color: _bronzeBorderLight,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 2.2,
          shadows: <Shadow>[
            Shadow(color: AppColors.inkBackground, blurRadius: 5, offset: Offset(0, 2)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: 280);

    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
    textPainter.dispose();
  }

  void _paintFocusPin(Canvas canvas) {
    final target = focusTarget;
    if (target == null) {
      return;
    }
    var coord = target.coord;
    coord ??= worldMap.zonesById[target.zoneId]?.labelCoord;
    if (coord == null) {
      return;
    }
    final center = HexLayout.hexToPixel(coord, origin: origin);
    final radius = (isOverview ? 36.0 : 28.0) + pulseValue * 10.0;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = _goldHighlight.withValues(alpha: 0.9 - pulseValue * 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isOverview ? 4.5 : 3.0,
    );
  }

  Path _buildHexPath(Offset center, double radius) {
    final corners = HexLayout.hexCorners(center, radius: radius);
    final path = Path()..moveTo(corners.first.dx, corners.first.dy);
    for (var i = 1; i < corners.length; i++) {
      path.lineTo(corners[i].dx, corners[i].dy);
    }
    path.close();
    return path;
  }

  Color _terrainFallbackColor(HexTerrain terrain) {
    switch (terrain) {
      case HexTerrain.grass:
        return const Color(0xFF6B8451);
      case HexTerrain.path:
        return const Color(0xFFA9936D);
      case HexTerrain.water:
        return const Color(0xFF3E8C9E);
      case HexTerrain.bridge:
        return const Color(0xFF8A6542);
      case HexTerrain.forest:
        return const Color(0xFF435E43);
      case HexTerrain.bamboo:
        return const Color(0xFF527858);
      case HexTerrain.mountain:
        return const Color(0xFF4F5559);
      case HexTerrain.stone:
        return const Color(0xFF70706C);
      case HexTerrain.villageGround:
        return const Color(0xFF8D9C5D);
      case HexTerrain.townGround:
        return const Color(0xFF8D8576);
      case HexTerrain.palaceFloor:
        return const Color(0xFFB3A997);
      case HexTerrain.tombFloor:
        return const Color(0xFF3A4146);
      case HexTerrain.mistWall:
        return const Color(0xFFB5C0C4);
    }
  }

  @override
  bool shouldRepaint(covariant HexWorldPainter oldDelegate) {
    return oldDelegate.isOverview != isOverview ||
        oldDelegate.player != player ||
        oldDelegate.atlas != atlas ||
        oldDelegate.selectedCoord != selectedCoord ||
        oldDelegate.previewPath != previewPath ||
        oldDelegate.previewStepCost != previewStepCost ||
        oldDelegate.canAffordPreview != canAffordPreview ||
        oldDelegate.isSelectedBlocked != isSelectedBlocked ||
        oldDelegate.playerRenderPosition != playerRenderPosition ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.focusTarget != focusTarget ||
        oldDelegate.revealedKeys.length != revealedKeys.length ||
        !oldDelegate.revealedKeys.containsAll(revealedKeys);
  }
}
