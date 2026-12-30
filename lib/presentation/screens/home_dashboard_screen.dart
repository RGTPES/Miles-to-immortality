import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/debug_step_simulator_panel.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_showcase_illustration.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Màn 2: Động Phủ (Realm, EXP, 1k/2k step milestones, AP/100 tank, 12 AP/day cap, Secluded Cultivation).
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  int _selectedSecludedAp = CultivationEngine.minSecludedAp;
  bool _isSyncing = false;

  Future<void> _syncSteps() async {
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
        final player = session.player;
        final derived = session.derivedStats;
        final progression = session.catalog.statsProgression;
        final levelInfo =
            progression.levelFor(player.lv) ?? progression.levels.first;
        final nextLevel = progression.nextLevelAfter(player.lv);
        final stepRewards = progression.stepRewards;

        final todayKey = session.activeDateKey;
        final isToday = player.lastSyncedDate == todayKey;
        final stepsToday = isToday ? player.syncedStepsToday : 0;
        final dailyApEarned = isToday ? player.dailyApEarnedToday : 0;
        final stepCalculator = ref.read(healthStepCalculatorProvider);
        final cultivationEngine = ref.read(cultivationEngineProvider);
        final claimed1k = stepCalculator.isMilestoneClaimed(
          state: player,
          dateKey: todayKey,
          milestoneSteps: HealthStepCalculator.milestone1000Steps,
        );
        final claimed2k = stepCalculator.isMilestoneClaimed(
          state: player,
          dateKey: todayKey,
          milestoneSteps: HealthStepCalculator.milestone2000Steps,
        );

        final currentNodeName =
            session.catalog.nodesById[player.currentNodeId]?.name ??
                player.currentNodeId;

        final hpRatio = derived.maxHp > 0
            ? (player.currentHp / derived.maxHp).clamp(0.0, 1.0)
            : 0.0;
        final expRatio = nextLevel != null && nextLevel.requiredExp > 0
            ? (player.currentExp / nextLevel.requiredExp).clamp(0.0, 1.0)
            : 1.0;
        final apRatio = (player.currentAp / HealthStepCalculator.maxApCapacity)
            .clamp(0.0, 1.0);

        final previewExp = cultivationEngine.previewSecludedExp(
          apToSpend: _selectedSecludedAp,
          progression: progression,
        );
        final canSeclude = player.currentAp >= _selectedSecludedAp;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            InkCard(
              title: GameMessages.realmSectionTitle,
              trailing: StatusPill(
                label: GameMessages.levelBadge(player.lv),
                color: AppColors.jadeAccent,
                filled: true,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      HeroShowcaseIllustration(
                        key: const Key('home_hero_avatar'),
                        gender: player.gender,
                        width: 52,
                        height: 76,
                        framed: true,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (player.characterName.trim().isNotEmpty) ...<Widget>[
                              Text(
                                player.characterName.trim(),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppColors.bronzeBorder,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                            ],
                            Text(
                              levelInfo.realmName,
                              style: theme.textTheme.headlineSmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              GameMessages.currentLocationLabel(
                                currentNodeName,
                              ),
                              style: theme.textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _ProgressMetricRow(
                    label: GameMessages.hpBarLabel(
                      player.currentHp,
                      derived.maxHp,
                    ),
                    value: hpRatio,
                    color: AppColors.cinnabarAccent,
                  ),
                  const SizedBox(height: 10),
                  _ProgressMetricRow(
                    label: nextLevel != null
                        ? GameMessages.expBarLabel(
                            player.currentExp,
                            nextLevel.requiredExp,
                          )
                        : '${GameMessages.maxRealmReachedLabel} (${GameMessages.expCurrentOnlyLabel(player.currentExp)})',
                    value: expRatio,
                    color: AppColors.jadeAccent,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      StatusPill(
                        label: GameMessages.apTankLabel(
                          player.currentAp,
                          HealthStepCalculator.maxApCapacity,
                        ),
                        icon: Icons.bolt,
                        color: AppColors.jadeAccent,
                        filled: true,
                      ),
                      StatusPill(
                        label: GameMessages.silverBadge(player.silver),
                        icon: Icons.monetization_on_outlined,
                        color: AppColors.bronzeBorder,
                      ),
                      StatusPill(
                        label: GameMessages.statPointsBadge(
                          player.unspentStatPoints,
                        ),
                        icon: Icons.auto_awesome,
                        color: player.unspentStatPoints > 0
                            ? AppColors.jadeAccent
                            : AppColors.bronzeBorder,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            InkCard(
              title: GameMessages.stepEconomySectionTitle,
              trailing: StatusPill(
                label: GameMessages.stepsTodayLabel(stepsToday),
                icon: Icons.directions_walk,
                color: AppColors.jadeAccent,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _ProgressMetricRow(
                    label: GameMessages.apTankLabel(
                      player.currentAp,
                      HealthStepCalculator.maxApCapacity,
                    ),
                    value: apRatio,
                    color: AppColors.jadeAccent,
                  ),
                  const SizedBox(height: 10),
                  _ProgressMetricRow(
                    label: GameMessages.worldMapStepBankLabel(
                      player.stepBank,
                      HealthStepCalculator.maxStepBank,
                    ),
                    value: (player.stepBank / HealthStepCalculator.maxStepBank)
                        .clamp(0.0, 1.0),
                    color: AppColors.bronzeBorder,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    GameMessages.worldMapStepCostLine(
                      HexPathfinder.revealedStepCost,
                      HexPathfinder.unrevealedStepCost,
                    ),
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        GameMessages.dailyApCapLabel(
                          dailyApEarned,
                          HealthStepCalculator.maxDailyAp,
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        GameMessages.remainderStepsLabel(
                          player.savedRemainderSteps,
                          HealthStepCalculator.stepsPerAp,
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Text(
                    GameMessages.dailyMilestonesTitle,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  _MilestoneRow(
                    label: GameMessages.milestoneRowLabel(
                      HealthStepCalculator.milestone1000Steps,
                      stepRewards.milestone1000Exp,
                    ),
                    claimed: claimed1k,
                  ),
                  const SizedBox(height: 6),
                  _MilestoneRow(
                    label: GameMessages.milestoneRowLabel(
                      HealthStepCalculator.milestone2000Steps,
                      stepRewards.milestone2000Exp,
                    ),
                    claimed: claimed2k,
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    key: const Key('home_sync_steps_button'),
                    onPressed: _isSyncing ? null : _syncSteps,
                    icon: const Icon(Icons.sync, size: 18),
                    label: Text(
                      _isSyncing
                          ? GameMessages.syncingStepsButton
                          : GameMessages.syncStepsButton,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            InkCard(
              title: GameMessages.secludedSectionTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    GameMessages.secludedDescription,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (var ap = CultivationEngine.minSecludedAp;
                          ap <= CultivationEngine.maxSecludedAp;
                          ap++)
                        ChoiceChip(
                          key: Key('secluded_ap_chip_$ap'),
                          label: Text(GameMessages.secludedApChip(ap)),
                          selected: _selectedSecludedAp == ap,
                          onSelected: (bool selected) {
                            if (selected) {
                              setState(() {
                                _selectedSecludedAp = ap;
                              });
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    GameMessages.secludedPreviewExp(previewExp),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.jadeAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    key: const Key('home_secluded_cultivate_button'),
                    onPressed: canSeclude
                        ? () async {
                            await ref
                                .read(gameSessionControllerProvider.notifier)
                                .secludedCultivation(_selectedSecludedAp);
                          }
                        : null,
                    child: Text(
                      GameMessages.secludedActionButton(_selectedSecludedAp),
                    ),
                  ),
                ],
              ),
            ),
            if (kDebugMode) ...<Widget>[
              const SizedBox(height: 14),
              const DebugStepSimulatorPanel(),
            ],
          ],
        );
      },
    );
  }
}

class _ProgressMetricRow extends StatelessWidget {
  const _ProgressMetricRow({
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.parchmentText,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 8,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.label,
    required this.claimed,
  });

  final String label;
  final bool claimed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(
          claimed ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 18,
          color: claimed ? AppColors.jadeAccent : AppColors.bronzeBorder,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        StatusPill(
          label: claimed
              ? GameMessages.milestoneClaimedLabel
              : GameMessages.milestonePendingLabel,
          color: claimed ? AppColors.jadeAccent : AppColors.bronzeBorder,
          filled: claimed,
        ),
      ],
    );
  }
}
