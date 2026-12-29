import 'package:miles_to_immortality/domain/models/loot_drop_entry.dart';
import 'package:miles_to_immortality/domain/models/quest_definition.dart';
import 'package:miles_to_immortality/domain/models/recipe_definition.dart';

/// How a secret event is surfaced to the player.
enum SecretEventTriggerMode {
  hiddenSite('hidden_site'),
  encounter('encounter');

  const SecretEventTriggerMode(this.jsonValue);
  final String jsonValue;

  static SecretEventTriggerMode fromJson(String value) {
    return SecretEventTriggerMode.values.firstWhere(
      (SecretEventTriggerMode e) => e.jsonValue == value,
      orElse: () =>
          throw FormatException('Unknown SecretEventTriggerMode: $value'),
    );
  }
}

/// Minimum attribute check for a secret event choice.
class StatRequirement {
  const StatRequirement({
    required this.stat,
    required this.minValue,
  });

  factory StatRequirement.fromJson(Map<String, dynamic> json) {
    return StatRequirement(
      stat: json['stat'] as String,
      minValue: (json['min_value'] as num).toInt(),
    );
  }

  final String stat;
  final int minValue;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'stat': stat,
      'min_value': minValue,
    };
  }
}

/// Interactive choice inside a secret event.
class SecretEventChoice {
  const SecretEventChoice({
    required this.choiceId,
    required this.label,
    required this.requiredStat,
    required this.hpDelta,
    required this.outcomeText,
    required this.rewards,
    this.apCost = 0,
  });

  factory SecretEventChoice.fromJson(Map<String, dynamic> json) {
    final reqStatRaw = json['required_stat'] as Map<String, dynamic>?;
    final rewardsRaw = json['rewards'] as Map<String, dynamic>?;
    return SecretEventChoice(
      choiceId: json['choice_id'] as String,
      label: json['label'] as String,
      apCost: (json['ap_cost'] as num?)?.toInt() ?? 0,
      requiredStat:
          reqStatRaw != null ? StatRequirement.fromJson(reqStatRaw) : null,
      hpDelta: (json['hp_delta'] as num?)?.toInt() ?? 0,
      outcomeText: json['outcome_text'] as String,
      rewards: rewardsRaw != null
          ? QuestRewards.fromJson(rewardsRaw)
          : QuestRewards.empty,
    );
  }

  final String choiceId;
  final String label;
  final int apCost;
  final StatRequirement? requiredStat;
  final int hpDelta;
  final String outcomeText;
  final QuestRewards rewards;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'choice_id': choiceId,
      'label': label,
      'ap_cost': apCost,
      'required_stat': requiredStat?.toJson(),
      'hp_delta': hpDelta,
      'outcome_text': outcomeText,
      'rewards': rewards.toJson(),
    };
  }
}

/// Secret event / opportunity located at a map node.
class SecretEventDefinition {
  const SecretEventDefinition({
    required this.eventId,
    required this.title,
    required this.apCost,
    required this.requiredLv,
    required this.requiredFlags,
    required this.forbiddenFlags,
    required this.repeatable,
    required this.description,
    required this.choices,
    this.triggerMode = SecretEventTriggerMode.hiddenSite,
    this.triggerSources = const <String>[],
    this.triggerChance = 0.0,
    this.pityLimit = 0,
  });

