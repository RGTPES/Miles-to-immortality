import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_pixel_avatar.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/tile_inspect_card.dart';

/// Floating HUD overlay for `WorldMapScreen`, safe for both `360×800` portrait and `800×360` landscape.
class WorldMapHud extends StatelessWidget {
  const WorldMapHud({
    super.key,
    required this.zoneName,
    required this.player,
    required this.derivedStats,
    required this.nextLevelRequiredExp,
    required this.isOverview,
    required this.onToggleOverview,
    required this.onRecenter,
    required this.onSyncSteps,
    required this.onDebugAddSteps,
    required this.isSyncing,
    this.activeMainQuestTitle,
    this.previewPlan,
    this.inspectCard,
    this.isMoving = false,
    this.onConfirmMove,
    this.onCancelMove,
  });

  final String zoneName;
  final PlayerState player;
  final DerivedStats derivedStats;
  final int nextLevelRequiredExp;
  final bool isOverview;
  final bool isSyncing;
  final bool isMoving;
  final String? activeMainQuestTitle;
  final HexPathPlan? previewPlan;
  final TileInspectCard? inspectCard;
  final VoidCallback onToggleOverview;
  final VoidCallback onRecenter;
  final VoidCallback onSyncSteps;
  final VoidCallback onDebugAddSteps;
  final VoidCallback? onConfirmMove;
  final VoidCallback? onCancelMove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hpRatio = derivedStats.maxHp > 0
        ? (player.currentHp / derivedStats.maxHp).clamp(0.0, 1.0)
        : 0.0;
    final expRatio = nextLevelRequiredExp > 0
        ? (player.currentExp / nextLevelRequiredExp).clamp(0.0, 1.0)
        : 1.0;
    final stepRatio =
        (player.stepBank / HealthStepCalculator.maxStepBank).clamp(0.0, 1.0);
    final apRatio =
        (player.currentAp / HealthStepCalculator.maxApCapacity).clamp(0.0, 1.0);

