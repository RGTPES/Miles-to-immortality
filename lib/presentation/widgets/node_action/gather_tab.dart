import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/encounter_modal.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Sub-tab 2: Resource gathering activities at the current node (1 AP).
class GatherTab extends ConsumerWidget {
  const GatherTab({
    super.key,
    required this.node,
    this.activityIdFilter,
  });

  final NodeDefinition node;
  final String? activityIdFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final player = session.player;
    final itemsById = session.catalog.itemsById;
    final theme = Theme.of(context);

    final activities = activityIdFilter == null
        ? node.gatherActivities
        : node.gatherActivities
            .where((GatherActivity a) => a.activityId == activityIdFilter)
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
              final dropNames = activity.lootTable
                  .map(
                    (LootDropEntry e) =>
                        itemsById[e.itemId]?.name ?? e.itemId,
                  )
                  .toSet()
                  .join(', ');
              final canAfford = player.currentAp >= activity.apCost;

              return InkCard(
                title: activity.name,
                trailing: StatusPill(
                  label: GameMessages.secludedApChip(activity.apCost),
                  icon: Icons.bolt,
                  color: canAfford
                      ? AppColors.jadeAccent
                      : AppColors.cinnabarAccent,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (dropNames.isNotEmpty) ...<Widget>[
                      Text(
                        GameMessages.gatherDropsLabel(dropNames),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                    ],
                    ElevatedButton.icon(
                      key: Key('gather_btn_${activity.activityId}'),
                      onPressed: canAfford
                          ? () async {
                              await ref
                                  .read(gameSessionControllerProvider.notifier)
                                  .gather(activity.activityId);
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
      ],
    );
  }
}