  factory SecretEventDefinition.fromJson(Map<String, dynamic> json) {
    final rawReqFlags =
        json['required_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawForbiddenFlags =
        json['forbidden_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawChoices = json['choices'] as List<dynamic>? ?? const <dynamic>[];
    final rawTriggerSources =
        json['trigger_sources'] as List<dynamic>? ?? const <dynamic>[];
    final rawTriggerMode = json['trigger_mode'] as String?;
    return SecretEventDefinition(
      eventId: json['event_id'] as String,
      title: json['title'] as String,
      triggerMode: rawTriggerMode != null
          ? SecretEventTriggerMode.fromJson(rawTriggerMode)
          : SecretEventTriggerMode.hiddenSite,
      triggerSources:
          rawTriggerSources.map((dynamic e) => e as String).toList(),
      triggerChance: (json['trigger_chance'] as num?)?.toDouble() ?? 0.0,
      pityLimit: (json['pity_limit'] as num?)?.toInt() ?? 0,
      apCost: (json['ap_cost'] as num).toInt(),
      requiredLv: (json['required_lv'] as num?)?.toInt() ?? 1,
      requiredFlags: rawReqFlags.map((dynamic e) => e as String).toList(),
      forbiddenFlags:
          rawForbiddenFlags.map((dynamic e) => e as String).toList(),
      repeatable: json['repeatable'] as bool? ?? false,
      description: json['description'] as String,
      choices: rawChoices
          .map(
            (dynamic e) =>
                SecretEventChoice.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  final String eventId;
  final String title;
  final SecretEventTriggerMode triggerMode;
  final List<String> triggerSources;
  final double triggerChance;
  final int pityLimit;
  final int apCost;
  final int requiredLv;
  final List<String> requiredFlags;
  final List<String> forbiddenFlags;
  final bool repeatable;
  final String description;
  final List<SecretEventChoice> choices;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'event_id': eventId,
      'title': title,
      'trigger_mode': triggerMode.jsonValue,
      'trigger_sources': triggerSources,
      'trigger_chance': triggerChance,
      'pity_limit': pityLimit,
      'ap_cost': apCost,
      'required_lv': requiredLv,
      'required_flags': requiredFlags,
      'forbidden_flags': forbiddenFlags,
      'repeatable': repeatable,
      'description': description,
      'choices': choices.map((SecretEventChoice e) => e.toJson()).toList(),
    };
  }
}

/// Gather skill category associated with a resource gathering activity.
enum GatherSkillType {
  herbalism('herbalism'),
  mining('mining'),
  woodcutting('woodcutting'),
  fishing('fishing');

  const GatherSkillType(this.jsonValue);
  final String jsonValue;

  static GatherSkillType fromJson(String value) {
    return GatherSkillType.values.firstWhere(
      (GatherSkillType e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown GatherSkillType: $value'),
    );
  }

  /// Infers skill type from conventional `gather_<type>_*` IDs when JSON omits `skill_type`.
  static GatherSkillType inferFromActivityId(String activityId) {
    if (activityId.startsWith('gather_ore_')) {
      return GatherSkillType.mining;
    }
    if (activityId.startsWith('gather_wood_')) {
      return GatherSkillType.woodcutting;
    }
    if (activityId.startsWith('gather_fish_')) {
      return GatherSkillType.fishing;
    }
    return GatherSkillType.herbalism;
  }
}

/// Resource gathering activity available at a map node.
class GatherActivity {
  const GatherActivity({
    required this.activityId,
    required this.name,
    required this.apCost,
    required this.lootTable,
    this.skillType,
    this.requiredSkillLv = 1,
    this.maxCharges = 3,
  });

  factory GatherActivity.fromJson(Map<String, dynamic> json) {
    final activityId = json['activity_id'] as String;
    final rawLoot = json['loot_table'] as List<dynamic>? ?? const <dynamic>[];
    final rawSkill = json['skill_type'] as String?;
    return GatherActivity(
      activityId: activityId,
      name: json['name'] as String,
      apCost: (json['ap_cost'] as num).toInt(),
      skillType: rawSkill != null
          ? GatherSkillType.fromJson(rawSkill)
          : GatherSkillType.inferFromActivityId(activityId),
      requiredSkillLv: (json['required_skill_lv'] as num?)?.toInt() ?? 1,
      maxCharges: (json['max_charges'] as num?)?.toInt() ?? 3,
      lootTable: rawLoot
          .map((dynamic e) => LootDropEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String activityId;
  final String name;
  final int apCost;
  final List<LootDropEntry> lootTable;
  final GatherSkillType? skillType;
  final int requiredSkillLv;
  final int maxCharges;

  /// Effective gather skill type (falls back to inferring from [activityId]).
  GatherSkillType get effectiveSkillType =>
      skillType ?? GatherSkillType.inferFromActivityId(activityId);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'activity_id': activityId,
      'name': name,
      'skill_type': effectiveSkillType.jsonValue,
      'required_skill_lv': requiredSkillLv,
      'max_charges': maxCharges,
      'ap_cost': apCost,
      'loot_table': lootTable.map((LootDropEntry e) => e.toJson()).toList(),
    };
  }
}

/// Static map node definition loaded from `assets/data/nodes.json`.
class NodeDefinition {
  const NodeDefinition({
    required this.nodeId,
    required this.name,
    required this.recommendedLv,
    required this.unlockApCost,
    required this.requiredFlags,
    required this.connectedNodes,
    required this.gatherActivities,
    required this.secretEvents,
    required this.enemyIds,
    required this.npcIds,
    required this.description,
    this.availableStations = const <CraftStation>[],
    this.maxCraftTier = 0,
  });

  factory NodeDefinition.fromJson(Map<String, dynamic> json) {
    final rawReqFlags =
        json['required_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawConnected =
        json['connected_nodes'] as List<dynamic>? ?? const <dynamic>[];
    final rawGather =
        json['gather_activities'] as List<dynamic>? ?? const <dynamic>[];
    final rawEvents =
        json['secret_events'] as List<dynamic>? ?? const <dynamic>[];
    final rawEnemies =
        json['enemy_ids'] as List<dynamic>? ?? const <dynamic>[];
    final rawNpcs = json['npc_ids'] as List<dynamic>? ?? const <dynamic>[];
    final rawStations =
        json['available_stations'] as List<dynamic>? ?? const <dynamic>[];

    return NodeDefinition(
      nodeId: json['node_id'] as String,
      name: json['name'] as String,
      recommendedLv: (json['recommended_lv'] as num).toInt(),
      unlockApCost: (json['unlock_ap_cost'] as num).toInt(),
      requiredFlags: rawReqFlags.map((dynamic e) => e as String).toList(),
      connectedNodes: rawConnected.map((dynamic e) => e as String).toList(),
      gatherActivities: rawGather
          .map(
            (dynamic e) => GatherActivity.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      secretEvents: rawEvents
          .map(
            (dynamic e) =>
                SecretEventDefinition.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      enemyIds: rawEnemies.map((dynamic e) => e as String).toList(),
      npcIds: rawNpcs.map((dynamic e) => e as String).toList(),
      availableStations: rawStations
          .map((dynamic e) => CraftStation.fromJson(e as String))
          .toList(),
      maxCraftTier: (json['max_craft_tier'] as num?)?.toInt() ?? 0,
      description: json['description'] as String,
    );
  }

  final String nodeId;
  final String name;
  final int recommendedLv;
  final int unlockApCost;
  final List<String> requiredFlags;
  final List<String> connectedNodes;
  final List<GatherActivity> gatherActivities;
  final List<SecretEventDefinition> secretEvents;
  final List<String> enemyIds;
  final List<String> npcIds;
  final List<CraftStation> availableStations;
  final int maxCraftTier;
  final String description;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'node_id': nodeId,
      'name': name,
      'recommended_lv': recommendedLv,
      'unlock_ap_cost': unlockApCost,
      'required_flags': requiredFlags,
      'connected_nodes': connectedNodes,
      'gather_activities':
          gatherActivities.map((GatherActivity e) => e.toJson()).toList(),
      'secret_events':
          secretEvents.map((SecretEventDefinition e) => e.toJson()).toList(),
      'enemy_ids': enemyIds,
      'npc_ids': npcIds,
      'available_stations':
          availableStations.map((CraftStation e) => e.jsonValue).toList(),
      'max_craft_tier': maxCraftTier,
      'description': description,
    };
  }
}
