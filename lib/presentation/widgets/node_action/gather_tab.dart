import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/encounter_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Sub-tab 2: Resource gathering activities at the current node (1 AP),
/// displaying skill level/EXP, remaining harvest charges (2–3x), respawn hint,
/// dedicated pixel sprites, and exact dropped items inline after each gather.
class GatherTab extends ConsumerStatefulWidget {
  const GatherTab({
    super.key,
    required this.node,
    this.activityIdFilter,
  });

  final NodeDefinition node;
  final String? activityIdFilter;

  @override
  ConsumerState<GatherTab> createState() => _GatherTabState();
}

class _GatherTabState extends ConsumerState<GatherTab> {
  String? _lastResultMessage;
  List<ItemQuantity> _lastDrops = const <ItemQuantity>[];
  int _observedSequence = -1;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final player = session.player;
    final itemsById = session.catalog.itemsById;
    final skillsConfig = session.catalog.statsProgression.gatherSkills;
    final explorationEngine = ref.read(explorationEngineProvider);
    final theme = Theme.of(context);

    final activities = widget.activityIdFilter == null
        ? widget.node.gatherActivities
        : widget.node.gatherActivities
            .where((GatherActivity a) => a.activityId == widget.activityIdFilter)
            .toList();

    if (activities.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          InkCard(child: Text(GameMessages.noGatherActivities)),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        for (var i = 0; i < activities.length; i++) ...<Widget>[
          Builder(
            builder: (BuildContext context) {
              final activity = activities[i];
              final skillType = activity.effectiveSkillType;
              final skillName = GameMessages.gatherSkillName(skillType);
              final playerSkillLv = player.gatherSkillLevel(skillType);
              final playerSkillExp = player.gatherSkillExpFor(skillType);
              final neededExp = skillsConfig.expNeededForNextLevel(playerSkillLv);
              final expRatio = neededExp <= 0
                  ? 1.0
                  : (playerSkillExp / neededExp).clamp(0.0, 1.0);
              final dropBonusPct =
                  ((playerSkillLv - 1) * skillsConfig.dropRateBonusPerLv * 100)
                      .round();
              final hasBonusQty = playerSkillLv >=
                  activity.requiredSkillLv + skillsConfig.bonusQtyLvAdvantage;

              final remaining = explorationEngine.remainingGatherCharges(
                state: player,
                activity: activity,
              );
              final respawnLeft =
                  player.gatherRemainingRespawnSteps(activity.activityId);
              final effectiveRespawn =
                  respawnLeft > 0 ? respawnLeft : skillsConfig.respawnSteps;
              final meetsSkill = playerSkillLv >= activity.requiredSkillLv;
              final canAffordAp = player.currentAp >= activity.apCost;
              final canGather = remaining > 0 && meetsSkill && canAffordAp;

              final primaryItemId = activity.lootTable.isNotEmpty
                  ? activity.lootTable.first.itemId
                  : '';
              final dropNames = activity.lootTable
                  .map(
                    (LootDropEntry e) =>
                        itemsById[e.itemId]?.name ?? e.itemId,
                  )
                  .toSet()
                  .join(', ');

              return InkCard(
                title: activity.name,
                trailing: StatusPill(
                  label: remaining > 0
                      ? GameMessages.gatherChargesLabel(
                          remaining,
                          activity.maxCharges,
                        )
                      : GameMessages.gatherDepletedLabel,
                  color: remaining > 0
                      ? AppColors.jadeAccent
                      : AppColors.cinnabarAccent,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Compact gather skill level + EXP header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            GameMessages.gatherSkillLevelBadge(
                              skillName,
                              playerSkillLv,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.bronzeBorder,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          neededExp > 0
                              ? GameMessages.gatherSkillExpProgress(
                                  playerSkillExp,
                                  neededExp,
                                )
                              : GameMessages.gatherSkillMaxLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.parchmentText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: expRatio,
                        minHeight: 6,
                        backgroundColor: AppColors.inkBackground,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.jadeAccent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      GameMessages.gatherSkillBonusSummary(
                        dropBonusPct,
                        hasBonusQty,
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.jadeAccent,
                      ),
                    ),
                    const Divider(height: 18),
                    Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.inkBackground,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: remaining > 0
                                  ? AppColors.bronzeBorder
                                      .withValues(alpha: 0.7)
                                  : AppColors.cinnabarAccent
                                      .withValues(alpha: 0.7),
                            ),
                          ),
                          child: Opacity(
                            opacity: remaining > 0 ? 1.0 : 0.45,
                            child: Image.asset(
                              ResourceAppearance.assetFor(primaryItemId),
                              width: 32,
                              height: 32,
                              filterQuality: FilterQuality.none,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.spa_outlined,
                                size: 20,
                                color: AppColors.jadeAccent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                GameMessages.gatherSkillRequiredLabel(
                                  skillName,
                                  activity.requiredSkillLv,
                                  playerSkillLv,
                                ),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: meetsSkill
                                      ? AppColors.jadeAccent
                                      : AppColors.cinnabarAccent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (dropNames.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  GameMessages.gatherDropsLabel(dropNames),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (remaining <= 0) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        GameMessages.gatherRespawnHint(effectiveRespawn),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.cinnabarAccent,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      key: Key('gather_btn_${activity.activityId}'),
                      onPressed: canGather
                          ? () async {
                              final prevSeq = ref
                                      .read(gameSessionControllerProvider)
                                      .asData
                                      ?.value
                                      .lastGatherSequence ??
                                  0;
                              await ref
                                  .read(gameSessionControllerProvider.notifier)
                                  .gather(activity.activityId);
                              if (!context.mounted || !mounted) {
                                return;
                              }
                              final latest = ref
                                  .read(gameSessionControllerProvider)
                                  .asData
                                  ?.value;
                              if (latest != null &&
                                  latest.lastGatherSequence > prevSeq &&
                                  latest.lastGatherSequence !=
                                      _observedSequence) {
                                setState(() {
                                  _observedSequence = latest.lastGatherSequence;
                                  _lastDrops = latest.lastGatherDrops;
                                  _lastResultMessage = latest.lastMessage;
                                });
                              }
                              final pending = latest?.pendingEncounter;
                              if (pending != null) {
                                await showDialog<void>(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (_) => const EncounterModal(),
                                );
                              }
                            }
                          : null,
                      icon: const Icon(Icons.spa_outlined, size: 18),
                      label: Text(
                        GameMessages.gatherActionButton(activity.apCost),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (i < activities.length - 1) const SizedBox(height: 12),
        ],
        if (_lastResultMessage != null) ...<Widget>[
          const SizedBox(height: 12),
          _GatherResultCard(
            message: _lastResultMessage!,
            drops: _lastDrops,
            itemsById: itemsById,
          ),
        ],
      ],
    );
  }
}

class _GatherResultCard extends StatelessWidget {
  const _GatherResultCard({
    required this.message,
    required this.drops,
    required this.itemsById,
  });

  final String message;
  final List<ItemQuantity> drops;
  final Map<String, ItemDefinition> itemsById;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aggregated = <String, int>{};
    for (final drop in drops) {
      aggregated[drop.itemId] = (aggregated[drop.itemId] ?? 0) + drop.quantity;
    }

    return Container(
      key: const Key('gather_result_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.woodCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: aggregated.isNotEmpty
              ? AppColors.jadeAccent
              : AppColors.bronzeBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            GameMessages.gatherResultHeader,
            style: theme.textTheme.labelMedium?.copyWith(
              color: aggregated.isNotEmpty
                  ? AppColors.jadeAccent
                  : AppColors.bronzeBorder,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.parchmentText,
            ),
          ),
          if (aggregated.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final entry in aggregated.entries)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.inkBackground,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppColors.bronzeBorder.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Image.asset(
                          ResourceAppearance.assetFor(entry.key),
                          width: 24,
                          height: 24,
                          filterQuality: FilterQuality.none,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.inventory_2_outlined,
                            size: 16,
                            color: AppColors.jadeAccent,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${itemsById[entry.key]?.name ?? entry.key} ${GameMessages.itemQuantityBadge(entry.value)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.parchmentText,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
