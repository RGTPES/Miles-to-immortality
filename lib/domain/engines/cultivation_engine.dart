import 'package:miles_to_immortality/domain/models/models.dart';

/// Base attributes that can be inspected or upgraded.
enum AllocatableAttribute { str, dex, con, spi }

/// Result wrapper for cultivation actions.
class CultivationActionResult {
  const CultivationActionResult({
    required this.success,
    required this.state,
    required this.message,
  });

  final bool success;
  final PlayerState state;
  final String message;
}

/// Pure-Dart engine handling derived stats, stat allocation, secluded cultivation, and breakthrough.
class CultivationEngine {
  const CultivationEngine();

  static const int minSecludedAp = 1;
  static const int maxSecludedAp = 5;

  /// Previews cultivation EXP gained when spending [apToSpend] AP in secluded cultivation.
  /// Returns `0` if [apToSpend] is outside `[minSecludedAp, maxSecludedAp]`.
  int previewSecludedExp({
    required int apToSpend,
    required StatsProgressionConfig progression,
  }) {
    if (apToSpend < minSecludedAp || apToSpend > maxSecludedAp) {
      return 0;
    }
    return apToSpend * progression.stepRewards.secludedCultivationExpPerAp;
  }

  /// Computes integer derived stats from base level stats, free bonuses, and equipped items.
  DerivedStats computeDerivedStats({
    required PlayerState state,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
  }) {
    final levelData = progression.levelFor(state.lv) ?? progression.levels.first;
    final str = levelData.baseStats.str + state.bonusStr;
    final dex = levelData.baseStats.dex + state.bonusDex;
    final con = levelData.baseStats.con + state.bonusCon;
    final spi = levelData.baseStats.spi;

    var equipAtk = 0;
    var equipDef = 0;
    var equipMaxHp = 0;
    var equipSpd = 0;

    for (final itemId in state.equippedItems.values) {
      if (itemId == null) {
        continue;
      }
      final bonus = itemsById[itemId]?.statsBonus;
      if (bonus == null) {
        continue;
      }
      equipAtk += bonus.atk;
      equipDef += bonus.def;
      equipMaxHp += bonus.maxHp;
      equipSpd += bonus.spd;
    }

    final maxHp = 10 + (con * 5) + equipMaxHp;
    final atk = str + equipAtk;
    final def = (con ~/ 2) + equipDef;
    final spd = dex + equipSpd;

    return DerivedStats(
      str: str,
      dex: dex,
      con: con,
      spi: spi,
      maxHp: maxHp < 1 ? 1 : maxHp,
      atk: atk,
      def: def,
      spd: spd,
    );
  }

  /// Allocates 1 free stat point into `str`, `dex`, or `con`.
  CultivationActionResult allocateStatPoint({
    required PlayerState state,
    required AllocatableAttribute attribute,
  }) {
    if (state.unspentStatPoints <= 0) {
      return CultivationActionResult(
        success: false,
        state: state,
        message: 'Không đủ điểm tiềm năng tự do.',
      );
    }
    if (attribute == AllocatableAttribute.spi) {
      return CultivationActionResult(
        success: false,
        state: state,
        message: 'Không thể tự cộng điểm Linh Lực.',
      );
    }

    final nextState = switch (attribute) {
      AllocatableAttribute.str => state.copyWith(
          bonusStr: state.bonusStr + 1,
          unspentStatPoints: state.unspentStatPoints - 1,
        ),
      AllocatableAttribute.dex => state.copyWith(
          bonusDex: state.bonusDex + 1,
          unspentStatPoints: state.unspentStatPoints - 1,
        ),
      AllocatableAttribute.con => state.copyWith(
          bonusCon: state.bonusCon + 1,
          unspentStatPoints: state.unspentStatPoints - 1,
          currentHp: state.currentHp + 5,
        ),
      AllocatableAttribute.spi => state,
    };

    return CultivationActionResult(
      success: true,
      state: nextState,
      message: 'Đã cộng 1 điểm tiềm năng.',
    );
  }

  /// Spends 1..5 AP for direct cultivation EXP.
  CultivationActionResult secludedCultivation({
    required PlayerState state,
    required int apToSpend,
    required StatsProgressionConfig progression,
  }) {
    if (apToSpend < minSecludedAp || apToSpend > maxSecludedAp) {
      return CultivationActionResult(
        success: false,
        state: state,
        message: 'Bế quan chỉ cho phép tiêu hao từ 1 đến 5 Hành Lực.',
      );
    }
    if (state.currentAp < apToSpend) {
      return CultivationActionResult(
        success: false,
        state: state,
        message: 'Không đủ Hành Lực để bế quan.',
      );
    }

    final gainedExp =
        apToSpend * progression.stepRewards.secludedCultivationExpPerAp;
    return CultivationActionResult(
      success: true,
      state: state.copyWith(
        currentAp: state.currentAp - apToSpend,
        currentExp: state.currentExp + gainedExp,
      ),
      message: 'Bế quan thành công, nhận $gainedExp Tu Vi.',
    );
  }

