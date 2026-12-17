import 'package:miles_to_immortality/domain/models/item_quantity.dart';

/// Quest classification.
enum QuestType {
  main('main'),
  side('side'),
  kyNgo('ky_ngo');

  const QuestType(this.jsonValue);
  final String jsonValue;

  static QuestType fromJson(String value) {
    return QuestType.values.firstWhere(
      (QuestType e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown QuestType: $value'),
    );
  }
}

/// Supported quest objective types per SRS v1.1.
enum QuestObjectiveType {
  gather('gather'),
  kill('kill'),
  talk('talk'),
  reachLv('reach_lv');

  const QuestObjectiveType(this.jsonValue);
  final String jsonValue;

  static QuestObjectiveType fromJson(String value) {
    return QuestObjectiveType.values.firstWhere(
      (QuestObjectiveType e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown QuestObjectiveType: $value'),
    );
  }
}

/// Single objective within a quest.
class QuestObjective {
  const QuestObjective({
    required this.type,
    required this.targetId,
    required this.requiredCount,
  });

  factory QuestObjective.fromJson(Map<String, dynamic> json) {
    return QuestObjective(
      type: QuestObjectiveType.fromJson(json['type'] as String),
      targetId: json['target_id'] as String,
      requiredCount: (json['required_count'] as num).toInt(),
    );
  }

  final QuestObjectiveType type;
  final String targetId;
  final int requiredCount;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': type.jsonValue,
      'target_id': targetId,
      'required_count': requiredCount,
    };
  }
}

/// Reward bundle shared by quests and secret event choices.
class QuestRewards {
  const QuestRewards({
    required this.exp,
    required this.silver,
    required this.items,
    required this.setFlags,
  });

  factory QuestRewards.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const <dynamic>[];
    final rawFlags = json['set_flags'] as List<dynamic>? ?? const <dynamic>[];
    return QuestRewards(
      exp: (json['exp'] as num?)?.toInt() ?? 0,
      silver: (json['silver'] as num?)?.toInt() ?? 0,
      items: rawItems
          .map((dynamic e) => ItemQuantity.fromJson(e as Map<String, dynamic>))
          .toList(),
      setFlags: rawFlags.map((dynamic e) => e as String).toList(),
    );
  }

  static const QuestRewards empty = QuestRewards(
    exp: 0,
    silver: 0,
    items: <ItemQuantity>[],
    setFlags: <String>[],
  );

  final int exp;
  final int silver;
  final List<ItemQuantity> items;
  final List<String> setFlags;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'exp': exp,
      'silver': silver,
      'items': items.map((ItemQuantity e) => e.toJson()).toList(),
      'set_flags': setFlags,
    };
  }
}

/// Static quest definition loaded from `assets/data/quests.json`.
class QuestDefinition {
  const QuestDefinition({
    required this.questId,
    required this.title,
    required this.type,
    required this.giverNpcId,
    required this.requiredLv,
    required this.requiredFlags,
    required this.objectives,
    required this.rewards,
    required this.description,
  });

  factory QuestDefinition.fromJson(Map<String, dynamic> json) {
    final rawFlags =
        json['required_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawObjectives = json['objectives'] as List<dynamic>;
    return QuestDefinition(
      questId: json['quest_id'] as String,
      title: json['title'] as String,
      type: QuestType.fromJson(json['type'] as String),
      giverNpcId: json['giver_npc_id'] as String,
      requiredLv: (json['required_lv'] as num).toInt(),
      requiredFlags: rawFlags.map((dynamic e) => e as String).toList(),
      objectives: rawObjectives
          .map(
            (dynamic e) => QuestObjective.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      rewards: QuestRewards.fromJson(json['rewards'] as Map<String, dynamic>),
      description: json['description'] as String,
    );
  }

  final String questId;
  final String title;
  final QuestType type;
  final String giverNpcId;
  final int requiredLv;
  final List<String> requiredFlags;
  final List<QuestObjective> objectives;
  final QuestRewards rewards;
  final String description;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'quest_id': questId,
      'title': title,
      'type': type.jsonValue,
      'giver_npc_id': giverNpcId,
      'required_lv': requiredLv,
      'required_flags': requiredFlags,
      'objectives':
          objectives.map((QuestObjective e) => e.toJson()).toList(),
      'rewards': rewards.toJson(),
      'description': description,
    };
  }
}
