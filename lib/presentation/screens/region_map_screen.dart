import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Màn 3: Region Map (9 nodes of Biên Hoang Chi Địa: locked / unlocked / cleared).
class RegionMapScreen extends ConsumerWidget {
  const RegionMapScreen({
    super.key,
    required this.onEnterNode,
  });

  final VoidCallback onEnterNode;

  Future<void> _onNodeTap(
    BuildContext context,
    WidgetRef ref,
    NodeDefinition node,
    NodeStatus status,
    String currentNodeId,
  ) async {
    if (status != NodeStatus.locked) {
      if (node.nodeId != currentNodeId) {
        await ref
            .read(gameSessionControllerProvider.notifier)
            .travelToNode(node.nodeId);
      }
      if (context.mounted) {
        onEnterNode();
      }
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return _LockedNodeBottomSheet(
          nodeId: node.nodeId,
          onUnlockedAndEntered: () {
            if (sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
            onEnterNode();
          },
        );
      },
    );
  }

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
        final nodesById = session.catalog.nodesById;
        final explorationEngine = ref.read(explorationEngineProvider);

        final orderedNodes = <NodeDefinition>[
          for (final id in region1NodeIds)
            if (nodesById[id] != null) nodesById[id]!,
        ];

        final unlockedCount = orderedNodes.where((NodeDefinition node) {
          final status = player.nodeStates[node.nodeId] ?? NodeStatus.locked;
          return status != NodeStatus.locked;
        }).length;

