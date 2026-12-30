import 'package:miles_to_immortality/domain/models/hero_appearance.dart';
import 'package:miles_to_immortality/domain/models/hex_coord.dart';
import 'package:miles_to_immortality/domain/models/item_definition.dart';
import 'package:miles_to_immortality/domain/models/node_definition.dart';

/// Canonical ordered Region 1 node IDs.
const List<String> region1NodeIds = <String>[
  'node_01_thanh_khe_thon',
  'node_02_bo_suoi_thanh_khe',
  'node_03_rung_sau_ngoai_vi',
  'node_04_hac_thach_tran',
  'node_05_trai_son_tac',
  'node_06_lac_nhat_vo_phu',
  'node_07_hoang_do_thien_khai',
  'node_08_hoang_lang_cam_dia',
  'node_09_hoang_that_mat_that',
];

/// Exploration status of a map node.
enum NodeStatus {
  locked('locked'),
  unlocked('unlocked'),
  cleared('cleared');

  const NodeStatus(this.jsonValue);
  final String jsonValue;

  static NodeStatus fromJson(String value) {
    return NodeStatus.values.firstWhere(
      (NodeStatus e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown NodeStatus: $value'),
    );
  }
}

/// Inventory item entry stored in [PlayerState.inventory].
class InventoryEntry {
  const InventoryEntry({
    required this.instanceId,
    required this.itemId,
    required this.quantity,
  });

