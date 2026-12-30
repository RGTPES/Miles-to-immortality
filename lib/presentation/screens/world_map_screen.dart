import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hero_map_walker.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hex_layout.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hex_world_painter.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/poi_interaction_sheets.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/tile_inspect_card.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/world_map_hud.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/world_tile_atlas.dart';

/// Main v2.0 Region 1 seamless 2D pixel hex world map with Step Bank walking,
/// 3-layer fog-of-war, 2-tier Semantic Zoom, and floating HUD.
class WorldMapScreen extends ConsumerStatefulWidget {
  const WorldMapScreen({
    super.key,
    this.initialAtlas,
  });

  /// Optional preloaded atlas override for deterministic tests.
  final WorldTileAtlas? initialAtlas;

  static const double overviewZoomThreshold = 0.72;
  static const double detailZoomScale = 1.0;
  static const double overviewZoomScale = 0.42;

  @override
  ConsumerState<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends ConsumerState<WorldMapScreen>
    with TickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _cameraAnimController;
  late final AnimationController _walkAnimController;
  Animation<Matrix4>? _cameraAnimation;

  WorldTileAtlas _atlas = const WorldTileAtlas.empty();
  bool _ownsAtlas = false;
  bool _isOverview = false;
  bool _didCenterInitial = false;
  bool _isSyncing = false;
  bool _isWalking = false;

  HexCoord? _selectedCoord;
  HexPathPlan? _previewPlan;
  MapPoi? _pendingPoiOnArrival;
  Offset? _animatedHeroOffset;
  List<HexCoord> _walkWaypoints = const <HexCoord>[];
  List<HexCoord> _walkRemainingSteps = const <HexCoord>[];
  Set<String>? _walkVisualRevealed;
  int _lastWalkRevealIdx = 0;
  double _walkHopOffset = 0.0;
  bool _walkFacingLeft = false;
  int _lastFocusSequence = 0;

