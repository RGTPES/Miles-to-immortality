import 'package:miles_to_immortality/domain/models/enemy_definition.dart';
import 'package:miles_to_immortality/domain/models/item_definition.dart';
import 'package:miles_to_immortality/domain/models/node_definition.dart';
import 'package:miles_to_immortality/domain/models/npc_definition.dart';
import 'package:miles_to_immortality/domain/models/quest_definition.dart';
import 'package:miles_to_immortality/domain/models/recipe_definition.dart';
import 'package:miles_to_immortality/domain/models/stats_progression.dart';
import 'package:miles_to_immortality/domain/models/world_map_definition.dart';

/// Immutable in-memory catalog of all 7 static JSON datasets.
class GameCatalog {
  GameCatalog({
    required this.statsProgression,
    required List<NodeDefinition> nodes,
    required List<QuestDefinition> quests,
    required List<NpcDefinition> npcs,
    required List<ItemDefinition> items,
    required List<RecipeDefinition> recipes,
    required List<EnemyDefinition> enemies,
    this.worldMap = WorldMapDefinition.empty,
  })  : nodes = List<NodeDefinition>.unmodifiable(nodes),
        quests = List<QuestDefinition>.unmodifiable(quests),
        npcs = List<NpcDefinition>.unmodifiable(npcs),
        items = List<ItemDefinition>.unmodifiable(items),
        recipes = List<RecipeDefinition>.unmodifiable(recipes),
        enemies = List<EnemyDefinition>.unmodifiable(enemies),
        nodesById = Map<String, NodeDefinition>.unmodifiable(<String, NodeDefinition>{
          for (final n in nodes) n.nodeId: n,
        }),
        questsById = Map<String, QuestDefinition>.unmodifiable(<String, QuestDefinition>{
          for (final q in quests) q.questId: q,
        }),
        npcsById = Map<String, NpcDefinition>.unmodifiable(<String, NpcDefinition>{
          for (final npc in npcs) npc.npcId: npc,
        }),
        itemsById = Map<String, ItemDefinition>.unmodifiable(<String, ItemDefinition>{
          for (final item in items) item.itemId: item,
        }),
        recipesById = Map<String, RecipeDefinition>.unmodifiable(<String, RecipeDefinition>{
          for (final recipe in recipes) recipe.recipeId: recipe,
        }),
        enemiesById = Map<String, EnemyDefinition>.unmodifiable(<String, EnemyDefinition>{
          for (final enemy in enemies) enemy.enemyId: enemy,
        });

  final StatsProgressionConfig statsProgression;
  final List<NodeDefinition> nodes;
  final List<QuestDefinition> quests;
  final List<NpcDefinition> npcs;
  final List<ItemDefinition> items;
  final List<RecipeDefinition> recipes;
  final List<EnemyDefinition> enemies;
  final WorldMapDefinition worldMap;

  final Map<String, NodeDefinition> nodesById;
  final Map<String, QuestDefinition> questsById;
  final Map<String, NpcDefinition> npcsById;
  final Map<String, ItemDefinition> itemsById;
  final Map<String, RecipeDefinition> recipesById;
  final Map<String, EnemyDefinition> enemiesById;
}
