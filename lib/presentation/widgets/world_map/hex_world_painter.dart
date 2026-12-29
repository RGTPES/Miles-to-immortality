import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hex_layout.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/world_tile_atlas.dart';

/// Paints both Semantic Zoom modes of the Region 1 Pointy-Top Axial Hex World Map:
/// - **Detail Mode** (`!isOverview`): pixel tiles, props, 3-layer fog, path preview, POI bubbles.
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
  final MapFocusTarget? focusTarget;

  static const Color _fogShrouded = Color(0xA6121417);
  static const Color _goldHighlight = Color(0xFFE9C46A);
  static const Color _bronzeBorderLight = Color(0xFFC2A36B);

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
    final fogUnseenPaint = Paint()..color = AppColors.inkBackground;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.inkBackground.withValues(alpha: 0.45);

    // 1. Base hex tiles + 3-layer fog
    for (final tile in sortedTiles) {
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final isRevealed = revealedKeys.contains(tile.key);
      final isShrouded = !isRevealed && shroudedKeys.contains(tile.key);

      if (!isRevealed && !isShrouded) {
        final unseenPath = _buildHexPath(center, HexLayout.hexRadius + 0.5);
        canvas.drawPath(unseenPath, fogUnseenPaint);
        continue;
      }

      final terrainImg = atlas.terrainImage(tile.terrain);
      if (terrainImg != null) {
        // Source is 64x72 where top hex spans 64x56 centered around y=28
        const dstW = 64.0;
        const dstH = 72.0;
        final dstRect = Rect.fromLTWH(
          center.dx - dstW / 2.0,
          center.dy - 28.0,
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

      // Draw decorative prop overlays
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

      // Locked gate visual seal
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

      // Shrouded border veil
      if (isShrouded) {
        canvas.drawPath(
          _buildHexPath(center, HexLayout.hexRadius + 0.5),
          fogShroudPaint,
        );
      }
    }

    // 2. Highlight selected coordinate & preview path
    if (selectedCoord != null) {
      final selCenter = HexLayout.hexToPixel(selectedCoord!, origin: origin);
      canvas.drawPath(
        _buildHexPath(selCenter, HexLayout.hexRadius - 2),
        Paint()
          ..color = _goldHighlight
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    if (previewPath.isNotEmpty) {
      final dotPaint = Paint()..color = _goldHighlight;
      final linePaint = Paint()
        ..color = _goldHighlight.withValues(alpha: 0.65)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;

      var prev = playerRenderPosition;
      for (final step in previewPath) {
        final next = HexLayout.hexToPixel(step, origin: origin);
        canvas.drawLine(prev, next, linePaint);
        canvas.drawCircle(next, 4.5, dotPaint);
        prev = next;
      }
    }

    // 3. Draw visible POI bubbles on revealed tiles only
    for (final poi in worldMap.pois) {
      if (!revealedKeys.contains(poi.tileKey)) {
        continue;
      }
      final iconKey = _resolvePoiIconKey(poi);
      if (iconKey == null) {
        continue;
      }
      final center = HexLayout.hexToPixel(poi.coord, origin: origin);
      final iconImg = atlas.poiImage(iconKey);
      if (iconImg != null) {
        const iconSize = 26.0;
        final floatY = center.dy - 30.0 - math.sin(pulseValue * math.pi * 2) * 1.5;
        canvas.drawImageRect(
          iconImg,
          Rect.fromLTWH(
            0,
            0,
            iconImg.width.toDouble(),
            iconImg.height.toDouble(),
          ),
          Rect.fromLTWH(
            center.dx - iconSize / 2.0,
            floatY - iconSize / 2.0,
            iconSize,
            iconSize,
          ),
          pixelPaint,
        );
      } else {
        canvas.drawCircle(
          Offset(center.dx, center.dy - 22),
          9,
          Paint()..color = _goldHighlight,
        );
      }
    }
  }

  void _paintOverview(Canvas canvas) {
    // 1. Flat muted hex fills
    for (final tile in worldMap.tiles) {
      final isRevealed = revealedKeys.contains(tile.key);
      final isShrouded = !isRevealed && shroudedKeys.contains(tile.key);
      if (!isRevealed && !isShrouded) {
        continue;
      }
      final center = HexLayout.hexToPixel(tile.coord, origin: origin);
      final base = _terrainFallbackColor(tile.terrain);
      final color = isRevealed
          ? Color.lerp(base, AppColors.inkBackground, 0.25)!
          : Color.lerp(base, AppColors.inkBackground, 0.65)!;
      canvas.drawPath(
        _buildHexPath(center, HexLayout.hexRadius + 0.8),
        Paint()..color = color,
      );
    }

    // 2. Bronze border segments along zone boundaries
    final borderPaint = Paint()
      ..color = _bronzeBorderLight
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
      final tileVisible =
          revealedKeys.contains(tile.key) || shroudedKeys.contains(tile.key);
      if (!tileVisible) {
        continue;
      }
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

    // 4. Zone labels (Hub: ──◆──, Wild: SPACED UPPERCASE)
    for (final zone in worldMap.zones) {
      final zoneTiles = worldMap.tilesByZoneId[zone.zoneId] ?? const <HexTile>[];
      final hasVisibleTile = zoneTiles.any(
        (HexTile t) => revealedKeys.contains(t.key) || shroudedKeys.contains(t.key),
      );
      final isFocused = focusTarget?.zoneId == zone.zoneId;
      if (!hasVisibleTile && !isFocused) {
        continue;
      }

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

  String? _resolvePoiIconKey(MapPoi poi) {
    switch (poi.type) {
      case MapPoiType.npc:
        final npc = catalog.npcsById[poi.targetId];
        if (npc == null || !questEngine.isNpcVisible(state: player, npc: npc)) {
          return null;
        }
        final hasReady = catalog.quests.any(
          (QuestDefinition q) =>
              q.giverNpcId == npc.npcId &&
              questEngine.canCompleteQuest(state: player, quest: q),
        );
        if (hasReady) {
          return 'quest_ready';
        }
        final hasAvailable = catalog.quests.any(
          (QuestDefinition q) =>
              q.giverNpcId == npc.npcId &&
              questEngine.canAcceptQuest(state: player, quest: q),
        );
        if (hasAvailable) {
          return 'quest_available';
        }
        return 'npc';
      case MapPoiType.gather:
        return 'gather';
      case MapPoiType.enemy:
        final enemy = catalog.enemiesById[poi.targetId];
        if (enemy == null) {
          return null;
        }
        return enemy.isBoss ? 'boss' : 'enemy';
      case MapPoiType.station:
        return poi.targetId == CraftStation.tiemRen.jsonValue
            ? 'tiem_ren'
            : 'y_quan';
      case MapPoiType.hiddenSite:
        final node = catalog.nodesById[poi.zoneId];
        if (node == null) {
          return null;
        }
        final visible = explorationEngine.visibleHiddenEvents(
          state: player,
          node: node,
        );
        if (!visible.any((SecretEventDefinition e) => e.eventId == poi.targetId)) {
          return null;
        }
        return 'hidden_site';
    }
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
        oldDelegate.playerRenderPosition != playerRenderPosition ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.focusTarget != focusTarget ||
        oldDelegate.revealedKeys.length != revealedKeys.length;
  }
}
