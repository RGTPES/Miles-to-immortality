import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/crafting_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/gather_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/hunt_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/npc_quest_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/secret_events_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Màn 4: Node Action Screen hosting NPC/Quest, Gather, Hunt, Crafting (0 AP), and Secret Events.
class NodeActionScreen extends ConsumerWidget {
  const NodeActionScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  final int initialTabIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        final node = session.catalog.nodesById[player.currentNodeId];
        if (node == null) {
          return const Center(
            child: Text(GameMessages.sessionLoadError),
          );
        }

        final status = player.nodeStates[node.nodeId] ?? NodeStatus.unlocked;
        final statusLabel = switch (status) {
          NodeStatus.locked => GameMessages.nodeStatusLocked,
          NodeStatus.unlocked => GameMessages.nodeStatusUnlocked,
          NodeStatus.cleared => GameMessages.nodeStatusCleared,
        };

        return DefaultTabController(
          length: 5,
          initialIndex: initialTabIndex.clamp(0, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: InkCard(
                  title: node.name,
                  borderColor: status == NodeStatus.cleared
                      ? AppColors.jadeAccent
                      : AppColors.bronzeBorder,
                  trailing: StatusPill(
                    label: statusLabel,
                    color: status == NodeStatus.cleared
                        ? AppColors.jadeAccent
                        : AppColors.bronzeBorder,
                    filled: status == NodeStatus.cleared,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        node.description,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          StatusPill(
                            label: GameMessages.hpBarLabel(
                              player.currentHp,
                              derived.maxHp,
                            ),
                            icon: Icons.favorite_outline,
                            color: AppColors.cinnabarAccent,
                          ),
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
                            label: GameMessages.recommendedLvBadge(
                              node.recommendedLv,
                            ),
                            color: AppColors.bronzeBorder,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: <Tab>[
                  Tab(text: GameMessages.nodeTabNpcQuest),
                  Tab(text: GameMessages.nodeTabGather),
                  Tab(text: GameMessages.nodeTabHunt),
                  Tab(text: GameMessages.nodeTabCrafting),
                  Tab(text: GameMessages.nodeTabSecretEvents),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[
                    NpcQuestTab(node: node),
                    GatherTab(node: node),
                    HuntTab(node: node),
                    const CraftingTab(),
                    SecretEventsTab(node: node),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