  /// Checks whether the player can deterministically break through to the next level.
  bool canBreakthrough({
    required PlayerState state,
    required StatsProgressionConfig progression,
  }) {
    final nextLevel = progression.nextLevelAfter(state.lv);
    if (nextLevel == null) {
      return false;
    }
    if (state.currentExp < nextLevel.requiredExp) {
      return false;
    }
    for (final req in nextLevel.requiredItems) {
      if (_countItem(state.inventory, req.itemId) < req.quantity) {
        return false;
      }
    }
    return true;
  }

  /// Breaks through deterministically (0 RNG, no failure) when requirements are met.
  CultivationActionResult attemptBreakthrough({
    required PlayerState state,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
  }) {
    final nextLevel = progression.nextLevelAfter(state.lv);
    if (nextLevel == null) {
      return CultivationActionResult(
        success: false,
        state: state,
        message: 'Đã đạt cảnh giới tối đa của Vùng 1.',
      );
    }
    if (state.currentExp < nextLevel.requiredExp) {
      return CultivationActionResult(
        success: false,
        state: state,
        message: 'Tu Vi chưa đủ để đột phá.',
      );
    }

    var updatedInventory = List<InventoryEntry>.from(state.inventory);
    for (final req in nextLevel.requiredItems) {
      if (_countItem(updatedInventory, req.itemId) < req.quantity) {
        return CultivationActionResult(
          success: false,
          state: state,
          message: 'Thiếu vật phẩm đột phá cần thiết.',
        );
      }
      updatedInventory = _deductItem(updatedInventory, req.itemId, req.quantity);
    }

    final newStr = nextLevel.baseStats.str + state.bonusStr;
    final newDex = nextLevel.baseStats.dex + state.bonusDex;
    final nextEquipped = Map<EquipSlot, String?>.from(state.equippedItems);

    for (final slot in EquipSlot.values) {
      final equippedId = nextEquipped[slot];
      if (equippedId == null) {
        continue;
      }
      final item = itemsById[equippedId];
      final req = item?.requirements;
      if (req != null &&
          (nextLevel.lv < req.lv ||
              newStr < req.reqStr ||
              newDex < req.reqDex)) {
        nextEquipped[slot] = null;
        var suffix = updatedInventory.length + 1;
        var instanceId = 'eq_${equippedId}_$suffix';
        while (updatedInventory
            .any((InventoryEntry e) => e.instanceId == instanceId)) {
          suffix++;
          instanceId = 'eq_${equippedId}_$suffix';
        }
        updatedInventory.add(
          InventoryEntry(
            instanceId: instanceId,
            itemId: equippedId,
            quantity: 1,
          ),
        );
      }
    }

    final upgraded = state.copyWith(
      lv: nextLevel.lv,
      currentExp: state.currentExp - nextLevel.requiredExp,
      unspentStatPoints: state.unspentStatPoints + nextLevel.freeStatPoints,
      equippedItems: nextEquipped,
      inventory: updatedInventory,
    );

    final newStats = computeDerivedStats(
      state: upgraded,
      progression: progression,
      itemsById: itemsById,
    );

    return CultivationActionResult(
      success: true,
      state: upgraded.copyWith(currentHp: newStats.maxHp),
      message: 'Đột phá thành công lên ${nextLevel.realmName}.',
    );
  }

  int _countItem(List<InventoryEntry> inventory, String itemId) {
    var total = 0;
    for (final entry in inventory) {
      if (entry.itemId == itemId) {
        total += entry.quantity;
      }
    }
    return total;
  }

  List<InventoryEntry> _deductItem(
    List<InventoryEntry> inventory,
    String itemId,
    int quantity,
  ) {
    var remaining = quantity;
    final next = <InventoryEntry>[];
    for (final entry in inventory) {
      if (entry.itemId != itemId || remaining <= 0) {
        next.add(entry);
        continue;
      }
      if (entry.quantity > remaining) {
        next.add(entry.copyWith(quantity: entry.quantity - remaining));
        remaining = 0;
      } else {
        remaining -= entry.quantity;
      }
    }
    return next;
  }
}
