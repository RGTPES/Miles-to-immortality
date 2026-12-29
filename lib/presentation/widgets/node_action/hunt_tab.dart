import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/combat_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/encounter_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Sub-tab 3: Hunt enemies and Bosses at the current node (0 AP).
class HuntTab extends ConsumerWidget {
  const HuntTab({
    super.key,
    required this.node,
    this.enemyIdFilter,
    this.randomPoolMode = false,
  });

  final NodeDefinition node;
  final String? enemyIdFilter;
  final bool randomPoolMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final enemiesById = session.catalog.enemiesById;
    final theme = Theme.of(context);
    final enemies = <EnemyDefinition>[
      for (final enemyId in node.enemyIds)
        if ((enemyIdFilter == null || enemyId == enemyIdFilter) &&
            enemiesById[enemyId] != null &&
            (!randomPoolMode || !enemiesById[enemyId]!.isBoss))
          enemiesById[enemyId]!,
    ];

    if (enemies.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          InkCard(
            borderColor: AppColors.jadeAccent,
            child: Row(
              children: <Widget>[
                Icon(Icons.shield_outlined, color: AppColors.jadeAccent),
                SizedBox(width: 10),
                Expanded(child: Text(GameMessages.safeZoneNoEnemies)),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (randomPoolMode) ...<Widget>[
          ElevatedButton.icon(
            key: const Key('hunt_random_enemy_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.cinnabarAccent,
              foregroundColor: AppColors.parchmentText,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () async {
              final chosenId = await ref
                  .read(gameSessionControllerProvider.notifier)
                  .fightRandomNormalEnemy();
              if (chosenId == null || !context.mounted) {
                return;
              }
              await showDialog<void>(
                context: context,
                builder: (_) => CombatModal(enemyId: chosenId),
              );
              if (!context.mounted) {
                return;
              }
              final pending = ref
                  .read(gameSessionControllerProvider)
                  .asData
                  ?.value
                  .pendingEncounter;
              if (pending != null) {
                await showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const EncounterModal(),
                );
              }
            },
            icon: const Icon(Icons.casino_outlined, size: 20),
            label: const Text(GameMessages.tileInspectRandomButton),
          ),
          const SizedBox(height: 12),
          Text(
            GameMessages.huntRandomSectionTitle,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < enemies.length; i++) ...<Widget>[
          Builder(
            builder: (BuildContext context) {
              final enemy = enemies[i];
              return InkCard(
                title: enemy.name,
                borderColor: enemy.isBoss
                    ? AppColors.cinnabarAccent
                    : AppColors.bronzeBorder,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (enemy.isBoss) ...<Widget>[
                      const StatusPill(
                        label: GameMessages.bossBadge,
                        color: AppColors.cinnabarAccent,
                        filled: true,
                      ),
                      const SizedBox(width: 6),
                    ],
                    StatusPill(
                      label: GameMessages.enemyLevelBadge(enemy.lv),
                      color: AppColors.bronzeBorder,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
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
                            width: 38,
                            height: 38,
                            filterQuality: FilterQuality.none,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.sports_kabaddi,
                              color: AppColors.cinnabarAccent,
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                GameMessages.enemyStatsLine(
                                  enemy.stats.maxHp,
                                  enemy.stats.atk,
                                  enemy.stats.def,
                                  enemy.stats.spd,
                                ),
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                GameMessages.enemyRewardsLine(
                                  enemy.silverReward,
                                  enemy.expReward,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.jadeAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (!randomPoolMode) ...<Widget>[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                      key: Key('hunt_challenge_${enemy.enemyId}'),
                      style: enemy.isBoss
                          ? ElevatedButton.styleFrom(
                              backgroundColor: AppColors.cinnabarAccent,
                              foregroundColor: AppColors.parchmentText,
                            )
                          : null,
                      onPressed: () async {
                        final prevSequence = ref
                                .read(gameSessionControllerProvider)
                                .asData
                                ?.value
                                .actionSequence ??
                            0;
                        await ref
                            .read(gameSessionControllerProvider.notifier)
                            .fightEnemy(enemy.enemyId);
                        if (!context.mounted) {
                          return;
                        }
                        final after = ref
                            .read(gameSessionControllerProvider)
                            .asData
                            ?.value;
                        if (after == null ||
                            after.actionSequence <= prevSequence ||
                            after.shouldShowSnackbar ||
                            after.lastCombatResult?.enemyId != enemy.enemyId) {
                          return;
                        }
                        await showDialog<void>(
                          context: context,
                          builder: (_) => CombatModal(enemyId: enemy.enemyId),
                        );
                        if (!context.mounted) {
                          return;
                        }
                        final pending = ref
                            .read(gameSessionControllerProvider)
                            .asData
                            ?.value
                            .pendingEncounter;
                        if (pending != null) {
                          await showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => const EncounterModal(),
                          );
                        }
                      },
                      icon: const Icon(Icons.sports_kabaddi, size: 18),
                        label: const Text(GameMessages.challengeEnemyButton),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          if (i < enemies.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
