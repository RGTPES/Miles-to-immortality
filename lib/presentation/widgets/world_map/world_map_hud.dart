import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/carved_bronze_frame.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hero_map_token.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/tile_inspect_card.dart';

/// Hybrid B+C floating HUD overlay for `WorldMapScreen`:
/// - Map-first slim top zone pill + unified single-bar bottom resource dock (Option B)
/// - Carved bronze corner brackets & circular compass-medallion map controls (Option C)
/// Safe for both `360×800` portrait and `800×360` landscape viewports.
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

  static const Color _goldHighlight = Color(0xFFE9C46A);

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

    final headerText = isOverview
        ? GameMessages.worldMapOverviewHeader(player.lv)
        : GameMessages.worldMapZoneHeader(zoneName, player.lv);
    final subtitleText =
        isOverview ? GameMessages.worldMapOverviewSubtitle : activeMainQuestTitle;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints outer) {
        final isLandscapeCompact = outer.maxHeight < 460;
        final compact = outer.maxWidth < 430;
        final showSubtitle =
            subtitleText != null && subtitleText.isNotEmpty && !isLandscapeCompact;

        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Top bar: slim carved bronze zone pill (left) + circular compass controls (right)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Flexible(
                    child: CarvedBronzeFrame(
                      borderRadius: 10,
                      cornerLength: 5.5,
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 10 : 12,
                        vertical: isLandscapeCompact ? 5 : 6,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: compact ? 225 : 265,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isOverview
                                    ? _goldHighlight
                                    : (activeMainQuestTitle != null
                                        ? AppColors.cinnabarAccent
                                        : _goldHighlight),
                                boxShadow: const <BoxShadow>[
                                  BoxShadow(
                                    color: Color(0x66E9C46A),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    headerText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: AppColors.parchmentText,
                                      fontWeight: FontWeight.w700,
                                      fontSize: compact ? 12 : 13,
                                    ),
                                  ),
                                  if (showSubtitle)
                                    Text(
                                      subtitleText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: AppColors.bronzeBorder,
                                        fontSize: 10,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _CompassMedallionButton(
                        key: const Key('world_map_recenter_button'),
                        icon: Icons.my_location,
                        tooltip: GameMessages.worldMapRecenterButton,
                        size: isLandscapeCompact ? 36 : 40,
                        onPressed: onRecenter,
                      ),
                      const SizedBox(height: 6),
                      _CompassMedallionButton(
                        key: const Key('world_map_overview_toggle_button'),
                        icon: isOverview
                            ? Icons.zoom_in_map
                            : Icons.map_outlined,
                        tooltip: isOverview
                            ? GameMessages.worldMapDetailButton
                            : GameMessages.worldMapOverviewButton,
                        size: isLandscapeCompact ? 36 : 40,
                        highlight: isOverview,
                        onPressed: onToggleOverview,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Bottom cluster: contextual TileInspectCard + unified single-bar resource dock
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (inspectCard != null) ...<Widget>[
                    inspectCard!,
                    const SizedBox(height: 6),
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
                    const SizedBox(height: 6),
                  ],

                  // Unified single-bar bottom resource dock (Option B layout + Option C carved bronze frame)
                  CarvedBronzeFrame(
                    borderRadius: 11,
                    cornerLength: 6.0,
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 7 : 10,
                      vertical: compact ? 5 : 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        HeroMapToken(
                          gender: player.gender,
                          weaponItemId:
                              player.equippedItems[EquipSlot.weapon],
                          armorItemId: player.equippedItems[EquipSlot.armor],
                          diameter: compact ? 36 : 42,
                          showShadow: false,
                        ),
                        SizedBox(width: compact ? 6 : 8),
                        // HP & EXP micro-gauges
                        Expanded(
                          flex: compact ? 5 : 6,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              _CompactGaugeRow(
                                label: GameMessages.worldMapHpCompactLabel,
                                valueText:
                                    '${player.currentHp}/${derivedStats.maxHp}',
                                ratio: hpRatio,
                                color: AppColors.cinnabarAccent,
                                compact: compact,
                              ),
                              const SizedBox(height: 4),
                              _CompactGaugeRow(
                                label: GameMessages.worldMapExpCompactLabel,
                                valueText: nextLevelRequiredExp > 0
                                    ? '${player.currentExp}/$nextLevelRequiredExp'
                                    : '${player.currentExp}',
                                ratio: expRatio,
                                color: AppColors.jadeAccent,
                                compact: compact,
                              ),
                            ],
                          ),
                        ),
                        _VerticalBronzeDivider(height: compact ? 28 : 32),
                        // Step bank counter
                        Expanded(
                          flex: compact ? 3 : 3,
                          child: _CounterColumn(
                            valueText: '${player.stepBank}',
                            label: GameMessages.worldMapStepBankShortLabel,
                            ratio: stepRatio,
                            valueColor: AppColors.parchmentText,
                            accentColor: AppColors.bronzeBorder,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Action points counter
                        Expanded(
                          flex: 2,
                          child: _CounterColumn(
                            valueText: '${player.currentAp}',
                            label: GameMessages.worldMapApCompactLabel,
                            ratio: apRatio,
                            valueColor: AppColors.jadeAccent,
                            accentColor: AppColors.jadeAccent,
                          ),
                        ),
                        SizedBox(width: compact ? 5 : 7),
                        // Compact Sync icon button
                        Tooltip(
                          message: GameMessages.worldMapSyncShortButton,
                          child: Material(
                            color: AppColors.inkBackground,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: const BorderSide(
                                color: AppColors.bronzeBorder,
                                width: 1.1,
                              ),
                            ),
                            child: InkWell(
                              key: const Key('world_map_sync_button'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: isSyncing ? null : onSyncSteps,
                              child: SizedBox(
                                width: compact ? 32 : 34,
                                height: compact ? 32 : 34,
                                child: isSyncing
                                    ? const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.sync,
                                        size: compact ? 17 : 18,
                                        color: AppColors.parchmentText,
                                      ),
                              ),
                            ),
                          ),
                        ),
                        if (kDebugMode) ...<Widget>[
                          const SizedBox(width: 4),
                          SizedBox(
                            height: compact ? 30 : 32,
                            child: ElevatedButton(
                              key: const Key('world_map_debug_add_1k_button'),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 30),
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 5 : 7,
                                ),
                                backgroundColor: AppColors.bronzeBorder,
                                foregroundColor: AppColors.inkBackground,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                              onPressed: onDebugAddSteps,
                              child: Text(
                                GameMessages.worldMapDebugAdd1kButton,
                                style: TextStyle(
                                  fontSize: compact ? 9.5 : 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CompassMedallionButton extends StatelessWidget {
  const _CompassMedallionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 40.0,
    this.highlight = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;
  final bool highlight;

  static const Color _goldHighlight = Color(0xFFE9C46A);

  @override
  Widget build(BuildContext context) {
    final rimColor = highlight ? AppColors.jadeAccent : AppColors.bronzeBorder;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(2.0),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  highlight ? AppColors.jadeAccent : _goldHighlight,
                  rimColor,
                  const Color(0xFF5D4B30),
                ],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.inkBackground.withValues(alpha: 0.7),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.woodCard.withValues(alpha: 0.96),
              ),
              child: Icon(
                icon,
                size: size * 0.48,
                color: highlight ? AppColors.jadeAccent : AppColors.parchmentText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VerticalBronzeDivider extends StatelessWidget {
  const _VerticalBronzeDivider({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        width: 1,
        height: height,
        color: AppColors.bronzeBorder.withValues(alpha: 0.45),
      ),
    );
  }
}

class _CompactGaugeRow extends StatelessWidget {
  const _CompactGaugeRow({
    required this.label,
    required this.valueText,
    required this.ratio,
    required this.color,
    required this.compact,
  });

  final String label;
  final String valueText;
  final double ratio;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 8.5 : 9.5,
                color: color,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  valueText,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: compact ? 9.5 : 10.5,
                    color: AppColors.parchmentText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 1.5),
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

class _CounterColumn extends StatelessWidget {
  const _CounterColumn({
    required this.valueText,
    required this.label,
    required this.ratio,
    required this.valueColor,
    required this.accentColor,
  });

  final String valueText;
  final String label;
  final double ratio;
  final Color valueColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            valueText,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12.5,
              color: valueColor,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9,
            color: accentColor,
            fontWeight: FontWeight.w600,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 2.5),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 2.5,
            backgroundColor: AppColors.inkBackground,
            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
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
    return CarvedBronzeFrame(
      borderRadius: 10,
      borderColor: canAfford ? AppColors.jadeAccent : AppColors.cinnabarAccent,
      cornerLength: 5.5,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
                color: canAfford
                    ? AppColors.parchmentText
                    : AppColors.cinnabarAccent,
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