  Timer? _pulseTimer;
  double _pulseValue = 0.0;
  Size _viewportSize = const Size(360, 720);
  Rect _worldBounds = const Rect.fromLTWH(0, 0, 800, 800);
  Offset _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _cameraAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        final anim = _cameraAnimation;
        if (anim != null) {
          _transformController.value = anim.value;
          _syncOverviewFlagFromMatrix();
        }
      });

    // Finite walk glide animation (never .repeat()) so pumpAndSettle completes cleanly.
    _walkAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    )..addListener(_onWalkTick);

    _transformController.addListener(_syncOverviewFlagFromMatrix);

    if (widget.initialAtlas != null) {
      _atlas = widget.initialAtlas!;
    } else {
      unawaited(_loadAtlas());
    }

    // Use Timer.periodic (not AnimationController.repeat) so widget tests settle cleanly.
    _pulseTimer = Timer.periodic(const Duration(milliseconds: 180), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _pulseValue = (_pulseValue + 0.12) % 1.0;
      });
    });
  }

  Future<void> _loadAtlas() async {
    final loaded = await WorldTileAtlas.load();
    if (!mounted) {
      loaded.dispose();
      return;
    }
    setState(() {
      _atlas = loaded;
      _ownsAtlas = true;
    });
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _pulseTimer = null;
    _transformController.removeListener(_syncOverviewFlagFromMatrix);
    _transformController.dispose();
    _cameraAnimController.dispose();
    _walkAnimController.dispose();
    if (_ownsAtlas) {
      _atlas.dispose();
    }
    super.dispose();
  }

  void _syncOverviewFlagFromMatrix() {
    if (_cameraAnimController.isAnimating) {
      return;
    }
    final scale = _transformController.value.storage[0];
    final nextOverview = scale < WorldMapScreen.overviewZoomThreshold;
    if (nextOverview != _isOverview && mounted) {
      setState(() {
        _isOverview = nextOverview;
        if (_isOverview) {
          _selectedCoord = null;
          _previewPlan = null;
          _pendingPoiOnArrival = null;
        }
      });
    }
  }

  void _animateCameraTo(Offset worldPoint, double targetScale, {bool? forceOverview}) {
    final clampedScale = targetScale.clamp(0.32, 1.85);
    final tx = _viewportSize.width / 2.0 - worldPoint.dx * clampedScale;
    final ty = _viewportSize.height / 2.0 - worldPoint.dy * clampedScale;
    final target = Matrix4.identity()
      ..translateByDouble(tx, ty, 0.0, 1.0)
      ..scaleByDouble(clampedScale, clampedScale, clampedScale, 1.0);

    if (forceOverview != null && mounted) {
      setState(() {
        _isOverview = forceOverview;
        if (_isOverview) {
          _selectedCoord = null;
          _previewPlan = null;
          _pendingPoiOnArrival = null;
        }
      });
    }

    _cameraAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: target,
    ).animate(
      CurvedAnimation(
        parent: _cameraAnimController,
        curve: Curves.easeOutCubic,
      ),
    );
    _cameraAnimController.forward(from: 0);
  }

  void _jumpCameraTo(Offset worldPoint, double targetScale) {
    final clampedScale = targetScale.clamp(0.32, 1.85);
    final tx = _viewportSize.width / 2.0 - worldPoint.dx * clampedScale;
    final ty = _viewportSize.height / 2.0 - worldPoint.dy * clampedScale;
    _transformController.value = Matrix4.identity()
      ..translateByDouble(tx, ty, 0.0, 1.0)
      ..scaleByDouble(clampedScale, clampedScale, clampedScale, 1.0);
  }

  void _showMapMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleSyncSteps() async {
    if (_isSyncing) {
      return;
    }
    setState(() {
      _isSyncing = true;
    });
    try {
      await ref
          .read(gameSessionControllerProvider.notifier)
          .syncHealthSteps(requestPermissionsIfNeeded: true);
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  Future<void> _handleDebugAdd1k() async {
    if (!kDebugMode) {
      return;
    }
    await ref.read(gameSessionControllerProvider.notifier).simulateDebugSteps(1000);
  }

  void _handleToggleOverview(GameSessionState session) {
    final worldMap = session.catalog.worldMap;
    if (_isOverview) {
      final heroPoint = HexLayout.hexToPixel(
        session.player.playerHex,
        origin: _origin,
      );
      _animateCameraTo(
        heroPoint,
        WorldMapScreen.detailZoomScale,
        forceOverview: false,
      );
    } else {
      final centerWorld = Offset(_worldBounds.width / 2.0, _worldBounds.height / 2.0);
      final fitScale = math.min(
        _viewportSize.width / math.max(1.0, _worldBounds.width),
        _viewportSize.height / math.max(1.0, _worldBounds.height),
      );
      final targetScale = worldMap.tiles.isEmpty
          ? WorldMapScreen.overviewZoomScale
          : fitScale.clamp(0.32, 0.62);
      _animateCameraTo(
        centerWorld,
        targetScale,
        forceOverview: true,
      );
    }
  }

  void _handleRecenter(GameSessionState session) {
    final heroPoint = HexLayout.hexToPixel(
      session.player.playerHex,
      origin: _origin,
    );
    _animateCameraTo(heroPoint, WorldMapScreen.detailZoomScale);
  }

  void _handleMapTap(TapUpDetails details, GameSessionState session) {
    if (_isWalking) {
      return;
    }
    final worldMap = session.catalog.worldMap;
    if (worldMap.tiles.isEmpty) {
      return;
    }

    final inverse = Matrix4.inverted(_transformController.value);
    final scenePoint = MatrixUtils.transformPoint(inverse, details.localPosition);
    final coord = HexLayout.pixelToHex(scenePoint, origin: _origin);
    final tile = worldMap.tilesByKey[coord.key];
    if (tile == null) {
      return;
    }

    final revealedKeys = Set<String>.from(session.player.revealedTiles);

    if (_isOverview) {
      final targetZone = worldMap.zonesById[tile.zoneId];
      final zoomPoint = HexLayout.hexToPixel(
        targetZone?.labelCoord ?? coord,
        origin: _origin,
      );
      _animateCameraTo(
        zoomPoint,
        WorldMapScreen.detailZoomScale,
        forceOverview: false,
      );
      return;
    }

    // Detail mode tap handling — every tap shows rich TileInspectCard (or opens POI when standing on its tile)
    final questEngine = ref.read(questEngineProvider);
    final explorationEngine = ref.read(explorationEngineProvider);

    final visiblePoi = _firstVisiblePoiAtTile(
      tileKey: coord.key,
      session: session,
      revealedKeys: revealedKeys,
      questEngine: questEngine,
      explorationEngine: explorationEngine,
    );

    if (visiblePoi != null) {
      final inRange = explorationEngine.isWithinInteractionRange(
        state: session.player,
        poi: visiblePoi,
        worldMap: worldMap,
      );
      if (inRange) {
        setState(() {
          _selectedCoord = coord;
          _previewPlan = const HexPathPlan.empty();
          _pendingPoiOnArrival = null;
        });
        unawaited(
          showPoiInteractionSheet(
            context: context,
            poi: visiblePoi,
            catalog: session.catalog,
          ),
        );
        return;
      }

      if (_selectedCoord == coord &&
          _previewPlan != null &&
          _previewPlan!.reachable &&
          _previewPlan!.steps.isNotEmpty) {
        unawaited(_executePlannedMove(session));
        return;
      }

      final approach = HexPathfinder.findApproachPathToCoord(
        start: session.player.playerHex,
        target: visiblePoi.coord,
        worldMap: worldMap,
        revealedKeys: revealedKeys,
        storyFlags: session.player.storyFlags,
        adjacentOnly: ExplorationEngine.requiresAdjacentInteraction(
          poi: visiblePoi,
          worldMap: worldMap,
        ),
      );
      setState(() {
        _selectedCoord = coord;
        _previewPlan = approach;
        _pendingPoiOnArrival = approach.reachable ? visiblePoi : null;
      });
      return;
    }

    // Player's current tile
    if (coord == session.player.playerHex) {
      setState(() {
        _selectedCoord = coord;
        _previewPlan = const HexPathPlan.empty();
        _pendingPoiOnArrival = null;
      });
      return;
    }

    // Locked gate or non-walkable terrain -> display rich TileInspectCard explaining why
    if (HexGridUtils.isGateLocked(tile, session.player.storyFlags)) {
      setState(() {
        _selectedCoord = coord;
        _previewPlan = const HexPathPlan.unreachable(
          GameMessages.worldMapGateLockedNotice,
        );
        _pendingPoiOnArrival = null;
      });
      return;
    }
    if (!tile.walkable) {
      setState(() {
        _selectedCoord = coord;
        _previewPlan = const HexPathPlan.unreachable(
          GameMessages.worldMapNonWalkableNotice,
        );
        _pendingPoiOnArrival = null;
      });
      return;
    }

    // Second tap on same selected walkable tile confirms multi-tile movement
    if (_selectedCoord == coord &&
        _previewPlan != null &&
        _previewPlan!.reachable &&
        _previewPlan!.steps.isNotEmpty) {
      unawaited(_executePlannedMove(session));
      return;
    }

    final plan = HexPathfinder.findPath(
      start: session.player.playerHex,
      goal: coord,
      worldMap: worldMap,
      revealedKeys: revealedKeys,
      storyFlags: session.player.storyFlags,
    );
    setState(() {
      _selectedCoord = coord;
      _previewPlan = plan;
      _pendingPoiOnArrival = null;
    });
  }

  void _onWalkTick() {
    if (!mounted || !_isWalking || _walkWaypoints.length < 2) {
      return;
    }
    final segCount = _walkWaypoints.length - 1;
    final scaled = (_walkAnimController.value * segCount).clamp(0.0, segCount.toDouble());
    final segIdx = math.min(scaled.floor(), segCount - 1);
    final rawFrac = (scaled - segIdx).clamp(0.0, 1.0);
    final easedFrac = Curves.easeInOut.transform(rawFrac);

    final p0 = HexLayout.hexToPixel(_walkWaypoints[segIdx], origin: _origin);
    final p1 = HexLayout.hexToPixel(_walkWaypoints[segIdx + 1], origin: _origin);
    final nextOffset = Offset.lerp(p0, p1, easedFrac)!;
    final hop = -math.sin(rawFrac * math.pi) * 5.0;
    final nextFacingLeft =
        (p1.dx - p0.dx).abs() > 0.5 ? (p1.dx < p0.dx) : _walkFacingLeft;

    final arrivedIdx = rawFrac >= 0.99 ? segIdx + 1 : segIdx;
    final nextRevealed = _walkVisualRevealed;
    if (nextRevealed != null && arrivedIdx > _lastWalkRevealIdx) {
      final latest = ref.read(gameSessionControllerProvider).asData?.value;
      if (latest != null) {
        for (var i = _lastWalkRevealIdx + 1; i <= arrivedIdx; i++) {
          nextRevealed.addAll(
            HexGridUtils.computeRevealedFrom(
              origin: _walkWaypoints[i],
              worldMap: latest.catalog.worldMap,
              storyFlags: latest.player.storyFlags,
            ),
          );
        }
      }
      _lastWalkRevealIdx = arrivedIdx;
    }

    final remainingStart = (segIdx + 1).clamp(1, _walkWaypoints.length);
    setState(() {
      _animatedHeroOffset = nextOffset;
      _walkHopOffset = hop;
      _walkFacingLeft = nextFacingLeft;
      _walkRemainingSteps = remainingStart < _walkWaypoints.length
          ? _walkWaypoints.sublist(remainingStart)
          : const <HexCoord>[];
    });

    // Gently keep token inside comfortable 22% viewport margin while gliding
    final matrix = _transformController.value;
    final screenPt = MatrixUtils.transformPoint(matrix, nextOffset);
    final marginX = _viewportSize.width * 0.22;
    final marginY = _viewportSize.height * 0.24;
    if (_viewportSize.width > 0 &&
        _viewportSize.height > 0 &&
        !_cameraAnimController.isAnimating &&
        (screenPt.dx < marginX ||
            screenPt.dx > _viewportSize.width - marginX ||
            screenPt.dy < marginY ||
            screenPt.dy > _viewportSize.height - marginY)) {
      final scale = matrix.storage[0];
      final targetTx = _viewportSize.width / 2.0 - nextOffset.dx * scale;
      final targetTy = _viewportSize.height / 2.0 - nextOffset.dy * scale;
      final curTx = matrix.storage[12];
      final curTy = matrix.storage[13];
      final dampedTx = curTx + (targetTx - curTx) * 0.22;
      final dampedTy = curTy + (targetTy - curTy) * 0.22;
      _transformController.value = Matrix4.identity()
        ..translateByDouble(dampedTx, dampedTy, 0.0, 1.0)
        ..scaleByDouble(scale, scale, scale, 1.0);
    }
  }

  Future<void> _executePlannedMove(GameSessionState session) async {
    final plan = _previewPlan;
    if (plan == null || !plan.reachable || plan.steps.isEmpty || _isWalking) {
      return;
    }
    if (session.player.stepBank < plan.totalStepCost) {
      _showMapMessage(GameMessages.stepBankInsufficient);
      return;
    }

    final startHex = session.player.playerHex;
    final beforeRevealed = Set<String>.from(session.player.revealedTiles);

    setState(() {
      _isWalking = true;
      _walkWaypoints = <HexCoord>[startHex, ...plan.steps];
      _walkRemainingSteps = List<HexCoord>.from(plan.steps);
      _walkVisualRevealed = beforeRevealed;
      _lastWalkRevealIdx = 0;
      _animatedHeroOffset = HexLayout.hexToPixel(startHex, origin: _origin);
      _walkHopOffset = 0.0;
    });

    final ok = await ref
        .read(gameSessionControllerProvider.notifier)
        .movePlayerAlongPath(plan.steps);

    if (!mounted) {
      return;
    }

    if (ok) {
      _walkAnimController.duration = Duration(
        milliseconds: (plan.steps.length * 155).clamp(160, 1400),
      );
      await _walkAnimController.forward(from: 0);
    }

    if (!mounted) {
      return;
    }

    final pendingOnFinish = _pendingPoiOnArrival;

    setState(() {
      _isWalking = false;
      _animatedHeroOffset = null;
      _walkHopOffset = 0.0;
      _walkWaypoints = const <HexCoord>[];
      _walkRemainingSteps = const <HexCoord>[];
      _walkVisualRevealed = null;
      _lastWalkRevealIdx = 0;
      _selectedCoord = null;
      _previewPlan = null;
      _pendingPoiOnArrival = null;
    });

    if (ok && pendingOnFinish != null && mounted) {
      final latest = ref.read(gameSessionControllerProvider).asData?.value;
      if (latest != null) {
        await showPoiInteractionSheet(
          context: context,
          poi: pendingOnFinish,
          catalog: latest.catalog,
        );
      }
    }
  }

  TileInspectCard? _buildInspectCard(
    GameSessionState session,
    Set<String> revealedKeys,
  ) {
    final coord = _selectedCoord;
    if (coord == null) {
      return null;
    }
    final tile = session.catalog.worldMap.tilesByKey[coord.key];
    if (tile == null) {
      return null;
    }
    final questEngine = ref.read(questEngineProvider);
    final explorationEngine = ref.read(explorationEngineProvider);
    final craftingEngine = ref.read(craftingEngineProvider);
    final isRevealed = revealedKeys.contains(tile.key);
    final poi = _firstVisiblePoiAtTile(
      tileKey: tile.key,
      session: session,
      revealedKeys: revealedKeys,
      questEngine: questEngine,
      explorationEngine: explorationEngine,
    );
    return TileInspectCard(
      tile: tile,
      catalog: session.catalog,
      player: session.player,
      questEngine: questEngine,
      craftingEngine: craftingEngine,
      explorationEngine: explorationEngine,
      isRevealed: isRevealed,
      isMoving: _isWalking,
      poi: poi,
      plan: _previewPlan,
      onConfirmMove: () => _executePlannedMove(session),
      onCancel: () {
        setState(() {
          _selectedCoord = null;
          _previewPlan = null;
          _pendingPoiOnArrival = null;
        });
      },
      onOpenPoiNow: poi == null
          ? null
          : () {
              unawaited(
                showPoiInteractionSheet(
                  context: context,
                  poi: poi,
                  catalog: session.catalog,
                ),
              );
            },
    );
  }

  MapPoi? _firstVisiblePoiAtTile({
    required String tileKey,
    required GameSessionState session,
    required Set<String> revealedKeys,
    required QuestEngine questEngine,
    required ExplorationEngine explorationEngine,
  }) {
    if (!revealedKeys.contains(tileKey)) {
      return null;
    }
    final pois = session.catalog.worldMap.poisByTileKey[tileKey];
    if (pois == null || pois.isEmpty) {
      return null;
    }
    for (final poi in pois) {
      if (poi.type == MapPoiType.npc) {
        final npc = session.catalog.npcsById[poi.targetId];
        if (npc == null ||
            !questEngine.isNpcVisible(state: session.player, npc: npc)) {
          continue;
        }
      }
      if (poi.type == MapPoiType.hiddenSite) {
        final node = session.catalog.nodesById[poi.zoneId];
        if (node == null) {
          continue;
        }
        final visible = explorationEngine.visibleHiddenEvents(
          state: session.player,
          node: node,
        );
        if (!visible.any((SecretEventDefinition e) => e.eventId == poi.targetId)) {
          continue;
        }
      }
      return poi;
    }
    return null;
  }

  void _applyFocusTargetIfNeeded(GameSessionState session) {
    final target = session.mapFocusTarget;
    if (target == null || target.sequence <= _lastFocusSequence) {
      return;
    }
    _lastFocusSequence = target.sequence;

    final worldMap = session.catalog.worldMap;
    final HexCoord? focusCoord =
        target.coord ?? worldMap.zonesById[target.zoneId]?.labelCoord;
    if (focusCoord == null) {
      return;
    }

    final point = HexLayout.hexToPixel(focusCoord, origin: _origin);
    final desiredScale = target.forceOverview
        ? WorldMapScreen.overviewZoomScale
        : WorldMapScreen.detailZoomScale;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isOverview = target.forceOverview;
      });
      _animateCameraTo(point, desiredScale);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(gameSessionControllerProvider);
    final theme = Theme.of(context);

    return sessionAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (Object error, StackTrace stackTrace) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: InkCard(
            title: GameMessages.sessionLoadError,
            borderColor: AppColors.cinnabarAccent,
            child: Text(error.toString(), style: theme.textTheme.bodySmall),
          ),
        ),
      ),
      data: (GameSessionState session) {
        final worldMap = session.catalog.worldMap;
        final player = session.player;
        final progression = session.catalog.statsProgression;
        final nextLevel = progression.nextLevelAfter(player.lv);

        _worldBounds = HexLayout.computeWorldBounds(worldMap);
        _origin = Offset(-_worldBounds.left, -_worldBounds.top);

        final revealedKeys = _walkVisualRevealed ?? Set<String>.from(player.revealedTiles);
        final shroudedKeys = HexGridUtils.computeShroudedKeys(
          revealedKeys: revealedKeys,
          worldMap: worldMap,
          storyFlags: player.storyFlags,
        );

        final heroWorldPos = _animatedHeroOffset ??
            HexLayout.hexToPixel(player.playerHex, origin: _origin);

        final effectivePreviewPath = _isWalking
            ? _walkRemainingSteps
            : (_previewPlan?.steps ?? const <HexCoord>[]);
        final previewCost = (_isWalking || _previewPlan == null || !_previewPlan!.reachable)
            ? null
            : _previewPlan!.totalStepCost;
        final canAffordPreview = _previewPlan == null ||
            !_previewPlan!.reachable ||
            player.stepBank >= _previewPlan!.totalStepCost;
        final isSelectedBlocked = _previewPlan != null && !_previewPlan!.reachable;

        final activeMainQuest = session.catalog.quests
            .where(
              (QuestDefinition q) =>
                  q.type == QuestType.main &&
                  player.activeQuests.containsKey(q.questId),
            )
            .firstOrNull;

        final zoneName = worldMap.zonesById[player.currentNodeId]?.name ??
            session.catalog.nodesById[player.currentNodeId]?.name ??
            player.currentNodeId;

        _applyFocusTargetIfNeeded(session);

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
            if (!_didCenterInitial &&
                constraints.maxWidth > 0 &&
                constraints.maxHeight > 0) {
              _didCenterInitial = true;
              _jumpCameraTo(heroWorldPos, WorldMapScreen.detailZoomScale);
            }

            return ColoredBox(
              color: AppColors.inkBackground,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  GestureDetector(
                    key: const Key('world_map_tap_surface'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (TapUpDetails details) =>
                        _handleMapTap(details, session),
                    child: InteractiveViewer(
                      key: const Key('world_map_interactive_viewer'),
                      transformationController: _transformController,
                      constrained: false,
                      boundaryMargin: const EdgeInsets.all(240),
                      minScale: 0.32,
                      maxScale: 1.85,
                      child: SizedBox(
                        width: _worldBounds.width,
                        height: _worldBounds.height,
                        child: Stack(
                          children: <Widget>[
                            CustomPaint(
                              size: Size(
                                _worldBounds.width,
                                _worldBounds.height,
                              ),
                              painter: HexWorldPainter(
                                worldMap: worldMap,
                                origin: _origin,
                                catalog: session.catalog,
                                player: player,
                                atlas: _atlas,
                                revealedKeys: revealedKeys,
                                shroudedKeys: shroudedKeys,
                                isOverview: _isOverview,
                                questEngine: ref.read(questEngineProvider),
                                explorationEngine:
                                    ref.read(explorationEngineProvider),
                                previewPath: effectivePreviewPath,
                                selectedCoord: _selectedCoord,
                                playerRenderPosition: heroWorldPos,
                                pulseValue: _pulseValue,
                                previewStepCost: previewCost,
                                canAffordPreview: canAffordPreview,
                                isSelectedBlocked: isSelectedBlocked,
                                focusTarget: session.mapFocusTarget,
                              ),
                            ),
                            if (!_isOverview && worldMap.tiles.isNotEmpty)
                              Positioned(
                                left: heroWorldPos.dx -
                                    HeroMapWalker.widgetWidth / 2.0,
                                top: heroWorldPos.dy -
                                    HeroMapWalker.widgetHeight +
                                    10.0,
                                child: IgnorePointer(
                                  child: HeroMapWalker(
                                    key: const Key('world_map_hero_avatar'),
                                    gender: player.gender,
                                    weaponItemId:
                                        player.equippedItems[EquipSlot.weapon],
                                    armorItemId:
                                        player.equippedItems[EquipSlot.armor],
                                    isWalking: _isWalking,
                                    facingLeft: _walkFacingLeft,
                                    hopOffset: _walkHopOffset,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Subtle dark-ink tabletop vignette framing the hex world without blocking taps
                  IgnorePointer(
                    child: DecoratedBox(
                      key: const Key('world_map_vignette'),
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.92,
                          colors: <Color>[
                            Colors.transparent,
                            AppColors.inkBackground.withValues(alpha: 0.0),
                            AppColors.inkBackground.withValues(alpha: 0.42),
                          ],
                          stops: const <double>[0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                  WorldMapHud(
                    zoneName: zoneName,
                    player: player,
                    derivedStats: session.derivedStats,
                    nextLevelRequiredExp: nextLevel?.requiredExp ?? 0,
                    isOverview: _isOverview,
                    isSyncing: _isSyncing,
                    isMoving: _isWalking,
                    activeMainQuestTitle: activeMainQuest?.title,
                    previewPlan: _previewPlan,
                    inspectCard: (!_isOverview && _selectedCoord != null)
                        ? _buildInspectCard(session, revealedKeys)
                        : null,
                    onToggleOverview: () => _handleToggleOverview(session),
                    onRecenter: () => _handleRecenter(session),
                    onSyncSteps: _handleSyncSteps,
                    onDebugAddSteps: _handleDebugAdd1k,
                    onConfirmMove: () => _executePlannedMove(session),
                    onCancelMove: () {
                      setState(() {
                        _selectedCoord = null;
                        _previewPlan = null;
                        _pendingPoiOnArrival = null;
                      });
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
