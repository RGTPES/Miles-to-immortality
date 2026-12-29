import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Sub-tab 1: NPC interactions (0 AP) and quest tracking/acceptance/turn-in (0 AP).
class NpcQuestTab extends ConsumerWidget {
  const NpcQuestTab({
    super.key,
    required this.node,
    this.npcIdFilter,
  });

  final NodeDefinition node;
  final String? npcIdFilter;

  String _formatRewardItems(
    List<ItemQuantity> items,
    Map<String, ItemDefinition> itemsById,
  ) {
    return items
        .map((ItemQuantity e) => '${itemsById[e.itemId]?.name ?? e.itemId} x${e.quantity}')
        .join(', ');
  }

  String _objectiveLabel(
    GameSessionState session,
    QuestEngine questEngine,
    String questId,
    QuestObjective objective, {
    required bool showProgress,
  }) {
    if (!showProgress) {
      switch (objective.type) {
        case QuestObjectiveType.gather:
          final itemName =
              session.catalog.itemsById[objective.targetId]?.name ??
                  objective.targetId;
          return GameMessages.questObjectiveRequirement(
            itemName,
            objective.requiredCount,
          );
        case QuestObjectiveType.kill:
          final enemyName =
              session.catalog.enemiesById[objective.targetId]?.name ??
                  objective.targetId;
          return GameMessages.questObjectiveRequirement(
            enemyName,
            objective.requiredCount,
          );
        case QuestObjectiveType.talk:
          final npcName =
              session.catalog.npcsById[objective.targetId]?.name ??
                  objective.targetId;
          return GameMessages.questObjectiveRequirement(
            npcName,
            objective.requiredCount,
          );
        case QuestObjectiveType.reachLv:
          return GameMessages.questObjectiveReachLvRequirement(
            objective.requiredCount,
          );
      }
    }

    final current = questEngine.getObjectiveProgress(
      state: session.player,
      questId: questId,
      objective: objective,
    );
    switch (objective.type) {
      case QuestObjectiveType.gather:
        final itemName =
            session.catalog.itemsById[objective.targetId]?.name ??
                objective.targetId;
        return GameMessages.questObjectiveLabel(
          itemName,
          current,
          objective.requiredCount,
        );
      case QuestObjectiveType.kill:
        final enemyName =
            session.catalog.enemiesById[objective.targetId]?.name ??
                objective.targetId;
        return GameMessages.questObjectiveLabel(
          enemyName,
          current,
          objective.requiredCount,
        );
      case QuestObjectiveType.talk:
        final npcName =
            session.catalog.npcsById[objective.targetId]?.name ??
                objective.targetId;
        return GameMessages.questObjectiveLabel(
          npcName,
          current,
          objective.requiredCount,
        );
      case QuestObjectiveType.reachLv:
        return GameMessages.questObjectiveReachLv(
          current,
          objective.requiredCount,
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final questEngine = ref.read(questEngineProvider);
    final player = session.player;
    final catalog = session.catalog;
    final theme = Theme.of(context);

    final npcs = <NpcDefinition>[
      for (final npcId in node.npcIds)
        if ((npcIdFilter == null || npcId == npcIdFilter) &&
            catalog.npcsById[npcId] != null &&
            questEngine.isNpcVisible(
              state: player,
              npc: catalog.npcsById[npcId]!,
            ))
          catalog.npcsById[npcId]!,
    ];

    final activeQuestsGlobal = catalog.quests
        .where(
          (QuestDefinition q) =>
              player.activeQuests.containsKey(q.questId) &&
              (npcIdFilter == null || q.giverNpcId == npcIdFilter),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(GameMessages.npcSectionTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        if (npcs.isEmpty)
          const InkCard(
            child: Text(GameMessages.noNpcsHere),
          )
        else
          for (final npc in npcs) ...<Widget>[
            InkCard(
              title: npc.name,
              trailing: ElevatedButton(
                key: Key('npc_talk_${npc.npcId}'),
                onPressed: () async {
                  await ref
                      .read(gameSessionControllerProvider.notifier)
                      .talkToNpc(npc.npcId);
                  if (!context.mounted) {
                    return;
                  }
                  final dialogueText = ref
                          .read(gameSessionControllerProvider)
                          .asData
                          ?.value
                          .lastDialogueResult
                          ?.dialogue
                          ?.text ??
                      GameMessages.noAvailableDialogue;
                  await showDialog<void>(
                    context: context,
                    builder: (BuildContext dialogContext) {
                      return AlertDialog(
                        title: Text(GameMessages.dialogueDialogTitle(npc.name)),
                        content: Text(dialogueText),
                        actions: <Widget>[
                          TextButton(
                            key: const Key('dialogue_close_button'),
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: const Text(GameMessages.closeButton),
                          ),
                        ],
                      );
                    },
                  );
                },
                child: const Text(GameMessages.talkNpcButton),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final quest in catalog.quests.where(
                    (QuestDefinition q) =>
                        q.giverNpcId == npc.npcId &&
                        !player.activeQuests.containsKey(q.questId) &&
                        (questEngine.canAcceptQuest(state: player, quest: q) ||
                            player.completedQuestIds.contains(q.questId)),
                  )) ...<Widget>[
                    const Divider(height: 18),
                    _QuestEntrySection(
                      quest: quest,
                      session: session,
                      questEngine: questEngine,
                      objectiveLabelBuilder: (QuestObjective obj) =>
                          _objectiveLabel(
                        session,
                        questEngine,
                        quest.questId,
                        obj,
                        showProgress: false,
                      ),
                      rewardItemsText:
                          _formatRewardItems(quest.rewards.items, catalog.itemsById),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        if (npcIdFilter == null || activeQuestsGlobal.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            GameMessages.activeQuestsSectionTitle,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          if (activeQuestsGlobal.isEmpty)
            const InkCard(
              child: Text(GameMessages.noActiveQuests),
            )
          else
            for (final quest in activeQuestsGlobal) ...<Widget>[
              InkCard(
                borderColor:
                    questEngine.canCompleteQuest(state: player, quest: quest)
                        ? AppColors.jadeAccent
                        : AppColors.bronzeBorder,
                child: _QuestEntrySection(
                  quest: quest,
                  session: session,
                  questEngine: questEngine,
                  objectiveLabelBuilder: (QuestObjective obj) =>
                      _objectiveLabel(
                    session,
                    questEngine,
                    quest.questId,
                    obj,
                    showProgress: true,
                  ),
                  rewardItemsText: _formatRewardItems(
                    quest.rewards.items,
                    catalog.itemsById,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ],
    );
  }
}

class _QuestEntrySection extends ConsumerWidget {
  const _QuestEntrySection({
    required this.quest,
    required this.session,
    required this.questEngine,
    required this.objectiveLabelBuilder,
    required this.rewardItemsText,
  });

  final QuestDefinition quest;
  final GameSessionState session;
  final QuestEngine questEngine;
  final String Function(QuestObjective objective) objectiveLabelBuilder;
  final String rewardItemsText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = session.player;
    final theme = Theme.of(context);
    final isCompleted = player.completedQuestIds.contains(quest.questId);
    final isActive = player.activeQuests.containsKey(quest.questId);
    final canAccept = questEngine.canAcceptQuest(state: player, quest: quest);
    final canComplete = questEngine.canCompleteQuest(state: player, quest: quest);

    final StatusPill statusPill;
    if (isCompleted) {
      statusPill = const StatusPill(
        label: GameMessages.questCompletedBadge,
        color: AppColors.jadeAccent,
        filled: true,
      );
    } else if (canComplete) {
      statusPill = const StatusPill(
        label: GameMessages.questReadyBadge,
        color: AppColors.jadeAccent,
        filled: true,
      );
    } else if (isActive) {
      statusPill = const StatusPill(
        label: GameMessages.questInProgressBadge,
        color: AppColors.bronzeBorder,
      );
    } else {
      statusPill = StatusPill(
        label: GameMessages.questTypeLabel(quest.type),
        color: AppColors.bronzeBorder,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(quest.title, style: theme.textTheme.titleSmall),
            ),
            const SizedBox(width: 8),
            statusPill,
          ],
        ),
        const SizedBox(height: 4),
        Text(quest.description, style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        for (final obj in quest.objectives)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '• ${objectiveLabelBuilder(obj)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.parchmentText,
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text(
          GameMessages.rewardsSummary(
            quest.rewards.exp,
            quest.rewards.silver,
            rewardItemsText,
          ),
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.jadeAccent,
          ),
        ),
        if (canAccept) ...<Widget>[
          const SizedBox(height: 8),
          OutlinedButton(
            key: Key('quest_accept_${quest.questId}'),
            onPressed: () async {
              await ref
                  .read(gameSessionControllerProvider.notifier)
                  .acceptQuest(quest.questId);
            },
            child: const Text(GameMessages.acceptQuestButton),
          ),
        ] else if (isActive) ...<Widget>[
          const SizedBox(height: 8),
          ElevatedButton(
            key: Key('quest_complete_${quest.questId}'),
            onPressed: canComplete
                ? () async {
                    await ref
                        .read(gameSessionControllerProvider.notifier)
                        .completeQuest(quest.questId);
                  }
                : null,
            child: const Text(GameMessages.completeQuestButton),
          ),
        ],
      ],
    );
  }
}
