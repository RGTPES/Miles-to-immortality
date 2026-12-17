/// Defines a probabilistic loot drop with pity protection.
class LootDropEntry {
  const LootDropEntry({
    required this.itemId,
    required this.dropRate,
    required this.minQty,
    required this.maxQty,
    required this.pityLimit,
  });

  factory LootDropEntry.fromJson(Map<String, dynamic> json) {
    return LootDropEntry(
      itemId: json['item_id'] as String,
      dropRate: (json['drop_rate'] as num).toDouble(),
      minQty: (json['min_qty'] as num).toInt(),
      maxQty: (json['max_qty'] as num).toInt(),
      pityLimit: (json['pity_limit'] as num).toInt(),
    );
  }

  final String itemId;
  final double dropRate;
  final int minQty;
  final int maxQty;
  final int pityLimit;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'item_id': itemId,
      'drop_rate': dropRate,
      'min_qty': minQty,
      'max_qty': maxQty,
      'pity_limit': pityLimit,
    };
  }
}
