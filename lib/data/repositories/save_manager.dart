import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Persists [PlayerState] offline via Hive with auto-save and safe fallback recovery.
class SaveManager {
  SaveManager.fromBox(this._box);

  static const String boxName = 'miles_to_immortality_save';
  static const String playerStateKey = 'player_state_v1';

  final Box<String> _box;

  /// Initializes Hive for Flutter and opens the player save box.
  static Future<SaveManager> open() async {
    await Hive.initFlutter();
    final box = await Hive.openBox<String>(boxName);
    return SaveManager.fromBox(box);
  }

  /// Writes [state] immediately to local Hive storage.
  Future<void> save(PlayerState state) async {
    final encoded = jsonEncode(state.toJson());
    await _box.put(playerStateKey, encoded);
  }

  /// Loads the saved [PlayerState], returning `null` if absent or corrupted.
  PlayerState? load() {
    final raw = _box.get(playerStateKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return PlayerState.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Loads an existing save or creates a fresh Lv 1 [PlayerState].
  PlayerState loadOrCreateDefault({required String initialDate}) {
    return load() ?? PlayerState.initial(initialDate: initialDate);
  }

  /// Clears saved state from local storage.
  Future<void> clear() async {
    await _box.delete(playerStateKey);
  }
}
