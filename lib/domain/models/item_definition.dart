/// Item classification aligned with SRS v1.1.
enum ItemCategory {
  equipment('equipment'),
  consumable('consumable'),
  material('material'),
  questItem('quest_item');

  const ItemCategory(this.jsonValue);
  final String jsonValue;

  static ItemCategory fromJson(String value) {
    return ItemCategory.values.firstWhere(
      (ItemCategory e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown ItemCategory: $value'),
    );
  }
}

/// Fixed 3 equipment slots for MVP Phase 1.
enum EquipSlot {
  weapon('weapon'),
  armor('armor'),
  accessory('accessory');

  const EquipSlot(this.jsonValue);
  final String jsonValue;

  static EquipSlot fromJson(String value) {
    return EquipSlot.values.firstWhere(
      (EquipSlot e) => e.jsonValue == value,
      orElse: () => throw FormatException('Unknown EquipSlot: $value'),
    );
  }
}

/// Minimum player level and attribute requirements to equip an item.
class ItemRequirements {
  const ItemRequirements({
    required this.lv,
    required this.reqStr,
    required this.reqDex,
  });

  factory ItemRequirements.fromJson(Map<String, dynamic> json) {
    return ItemRequirements(
      lv: (json['lv'] as num).toInt(),
      reqStr: (json['req_str'] as num).toInt(),
      reqDex: (json['req_dex'] as num).toInt(),
    );
  }

  final int lv;
  final int reqStr;
  final int reqDex;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'lv': lv,
      'req_str': reqStr,
      'req_dex': reqDex,
    };
  }
}

/// Flat combat stat modifiers granted by an equipped item.
class StatsBonus {
  const StatsBonus({
    required this.atk,
    required this.def,
    required this.maxHp,
    required this.spd,
  });

  factory StatsBonus.fromJson(Map<String, dynamic> json) {
    return StatsBonus(
      atk: (json['atk'] as num).toInt(),
      def: (json['def'] as num).toInt(),
      maxHp: (json['max_hp'] as num).toInt(),
      spd: (json['spd'] as num).toInt(),
    );
  }

  static const StatsBonus zero = StatsBonus(atk: 0, def: 0, maxHp: 0, spd: 0);

  final int atk;
  final int def;
  final int maxHp;
  final int spd;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'atk': atk,
      'def': def,
      'max_hp': maxHp,
      'spd': spd,
    };
  }
}

/// Immediate out-of-combat effects when using a consumable item.
class ConsumableEffect {
  const ConsumableEffect({
    required this.healHp,
    required this.grantExp,
    required this.grantStatPoints,
  });

  factory ConsumableEffect.fromJson(Map<String, dynamic> json) {
    return ConsumableEffect(
      healHp: (json['heal_hp'] as num).toInt(),
      grantExp: (json['grant_exp'] as num).toInt(),
      grantStatPoints: (json['grant_stat_points'] as num).toInt(),
    );
  }

  final int healHp;
  final int grantExp;
  final int grantStatPoints;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'heal_hp': healHp,
      'grant_exp': grantExp,
      'grant_stat_points': grantStatPoints,
    };
  }
}

/// Static item definition loaded from `assets/data/items.json`.
class ItemDefinition {
  const ItemDefinition({
    required this.itemId,
    required this.name,
    required this.category,
    required this.equipSlot,
    required this.requirements,
    required this.statsBonus,
    required this.consumableEffect,
    required this.sellPrice,
    required this.description,
  });

  factory ItemDefinition.fromJson(Map<String, dynamic> json) {
    final slotRaw = json['equip_slot'] as String?;
    final reqRaw = json['requirements'] as Map<String, dynamic>?;
    final bonusRaw = json['stats_bonus'] as Map<String, dynamic>?;
    final effectRaw = json['consumable_effect'] as Map<String, dynamic>?;

    return ItemDefinition(
      itemId: json['item_id'] as String,
      name: json['name'] as String,
      category: ItemCategory.fromJson(json['category'] as String),
      equipSlot: slotRaw != null ? EquipSlot.fromJson(slotRaw) : null,
      requirements: reqRaw != null ? ItemRequirements.fromJson(reqRaw) : null,
      statsBonus: bonusRaw != null ? StatsBonus.fromJson(bonusRaw) : null,
      consumableEffect:
          effectRaw != null ? ConsumableEffect.fromJson(effectRaw) : null,
      sellPrice: (json['sell_price'] as num).toInt(),
      description: json['description'] as String,
    );
  }

  final String itemId;
  final String name;
  final ItemCategory category;
  final EquipSlot? equipSlot;
  final ItemRequirements? requirements;
  final StatsBonus? statsBonus;
  final ConsumableEffect? consumableEffect;
  final int sellPrice;
  final String description;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'item_id': itemId,
      'name': name,
      'category': category.jsonValue,
      'equip_slot': equipSlot?.jsonValue,
      'requirements': requirements?.toJson(),
      'stats_bonus': statsBonus?.toJson(),
      'consumable_effect': consumableEffect?.toJson(),
      'sell_price': sellPrice,
      'description': description,
    };
  }
}
