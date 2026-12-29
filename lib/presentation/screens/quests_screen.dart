import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

enum _QuestFilter { active, available, completed }

/// Dedicated v2.0 Quests screen.
///
/// Players can inspect progress and locate NPCs/objectives on the hex map,
/// but CANNOT accept or turn in quests remotely — they must walk onto the NPC tile (`hexDistance == 0`).
class QuestsScreen extends ConsumerStatefulWidget {
  const QuestsScreen({
    super.key,
    required this.onLocateOnMap,
  });

  final VoidCallback onLocateOnMap;

  @override
  ConsumerState<QuestsScreen> createState() => _QuestsScreenState();
}

class _QuestsScreenState extends ConsumerState<QuestsScreen> {
  _QuestFilter _filter = _QuestFilter.active;

  void _locateQuestOnMap(
    GameSessionState session,
    QuestDefinition quest, {
    required bool targetGiverNpc,
  }) {
    final catalog = session.catalog;
    final worldMap = catalog.worldMap;
    final player = session.player;
    final questEngine = ref.read(questEngineProvider);

    MapPoi? targetPoi;
    String label = quest.title;

    if (!targetGiverNpc) {
      for (final obj in quest.objectives) {
        final progress = questEngine.getObjectiveProgress(
          state: player,
          questId: quest.questId,
          objective: obj,
        );
        if (progress >= obj.requiredCount) {
          continue;
        }
        if (obj.type == QuestObjectiveType.kill) {
          targetPoi = worldMap.findPoi(
            type: MapPoiType.enemy,
            targetId: obj.targetId,
          );
          if (targetPoi == null) {
            for (final n in catalog.nodes) {
              if (n.enemyIds.contains(obj.targetId)) {
                targetPoi = worldMap.findPoi(
                  type: MapPoiType.huntPool,
                  targetId: n.nodeId,
                  zoneId: n.nodeId,
                );
                if (targetPoi != null) break;
              }
            }
          }
          label = catalog.enemiesById[obj.targetId]?.name ?? obj.targetId;
          break;
        }
        if (obj.type == QuestObjectiveType.talk) {
          targetPoi = worldMap.findPoi(
            type: MapPoiType.npc,
            targetId: obj.targetId,
          );
          label = catalog.npcsById[obj.targetId]?.name ?? obj.targetId;
          break;
        }
        if (obj.type == QuestObjectiveType.gather) {
          final gatherMatch = _findGatherPoiForItem(catalog, obj.targetId);
          if (gatherMatch != null) {
            targetPoi = gatherMatch;
            label = catalog.itemsById[obj.targetId]?.name ?? obj.targetId;
            break;
          }
        }
      }
    }

    targetPoi ??= worldMap.findPoi(
      type: MapPoiType.npc,
      targetId: quest.giverNpcId,
    );
    if (targetGiverNpc) {
      label = catalog.npcsById[quest.giverNpcId]?.name ?? quest.giverNpcId;
    }

    if (targetPoi == null) {
      widget.onLocateOnMap();
      return;
    }

    final revealed = Set<String>.from(player.revealedTiles);
    final fog = HexGridUtils.fogStateFor(
      coord: targetPoi.coord,
      revealedKeys: revealed,
      worldMap: worldMap,
      storyFlags: player.storyFlags,
    );

    final notifier = ref.read(gameSessionControllerProvider.notifier);
    if (fog == TileFogState.revealed || fog == TileFogState.shrouded) {
      notifier.requestMapFocus(
        zoneId: targetPoi.zoneId,
        coord: targetPoi.coord,
        label: label,
        forceOverview: false,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(GameMessages.questsLocateTargetMessage(label))),
        );
    } else {
      // Do NOT expose hidden POI coordinates under unseen fog.
      final gateCoord = _findRevealedGateForZone(
        worldMap: worldMap,
        targetZoneId: targetPoi.zoneId,
        revealed: revealed,
        storyFlags: player.storyFlags,
      );
      final targetZoneName =
          worldMap.zonesById[targetPoi.zoneId]?.name ?? targetPoi.zoneId;
      notifier.requestMapFocus(
        zoneId: targetPoi.zoneId,
        coord: gateCoord,
        label: targetZoneName,
        forceOverview: gateCoord == null,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(GameMessages.questsLocateGateMessage(targetZoneName)),
          ),
        );
    }
    widget.onLocateOnMap();
  }

  MapPoi? _findGatherPoiForItem(GameCatalog catalog, String itemId) {
    for (final node in catalog.nodes) {
      for (final act in node.gatherActivities) {
        if (act.lootTable.any((LootDropEntry d) => d.itemId == itemId)) {
          final poi = catalog.worldMap.findPoi(
            type: MapPoiType.gather,
            targetId: act.activityId,
            zoneId: node.nodeId,
          );
          if (poi != null) {
            return poi;
          }
        }
      }
    }
    return null;
  }

  HexCoord? _findRevealedGateForZone({
    required WorldMapDefinition worldMap,
    required String targetZoneId,
    required Set<String> revealed,
    required List<String> storyFlags,
  }) {
    final targetZone = worldMap.zonesById[targetZoneId];
    if (targetZone == null || targetZone.requiredFlags.isEmpty) {
      return null;
    }
    for (final tile in worldMap.tiles) {
      if (tile.gateRequiredFlags.isEmpty) {
        continue;
      }
      final matchesTarget = tile.gateRequiredFlags
          .every((String f) => targetZone.requiredFlags.contains(f));
      if (!matchesTarget) {
        continue;
      }
      final fog = HexGridUtils.fogStateFor(
        coord: tile.coord,
        revealedKeys: revealed,
        worldMap: worldMap,
        storyFlags: storyFlags,
      );
      if (fog == TileFogState.revealed || fog == TileFogState.shrouded) {
        return tile.coord;
      }
    }
    return null;
  }

  String _objectiveLine(
    GameSessionState session,
    QuestEngine questEngine,
    String questId,
    QuestObjective obj,
  ) {
    final current = questEngine.getObjectiveProgress(
      state: session.player,
      questId: questId,
      objective: obj,
    );
    switch (obj.type) {
      case QuestObjectiveType.gather:
        final name =
            session.catalog.itemsById[obj.targetId]?.name ?? obj.targetId;
        return GameMessages.questObjectiveLabel(name, current, obj.requiredCount);
      case QuestObjectiveType.kill:
        final name =
            session.catalog.enemiesById[obj.targetId]?.name ?? obj.targetId;
        return GameMessages.questObjectiveLabel(name, current, obj.requiredCount);
      case QuestObjectiveType.talk:
        final name =
            session.catalog.npcsById[obj.targetId]?.name ?? obj.targetId;
        return GameMessages.questObjectiveLabel(name, current, obj.requiredCount);
      case QuestObjectiveType.reachLv:
        return GameMessages.questObjectiveReachLv(current, obj.requiredCount);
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
        final catalog = session.catalog;
        final questEngine = ref.read(questEngineProvider);

        final activeQuests = catalog.quests
            .where((QuestDefinition q) => player.activeQuests.containsKey(q.questId))
            .toList()
          ..sort((QuestDefinition a, QuestDefinition b) {
            final aReady = questEngine.canCompleteQuest(state: player, quest: a);
            final bReady = questEngine.canCompleteQuest(state: player, quest: b);
            if (aReady != bReady) {
              return aReady ? -1 : 1;
            }
            return a.type.index.compareTo(b.type.index);
          });

        final availableQuests = catalog.quests
            .where(
              (QuestDefinition q) =>
                  questEngine.canAcceptQuest(state: player, quest: q),
            )
            .toList();

        final completedQuests = catalog.quests
            .where(
              (QuestDefinition q) => player.completedQuestIds.contains(q.questId),
            )
            .toList();

        final List<QuestDefinition> displayed;
        final String emptyMessage;
        switch (_filter) {
          case _QuestFilter.active:
            displayed = activeQuests;
            emptyMessage = GameMessages.questsEmptyActive;
          case _QuestFilter.available:
            displayed = availableQuests;
            emptyMessage = GameMessages.questsEmptyAvailable;
          case _QuestFilter.completed:
            displayed = completedQuests;
            emptyMessage = GameMessages.questsEmptyCompleted;
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              GameMessages.questsScreenTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoiceChip(
                  key: const Key('quests_filter_active'),
                  label: Text(
                    '${GameMessages.questsFilterActive} (${activeQuests.length})',
                  ),
                  selected: _filter == _QuestFilter.active,
                  onSelected: (_) => setState(() => _filter = _QuestFilter.active),
                ),
                ChoiceChip(
                  key: const Key('quests_filter_available'),
                  label: Text(
                    '${GameMessages.questsFilterAvailable} (${availableQuests.length})',
                  ),
                  selected: _filter == _QuestFilter.available,
                  onSelected: (_) =>
                      setState(() => _filter = _QuestFilter.available),
                ),
                ChoiceChip(
                  key: const Key('quests_filter_completed'),
                  label: Text(
                    '${GameMessages.questsFilterCompleted} (${completedQuests.length})',
                  ),
                  selected: _filter == _QuestFilter.completed,
                  onSelected: (_) =>
                      setState(() => _filter = _QuestFilter.completed),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (displayed.isEmpty)
              InkCard(child: Text(emptyMessage))
            else
              for (final quest in displayed) ...<Widget>[
                _buildQuestCard(
                  context: context,
                  session: session,
                  questEngine: questEngine,
                  quest: quest,
                ),
                const SizedBox(height: 12),
              ],
          ],
        );
      },
    );
  }

  Widget _buildQuestCard({
    required BuildContext context,
    required GameSessionState session,
    required QuestEngine questEngine,
    required QuestDefinition quest,
  }) {
    final theme = Theme.of(context);
    final player = session.player;
    final catalog = session.catalog;
    final isCompleted = player.completedQuestIds.contains(quest.questId);
    final isReady = questEngine.canCompleteQuest(state: player, quest: quest);
    final isAvailable = questEngine.canAcceptQuest(state: player, quest: quest);

    final giverNpc = catalog.npcsById[quest.giverNpcId];
    final giverZoneName = giverNpc != null
        ? (catalog.worldMap.zonesById[giverNpc.nodeId]?.name ??
            catalog.nodesById[giverNpc.nodeId]?.name ??
            giverNpc.nodeId)
        : '';

    final rewardItemsText = quest.rewards.items
        .map(
          (ItemQuantity e) =>
              '${catalog.itemsById[e.itemId]?.name ?? e.itemId} x${e.quantity}',
        )
        .join(', ');

    final StatusPill badge;
    if (isCompleted) {
      badge = const StatusPill(
        label: GameMessages.questCompletedBadge,
        color: AppColors.jadeAccent,
        filled: true,
      );
    } else if (isReady) {
      badge = const StatusPill(
        label: GameMessages.questReadyBadge,
        color: AppColors.jadeAccent,
        filled: true,
      );
    } else {
      badge = StatusPill(
        label: GameMessages.questTypeLabel(quest.type),
        color: AppColors.bronzeBorder,
      );
    }

    return InkCard(
      borderColor: isReady ? AppColors.jadeAccent : AppColors.bronzeBorder,
      title: quest.title,
      trailing: badge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(quest.description, style: theme.textTheme.bodySmall),
          if (isReady && giverNpc != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              GameMessages.questsTurnInAtNpcLabel(giverNpc.name, giverZoneName),
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.jadeAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ] else if (isAvailable && giverNpc != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              GameMessages.questsAcceptAtNpcLabel(giverNpc.name, giverZoneName),
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.bronzeBorder,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (final obj in quest.objectives)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '• ${_objectiveLine(session, questEngine, quest.questId, obj)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.parchmentText,
                ),
              ),
            ),
          const SizedBox(height: 6),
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
          if (!isCompleted) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: Key('quest_locate_${quest.questId}'),
              onPressed: () => _locateQuestOnMap(
                session,
                quest,
                targetGiverNpc: isReady || isAvailable,
              ),
              icon: const Icon(Icons.location_searching, size: 18),
              label: const Text(GameMessages.questsLocateOnMapButton),
            ),
          ],
        ],
      ),
    );
  }
}
