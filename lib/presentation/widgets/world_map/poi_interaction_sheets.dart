import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/crafting_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/gather_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/hunt_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/npc_quest_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/rest_house_tab.dart';
import 'package:miles_to_immortality/presentation/widgets/node_action/secret_events_tab.dart';

/// Opens the appropriate modal bottom sheet for an in-range [poi],
/// reusing existing node-action widgets with single-POI filters.
Future<void> showPoiInteractionSheet({
  required BuildContext context,
  required MapPoi poi,
  required GameCatalog catalog,
}) {
  final node = catalog.nodesById[poi.zoneId];
  if (node == null) {
    return Future<void>.value();
  }

  final String title;
  final Widget content;
  switch (poi.type) {
    case MapPoiType.npc:
      title = catalog.npcsById[poi.targetId]?.name ?? GameMessages.nodeTabNpcQuest;
      content = NpcQuestTab(node: node, npcIdFilter: poi.targetId);
    case MapPoiType.gather:
      final activity = node.gatherActivities.where(
        (GatherActivity a) => a.activityId == poi.targetId,
      );
      title = activity.isNotEmpty
          ? activity.first.name
          : GameMessages.nodeTabGather;
      content = GatherTab(node: node, activityIdFilter: poi.targetId);
    case MapPoiType.enemy:
      title =
          catalog.enemiesById[poi.targetId]?.name ?? GameMessages.nodeTabHunt;
      content = HuntTab(node: node, enemyIdFilter: poi.targetId);
    case MapPoiType.huntPool:
      title = GameMessages.huntPoolModalTitle;
      content = HuntTab(node: node, randomPoolMode: true);
    case MapPoiType.station:
      final station = CraftStation.fromJson(poi.targetId);
      title = station == CraftStation.tiemRen
          ? GameMessages.stationTiemRen
          : GameMessages.stationYQuan;
      content = CraftingTab(node: node, stationFilter: station);
    case MapPoiType.rest:
      final zone = catalog.worldMap.zonesById[poi.zoneId];
      if (zone == null) {
        return Future<void>.value();
      }
      title = zone.restName.isNotEmpty
          ? zone.restName
          : GameMessages.restHouseDefaultTitle;
      content = RestHouseTab(zone: zone);
    case MapPoiType.hiddenSite:
      final ev = node.secretEvents.where(
        (SecretEventDefinition e) => e.eventId == poi.targetId,
      );
      title =
          ev.isNotEmpty ? ev.first.title : GameMessages.nodeTabSecretEvents;
      content = SecretEventsTab(node: node, eventIdFilter: poi.targetId);
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.inkBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      side: BorderSide(color: AppColors.bronzeBorder, width: 1.2),
    ),
    builder: (BuildContext sheetContext) {
      final maxHeight = MediaQuery.of(sheetContext).size.height * 0.72;
      return SafeArea(
        child: SizedBox(
          height: maxHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(sheetContext)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: AppColors.parchmentText),
                      ),
                    ),
                    IconButton(
                      key: const Key('poi_sheet_close_button'),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.parchmentText,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.bronzeBorder),
              Expanded(child: content),
            ],
          ),
        ),
      );
    },
  );
}
