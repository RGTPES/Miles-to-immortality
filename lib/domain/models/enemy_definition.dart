import 'package:miles_to_immortality/domain/models/loot_drop_entry.dart';

/// Combat statistics for an enemy or boss.
class EnemyStats {
  const EnemyStats({
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.spd,
    required this.critRate,
  });

  factory EnemyStats.fromJson(Map<String, dynamic> json) {
    return EnemyStats(
      maxHp: (json['max_hp'] as num).toInt(),
      atk: (json['atk'] as num).toInt(),
      def: (json['def'] as num).toInt(),
      spd: (json['spd'] as num).toInt(),
      critRate: (json['crit_rate'] as num).toDouble(),
    );
  }

  final int maxHp;
  final int atk;
  final int def;
  final int spd;
  final double critRate;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'max_hp': maxHp,
      'atk': atk,
      'def': def,
      'spd': spd,
      'crit_rate': critRate,
    };
  }
}

/// Static enemy definition loaded from `assets/data/enemies.json`.
class EnemyDefinition {
  const EnemyDefinition({
    required this.enemyId,
    required this.name,
    required this.lv,
    required this.isBoss,
    required this.stats,
    required this.silverReward,
    required this.expReward,
    required this.lootTable,
    this.onDefeatFlags = const <String>[],
  });

  factory EnemyDefinition.fromJson(Map<String, dynamic> json) {
    final rawLoot = json['loot_table'] as List<dynamic>? ?? const <dynamic>[];
    final rawOnDefeatFlags =
        json['on_defeat_flags'] as List<dynamic>? ?? const <dynamic>[];
    return EnemyDefinition(
      enemyId: json['enemy_id'] as String,
      name: json['name'] as String,
      lv: (json['lv'] as num).toInt(),
      isBoss: json['is_boss'] as bool? ?? false,
      stats: EnemyStats.fromJson(json['stats'] as Map<String, dynamic>),
      silverReward: (json['silver_reward'] as num).toInt(),
      expReward: (json['exp_reward'] as num).toInt(),
      lootTable: rawLoot
          .map((dynamic e) => LootDropEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      onDefeatFlags:
          rawOnDefeatFlags.map((dynamic e) => e as String).toList(),
    );
  }

  final String enemyId;
  final String name;
  final int lv;
  final bool isBoss;
  final EnemyStats stats;
  final int silverReward;
  final int expReward;
  final List<LootDropEntry> lootTable;
  final List<String> onDefeatFlags;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'enemy_id': enemyId,
      'name': name,
      'lv': lv,
      'is_boss': isBoss,
      'stats': stats.toJson(),
      'silver_reward': silverReward,
      'exp_reward': expReward,
      'loot_table': lootTable.map((LootDropEntry e) => e.toJson()).toList(),
      'on_defeat_flags': onDefeatFlags,
    };
  }
}
