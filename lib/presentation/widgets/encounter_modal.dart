import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Modal popup shown when a random encounter ("Cơ Duyên Đột Hiện!") triggers on gather/combat.
class EncounterModal extends ConsumerStatefulWidget {
  const EncounterModal({super.key});

  @override
  ConsumerState<EncounterModal> createState() => _EncounterModalState();
}

class _EncounterModalState extends ConsumerState<EncounterModal> {
  SecretEventChoice? _resolvedChoice;
  SecretEventResult? _resolvedOutcome;
  String? _resolvedTitle;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    final theme = Theme.of(context);
    if (session == null) {
      return const SizedBox.shrink();
    }

    final resolved = _resolvedOutcome;
    final resolvedChoice = _resolvedChoice;
    if (resolved != null && resolvedChoice != null) {
      final itemsText = resolved.grantedItems
          .map(
            (ItemQuantity e) =>
                '${session.catalog.itemsById[e.itemId]?.name ?? e.itemId} x${e.quantity}',
          )
          .join(', ');
      return Dialog(
        backgroundColor: AppColors.woodCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.jadeAccent, width: 1.5),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  GameMessages.secretOutcomeDialogTitle(_resolvedTitle ?? ''),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.jadeAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(resolved.outcomeText, style: theme.textTheme.bodyMedium),
                if (resolvedChoice.hpDelta < 0) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    GameMessages.secretOutcomeHpLoss(resolvedChoice.hpDelta),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.cinnabarAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  GameMessages.rewardsSummary(
                    resolvedChoice.rewards.exp,
                    resolvedChoice.rewards.silver,
                    itemsText,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.jadeAccent,
                  ),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    key: const Key('encounter_outcome_close_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(GameMessages.closeButton),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final encounter = session.pendingEncounter;
    if (encounter == null) {
      return const SizedBox.shrink();
    }

    final player = session.player;
    final derived = session.derivedStats;
    final explorationEngine = ref.read(explorationEngineProvider);

    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop && _resolvedOutcome == null) {
          ref
              .read(gameSessionControllerProvider.notifier)
              .dismissPendingEncounter();
        }
      },
      child: Dialog(
        backgroundColor: AppColors.woodCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.jadeAccent, width: 1.5),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 440,
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
              const Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  StatusPill(
                    label: GameMessages.encounterModalTitle,
                    icon: Icons.auto_awesome,
                    color: AppColors.jadeAccent,
                    filled: true,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                encounter.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.parchmentText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                encounter.description,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              for (final choice in encounter.choices)
                Builder(
                  builder: (BuildContext context) {
                    final totalAp = explorationEngine.choiceTotalApCost(
                      event: encounter,
                      choice: choice,
                    );
                    final hasAp = player.currentAp >= totalAp;
                    final reqStat = choice.requiredStat;
                    final actualStat = reqStat == null
                        ? 0
                        : explorationEngine.getStatValue(
                            derived,
                            reqStat.stat,
                          );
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
                                choice.hpDelta < 0 ||
                                totalAp > 0) ...<Widget>[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  if (totalAp > 0)
                                    StatusPill(
                                      label: GameMessages.secludedApChip(totalAp),
                                      icon: Icons.bolt,
                                      color: hasAp
                                          ? AppColors.jadeAccent
                                          : AppColors.cinnabarAccent,
                                    ),
                                  if (reqStat != null)
                                    StatusPill(
                                      label: GameMessages.secretChoiceStatReq(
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
                                      label: GameMessages.secretChoiceHpWarning(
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
                                'encounter_choice_${encounter.eventId}_${choice.choiceId}',
                              ),
                              onPressed: hasAp && meetsStat
                                  ? () async {
                                      await ref
                                          .read(
                                            gameSessionControllerProvider
                                                .notifier,
                                          )
                                          .resolvePendingEncounter(
                                            choice.choiceId,
                                          );
                                      if (!mounted) {
                                        return;
                                      }
                                      final outcome = ref
                                          .read(gameSessionControllerProvider)
                                          .asData
                                          ?.value
                                          .lastSecretEventResult;
                                      if (outcome != null && outcome.success) {
                                        setState(() {
                                          _resolvedTitle = encounter.title;
                                          _resolvedChoice = choice;
                                          _resolvedOutcome = outcome;
                                        });
                                      }
                                    }
                                  : null,
                              child: Text(
                                GameMessages.encounterChoiceActionButton(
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
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.end,
                children: <Widget>[
                  TextButton(
                    key: const Key('encounter_dismiss_button'),
                    onPressed: () {
                      ref
                          .read(gameSessionControllerProvider.notifier)
                          .dismissPendingEncounter();
                      Navigator.of(context).pop();
                    },
                    child: const Text(GameMessages.encounterDismissButton),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