        final currentNodeName =
            nodesById[player.currentNodeId]?.name ?? player.currentNodeId;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            InkCard(
              title: GameMessages.regionMapTitle,
              trailing: StatusPill(
                label: GameMessages.apTankLabel(
                  player.currentAp,
                  HealthStepCalculator.maxApCapacity,
                ),
                icon: Icons.bolt,
                color: AppColors.jadeAccent,
                filled: true,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    GameMessages.regionProgressLabel(
                      unlockedCount,
                      orderedNodes.length,
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    GameMessages.currentLocationLabel(currentNodeName),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < orderedNodes.length; index++) ...<Widget>[
              _RegionNodeCard(
                index: index,
                node: orderedNodes[index],
                status: player.nodeStates[orderedNodes[index].nodeId] ??
                    NodeStatus.locked,
                isCurrent: player.currentNodeId == orderedNodes[index].nodeId,
                canUnlock: explorationEngine.canUnlockNode(
                  state: player,
                  targetNodeId: orderedNodes[index].nodeId,
                  nodesById: nodesById,
                ),
                nodesById: nodesById,
                onTap: () {
                  unawaited(
                    _onNodeTap(
                      context,
                      ref,
                      orderedNodes[index],
                      player.nodeStates[orderedNodes[index].nodeId] ??
                          NodeStatus.locked,
                      player.currentNodeId,
                    ),
                  );
                },
              ),
              if (index < orderedNodes.length - 1) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _RegionNodeCard extends StatelessWidget {
  const _RegionNodeCard({
    required this.index,
    required this.node,
    required this.status,
    required this.isCurrent,
    required this.canUnlock,
    required this.nodesById,
    required this.onTap,
  });

  final int index;
  final NodeDefinition node;
  final NodeStatus status;
  final bool isCurrent;
  final bool canUnlock;
  final Map<String, NodeDefinition> nodesById;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLocked = status == NodeStatus.locked;
    final isCleared = status == NodeStatus.cleared;

    final Color borderColor;
    final Color statusColor;
    final String statusLabel;
    if (isCurrent || isCleared) {
      borderColor = AppColors.jadeAccent;
      statusColor = AppColors.jadeAccent;
      statusLabel = isCleared
          ? GameMessages.nodeStatusCleared
          : GameMessages.nodeStatusUnlocked;
    } else if (status == NodeStatus.unlocked) {
      borderColor = AppColors.bronzeBorder;
      statusColor = AppColors.jadeAccent;
      statusLabel = GameMessages.nodeStatusUnlocked;
    } else {
      borderColor = canUnlock
          ? AppColors.bronzeBorder
          : AppColors.bronzeBorder.withValues(alpha: 0.45);
      statusColor = AppColors.bronzeBorder;
      statusLabel = GameMessages.nodeStatusLocked;
    }

    final connectedNames = node.connectedNodes
        .map((String id) => nodesById[id]?.name ?? id)
        .join(', ');

    return Opacity(
      opacity: isLocked && !canUnlock ? 0.72 : 1.0,
      child: InkCard(
        key: Key('region_node_card_${node.nodeId}'),
        borderColor: borderColor,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                StatusPill(
                  label: GameMessages.nodeOrderLabel(index + 1),
                  color: borderColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    node.name,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                StatusPill(
                  label: statusLabel,
                  color: statusColor,
                  filled: !isLocked,
                ),
              ],
            ),
            const SizedBox(height: 8),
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
                if (isCurrent)
                  const StatusPill(
                    label: GameMessages.currentNodeBadge,
                    icon: Icons.my_location,
                    color: AppColors.jadeAccent,
                    filled: true,
                  ),
                StatusPill(
                  label: GameMessages.recommendedLvBadge(node.recommendedLv),
                  color: AppColors.bronzeBorder,
                ),
                StatusPill(
                  label: isLocked
                      ? GameMessages.unlockCostBadge(node.unlockApCost)
                      : GameMessages.travelCostFreeBadge,
                  icon: isLocked ? Icons.lock_outline : Icons.directions_walk,
                  color: isLocked ? AppColors.cinnabarAccent : AppColors.jadeAccent,
                ),
              ],
            ),
            if (connectedNames.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                GameMessages.connectedNodesLabel(connectedNames),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LockedNodeBottomSheet extends ConsumerStatefulWidget {
  const _LockedNodeBottomSheet({
    required this.nodeId,
    required this.onUnlockedAndEntered,
  });

  final String nodeId;
  final VoidCallback onUnlockedAndEntered;

  @override
  ConsumerState<_LockedNodeBottomSheet> createState() =>
      _LockedNodeBottomSheetState();
}

class _LockedNodeBottomSheetState
    extends ConsumerState<_LockedNodeBottomSheet> {
  bool _isUnlocking = false;

  bool _isAdjacentToUnlocked({
    required PlayerState player,
    required NodeDefinition target,
    required Map<String, NodeDefinition> nodesById,
  }) {
    for (final neighborId in target.connectedNodes) {
      final status = player.nodeStates[neighborId] ?? NodeStatus.locked;
      if (status != NodeStatus.locked) {
        return true;
      }
    }
    for (final entry in player.nodeStates.entries) {
      if (entry.value == NodeStatus.locked) {
        continue;
      }
      final neighbor = nodesById[entry.key];
      if (neighbor != null && neighbor.connectedNodes.contains(target.nodeId)) {
        return true;
      }
    }
    return false;
  }

  List<String> _buildLockReasons({
    required PlayerState player,
    required NodeDefinition node,
    required Map<String, NodeDefinition> nodesById,
  }) {
    final reasons = <String>[];
    if (!_isAdjacentToUnlocked(
      player: player,
      target: node,
      nodesById: nodesById,
    )) {
      reasons.add(GameMessages.nodeLockedReasonAdjacent);
    }
    final hasStoryFlags = node.requiredFlags.every(
      (String flag) => player.storyFlags.contains(flag),
    );
    if (!hasStoryFlags) {
      reasons.add(GameMessages.nodeLockedReasonStory);
    }
    if (player.currentAp < node.unlockApCost) {
      reasons.add(
        GameMessages.nodeLockedReasonAp(node.unlockApCost, player.currentAp),
      );
    }
    return reasons;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const SizedBox.shrink();
    }
    final node = session.catalog.nodesById[widget.nodeId];
    if (node == null) {
      return const SizedBox.shrink();
    }

    final player = session.player;
    final explorationEngine = ref.read(explorationEngineProvider);
    final canUnlock = explorationEngine.canUnlockNode(
      state: player,
      targetNodeId: node.nodeId,
      nodesById: session.catalog.nodesById,
    );
    final lockReasons = _buildLockReasons(
      player: player,
      node: node,
      nodesById: session.catalog.nodesById,
    );
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(node.name, style: theme.textTheme.titleLarge),
                ),
                const StatusPill(
                  label: GameMessages.nodeStatusLocked,
                  color: AppColors.bronzeBorder,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(node.description, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                StatusPill(
                  label: GameMessages.recommendedLvBadge(node.recommendedLv),
                  color: AppColors.bronzeBorder,
                ),
                StatusPill(
                  label: GameMessages.unlockCostBadge(node.unlockApCost),
                  color: AppColors.cinnabarAccent,
                ),
              ],
            ),
            if (lockReasons.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              for (final reason in lockReasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $reason',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.cinnabarAccent,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              key: Key('unlock_node_confirm_${node.nodeId}'),
              onPressed: canUnlock && !_isUnlocking
                  ? () async {
                      setState(() {
                        _isUnlocking = true;
                      });
                      await ref
                          .read(gameSessionControllerProvider.notifier)
                          .unlockNode(node.nodeId);
                      final updatedPlayer = ref
                          .read(gameSessionControllerProvider)
                          .asData
                          ?.value
                          .player;
                      if (updatedPlayer?.currentNodeId == node.nodeId) {
                        widget.onUnlockedAndEntered();
                        return;
                      }
                      if (mounted) {
                        setState(() {
                          _isUnlocking = false;
                        });
                      }
                    }
                  : null,
              child: Text(GameMessages.unlockFogButton(node.unlockApCost)),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _isUnlocking
                  ? null
                  : () => Navigator.of(context).pop(),
              child: const Text(GameMessages.closeButton),
            ),
          ],
        ),
      ),
    );
  }
}