    return IgnorePointer(
      ignoring: false,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Top-left zone header chip
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Align(
              alignment: Alignment.topLeft,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 260),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.woodCard.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.bronzeBorder, width: 1.2),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      GameMessages.worldMapZoneHeader(zoneName, player.lv),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.parchmentText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (activeMainQuestTitle != null)
                      Text(
                        activeMainQuestTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.bronzeBorder,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom controls cluster
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Rich tile/POI inspection card (shown when tapping any tile, near or far)
                if (inspectCard != null) ...<Widget>[
                  inspectCard!,
                  const SizedBox(height: 8),
                ] else if (previewPlan != null &&
                    previewPlan!.reachable &&
                    previewPlan!.steps.isNotEmpty) ...<Widget>[
                  _MoveConfirmBar(
                    plan: previewPlan!,
                    canAfford: player.stepBank >= previewPlan!.totalStepCost,
                    isMoving: isMoving,
                    onConfirm: onConfirmMove,
                    onCancel: onCancelMove,
                  ),
                  const SizedBox(height: 8),
                ],

                // Quick map action buttons aligned above bottom-right card
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    _MapIconActionButton(
                      key: const Key('world_map_recenter_button'),
                      icon: Icons.my_location,
                      tooltip: GameMessages.worldMapRecenterButton,
                      onPressed: onRecenter,
                    ),
                    const SizedBox(width: 8),
                    _MapIconActionButton(
                      key: const Key('world_map_overview_toggle_button'),
                      icon: isOverview ? Icons.zoom_in_map : Icons.map_outlined,
                      tooltip: isOverview
                          ? GameMessages.worldMapDetailButton
                          : GameMessages.worldMapOverviewButton,
                      onPressed: onToggleOverview,
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Two floating bottom HUD cards (Avatar/HP/EXP + Steps/AP/Sync)
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final compact = constraints.maxWidth < 430;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          flex: compact ? 11 : 10,
                          child: _HudBox(
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: compact ? 42 : 48,
                                  height: compact ? 48 : 54,
                                  decoration: BoxDecoration(
                                    color: AppColors.inkBackground,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.bronzeBorder,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: HeroPixelAvatar(
                                    weaponItemId:
                                        player.equippedItems[EquipSlot.weapon],
                                    armorItemId:
                                        player.equippedItems[EquipSlot.armor],
                                    width: compact ? 42 : 48,
                                    height: compact ? 48 : 54,
                                    animate: false,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      _MiniGauge(
                                        label:
                                            '${player.currentHp}/${derivedStats.maxHp}',
                                        value: hpRatio,
                                        color: AppColors.cinnabarAccent,
                                      ),
                                      const SizedBox(height: 5),
                                      _MiniGauge(
                                        label: nextLevelRequiredExp > 0
                                            ? '${player.currentExp}/$nextLevelRequiredExp'
                                            : '${player.currentExp}',
                                        value: expRatio,
                                        color: AppColors.jadeAccent,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: compact ? 13 : 12,
                          child: _HudBox(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _LabeledGauge(
                                  title: GameMessages.worldMapStepBankShortLabel,
                                  valueText:
                                      '${player.stepBank}/${HealthStepCalculator.maxStepBank}',
                                  ratio: stepRatio,
                                  color: AppColors.bronzeBorder,
                                ),
                                const SizedBox(height: 4),
                                _LabeledGauge(
                                  title: GameMessages.worldMapApShortLabel,
                                  valueText:
                                      '${player.currentAp}/${HealthStepCalculator.maxApCapacity}',
                                  ratio: apRatio,
                                  color: AppColors.jadeAccent,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: SizedBox(
                                        height: 28,
                                        child: OutlinedButton(
                                          key: const Key('world_map_sync_button'),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                            side: const BorderSide(
                                              color: AppColors.bronzeBorder,
                                            ),
                                          ),
                                          onPressed:
                                              isSyncing ? null : onSyncSteps,
                                          child: Text(
                                            GameMessages.worldMapSyncShortButton,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              color: AppColors.parchmentText,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (kDebugMode) ...<Widget>[
                                      const SizedBox(width: 6),
                                      SizedBox(
                                        height: 28,
                                        child: ElevatedButton(
                                          key: const Key(
                                            'world_map_debug_add_1k_button',
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            backgroundColor:
                                                AppColors.bronzeBorder,
                                            foregroundColor:
                                                AppColors.inkBackground,
                                          ),
                                          onPressed: onDebugAddSteps,
                                          child: const Text(
                                            GameMessages.worldMapDebugAdd1kButton,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HudBox extends StatelessWidget {
  const _HudBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.woodCard.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.bronzeBorder, width: 1.2),
      ),
      child: child,
    );
  }
}

class _MapIconActionButton extends StatelessWidget {
  const _MapIconActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.woodCard.withValues(alpha: 0.94),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.bronzeBorder, width: 1.2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 20, color: AppColors.parchmentText),
          ),
        ),
      ),
    );
  }
}

class _MiniGauge extends StatelessWidget {
  const _MiniGauge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.parchmentText,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 5,
            backgroundColor: AppColors.inkBackground,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _LabeledGauge extends StatelessWidget {
  const _LabeledGauge({
    required this.title,
    required this.valueText,
    required this.ratio,
    required this.color,
  });

  final String title;
  final String valueText;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.bronzeBorder,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              valueText,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.parchmentText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 4,
            backgroundColor: AppColors.inkBackground,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _MoveConfirmBar extends StatelessWidget {
  const _MoveConfirmBar({
    required this.plan,
    required this.canAfford,
    required this.isMoving,
    required this.onConfirm,
    required this.onCancel,
  });

  final HexPathPlan plan;
  final bool canAfford;
  final bool isMoving;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.woodCard.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: canAfford ? AppColors.jadeAccent : AppColors.cinnabarAccent,
          width: 1.4,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              GameMessages.worldMapMovePreviewLabel(
                plan.steps.length,
                plan.totalStepCost,
                canAfford,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    canAfford ? AppColors.parchmentText : AppColors.cinnabarAccent,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            key: const Key('world_map_cancel_move_button'),
            onPressed: isMoving ? null : onCancel,
            child: const Text(GameMessages.worldMapCancelPath),
          ),
          const SizedBox(width: 4),
          ElevatedButton(
            key: const Key('world_map_confirm_move_button'),
            onPressed: canAfford && !isMoving ? onConfirm : null,
            child: Text(
              GameMessages.worldMapConfirmMoveButton(plan.totalStepCost),
            ),
          ),
        ],
      ),
    );
  }
}
