import 'package:miles_to_immortality/domain/models/item_quantity.dart';

/// Cultivation EXP reward configuration for daily step milestones and secluded cultivation.
class StepRewardsConfig {
  const StepRewardsConfig({
    required this.milestone1000Exp,
    required this.milestone2000Exp,
    required this.secludedCultivationExpPerAp,
  });

  factory StepRewardsConfig.fromJson(Map<String, dynamic> json) {
    return StepRewardsConfig(
      milestone1000Exp: (json['milestone_1000_exp'] as num).toInt(),
      milestone2000Exp: (json['milestone_2000_exp'] as num).toInt(),
      secludedCultivationExpPerAp:
          (json['secluded_cultivation_exp_per_ap'] as num).toInt(),
    );
  }

  final int milestone1000Exp;
  final int milestone2000Exp;
  final int secludedCultivationExpPerAp;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'milestone_1000_exp': milestone1000Exp,
      'milestone_2000_exp': milestone2000Exp,
      'secluded_cultivation_exp_per_ap': secludedCultivationExpPerAp,
    };
  }
}

/// Base attributes granted at a specific cultivation level.
class BaseStats {
  const BaseStats({
    required this.str,
    required this.dex,
    required this.con,
    required this.spi,
  });

  factory BaseStats.fromJson(Map<String, dynamic> json) {
    return BaseStats(
      str: (json['str'] as num).toInt(),
      dex: (json['dex'] as num).toInt(),
      con: (json['con'] as num).toInt(),
      spi: (json['spi'] as num).toInt(),
    );
  }

  final int str;
  final int dex;
  final int con;
  final int spi;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'str': str,
      'dex': dex,
      'con': con,
      'spi': spi,
    };
  }
}

/// Progression definition for a single level (Lv 1..Lv 9).
class LevelProgression {
  const LevelProgression({
    required this.lv,
    required this.realmName,
    required this.requiredExp,
    required this.requiredItems,
    required this.baseStats,
    required this.freeStatPoints,
  });

  factory LevelProgression.fromJson(Map<String, dynamic> json) {
    final rawItems = json['required_items'] as List<dynamic>;
    return LevelProgression(
      lv: (json['lv'] as num).toInt(),
      realmName: json['realm_name'] as String,
      requiredExp: (json['required_exp'] as num).toInt(),
      requiredItems: rawItems
          .map((dynamic e) => ItemQuantity.fromJson(e as Map<String, dynamic>))
          .toList(),
      baseStats: BaseStats.fromJson(json['base_stats'] as Map<String, dynamic>),
      freeStatPoints: (json['free_stat_points'] as num).toInt(),
    );
  }

  final int lv;
  final String realmName;
  final int requiredExp;
  final List<ItemQuantity> requiredItems;
  final BaseStats baseStats;
  final int freeStatPoints;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'lv': lv,
      'realm_name': realmName,
      'required_exp': requiredExp,
      'required_items':
          requiredItems.map((ItemQuantity e) => e.toJson()).toList(),
      'base_stats': baseStats.toJson(),
      'free_stat_points': freeStatPoints,
    };
  }
}

/// Root configuration loaded from `assets/data/stats_progression.json`.
class StatsProgressionConfig {
  const StatsProgressionConfig({
    required this.stepRewards,
    required this.levels,
  });

  factory StatsProgressionConfig.fromJson(Map<String, dynamic> json) {
    final rawLevels = json['levels'] as List<dynamic>;
    return StatsProgressionConfig(
      stepRewards: StepRewardsConfig.fromJson(
        json['step_rewards'] as Map<String, dynamic>,
      ),
      levels: rawLevels
          .map(
            (dynamic e) => LevelProgression.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  final StepRewardsConfig stepRewards;
  final List<LevelProgression> levels;

  LevelProgression? levelFor(int lv) {
    for (final level in levels) {
      if (level.lv == lv) {
        return level;
      }
    }
    return null;
  }

  LevelProgression? nextLevelAfter(int lv) {
    return levelFor(lv + 1);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'step_rewards': stepRewards.toJson(),
      'levels': levels.map((LevelProgression e) => e.toJson()).toList(),
    };
  }
}
