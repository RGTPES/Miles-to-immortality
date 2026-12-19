import 'dart:math';

import 'package:miles_to_immortality/domain/engines/cultivation_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Result wrapper for inventory, equipment, and market operations.
class InventoryActionResult {
  const InventoryActionResult({
    required this.success,
    required this.state,
    required this.message,
  });

  final bool success;
  final PlayerState state;
  final String message;
}

/// Pure-Dart engine managing inventory stacking, consumables, selling, and 3 equipment slots.
class InventoryEngine {
  const InventoryEngine();

  static const CultivationEngine _cultivationEngine = CultivationEngine();

  /// Returns total quantity of [itemId] owned in inventory (not counting equipped slots).
  int countItem(PlayerState state, String itemId) {
    var total = 0;
    for (final entry in state.inventory) {
      if (entry.itemId == itemId) {
        total += entry.quantity;
      }
    }
    return total;
  }

  /// Adds [quantity] of [item] to inventory, stacking non-equipment items and separating equipment instances.
  PlayerState addItem({
    required PlayerState state,
    required ItemDefinition item,
    required int quantity,
  }) {
    if (quantity <= 0) {
      return state;
    }

    final nextInventory = List<InventoryEntry>.from(state.inventory);
    if (item.category == ItemCategory.equipment) {
      for (var i = 0; i < quantity; i++) {
        final instanceId = _nextEquipmentInstanceId(nextInventory, item.itemId);
        nextInventory.add(
          InventoryEntry(
            instanceId: instanceId,
            itemId: item.itemId,
            quantity: 1,
          ),
        );
      }
    } else {
      final index = nextInventory.indexWhere(
        (InventoryEntry e) => e.itemId == item.itemId,
      );
      if (index >= 0) {
        final existing = nextInventory[index];
        nextInventory[index] = existing.copyWith(
          quantity: existing.quantity + quantity,
        );
      } else {
        nextInventory.add(
          InventoryEntry(
            instanceId: 'stack_${item.itemId}',
            itemId: item.itemId,
            quantity: quantity,
          ),
        );
      }
    }

    return state.copyWith(inventory: nextInventory);
  }

  /// Removes [quantity] of [itemId] across inventory entries. Returns null if insufficient.
  PlayerState? removeItemById({
    required PlayerState state,
    required String itemId,
    required int quantity,
  }) {
    if (quantity < 0) {
      return null;
    }
    if (quantity == 0) {
      return state;
    }
    if (countItem(state, itemId) < quantity) {
      return null;
    }

    var remaining = quantity;
    final nextInventory = <InventoryEntry>[];
    for (final entry in state.inventory) {
      if (entry.itemId != itemId || remaining <= 0) {
        nextInventory.add(entry);
        continue;
      }
      if (entry.quantity > remaining) {
        nextInventory.add(entry.copyWith(quantity: entry.quantity - remaining));
        remaining = 0;
      } else {
        remaining -= entry.quantity;
      }
    }
    return state.copyWith(inventory: nextInventory);
  }

