import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Exception thrown when static game data assets fail to load or decode.
class DataLoadException implements Exception {
  const DataLoadException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? 'DataLoadException: $message' : 'DataLoadException: $message ($cause)';
}

/// Loads all 8 read-only static JSON datasets from `assets/data/`.
class AssetDataRepository {
  AssetDataRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String statsProgressionPath =
      'assets/data/stats_progression.json';
  static const String nodesPath = 'assets/data/nodes.json';
  static const String questsPath = 'assets/data/quests.json';
  static const String npcsPath = 'assets/data/npcs.json';
  static const String itemsPath = 'assets/data/items.json';
  static const String recipesPath = 'assets/data/recipes.json';
  static const String enemiesPath = 'assets/data/enemies.json';
  static const String worldMapPath = 'assets/data/world_map.json';

  final AssetBundle _bundle;

  Future<GameCatalog> loadCatalog() async {
    try {
      final results = await Future.wait<String>(<Future<String>>[
        _bundle.loadString(statsProgressionPath),
        _bundle.loadString(nodesPath),
        _bundle.loadString(questsPath),
        _bundle.loadString(npcsPath),
        _bundle.loadString(itemsPath),
        _bundle.loadString(recipesPath),
        _bundle.loadString(enemiesPath),
        _bundle.loadString(worldMapPath),
      ]);

      final statsMap = _decodeMap(results[0], statsProgressionPath);
      final nodesList = _decodeList(results[1], nodesPath);
      final questsList = _decodeList(results[2], questsPath);
      final npcsList = _decodeList(results[3], npcsPath);
      final itemsList = _decodeList(results[4], itemsPath);
      final recipesList = _decodeList(results[5], recipesPath);
      final enemiesList = _decodeList(results[6], enemiesPath);
      final worldMapJson = _decodeMap(results[7], worldMapPath);

      return GameCatalog(
        statsProgression: StatsProgressionConfig.fromJson(statsMap),
        nodes: nodesList
            .map((Map<String, dynamic> e) => NodeDefinition.fromJson(e))
            .toList(),
        quests: questsList
            .map((Map<String, dynamic> e) => QuestDefinition.fromJson(e))
            .toList(),
        npcs: npcsList
            .map((Map<String, dynamic> e) => NpcDefinition.fromJson(e))
            .toList(),
        items: itemsList
            .map((Map<String, dynamic> e) => ItemDefinition.fromJson(e))
            .toList(),
        recipes: recipesList
            .map((Map<String, dynamic> e) => RecipeDefinition.fromJson(e))
            .toList(),
        enemies: enemiesList
            .map((Map<String, dynamic> e) => EnemyDefinition.fromJson(e))
            .toList(),
        worldMap: WorldMapDefinition.fromJson(worldMapJson),
      );
    } on DataLoadException {
      rethrow;
    } catch (error) {
      throw DataLoadException('Failed to load static game catalog', error);
    }
  }

  Map<String, dynamic> _decodeMap(String raw, String path) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw DataLoadException('Expected JSON object in $path');
    }
    return decoded;
  }

  List<Map<String, dynamic>> _decodeList(String raw, String path) {
    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic>) {
      throw DataLoadException('Expected JSON array in $path');
    }
    return decoded.map((dynamic e) {
      if (e is! Map<String, dynamic>) {
        throw DataLoadException('Expected JSON object element in $path');
      }
      return e;
    }).toList();
  }
}
