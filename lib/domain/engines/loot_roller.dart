import 'dart:math';

import 'package:miles_to_immortality/domain/models/models.dart';

/// Output of rolling a loot table with pity protection.
class LootRollResult {
  const LootRollResult({
    required this.droppedItems,
    required this.pityCounters,
  });

  final List<ItemQuantity> droppedItems;
  final Map<String, int> pityCounters;
}

/// Shared pure-Dart helper for rolling `loot_table` entries with `pity_counters`.
class LootRoller {
  const LootRoller._();

  static LootRollResult roll({
    required String sourceId,
    required List<LootDropEntry> lootTable,
    required Map<String, int> pityCounters,
    required Random random,
    double dropRateBonus = 0.0,
    int bonusQty = 0,
  }) {
    final nextCounters = Map<String, int>.from(pityCounters);
    final drops = <ItemQuantity>[];

    for (final entry in lootTable) {
      final key = '$sourceId:${entry.itemId}';
      final misses = nextCounters[key] ?? 0;
      final effectiveRate = (entry.dropRate + dropRateBonus).clamp(0.0, 1.0);
      final hitByChance = random.nextDouble() < effectiveRate;
      final hitByPity = entry.pityLimit > 0 && (misses + 1) >= entry.pityLimit;

      if (hitByChance || hitByPity) {
        final span = entry.maxQty - entry.minQty;
        final baseQty = span <= 0
            ? entry.minQty
            : entry.minQty + random.nextInt(span + 1);
        final qty = baseQty + (bonusQty > 0 ? bonusQty : 0);
        drops.add(ItemQuantity(itemId: entry.itemId, quantity: qty));
        nextCounters[key] = 0;
      } else {
        nextCounters[key] = misses + 1;
      }
    }

    return LootRollResult(
      droppedItems: drops,
      pityCounters: nextCounters,
    );
  }
}