  /// Uses a consumable item out of combat, applying heal/exp/stat point effects.
  InventoryActionResult useConsumable({
    required PlayerState state,
    required String instanceId,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
  }) {
    final index = state.inventory.indexWhere(
      (InventoryEntry e) => e.instanceId == instanceId,
    );
    if (index < 0) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Không tìm thấy vật phẩm trong túi.',
      );
    }

    final entry = state.inventory[index];
    final item = itemsById[entry.itemId];
    if (item == null ||
        item.category != ItemCategory.consumable ||
        item.consumableEffect == null) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Vật phẩm này không thể sử dụng trực tiếp.',
      );
    }

    final effect = item.consumableEffect!;
    final stats = _cultivationEngine.computeDerivedStats(
      state: state,
      progression: progression,
      itemsById: itemsById,
    );
    final nextHp = min(stats.maxHp, state.currentHp + effect.healHp);
    final nextInventory = _consumeAtIndex(state.inventory, index, 1);

    return InventoryActionResult(
      success: true,
      state: state.copyWith(
        currentHp: nextHp,
        currentExp: state.currentExp + effect.grantExp,
        unspentStatPoints: state.unspentStatPoints + effect.grantStatPoints,
        inventory: nextInventory,
      ),
      message: 'Đã sử dụng ${item.name}.',
    );
  }

  /// Sells [quantity] of an inventory entry; blocks selling quest items.
  InventoryActionResult sellItem({
    required PlayerState state,
    required String instanceId,
    required int quantity,
    required Map<String, ItemDefinition> itemsById,
  }) {
    if (quantity <= 0) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Số lượng bán không hợp lệ.',
      );
    }
    final index = state.inventory.indexWhere(
      (InventoryEntry e) => e.instanceId == instanceId,
    );
    if (index < 0) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Không tìm thấy vật phẩm.',
      );
    }

    final entry = state.inventory[index];
    if (entry.quantity < quantity) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Không đủ số lượng để bán.',
      );
    }

    final item = itemsById[entry.itemId];
    if (item == null || item.category == ItemCategory.questItem) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Không thể bán vật phẩm nhiệm vụ.',
      );
    }

    final nextInventory = _consumeAtIndex(state.inventory, index, quantity);
    final gainedSilver = item.sellPrice * quantity;
    return InventoryActionResult(
      success: true,
      state: state.copyWith(
        silver: state.silver + gainedSilver,
        inventory: nextInventory,
      ),
      message: 'Đã bán ${item.name} x$quantity nhận $gainedSilver Bạc.',
    );
  }

  /// Returns true when [item] is equippable and [state]/[derivedStats] satisfy its requirements.
  bool canEquipItem({
    required PlayerState state,
    required ItemDefinition item,
    required DerivedStats derivedStats,
  }) {
    if (item.category != ItemCategory.equipment || item.equipSlot == null) {
      return false;
    }
    final req = item.requirements;
    if (req == null) {
      return true;
    }
    return state.lv >= req.lv &&
        derivedStats.str >= req.reqStr &&
        derivedStats.dex >= req.reqDex;
  }

  /// Equips an item if `lv`, `req_str`, and `req_dex` are satisfied, swapping any previous piece back to inventory.
  InventoryActionResult equipItem({
    required PlayerState state,
    required String instanceId,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
  }) {
    final index = state.inventory.indexWhere(
      (InventoryEntry e) => e.instanceId == instanceId,
    );
    if (index < 0) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Không tìm thấy trang bị trong túi.',
      );
    }

    final entry = state.inventory[index];
    final item = itemsById[entry.itemId];
    if (item == null ||
        item.category != ItemCategory.equipment ||
        item.equipSlot == null) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Vật phẩm này không phải trang bị.',
      );
    }

    final derived = _cultivationEngine.computeDerivedStats(
      state: state,
      progression: progression,
      itemsById: itemsById,
    );
    if (!canEquipItem(state: state, item: item, derivedStats: derived)) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Chưa đủ cấp độ hoặc thuộc tính để trang bị ${item.name}.',
      );
    }

    final slot = item.equipSlot!;
    final previousId = state.equippedItems[slot];
    var workingState = state.copyWith(
      inventory: _consumeAtIndex(state.inventory, index, 1),
      equippedItems: <EquipSlot, String?>{
        ...state.equippedItems,
        slot: item.itemId,
      },
    );

    if (previousId != null && itemsById[previousId] != null) {
      workingState = addItem(
        state: workingState,
        item: itemsById[previousId]!,
        quantity: 1,
      );
    }

    final newStats = _cultivationEngine.computeDerivedStats(
      state: workingState,
      progression: progression,
      itemsById: itemsById,
    );
    final clampedHp = min(workingState.currentHp, newStats.maxHp);

    return InventoryActionResult(
      success: true,
      state: workingState.copyWith(currentHp: clampedHp),
      message: 'Đã trang bị ${item.name}.',
    );
  }

  /// Unequips an item from [slot] and returns it to inventory.
  InventoryActionResult unequipItem({
    required PlayerState state,
    required EquipSlot slot,
    required StatsProgressionConfig progression,
    required Map<String, ItemDefinition> itemsById,
  }) {
    final equippedId = state.equippedItems[slot];
    if (equippedId == null) {
      return InventoryActionResult(
        success: false,
        state: state,
        message: 'Ô trang bị hiện đang trống.',
      );
    }

    final item = itemsById[equippedId];
    var workingState = state.copyWith(
      equippedItems: <EquipSlot, String?>{
        ...state.equippedItems,
        slot: null,
      },
    );
    if (item != null) {
      workingState = addItem(state: workingState, item: item, quantity: 1);
    }

    final newStats = _cultivationEngine.computeDerivedStats(
      state: workingState,
      progression: progression,
      itemsById: itemsById,
    );
    return InventoryActionResult(
      success: true,
      state: workingState.copyWith(
        currentHp: min(workingState.currentHp, newStats.maxHp),
      ),
      message: 'Đã tháo trang bị.',
    );
  }

  String _nextEquipmentInstanceId(
    List<InventoryEntry> inventory,
    String itemId,
  ) {
    var suffix = inventory.length + 1;
    var candidate = 'eq_${itemId}_$suffix';
    while (inventory.any((InventoryEntry e) => e.instanceId == candidate)) {
      suffix++;
      candidate = 'eq_${itemId}_$suffix';
    }
    return candidate;
  }

  List<InventoryEntry> _consumeAtIndex(
    List<InventoryEntry> inventory,
    int index,
    int quantity,
  ) {
    final next = List<InventoryEntry>.from(inventory);
    final entry = next[index];
    if (entry.quantity > quantity) {
      next[index] = entry.copyWith(quantity: entry.quantity - quantity);
    } else {
      next.removeAt(index);
    }
    return next;
  }
}
