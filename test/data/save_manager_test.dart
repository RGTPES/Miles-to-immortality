import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:miles_to_immortality/data/repositories/save_manager.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  late Directory tempDir;
  late Box<String> box;
  late SaveManager saveManager;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mti_save_test_');
    Hive.init(tempDir.path);
    box = await Hive.openBox<String>('test_player_state_box');
    saveManager = SaveManager.fromBox(box);
  });

  tearDown(() async {
    await box.close();
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('SaveManager', () {
    test('saves and loads PlayerState reliably with auto-save', () async {
      final initial = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        silver: 88,
        currentAp: 7,
        storyFlags: const <String>['flag_met_truong_thon'],
      );

      await saveManager.save(initial);
      final loaded = saveManager.load();

      expect(loaded, isNotNull);
      expect(loaded!.silver, 88);
      expect(loaded.currentAp, 7);
      expect(loaded.storyFlags, contains('flag_met_truong_thon'));
    });

    test('falls back safely to initial state when save data is missing or corrupted', () async {
      final defaultState = saveManager.loadOrCreateDefault(
        initialDate: '2026-12-17',
      );
      expect(defaultState.lv, 1);
      expect(defaultState.currentNodeId, 'node_01_thanh_khe_thon');

      await box.put(SaveManager.playerStateKey, '{corrupted_json');
      final recovered = saveManager.loadOrCreateDefault(
        initialDate: '2026-12-17',
      );
      expect(recovered.lv, 1);
      expect(recovered.silver, 0);
    });
  });
}