  factory InventoryEntry.fromJson(Map<String, dynamic> json) {
    return InventoryEntry(
      instanceId: json['instance_id'] as String,
      itemId: json['item_id'] as String,
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  final String instanceId;
  final String itemId;
  final int quantity;

  InventoryEntry copyWith({
    String? instanceId,
    String? itemId,
    int? quantity,
  }) {
    return InventoryEntry(
      instanceId: instanceId ?? this.instanceId,
      itemId: itemId ?? this.itemId,
      quantity: quantity ?? this.quantity,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'instance_id': instanceId,
      'item_id': itemId,
      'quantity': quantity,
    };
  }
}

/// Computed attributes and combat stats for a player.
class DerivedStats {
  const DerivedStats({
    required this.str,
    required this.dex,
    required this.con,
    required this.spi,
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.spd,
  });

  final int str;
  final int dex;
  final int con;
  final int spi;
  final int maxHp;
  final int atk;
  final int def;
  final int spd;
}

/// Persistent offline player state matching SRS v1.1 section 4.
class PlayerState {
  const PlayerState({
    required this.lv,
    required this.currentExp,
    required this.currentHp,
    required this.bonusStr,
    required this.bonusDex,
    required this.bonusCon,
    required this.unspentStatPoints,
    required this.silver,
    required this.currentAp,
    required this.savedRemainderSteps,
    required this.lastSyncedDate,
    required this.dailyApEarnedToday,
    required this.claimedDailyMilestones,
    required this.currentNodeId,
    required this.nodeStates,
    required this.equippedItems,
    required this.inventory,
    required this.activeQuests,
    required this.completedQuestIds,
    required this.storyFlags,
    required this.pityCounters,
    this.syncedStepsToday = 0,
    this.stepBank = 500,
    this.playerHexQ = 0,
    this.playerHexR = 0,
    this.revealedTiles = const <String>[],
    this.gatherSkillLevels = const <String, int>{},
    this.gatherSkillExp = const <String, int>{},
    this.gatherChargesUsed = const <String, int>{},
    this.gatherRespawnSteps = const <String, int>{},
    this.characterName = '',
    this.gender = HeroGender.male,
    this.hasCreatedCharacter = false,
  });

  factory PlayerState.initial({required String initialDate}) {
    final initialNodes = <String, NodeStatus>{
      for (var i = 0; i < region1NodeIds.length; i++)
        region1NodeIds[i]: i == 0 ? NodeStatus.unlocked : NodeStatus.locked,
    };
    return PlayerState(
      lv: 1,
      currentExp: 0,
      currentHp: 20, // 10 + (con: 2 * 5)
      bonusStr: 0,
      bonusDex: 0,
      bonusCon: 0,
      unspentStatPoints: 0,
      silver: 0,
      currentAp: 0,
      savedRemainderSteps: 0,
      lastSyncedDate: initialDate,
      dailyApEarnedToday: 0,
      claimedDailyMilestones: const <String>[],
      currentNodeId: region1NodeIds.first,
      nodeStates: initialNodes,
      equippedItems: const <EquipSlot, String?>{
        EquipSlot.weapon: null,
        EquipSlot.armor: null,
        EquipSlot.accessory: null,
      },
      inventory: const <InventoryEntry>[],
      activeQuests: const <String, Map<String, int>>{},
      completedQuestIds: const <String>[],
      storyFlags: const <String>[],
      pityCounters: const <String, int>{},
      syncedStepsToday: 0,
      stepBank: 500,
      playerHexQ: 0,
      playerHexR: 0,
      revealedTiles: const <String>[],
    );
  }

  factory PlayerState.fromJson(Map<String, dynamic> json) {
    final rawNodeStates = json['node_states'] as Map<String, dynamic>;
    final rawEquipped = json['equipped_items'] as Map<String, dynamic>;
    final rawInventory = json['inventory'] as List<dynamic>;
    final rawActiveQuests = json['active_quests'] as Map<String, dynamic>;
    final rawPity = json['pity_counters'] as Map<String, dynamic>;

    final equipped = <EquipSlot, String?>{
      for (final slot in EquipSlot.values)
        slot: rawEquipped[slot.jsonValue] as String?,
    };

    final activeQuests = <String, Map<String, int>>{};
    for (final entry in rawActiveQuests.entries) {
      final objectiveMap = entry.value as Map<String, dynamic>;
      activeQuests[entry.key] = objectiveMap.map(
        (String k, dynamic v) => MapEntry<String, int>(k, (v as num).toInt()),
      );
    }

    return PlayerState(
      lv: (json['lv'] as num).toInt(),
      currentExp: (json['current_exp'] as num).toInt(),
      currentHp: (json['current_hp'] as num).toInt(),
      bonusStr: (json['bonus_str'] as num).toInt(),
      bonusDex: (json['bonus_dex'] as num).toInt(),
      bonusCon: (json['bonus_con'] as num).toInt(),
      unspentStatPoints: (json['unspent_stat_points'] as num).toInt(),
      silver: (json['silver'] as num).toInt(),
      currentAp: (json['current_ap'] as num).toInt(),
      savedRemainderSteps: (json['saved_remainder_steps'] as num).toInt(),
      lastSyncedDate: json['last_synced_date'] as String,
      dailyApEarnedToday: (json['daily_ap_earned_today'] as num).toInt(),
      claimedDailyMilestones: (json['claimed_daily_milestones'] as List<dynamic>)
          .map((dynamic e) => e as String)
          .toList(),
      currentNodeId: json['current_node_id'] as String,
      nodeStates: rawNodeStates.map(
        (String k, dynamic v) =>
            MapEntry<String, NodeStatus>(k, NodeStatus.fromJson(v as String)),
      ),
      equippedItems: equipped,
      inventory: rawInventory
          .map(
            (dynamic e) => InventoryEntry.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      activeQuests: activeQuests,
      completedQuestIds: (json['completed_quest_ids'] as List<dynamic>)
          .map((dynamic e) => e as String)
          .toList(),
      storyFlags: (json['story_flags'] as List<dynamic>)
          .map((dynamic e) => e as String)
          .toList(),
      pityCounters: rawPity.map(
        (String k, dynamic v) => MapEntry<String, int>(k, (v as num).toInt()),
      ),
      syncedStepsToday: (json['synced_steps_today'] as num?)?.toInt() ?? 0,
      stepBank: (json['step_bank'] as num?)?.toInt() ?? 500,
      playerHexQ: (json['player_hex_q'] as num?)?.toInt() ?? 0,
      playerHexR: (json['player_hex_r'] as num?)?.toInt() ?? 0,
      revealedTiles: (json['revealed_tiles'] as List<dynamic>?)
              ?.map((dynamic e) => e as String)
              .toList() ??
          const <String>[],
      gatherSkillLevels: _readIntMap(json['gather_skill_levels']),
      gatherSkillExp: _readIntMap(json['gather_skill_exp']),
      gatherChargesUsed: _readIntMap(json['gather_charges_used']),
      gatherRespawnSteps: _readIntMap(json['gather_respawn_steps']),
      characterName: json['character_name'] as String? ?? '',
      gender: HeroGender.fromJson(json['gender'] as String?),
      hasCreatedCharacter: json['has_created_character'] as bool? ?? false,
    );
  }

  static Map<String, int> _readIntMap(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return const <String, int>{};
    }
    return raw.map(
      (String k, dynamic v) => MapEntry<String, int>(k, (v as num).toInt()),
    );
  }

  final int lv;
  final int currentExp;
  final int currentHp;
  final int bonusStr;
  final int bonusDex;
  final int bonusCon;
  final int unspentStatPoints;
  final int silver;
  final int currentAp;
  final int savedRemainderSteps;
  final String lastSyncedDate;
  final int dailyApEarnedToday;
  final List<String> claimedDailyMilestones;
  final String currentNodeId;
  final Map<String, NodeStatus> nodeStates;
  final Map<EquipSlot, String?> equippedItems;
  final List<InventoryEntry> inventory;
  final Map<String, Map<String, int>> activeQuests;
  final List<String> completedQuestIds;
  final List<String> storyFlags;
  final Map<String, int> pityCounters;
  final int syncedStepsToday;
  final int stepBank;
  final int playerHexQ;
  final int playerHexR;
  final List<String> revealedTiles;
  final Map<String, int> gatherSkillLevels;
  final Map<String, int> gatherSkillExp;
  final Map<String, int> gatherChargesUsed;
  final Map<String, int> gatherRespawnSteps;
  final String characterName;
  final HeroGender gender;
  final bool hasCreatedCharacter;

  HexCoord get playerHex => HexCoord(playerHexQ, playerHexR);

  int gatherSkillLevel(GatherSkillType type) =>
      gatherSkillLevels[type.jsonValue] ?? 1;

  int gatherSkillExpFor(GatherSkillType type) =>
      gatherSkillExp[type.jsonValue] ?? 0;

  int gatherUsedCharges(String activityId) =>
      gatherChargesUsed[activityId] ?? 0;

  int gatherRemainingRespawnSteps(String activityId) =>
      gatherRespawnSteps[activityId] ?? 0;

  PlayerState copyWith({
    int? lv,
    int? currentExp,
    int? currentHp,
    int? bonusStr,
    int? bonusDex,
    int? bonusCon,
    int? unspentStatPoints,
    int? silver,
    int? currentAp,
    int? savedRemainderSteps,
    String? lastSyncedDate,
    int? dailyApEarnedToday,
    List<String>? claimedDailyMilestones,
    String? currentNodeId,
    Map<String, NodeStatus>? nodeStates,
    Map<EquipSlot, String?>? equippedItems,
    List<InventoryEntry>? inventory,
    Map<String, Map<String, int>>? activeQuests,
    List<String>? completedQuestIds,
    List<String>? storyFlags,
    Map<String, int>? pityCounters,
    int? syncedStepsToday,
    int? stepBank,
    int? playerHexQ,
    int? playerHexR,
    List<String>? revealedTiles,
    Map<String, int>? gatherSkillLevels,
    Map<String, int>? gatherSkillExp,
    Map<String, int>? gatherChargesUsed,
    Map<String, int>? gatherRespawnSteps,
    String? characterName,
    HeroGender? gender,
    bool? hasCreatedCharacter,
  }) {
    return PlayerState(
      lv: lv ?? this.lv,
      currentExp: currentExp ?? this.currentExp,
      currentHp: currentHp ?? this.currentHp,
      bonusStr: bonusStr ?? this.bonusStr,
      bonusDex: bonusDex ?? this.bonusDex,
      bonusCon: bonusCon ?? this.bonusCon,
      unspentStatPoints: unspentStatPoints ?? this.unspentStatPoints,
      silver: silver ?? this.silver,
      currentAp: currentAp ?? this.currentAp,
      savedRemainderSteps: savedRemainderSteps ?? this.savedRemainderSteps,
      lastSyncedDate: lastSyncedDate ?? this.lastSyncedDate,
      dailyApEarnedToday: dailyApEarnedToday ?? this.dailyApEarnedToday,
      claimedDailyMilestones:
          claimedDailyMilestones ?? this.claimedDailyMilestones,
      currentNodeId: currentNodeId ?? this.currentNodeId,
      nodeStates: nodeStates ?? this.nodeStates,
      equippedItems: equippedItems ?? this.equippedItems,
      inventory: inventory ?? this.inventory,
      activeQuests: activeQuests ?? this.activeQuests,
      completedQuestIds: completedQuestIds ?? this.completedQuestIds,
      storyFlags: storyFlags ?? this.storyFlags,
      pityCounters: pityCounters ?? this.pityCounters,
      syncedStepsToday: syncedStepsToday ?? this.syncedStepsToday,
      stepBank: stepBank ?? this.stepBank,
      playerHexQ: playerHexQ ?? this.playerHexQ,
      playerHexR: playerHexR ?? this.playerHexR,
      revealedTiles: revealedTiles ?? this.revealedTiles,
      gatherSkillLevels: gatherSkillLevels ?? this.gatherSkillLevels,
      gatherSkillExp: gatherSkillExp ?? this.gatherSkillExp,
      gatherChargesUsed: gatherChargesUsed ?? this.gatherChargesUsed,
      gatherRespawnSteps: gatherRespawnSteps ?? this.gatherRespawnSteps,
      characterName: characterName ?? this.characterName,
      gender: gender ?? this.gender,
      hasCreatedCharacter: hasCreatedCharacter ?? this.hasCreatedCharacter,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'lv': lv,
      'current_exp': currentExp,
      'current_hp': currentHp,
      'bonus_str': bonusStr,
      'bonus_dex': bonusDex,
      'bonus_con': bonusCon,
      'unspent_stat_points': unspentStatPoints,
      'silver': silver,
      'current_ap': currentAp,
      'saved_remainder_steps': savedRemainderSteps,
      'last_synced_date': lastSyncedDate,
      'daily_ap_earned_today': dailyApEarnedToday,
      'claimed_daily_milestones': claimedDailyMilestones,
      'current_node_id': currentNodeId,
      'node_states': nodeStates.map(
        (String k, NodeStatus v) => MapEntry<String, String>(k, v.jsonValue),
      ),
      'equipped_items': equippedItems.map(
        (EquipSlot k, String? v) => MapEntry<String, String?>(k.jsonValue, v),
      ),
      'inventory': inventory.map((InventoryEntry e) => e.toJson()).toList(),
      'active_quests': activeQuests,
      'completed_quest_ids': completedQuestIds,
      'story_flags': storyFlags,
      'pity_counters': pityCounters,
      'synced_steps_today': syncedStepsToday,
      'step_bank': stepBank,
      'player_hex_q': playerHexQ,
      'player_hex_r': playerHexR,
      'revealed_tiles': revealedTiles,
      'gather_skill_levels': gatherSkillLevels,
      'gather_skill_exp': gatherSkillExp,
      'gather_charges_used': gatherChargesUsed,
      'gather_respawn_steps': gatherRespawnSteps,
      'character_name': characterName,
      'gender': gender.jsonValue,
      'has_created_character': hasCreatedCharacter,
    };
  }
}
