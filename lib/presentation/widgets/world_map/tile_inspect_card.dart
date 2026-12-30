import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/carved_bronze_frame.dart';

/// Rich Hybrid B+C inspection panel shown when tapping any hex tile (near or far) on `WorldMapScreen`.
class TileInspectCard extends StatelessWidget {
  const TileInspectCard({
    super.key,
    required this.tile,
    required this.catalog,
    required this.player,
    required this.questEngine,
    required this.craftingEngine,
    required this.explorationEngine,
    required this.isRevealed,
    required this.isMoving,
    this.poi,
    this.plan,
    this.onConfirmMove,
    this.onCancel,
    this.onOpenPoiNow,
  });

  final HexTile tile;
  final GameCatalog catalog;
  final PlayerState player;
  final QuestEngine questEngine;
  final CraftingEngine craftingEngine;
  final ExplorationEngine explorationEngine;
  final bool isRevealed;
  final bool isMoving;
  final MapPoi? poi;
  final HexPathPlan? plan;
  final VoidCallback? onConfirmMove;
  final VoidCallback? onCancel;
  final VoidCallback? onOpenPoiNow;

  Widget _enemySprite(String enemyId, {double size = 34}) {
    return Container(
      width: size + 4,
      height: size + 4,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.inkBackground,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: AppColors.bronzeBorder.withValues(alpha: 0.78),
        ),
      ),
      child: Image.asset(
        EnemyAppearance.assetFor(enemyId),
        width: size,
        height: size,
        filterQuality: FilterQuality.none,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Icon(
          Icons.sports_kabaddi,
          size: 18,
          color: AppColors.cinnabarAccent,
        ),
      ),
    );
  }

  Widget _buildRouteSeal({
    required bool canReach,
    required bool canAfford,
    required bool isDangerTile,
  }) {
    if (!canReach || plan == null) {
      return const SizedBox.shrink();
    }
    final useCinnabar = !canAfford || isDangerTile;
    return StatusPill(
      label: GameMessages.tileInspectRouteSeal(
        plan!.steps.length,
        plan!.totalStepCost,
      ),
      color: useCinnabar ? AppColors.cinnabarAccent : AppColors.bronzeBorder,
      filled: useCinnabar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zoneName =
        catalog.worldMap.zonesById[tile.zoneId]?.name ?? tile.zoneId;
    final terrainName = GameMessages.terrainDisplayName(tile.terrain);
    final isLockedGate = HexGridUtils.isGateLocked(tile, player.storyFlags);
    final canReach = plan != null && plan!.reachable && plan!.steps.isNotEmpty;
    final canAfford = canReach && player.stepBank >= plan!.totalStepCost;
    final isSameTile = tile.coord == player.playerHex;
    final isStandingOnPoi = poi != null &&
        explorationEngine.isWithinInteractionRange(
          state: player,
          poi: poi!,
          worldMap: catalog.worldMap,
        );
    final isEnemyTile = isRevealed && poi?.type == MapPoiType.enemy;

    final Color borderColor = isLockedGate
        ? AppColors.cinnabarAccent
        : (canReach && !canAfford
            ? AppColors.cinnabarAccent
            : (isStandingOnPoi ? AppColors.jadeAccent : AppColors.bronzeBorder));

    final routeSeal = _buildRouteSeal(
      canReach: canReach,
      canAfford: canAfford,
      isDangerTile: isEnemyTile,
    );

    return CarvedBronzeFrame(
      key: const Key('tile_inspect_card'),
      borderRadius: 12,
      borderColor: borderColor,
      cornerLength: 6.5,
      backgroundAlpha: 0.96,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeaderAndDetails(
            theme: theme,
            zoneName: zoneName,
            terrainName: terrainName,
            isLockedGate: isLockedGate,
            isSameTile: isSameTile,
            routeSeal: routeSeal,
          ),
          if (plan != null && !plan!.reachable) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              plan!.blockedReason ?? GameMessages.tileInspectRouteBlocked,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.cinnabarAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else if (canReach && !canAfford) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              GameMessages.worldMapMovePreviewLabel(
                plan!.steps.length,
                plan!.totalStepCost,
                false,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.cinnabarAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 7),
          Row(
            children: <Widget>[
              OutlinedButton(
                key: const Key('world_map_cancel_move_button'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: const BorderSide(color: AppColors.bronzeBorder),
                ),
                onPressed: isMoving ? null : onCancel,
                child: const Text(GameMessages.worldMapCancelPath),
              ),
              if (isStandingOnPoi && onOpenPoiNow != null) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('tile_inspect_open_poi_button'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: isMoving ? null : onOpenPoiNow,
                    child: const Text(GameMessages.tileInspectOpenNowButton),
                  ),
                ),
              ] else if (canReach) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('world_map_confirm_move_button'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: canAfford && !isMoving ? onConfirmMove : null,
                    child: Text(
                      GameMessages.worldMapConfirmMoveButton(
                        plan!.totalStepCost,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderAndDetails({
    required ThemeData theme,
    required String zoneName,
    required String terrainName,
    required bool isLockedGate,
    required bool isSameTile,
    required Widget routeSeal,
  }) {
    final activePoi = isRevealed ? poi : null;
    if (activePoi == null) {
      final statusLine = isSameTile
          ? GameMessages.tileInspectCurrentPos
          : (isLockedGate
              ? GameMessages.tileInspectGateLocked
              : (!tile.walkable
                  ? GameMessages.tileInspectBlockedTerrain
                  : (isRevealed
                      ? GameMessages.tileInspectEmptyRevealed
                      : GameMessages.tileInspectEmptyUnrevealed)));
      final stepCostTag = tile.walkable && !isLockedGate
          ? GameMessages.tileInspectStepCostTag(
              isRevealed
                  ? HexPathfinder.revealedStepCost
                  : HexPathfinder.unrevealedStepCost,
            )
          : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  terrainName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.parchmentText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (routeSeal is! SizedBox) ...<Widget>[
                const SizedBox(width: 6),
                routeSeal,
              ] else if (stepCostTag != null) ...<Widget>[
                const SizedBox(width: 6),
                StatusPill(
                  label: stepCostTag,
                  color: isRevealed
                      ? AppColors.jadeAccent
                      : AppColors.bronzeBorder,
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '$zoneName • $statusLine',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isLockedGate
                  ? AppColors.cinnabarAccent
                  : AppColors.bronzeBorder,
            ),
          ),
        ],
      );
    }

    switch (activePoi.type) {
      case MapPoiType.npc:
        final npc = catalog.npcsById[activePoi.targetId];
        final npcName = npc?.name ?? activePoi.targetId;
        final hasReady = npc != null &&
            catalog.quests.any(
              (QuestDefinition q) =>
                  q.giverNpcId == npc.npcId &&
                  questEngine.canCompleteQuest(state: player, quest: q),
            );
        final hasAvailable = npc != null &&
            catalog.quests.any(
              (QuestDefinition q) =>
                  q.giverNpcId == npc.npcId &&
                  questEngine.canAcceptQuest(state: player, quest: q),
            );
        final statusText = hasReady
            ? GameMessages.tileInspectNpcReady
            : (hasAvailable
                ? GameMessages.tileInspectNpcAvailable
                : GameMessages.tileInspectNpcTalk);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.person_pin,
                  size: 18,
                  color: AppColors.bronzeBorder,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    npcName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppColors.parchmentText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (routeSeal is! SizedBox) ...<Widget>[
                  const SizedBox(width: 4),
                  routeSeal,
                ],
              ],
            ),
            const SizedBox(height: 3),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  '$zoneName • $terrainName',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.bronzeBorder,
                  ),
                ),
                StatusPill(
                  label: statusText,
                  color: (hasReady || hasAvailable)
                      ? AppColors.jadeAccent
                      : AppColors.bronzeBorder,
                  filled: hasReady,
                ),
              ],
            ),
          ],
        );

      case MapPoiType.enemy:
        final enemy = catalog.enemiesById[activePoi.targetId];
        if (enemy == null) {
          return Text(terrainName, style: theme.textTheme.titleSmall);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _enemySprite(enemy.enemyId, size: 42),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          enemy.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.parchmentText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (enemy.isBoss) ...<Widget>[
                        const SizedBox(width: 4),
                        const StatusPill(
                          label: GameMessages.bossBadge,
                          color: AppColors.cinnabarAccent,
                          filled: true,
                        ),
                      ],
                      if (routeSeal is! SizedBox) ...<Widget>[
                        const SizedBox(width: 4),
                        routeSeal,
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${GameMessages.enemyLevelBadge(enemy.lv)} • ${GameMessages.enemyStatsLine(enemy.stats.maxHp, enemy.stats.atk, enemy.stats.def, enemy.stats.spd)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.parchmentText.withValues(alpha: 0.88),
                    ),
                  ),
                  const SizedBox(height: 3),
                  StatusPill(
                    label: GameMessages.enemyRewardsLine(
                      enemy.silverReward,
                      enemy.expReward,
                    ),
                    color: AppColors.jadeAccent,
                  ),
                ],
              ),
            ),
          ],
        );

      case MapPoiType.station:
        final station = CraftStation.fromJson(activePoi.targetId);
        final stationName = station == CraftStation.tiemRen
            ? GameMessages.stationTiemRen
            : GameMessages.stationYQuan;
        final node = catalog.nodesById[activePoi.zoneId];
        final recipes = node == null
            ? const <RecipeDefinition>[]
            : craftingEngine.availableRecipesForNode(
                node: node,
                station: station,
                allRecipes: catalog.recipes,
              );
        final craftableCount = recipes
            .where((RecipeDefinition r) => craftingEngine.canCraft(
                  state: player,
                  recipe: r,
                ))
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  station == CraftStation.tiemRen
                      ? Icons.hardware
                      : Icons.local_pharmacy_outlined,
                  size: 18,
                  color: AppColors.jadeAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    stationName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppColors.parchmentText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const StatusPill(
                  label: GameMessages.tileInspectStationCraftZeroAp,
                  color: AppColors.jadeAccent,
                  filled: true,
                ),
                if (routeSeal is! SizedBox) ...<Widget>[
                  const SizedBox(width: 4),
                  routeSeal,
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$zoneName • ${GameMessages.craftMaxTierBadge(node?.maxCraftTier ?? 0)} • ${GameMessages.tileInspectCraftableSummary(craftableCount, recipes.length)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.bronzeBorder,
              ),
            ),
          ],
        );

      case MapPoiType.gather:
        final node = catalog.nodesById[activePoi.zoneId];
        GatherActivity? activity;
        if (node != null) {
          for (final a in node.gatherActivities) {
            if (a.activityId == activePoi.targetId) {
              activity = a;
              break;
            }
          }
        }
        final primaryItemId =
            activity != null && activity.lootTable.isNotEmpty
                ? activity.lootTable.first.itemId
                : null;
        final remaining = activity == null
            ? 0
            : explorationEngine.remainingGatherCharges(
                state: player,
                activity: activity,
              );
        final maxCharges = activity?.maxCharges ?? 3;
        final skillType =
            activity?.effectiveSkillType ?? GatherSkillType.herbalism;
        final skillName = GameMessages.gatherSkillName(skillType);
        final playerSkillLv = player.gatherSkillLevel(skillType);
        final reqSkillLv = activity?.requiredSkillLv ?? 1;
        final meetsSkill = playerSkillLv >= reqSkillLv;
        final drops = activity == null
            ? ''
            : activity.lootTable
                .map(
                  (LootDropEntry e) =>
                      catalog.itemsById[e.itemId]?.name ?? e.itemId,
                )
                .toSet()
                .join(', ');
        final isFishingSpot = ExplorationEngine.requiresAdjacentInteraction(
          poi: activePoi,
          worldMap: catalog.worldMap,
        );
        final isInFishingRange = isFishingSpot &&
            explorationEngine.isWithinInteractionRange(
              state: player,
              poi: activePoi,
              worldMap: catalog.worldMap,
            );
        final shoreHint = (isFishingSpot && !isInFishingRange)
            ? ' • ${GameMessages.tileInspectFishingShoreHint}'
            : '';
        return Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: AppColors.inkBackground,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: remaining > 0
                      ? AppColors.bronzeBorder.withValues(alpha: 0.78)
                      : AppColors.cinnabarAccent.withValues(alpha: 0.78),
                ),
              ),
              child: Opacity(
                opacity: remaining > 0 ? 1.0 : 0.45,
                child: Image.asset(
                  ResourceAppearance.assetFor(primaryItemId ?? ''),
                  width: 32,
                  height: 32,
                  filterQuality: FilterQuality.none,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.spa_outlined,
                    size: 18,
                    color: AppColors.jadeAccent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          activity?.name ?? GameMessages.tileInspectGatherHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.parchmentText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      StatusPill(
                        label: remaining > 0
                            ? GameMessages.gatherChargesLabel(
                                remaining,
                                maxCharges,
                              )
                            : GameMessages.gatherDepletedLabel,
                        color: remaining > 0
                            ? AppColors.jadeAccent
                            : AppColors.cinnabarAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${GameMessages.gatherSkillRequiredLabel(skillName, reqSkillLv, playerSkillLv)}${drops.isNotEmpty ? ' • $drops' : ''}$shoreHint',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: meetsSkill
                                ? AppColors.bronzeBorder
                                : AppColors.cinnabarAccent,
                          ),
                        ),
                      ),
                      if (routeSeal is! SizedBox) ...<Widget>[
                        const SizedBox(width: 4),
                        routeSeal,
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        );

      case MapPoiType.rest:
        final zone = catalog.worldMap.zonesById[activePoi.zoneId];
        final restName = (zone != null && zone.restName.isNotEmpty)
            ? zone.restName
            : GameMessages.restHouseDefaultTitle;
        final restCost = zone?.restCost ?? 10;
        return Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: AppColors.inkBackground,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.bronzeBorder.withValues(alpha: 0.78),
                ),
              ),
              child: Image.asset(
                'assets/images/world/poi_rest_house.png',
                width: 36,
                height: 36,
                filterQuality: FilterQuality.none,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.home_outlined,
                  size: 20,
                  color: AppColors.bronzeBorder,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          restName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.parchmentText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const StatusPill(
                        label: GameMessages.restHouseZeroApBadge,
                        color: AppColors.jadeAccent,
                        filled: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '$zoneName • ${GameMessages.tileInspectRestCostSummary(restCost)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.bronzeBorder,
                          ),
                        ),
                      ),
                      if (routeSeal is! SizedBox) ...<Widget>[
                        const SizedBox(width: 4),
                        routeSeal,
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        );

      case MapPoiType.hiddenSite:
        final node = catalog.nodesById[activePoi.zoneId];
        SecretEventDefinition? event;
        if (node != null) {
          for (final ev in explorationEngine.visibleHiddenEvents(
            state: player,
            node: node,
          )) {
            if (ev.eventId == activePoi.targetId) {
              event = ev;
              break;
            }
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.auto_awesome,
                  size: 18,
                  color: AppColors.jadeAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    event?.title ?? GameMessages.tileInspectHiddenSiteTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppColors.parchmentText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (event != null)
                  StatusPill(
                    label: GameMessages.secretEventCostBadge(event.apCost),
                    color: AppColors.jadeAccent,
                  ),
                if (routeSeal is! SizedBox) ...<Widget>[
                  const SizedBox(width: 4),
                  routeSeal,
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              event?.description ?? GameMessages.tileInspectHiddenSiteHint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.bronzeBorder,
              ),
            ),
          ],
        );
    }
  }
}
