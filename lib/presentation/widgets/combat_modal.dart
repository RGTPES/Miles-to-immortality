import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_pixel_avatar.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Màn 5: Reactive turn-based Combat Modal reading live state from [gameSessionControllerProvider].
class CombatModal extends ConsumerWidget {
  const CombatModal({
    super.key,
    required this.enemyId,
  });

  final String enemyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    final theme = Theme.of(context);

    if (session == null) {
      return const Dialog(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final enemy = session.catalog.enemiesById[enemyId];
    final result = session.lastCombatResult;
    final derived = session.derivedStats;
    final itemsById = session.catalog.itemsById;

    if (enemy == null || result == null || result.enemyId != enemyId) {
      return Dialog(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                GameMessages.combatNoResultMessage,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                key: const Key('combat_close_button'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(GameMessages.closeButton),
              ),
            ],
          ),
        ),
      );
    }

    final lootSummary = result.droppedItems
        .map((ItemQuantity drop) {
          final name = itemsById[drop.itemId]?.name ?? drop.itemId;
          return '$name x${drop.quantity}';
        })
        .join(', ');
    final canRematch = session.catalog.nodesById[session.player.currentNodeId]
            ?.enemyIds
            .contains(enemyId) ??
        false;
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.85;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: maxDialogHeight,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          GameMessages.combatModalTitle,
                          style: theme.textTheme.labelMedium,
                        ),
                        Text(
                          enemy.name,
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  if (enemy.isBoss) ...<Widget>[
                    const SizedBox(width: 8),
                    const StatusPill(
                      label: GameMessages.bossBadge,
                      color: AppColors.cinnabarAccent,
                      filled: true,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _CombatantStatsCard(
                      title: GameMessages.combatPlayerLabel,
                      hpLine: GameMessages.combatHpRatio(
                        result.state.currentHp,
                        derived.maxHp,
                      ),
                      statsLine: GameMessages.combatStatsLine(
                        derived.atk,
                        derived.def,
                        derived.spd,
                      ),
                      accentColor: AppColors.jadeAccent,
                      leadingAvatar: HeroPixelAvatar(
                        key: const Key('combat_hero_avatar'),
                        weaponItemId:
                            session.player.equippedItems[EquipSlot.weapon],
                        armorItemId:
                            session.player.equippedItems[EquipSlot.armor],
                        width: 32,
                        height: 48,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CombatantStatsCard(
                      title:
                          '${enemy.name} (${GameMessages.enemyLevelBadge(enemy.lv)})',
                      hpLine: GameMessages.combatHpRatio(
                        result.enemyRemainingHp,
                        enemy.stats.maxHp,
                      ),
                      statsLine: GameMessages.combatStatsLine(
                        enemy.stats.atk,
                        enemy.stats.def,
                        enemy.stats.spd,
                      ),
                      accentColor: AppColors.cinnabarAccent,
                      leadingAvatar: Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: AppColors.inkBackground,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: enemy.isBoss
                                ? AppColors.cinnabarAccent
                                : AppColors.bronzeBorder,
                          ),
                        ),
                        child: Image.asset(
                          EnemyAppearance.assetFor(enemy.enemyId),
                          width: 40,
                          height: 40,
                          filterQuality: FilterQuality.none,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.sports_kabaddi,
                            color: AppColors.cinnabarAccent,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              StatusPill(
                label: result.playerActedFirst
                    ? GameMessages.combatFirstStrikePlayer(
                        derived.spd,
                        enemy.stats.spd,
                      )
                    : GameMessages.combatFirstStrikeEnemy(
                        enemy.stats.spd,
                        derived.spd,
                      ),
                icon: Icons.speed,
                color: result.playerActedFirst
                    ? AppColors.jadeAccent
                    : AppColors.cinnabarAccent,
              ),
              const SizedBox(height: 12),
              Text(
                GameMessages.combatLogSectionTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 180),
                decoration: BoxDecoration(
                  color: AppColors.inkBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.bronzeBorder.withValues(alpha: 0.6),
                  ),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(10),
                  itemCount: result.logs.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const Divider(height: 10),
                  itemBuilder: (BuildContext context, int index) {
                    final log = result.logs[index];
                    final actorName = log.actor == CombatActor.player
                        ? GameMessages.combatPlayerLabel
                        : enemy.name;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            GameMessages.combatTurnEntry(
                              turn: log.turn,
                              actorName: actorName,
                              damage: log.damage,
                              isCrit: log.isCrit,
                              remainingHp: log.targetRemainingHp,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: log.isCrit
                                  ? AppColors.cinnabarAccent
                                  : AppColors.parchmentText,
                              fontWeight: log.isCrit
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (log.isCrit) ...<Widget>[
                          const SizedBox(width: 6),
                          const StatusPill(
                            label: GameMessages.combatCritTag,
                            color: AppColors.cinnabarAccent,
                            filled: true,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              InkCard(
                padding: const EdgeInsets.all(12),
                borderColor: result.victory
                    ? AppColors.jadeAccent
                    : AppColors.cinnabarAccent,
                child: result.victory
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            GameMessages.combatVictoryTitle,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.jadeAccent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            GameMessages.enemyRewardsLine(
                              result.silverGained,
                              result.expGained,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.parchmentText,
                            ),
                          ),
                          if (lootSummary.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              GameMessages.combatLootLabel(lootSummary),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          if (enemy.isBoss) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              GameMessages.combatBossClearedNote,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.jadeAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            GameMessages.combatDefeatTitle,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.cinnabarAccent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            GameMessages.combatDefeatRecoveryNote(
                              result.state.currentHp,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.parchmentText,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: <Widget>[
                  OutlinedButton(
                    key: const Key('combat_rematch_button'),
                    onPressed: canRematch
                        ? () async {
                            await ref
                                .read(gameSessionControllerProvider.notifier)
                                .fightEnemy(enemyId);
                          }
                        : null,
                    child: const Text(GameMessages.combatRematchButton),
                  ),
                  ElevatedButton(
                    key: const Key('combat_close_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(GameMessages.closeButton),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CombatantStatsCard extends StatelessWidget {
  const _CombatantStatsCard({
    required this.title,
    required this.hpLine,
    required this.statsLine,
    required this.accentColor,
    this.leadingAvatar,
  });

  final String title;
  final String hpLine;
  final String statsLine;
  final Color accentColor;
  final Widget? leadingAvatar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.inkBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (leadingAvatar != null) ...<Widget>[
                leadingAvatar!,
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: accentColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hpLine,
            style: theme.textTheme.bodySmall,
          ),
          Text(
            statsLine,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
