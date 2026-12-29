import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Sub-tab 5: Secret events / opportunities at the current node (2-3 AP).
class SecretEventsTab extends ConsumerWidget {
  const SecretEventsTab({
    super.key,
    required this.node,
    this.eventIdFilter,
  });

  final NodeDefinition node;
  final String? eventIdFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final player = session.player;
    final derived = session.derivedStats;
    final itemsById = session.catalog.itemsById;
    final explorationEngine = ref.read(explorationEngineProvider);
    final theme = Theme.of(context);

    final allVisible = explorationEngine.visibleHiddenEvents(
      state: player,
      node: node,
    );
    final visibleEvents = eventIdFilter == null
        ? allVisible
        : allVisible
            .where((SecretEventDefinition e) => e.eventId == eventIdFilter)
            .toList();

    if (visibleEvents.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          InkCard(child: Text(GameMessages.noSecretEvents)),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        for (var i = 0; i < visibleEvents.length; i++) ...<Widget>[
          Builder(
            builder: (BuildContext context) {
              final event = visibleEvents[i];
              final completed = explorationEngine.isSecretEventCompleted(
                state: player,
                event: event,
              );
              final canTrigger = explorationEngine.canTriggerSecretEvent(
                state: player,
                event: event,
              );

              final StatusPill statusPill;
              if (completed) {
                statusPill = const StatusPill(
                  label: GameMessages.secretEventCompletedBadge,
                  color: AppColors.jadeAccent,
                  filled: true,
                );
              } else if (canTrigger) {
                statusPill = const StatusPill(
                  label: GameMessages.secretEventReadyBadge,
                  color: AppColors.jadeAccent,
                  filled: true,
                );
              } else {
                statusPill = const StatusPill(
                  label: GameMessages.secretEventUnavailableBadge,
                  color: AppColors.bronzeBorder,
                );
              }

              return InkCard(
                title: event.title,
                trailing: statusPill,
                borderColor:
                    canTrigger ? AppColors.jadeAccent : AppColors.bronzeBorder,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(event.description, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        StatusPill(
                          label: GameMessages.secretEventCostBadge(event.apCost),
                          icon: Icons.bolt,
                          color: player.currentAp >= event.apCost
                              ? AppColors.jadeAccent
                              : AppColors.cinnabarAccent,
                        ),
                        StatusPill(
                          label: GameMessages.secretEventRequiredLvBadge(
                            event.requiredLv,
                          ),
                          color: AppColors.bronzeBorder,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final choice in event.choices)
                      Builder(
                        builder: (BuildContext context) {
                          final reqStat = choice.requiredStat;
                          final actualStat = reqStat == null
                              ? 0
                              : explorationEngine.getStatValue(
                                  derived,
                                  reqStat.stat,
                                );
                          final totalAp = explorationEngine.choiceTotalApCost(
                            event: event,
                            choice: choice,
                          );
                          final hasAp = player.currentAp >= totalAp;
                          final meetsStat =
                              explorationEngine.meetsChoiceStatRequirement(
                            derived: derived,
                            choice: choice,
                          );

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.inkBackground,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.bronzeBorder
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Text(
                                    choice.label,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.parchmentText,
                                    ),
                                  ),
                                  if (reqStat != null ||
                                      choice.hpDelta < 0) ...<Widget>[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: <Widget>[
                                        if (reqStat != null)
                                          StatusPill(
                                            label:
                                                GameMessages.secretChoiceStatReq(
                                              GameMessages.attributeLabel(
                                                reqStat.stat,
                                              ),
                                              reqStat.minValue,
                                              actualStat,
                                            ),
                                            color: meetsStat
                                                ? AppColors.jadeAccent
                                                : AppColors.cinnabarAccent,
                                          ),
                                        if (choice.hpDelta < 0)
                                          StatusPill(
                                            label: GameMessages
                                                .secretChoiceHpWarning(
                                              choice.hpDelta,
                                            ),
                                            color: AppColors.cinnabarAccent,
                                            filled: true,
                                          ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  ElevatedButton(
                                    key: Key(
                                      'secret_choice_${event.eventId}_${choice.choiceId}',
                                    ),
                                    onPressed: canTrigger && hasAp && meetsStat
                                        ? () async {
                                            await ref
                                                .read(
                                                  gameSessionControllerProvider
                                                      .notifier,
                                                )
                                                .triggerSecretEvent(
                                                  event.eventId,
                                                  choice.choiceId,
                                                );
                                            if (!context.mounted) {
                                              return;
                                            }
                                            final outcome = ref
                                                .read(
                                                  gameSessionControllerProvider,
                                                )
                                                .asData
                                                ?.value
                                                .lastSecretEventResult;
                                            if (outcome == null ||
                                                !outcome.success) {
                                              return;
                                            }
                                            final itemsText = outcome
                                                .grantedItems
                                                .map(
                                                  (ItemQuantity e) =>
                                                      '${itemsById[e.itemId]?.name ?? e.itemId} x${e.quantity}',
                                                )
                                                .join(', ');
                                            await showDialog<void>(
                                              context: context,
                                              builder:
                                                  (BuildContext dialogContext) {
                                                return AlertDialog(
                                                  title: Text(
                                                    GameMessages
                                                        .secretOutcomeDialogTitle(
                                                      event.title,
                                                    ),
                                                  ),
                                                  content: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: <Widget>[
                                                      Text(outcome.outcomeText),
                                                      if (choice.hpDelta <
                                                          0) ...<Widget>[
                                                        const SizedBox(
                                                          height: 8,
                                                        ),
                                                        Text(
                                                          GameMessages
                                                              .secretOutcomeHpLoss(
                                                            choice.hpDelta,
                                                          ),
                                                          style: theme.textTheme
                                                              .bodySmall
                                                              ?.copyWith(
                                                            color: AppColors
                                                                .cinnabarAccent,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                      const SizedBox(height: 10),
                                                      Text(
                                                        GameMessages
                                                            .rewardsSummary(
                                                          choice.rewards.exp,
                                                          choice.rewards.silver,
                                                          itemsText,
                                                        ),
                                                        style: theme
                                                            .textTheme.bodySmall
                                                            ?.copyWith(
                                                          color: AppColors
                                                              .jadeAccent,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  actions: <Widget>[
                                                    TextButton(
                                                      key: const Key(
                                                        'secret_outcome_close_button',
                                                      ),
                                                      onPressed: () =>
                                                          Navigator.of(
                                                        dialogContext,
                                                      ).pop(),
                                                      child: const Text(
                                                        GameMessages
                                                            .closeButton,
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              },
                                            );
                                          }
                                        : null,
                                    child: Text(
                                      GameMessages.secretChoiceActionButton(
                                        totalAp,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
          if (i < visibleEvents.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
