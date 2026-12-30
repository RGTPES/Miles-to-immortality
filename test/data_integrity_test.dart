import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

final RegExp _snakeCasePattern = RegExp(r'^[a-z0-9]+(?:_[a-z0-9]+)*$');

const List<String> _alwaysForbiddenLoreKeywords = <String>[
  'thiên lô',
  'mệnh tủy',
  'đại kiếp thu hoạch',
  'trái đất',
  'chuyển sinh',
];

const List<String> _node1To8ForbiddenLoreKeywords = <String>[
  'pháp bảo',
  'đan dược tiên gia',
  'đan dược',
  'linh thảo',
  'linh thạch',
  'tiên gia',
  'linh khí',
  'linh căn',
];

const Map<int, List<int>> _expectedBaseStatsByLv = <int, List<int>>{
  1: <int>[2, 2, 2, 0],
  2: <int>[3, 3, 4, 0],
  3: <int>[5, 4, 5, 0],
  4: <int>[6, 7, 6, 0],
  5: <int>[9, 8, 9, 0],
  6: <int>[11, 10, 12, 0],
  7: <int>[14, 13, 15, 0],
  8: <int>[18, 17, 19, 0],
  9: <int>[15, 15, 16, 5],
};

Map<String, dynamic> _readJsonMap(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw StateError('Missing file: $path');
  }
  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map<String, dynamic>) {
    throw StateError('Expected JSON object in $path');
  }
  return decoded;
}

List<Map<String, dynamic>> _readJsonList(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw StateError('Missing file: $path');
  }
  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! List<dynamic>) {
    throw StateError('Expected JSON array in $path');
  }
  return decoded.map((dynamic e) => e as Map<String, dynamic>).toList();
}

void _expectSnakeCase(String id, String context) {
  expect(
    _snakeCasePattern.hasMatch(id),
    isTrue,
    reason: 'ID "$id" in $context must be snake_case',
  );
}

void main() {
  late Map<String, dynamic> statsMap;
  late List<Map<String, dynamic>> rawItems;
  late List<Map<String, dynamic>> rawRecipes;
  late List<Map<String, dynamic>> rawEnemies;
  late List<Map<String, dynamic>> rawNodes;
  late List<Map<String, dynamic>> rawNpcs;
  late List<Map<String, dynamic>> rawQuests;

  late StatsProgressionConfig statsProgression;
  late List<ItemDefinition> items;
  late List<RecipeDefinition> recipes;
  late List<EnemyDefinition> enemies;
  late List<NodeDefinition> nodes;
  late List<NpcDefinition> npcs;
  late List<QuestDefinition> quests;
  late GameCatalog catalog;

  setUpAll(() {
    statsMap = _readJsonMap('assets/data/stats_progression.json');
    rawItems = _readJsonList('assets/data/items.json');
    rawRecipes = _readJsonList('assets/data/recipes.json');
    rawEnemies = _readJsonList('assets/data/enemies.json');
    rawNodes = _readJsonList('assets/data/nodes.json');
    rawNpcs = _readJsonList('assets/data/npcs.json');
    rawQuests = _readJsonList('assets/data/quests.json');

    statsProgression = StatsProgressionConfig.fromJson(statsMap);
    items = rawItems
        .map((Map<String, dynamic> e) => ItemDefinition.fromJson(e))
        .toList();
    recipes = rawRecipes
        .map((Map<String, dynamic> e) => RecipeDefinition.fromJson(e))
        .toList();
    enemies = rawEnemies
        .map((Map<String, dynamic> e) => EnemyDefinition.fromJson(e))
        .toList();
    nodes = rawNodes
        .map((Map<String, dynamic> e) => NodeDefinition.fromJson(e))
        .toList();
    npcs = rawNpcs
        .map((Map<String, dynamic> e) => NpcDefinition.fromJson(e))
        .toList();
    quests = rawQuests
        .map((Map<String, dynamic> e) => QuestDefinition.fromJson(e))
        .toList();

    catalog = GameCatalog(
      statsProgression: statsProgression,
      nodes: nodes,
      quests: quests,
      npcs: npcs,
      items: items,
      recipes: recipes,
      enemies: enemies,
    );
  });

  group('7 JSON datasets integrity & cross-references', () {
    test('parses all 7 datasets cleanly with unique snake_case IDs', () {
      expect(catalog.items.length, rawItems.length);
      expect(catalog.recipes.length, rawRecipes.length);
      expect(catalog.enemies.length, rawEnemies.length);
      expect(catalog.nodes.length, rawNodes.length);
      expect(catalog.npcs.length, rawNpcs.length);
      expect(catalog.quests.length, rawQuests.length);

      expect(catalog.itemsById.length, items.length);
      expect(catalog.recipesById.length, recipes.length);
      expect(catalog.enemiesById.length, enemies.length);
      expect(catalog.nodesById.length, nodes.length);
      expect(catalog.npcsById.length, npcs.length);
      expect(catalog.questsById.length, quests.length);

      for (final item in items) {
        _expectSnakeCase(item.itemId, 'items.json');
      }
      for (final recipe in recipes) {
        _expectSnakeCase(recipe.recipeId, 'recipes.json');
      }
      for (final enemy in enemies) {
        _expectSnakeCase(enemy.enemyId, 'enemies.json');
        for (final flag in enemy.onDefeatFlags) {
          _expectSnakeCase(flag, 'enemies.json (${enemy.enemyId})');
        }
      }
      for (final node in nodes) {
        _expectSnakeCase(node.nodeId, 'nodes.json');
        for (final flag in node.requiredFlags) {
          _expectSnakeCase(flag, 'nodes.json (${node.nodeId})');
        }
        for (final act in node.gatherActivities) {
          _expectSnakeCase(act.activityId, 'nodes.json (${node.nodeId})');
        }
        for (final ev in node.secretEvents) {
          _expectSnakeCase(ev.eventId, 'nodes.json (${node.nodeId})');
          for (final flag in ev.requiredFlags) {
            _expectSnakeCase(flag, 'nodes.json (${ev.eventId})');
          }
          for (final flag in ev.forbiddenFlags) {
            _expectSnakeCase(flag, 'nodes.json (${ev.eventId})');
          }
          for (final choice in ev.choices) {
            _expectSnakeCase(choice.choiceId, 'nodes.json (${ev.eventId})');
            for (final flag in choice.rewards.setFlags) {
              _expectSnakeCase(flag, 'nodes.json (${choice.choiceId})');
            }
          }
        }
      }
      for (final npc in npcs) {
        _expectSnakeCase(npc.npcId, 'npcs.json');
        for (final flag in <String>[
          ...npc.requiredFlags,
          ...npc.forbiddenFlags,
        ]) {
          _expectSnakeCase(flag, 'npcs.json (${npc.npcId})');
        }
        for (final dlg in npc.dialogues) {
          _expectSnakeCase(dlg.dialogueId, 'npcs.json (${npc.npcId})');
          for (final flag in <String>[
            ...dlg.requiredFlags,
            ...dlg.forbiddenFlags,
            ...dlg.setFlags,
          ]) {
            _expectSnakeCase(flag, 'npcs.json (${dlg.dialogueId})');
          }
        }
      }
      for (final quest in quests) {
        _expectSnakeCase(quest.questId, 'quests.json');
        for (final flag in <String>[
          ...quest.requiredFlags,
          ...quest.rewards.setFlags,
        ]) {
          _expectSnakeCase(flag, 'quests.json (${quest.questId})');
        }
      }
    });

    test('recipes.json forbids ap_cost and references valid items and stations', () {
      for (final raw in rawRecipes) {
        expect(
          raw.containsKey('ap_cost'),
          isFalse,
          reason: 'Recipe ${raw['recipe_id']} must not define ap_cost',
        );
      }

      for (final recipe in recipes) {
        expect(
          recipe.station == CraftStation.yQuan ||
              recipe.station == CraftStation.tiemRen,
          isTrue,
        );
        expect(recipe.silverCost, greaterThanOrEqualTo(0));
        expect(recipe.requiredTier, inInclusiveRange(1, 8));
        expect(recipe.resultQuantity, greaterThanOrEqualTo(1));
        expect(recipe.ingredients, isNotEmpty);
        final reachableAtHub = nodes.any(
          (NodeDefinition node) =>
              node.availableStations.contains(recipe.station) &&
              recipe.requiredTier <= node.maxCraftTier,
        );
        expect(
          reachableAtHub,
          isTrue,
          reason:
              'Recipe ${recipe.recipeId} (${recipe.station.jsonValue} tier ${recipe.requiredTier}) is not craftable at any Region 1 hub',
        );
        if (recipe.station == CraftStation.tiemRen) {
          final expectedWood = recipe.requiredTier <= 2
              ? 'item_mat_go_thong'
              : (recipe.requiredTier <= 4
                  ? 'item_mat_go_lim'
                  : (recipe.requiredTier <= 6
                      ? 'item_mat_go_thiet_moc'
                      : 'item_mat_go_huyen_moc'));
          expect(
            recipe.ingredients.any((ItemQuantity ing) => ing.itemId == expectedWood),
            isTrue,
            reason:
                'Forge recipe ${recipe.recipeId} (tier ${recipe.requiredTier}) must require $expectedWood',
          );
        }
        expect(
          catalog.itemsById.containsKey(recipe.resultItemId),
          isTrue,
          reason: 'Missing result_item_id ${recipe.resultItemId} in ${recipe.recipeId}',
        );
        for (final ing in recipe.ingredients) {
          expect(ing.quantity, greaterThanOrEqualTo(1));
          expect(
            catalog.itemsById.containsKey(ing.itemId),
            isTrue,
            reason: 'Missing ingredient ${ing.itemId} in ${recipe.recipeId}',
          );
        }
      }
    });

    test('stats_progression.json matches Lv 1..9 base stats, gather_skills config, and references valid items', () {
      expect(statsProgression.gatherSkills.maxLv, 8);
      expect(statsProgression.gatherSkills.respawnSteps, greaterThan(0));
      expect(statsProgression.gatherSkills.expToNextLv.length, 7);
      expect(statsProgression.levels.length, 9);
      for (final entry in _expectedBaseStatsByLv.entries) {
        final level = statsProgression.levelFor(entry.key);
        expect(level, isNotNull, reason: 'Missing level ${entry.key}');
        final expected = entry.value;
        expect(level!.baseStats.str, expected[0], reason: 'Lv ${entry.key} str');
        expect(level.baseStats.dex, expected[1], reason: 'Lv ${entry.key} dex');
        expect(level.baseStats.con, expected[2], reason: 'Lv ${entry.key} con');
        expect(level.baseStats.spi, expected[3], reason: 'Lv ${entry.key} spi');

        for (final req in level.requiredItems) {
          expect(
            catalog.itemsById.containsKey(req.itemId),
            isTrue,
            reason: 'Missing breakthrough item ${req.itemId} at Lv ${level.lv}',
          );
        }
      }
    });

    test('enemies.json loot tables reference valid items with valid drop params', () {
      for (final enemy in enemies) {
        expect(enemy.stats.maxHp, greaterThan(0));
        for (final drop in enemy.lootTable) {
          expect(
            catalog.itemsById.containsKey(drop.itemId),
            isTrue,
            reason: 'Missing drop item ${drop.itemId} on ${enemy.enemyId}',
          );
          expect(drop.dropRate, greaterThan(0));
          expect(drop.dropRate, lessThanOrEqualTo(1.0));
          expect(drop.minQty, greaterThanOrEqualTo(1));
          expect(drop.maxQty, greaterThanOrEqualTo(drop.minQty));
          expect(drop.pityLimit, greaterThanOrEqualTo(1));
        }
      }
    });

    test('nodes.json has all 9 Region 1 nodes and valid cross-references & AP costs', () {
      expect(nodes.map((NodeDefinition n) => n.nodeId).toSet(), region1NodeIds.toSet());

      for (final node in nodes) {
        if (node.nodeId == region1NodeIds.first) {
          expect(node.unlockApCost, 0);
        } else {
          expect(node.unlockApCost, inInclusiveRange(1, 2));
        }

        for (final connectedId in node.connectedNodes) {
          expect(connectedId, isNot(node.nodeId));
          final connectedNode = catalog.nodesById[connectedId];
          expect(
            connectedNode,
            isNotNull,
            reason: 'Missing connected_node $connectedId in ${node.nodeId}',
          );
          expect(
            connectedNode!.connectedNodes.contains(node.nodeId),
            isTrue,
            reason:
                'Asymmetric connected_nodes: ${node.nodeId} -> $connectedId missing reverse link',
          );
        }

        for (final enemyId in node.enemyIds) {
          expect(
            catalog.enemiesById.containsKey(enemyId),
            isTrue,
            reason: 'Missing enemy_id $enemyId in ${node.nodeId}',
          );
        }

        for (final npcId in node.npcIds) {
          expect(
            catalog.npcsById.containsKey(npcId),
            isTrue,
            reason: 'Missing npc_id $npcId in ${node.nodeId}',
          );
        }

        for (final act in node.gatherActivities) {
          expect(
            act.apCost,
            1,
            reason: 'Gather ${act.activityId} must cost 1 AP',
          );
          expect(
            act.requiredSkillLv,
            inInclusiveRange(1, 4),
            reason: 'Gather ${act.activityId} required_skill_lv must be in 1..4',
          );
          expect(
            act.maxCharges,
            inInclusiveRange(2, 3),
            reason: 'Gather ${act.activityId} max_charges must be in 2..3',
          );
          for (final drop in act.lootTable) {
            expect(
              catalog.itemsById.containsKey(drop.itemId),
              isTrue,
              reason: 'Missing gather item ${drop.itemId} in ${act.activityId}',
            );
          }
        }

        if (node.availableStations.isEmpty) {
          expect(
            node.maxCraftTier,
            0,
            reason: 'Node ${node.nodeId} without stations must have max_craft_tier == 0',
          );
        } else {
          expect(
            node.maxCraftTier,
            inInclusiveRange(1, 8),
            reason: 'Node ${node.nodeId} with stations must have max_craft_tier in 1..8',
          );
        }

        for (final ev in node.secretEvents) {
          expect(ev.choices, isNotEmpty);
          if (ev.triggerMode == SecretEventTriggerMode.hiddenSite) {
            expect(
              ev.apCost,
              inInclusiveRange(2, 3),
              reason: 'Hidden site ${ev.eventId} ap_cost must be 2..3',
            );
          } else {
            expect(
              ev.apCost,
              0,
              reason: 'Encounter ${ev.eventId} event-level ap_cost must be 0',
            );
            expect(
              ev.triggerSources,
              isNotEmpty,
              reason: 'Encounter ${ev.eventId} must declare trigger_sources',
            );
            for (final source in ev.triggerSources) {
              expect(
                <String>{'gather', 'combat'},
                contains(source),
                reason: 'Invalid trigger_source "$source" in ${ev.eventId}',
              );
              if (source == 'gather') {
                expect(
                  node.gatherActivities,
                  isNotEmpty,
                  reason:
                      'Encounter ${ev.eventId} has trigger_source "gather" but ${node.nodeId} has no gather_activities',
                );
              }
              if (source == 'combat') {
                expect(
                  node.enemyIds,
                  isNotEmpty,
                  reason:
                      'Encounter ${ev.eventId} has trigger_source "combat" but ${node.nodeId} has no enemy_ids',
                );
              }
            }
            expect(
              ev.triggerChance,
              greaterThan(0.0),
              reason: 'Encounter ${ev.eventId} trigger_chance must be > 0',
            );
            expect(
              ev.triggerChance,
              lessThanOrEqualTo(1.0),
              reason: 'Encounter ${ev.eventId} trigger_chance must be <= 1.0',
            );
            expect(
              ev.pityLimit,
              greaterThanOrEqualTo(1),
              reason: 'Encounter ${ev.eventId} pity_limit must be >= 1',
            );
            expect(
              ev.choices.any((SecretEventChoice c) => c.apCost == 0),
              isTrue,
              reason: 'Encounter ${ev.eventId} must include at least one 0 AP choice',
            );
          }
          for (final choice in ev.choices) {
            if (ev.triggerMode == SecretEventTriggerMode.hiddenSite) {
              expect(
                choice.apCost,
                0,
                reason:
                    'Hidden site choice ${choice.choiceId} must keep ap_cost == 0',
              );
            }
            expect(
              choice.apCost,
              inInclusiveRange(0, 3),
              reason: 'Choice ${choice.choiceId} ap_cost must be 0..3',
            );
            if (choice.requiredStat != null) {
              expect(
                <String>{'str', 'dex', 'con', 'spi'},
                contains(choice.requiredStat!.stat),
              );
            }
            for (final rewardItem in choice.rewards.items) {
              expect(
                catalog.itemsById.containsKey(rewardItem.itemId),
                isTrue,
                reason: 'Missing reward item ${rewardItem.itemId} in ${choice.choiceId}',
              );
            }
          }
        }
      }
    });

    test('npcs.json references valid nodes and matches node.npc_ids', () {
      for (final npc in npcs) {
        final node = catalog.nodesById[npc.nodeId];
        expect(
          node,
          isNotNull,
          reason: 'Missing node_id ${npc.nodeId} on ${npc.npcId}',
        );
        expect(
          node!.npcIds.contains(npc.npcId),
          isTrue,
          reason: 'Node ${node.nodeId} missing ${npc.npcId} in npc_ids',
        );
      }
    });

    test('quests.json references valid givers, objective targets, and reward items', () {
      final validLevels = statsProgression.levels.map((LevelProgression l) => l.lv).toSet();

      for (final quest in quests) {
        expect(
          catalog.npcsById.containsKey(quest.giverNpcId),
          isTrue,
          reason: 'Missing giver_npc_id ${quest.giverNpcId} in ${quest.questId}',
        );
        expect(quest.objectives, isNotEmpty);

        for (final obj in quest.objectives) {
          switch (obj.type) {
            case QuestObjectiveType.gather:
              expect(
                catalog.itemsById.containsKey(obj.targetId),
                isTrue,
                reason: 'Missing gather target ${obj.targetId} in ${quest.questId}',
              );
            case QuestObjectiveType.kill:
              expect(
                catalog.enemiesById.containsKey(obj.targetId),
                isTrue,
                reason: 'Missing kill target ${obj.targetId} in ${quest.questId}',
              );
            case QuestObjectiveType.talk:
              expect(
                catalog.npcsById.containsKey(obj.targetId),
                isTrue,
                reason: 'Missing talk target ${obj.targetId} in ${quest.questId}',
              );
            case QuestObjectiveType.reachLv:
              final parsedLv = int.tryParse(obj.targetId);
              expect(
                parsedLv != null && validLevels.contains(parsedLv),
                isTrue,
                reason: 'Invalid reach_lv target ${obj.targetId} in ${quest.questId}',
              );
              expect(
                obj.requiredCount,
                parsedLv,
                reason: 'reach_lv required_count must match target_id in ${quest.questId}',
              );
          }
        }

        for (final rewardItem in quest.rewards.items) {
          expect(
            catalog.itemsById.containsKey(rewardItem.itemId),
            isTrue,
            reason: 'Missing reward item ${rewardItem.itemId} in ${quest.questId}',
          );
        }
      }
    });

    test('enforces Lore Guardrails by blocking forbidden terms outside Node 9 exemptions', () {
      const node9Id = 'node_09_hoang_that_mat_that';
      final node9 = catalog.nodesById[node9Id]!;
      final node9NpcIds = <String>{
        ...node9.npcIds,
        for (final npc in npcs)
          if (npc.nodeId == node9Id) npc.npcId,
      };
      final nonNode9EnemyIds = <String>{
        for (final node in nodes)
          if (node.nodeId != node9Id) ...node.enemyIds,
      };
      final node9OnlyEnemyIds = <String>{
        for (final enemyId in node9.enemyIds)
          if (!nonNode9EnemyIds.contains(enemyId)) enemyId,
      };
      final node9QuestIds = <String>{
        for (final quest in quests)
          if (node9NpcIds.contains(quest.giverNpcId)) quest.questId,
      };
      const node9ExemptItemIds = <String>{
        'item_quest_co_ngoc_dan_linh',
      };

      void assertNoForbiddenLore(
        String text,
        String source, {
        bool allowNode9Keywords = false,
      }) {
        final lower = text.toLowerCase();
        for (final keyword in _alwaysForbiddenLoreKeywords) {
          expect(
            lower.contains(keyword),
            isFalse,
            reason: 'Always-forbidden lore keyword "$keyword" found in $source: "$text"',
          );
        }
        if (!allowNode9Keywords) {
          for (final keyword in _node1To8ForbiddenLoreKeywords) {
            expect(
              lower.contains(keyword),
              isFalse,
              reason: 'Forbidden Node 1-8 lore keyword "$keyword" found in $source: "$text"',
            );
          }
        }
      }

      for (final node in nodes) {
        final isNode9 = node.nodeId == node9Id;
        assertNoForbiddenLore(
          node.name,
          'nodes.json:${node.nodeId}.name',
          allowNode9Keywords: isNode9,
        );
        assertNoForbiddenLore(
          node.description,
          'nodes.json:${node.nodeId}.description',
          allowNode9Keywords: isNode9,
        );
        for (final act in node.gatherActivities) {
          assertNoForbiddenLore(
            act.name,
            'nodes.json:${node.nodeId}.${act.activityId}',
            allowNode9Keywords: isNode9,
          );
        }
        for (final ev in node.secretEvents) {
          assertNoForbiddenLore(
            ev.title,
            'nodes.json:${ev.eventId}.title',
            allowNode9Keywords: isNode9,
          );
          assertNoForbiddenLore(
            ev.description,
            'nodes.json:${ev.eventId}.description',
            allowNode9Keywords: isNode9,
          );
          for (final choice in ev.choices) {
            assertNoForbiddenLore(
              choice.label,
              'nodes.json:${choice.choiceId}.label',
              allowNode9Keywords: isNode9,
            );
            assertNoForbiddenLore(
              choice.outcomeText,
              'nodes.json:${choice.choiceId}.outcome_text',
              allowNode9Keywords: isNode9,
            );
          }
        }
      }

      for (final npc in npcs) {
        final isNode9Npc = node9NpcIds.contains(npc.npcId);
        assertNoForbiddenLore(
          npc.name,
          'npcs.json:${npc.npcId}.name',
          allowNode9Keywords: isNode9Npc,
        );
        for (final dlg in npc.dialogues) {
          assertNoForbiddenLore(
            dlg.text,
            'npcs.json:${npc.npcId}.${dlg.dialogueId}',
            allowNode9Keywords: isNode9Npc,
          );
        }
      }

      for (final quest in quests) {
        final isNode9Quest = node9QuestIds.contains(quest.questId);
        assertNoForbiddenLore(
          quest.title,
          'quests.json:${quest.questId}.title',
          allowNode9Keywords: isNode9Quest,
        );
        assertNoForbiddenLore(
          quest.description,
          'quests.json:${quest.questId}.description',
          allowNode9Keywords: isNode9Quest,
        );
      }

      for (final item in items) {
        final isNode9Item = node9ExemptItemIds.contains(item.itemId);
        assertNoForbiddenLore(
          item.name,
          'items.json:${item.itemId}.name',
          allowNode9Keywords: isNode9Item,
        );
        assertNoForbiddenLore(
          item.description,
          'items.json:${item.itemId}.description',
          allowNode9Keywords: isNode9Item,
        );
      }

      for (final recipe in recipes) {
        final isNode9Recipe = node9ExemptItemIds.contains(recipe.resultItemId);
        assertNoForbiddenLore(
          recipe.name,
          'recipes.json:${recipe.recipeId}.name',
          allowNode9Keywords: isNode9Recipe,
        );
      }

      for (final enemy in enemies) {
        final isNode9Enemy = node9OnlyEnemyIds.contains(enemy.enemyId);
        assertNoForbiddenLore(
          enemy.name,
          'enemies.json:${enemy.enemyId}.name',
          allowNode9Keywords: isNode9Enemy,
        );
      }
    });

    test('items.json satisfies category-specific schema invariants and has no orphan required_flags', () {
      for (final item in items) {
        switch (item.category) {
          case ItemCategory.equipment:
            expect(item.equipSlot, isNotNull, reason: '${item.itemId} equip_slot');
            expect(item.requirements, isNotNull, reason: '${item.itemId} requirements');
            expect(item.statsBonus, isNotNull, reason: '${item.itemId} stats_bonus');
            expect(item.consumableEffect, isNull, reason: '${item.itemId} consumable_effect');
          case ItemCategory.consumable:
            expect(item.equipSlot, isNull, reason: '${item.itemId} equip_slot');
            expect(item.requirements, isNull, reason: '${item.itemId} requirements');
            expect(item.statsBonus, isNull, reason: '${item.itemId} stats_bonus');
            expect(item.consumableEffect, isNotNull, reason: '${item.itemId} consumable_effect');
          case ItemCategory.material:
            expect(item.equipSlot, isNull, reason: '${item.itemId} equip_slot');
            expect(item.requirements, isNull, reason: '${item.itemId} requirements');
            expect(item.statsBonus, isNull, reason: '${item.itemId} stats_bonus');
            expect(item.consumableEffect, isNull, reason: '${item.itemId} consumable_effect');
          case ItemCategory.questItem:
            expect(item.sellPrice, 0, reason: '${item.itemId} quest_item sell_price must be 0');
            expect(item.equipSlot, isNull, reason: '${item.itemId} equip_slot');
            expect(item.requirements, isNull, reason: '${item.itemId} requirements');
            expect(item.statsBonus, isNull, reason: '${item.itemId} stats_bonus');
            expect(item.consumableEffect, isNull, reason: '${item.itemId} consumable_effect');
        }
      }

      final producedFlags = <String>{
        for (final npc in npcs)
          for (final dlg in npc.dialogues) ...dlg.setFlags,
        for (final quest in quests) ...quest.rewards.setFlags,
        for (final enemy in enemies) ...enemy.onDefeatFlags,
        for (final node in nodes)
          for (final ev in node.secretEvents)
            for (final choice in ev.choices) ...choice.rewards.setFlags,
      };

      for (final node in nodes) {
        for (final flag in node.requiredFlags) {
          expect(
            producedFlags.contains(flag),
            isTrue,
            reason: 'Orphan required_flag "$flag" on ${node.nodeId}',
          );
        }
        for (final ev in node.secretEvents) {
          for (final flag in ev.requiredFlags) {
            expect(
              producedFlags.contains(flag),
              isTrue,
              reason: 'Orphan required_flag "$flag" on ${ev.eventId}',
            );
          }
        }
      }
      for (final npc in npcs) {
        for (final flag in npc.requiredFlags) {
          expect(
            producedFlags.contains(flag),
            isTrue,
            reason: 'Orphan required_flag "$flag" on ${npc.npcId}',
          );
        }
        for (final dlg in npc.dialogues) {
          for (final flag in dlg.requiredFlags) {
            expect(
              producedFlags.contains(flag),
              isTrue,
              reason: 'Orphan required_flag "$flag" on ${dlg.dialogueId}',
            );
          }
        }
      }
      for (final quest in quests) {
        for (final flag in quest.requiredFlags) {
          expect(
            producedFlags.contains(flag),
            isTrue,
            reason: 'Orphan required_flag "$flag" on ${quest.questId}',
          );
        }
      }
    });

    test('covers every equipment item with valid pixel PNG sprites and icons on disk', () {
      for (final item in items) {
        if (item.category != ItemCategory.equipment) {
          continue;
        }
        switch (item.equipSlot) {
          case EquipSlot.armor:
            expect(
              HeroAppearance.dedicatedArmorItemIds.contains(item.itemId),
              isTrue,
              reason: 'Missing dedicated armor sprite for ${item.itemId}',
            );
          case EquipSlot.weapon:
            expect(
              HeroAppearance.dedicatedWeaponItemIds.contains(item.itemId),
              isTrue,
              reason: 'Missing dedicated weapon sprite for ${item.itemId}',
            );
          case EquipSlot.accessory:
            expect(
              HeroAppearance.dedicatedAccessoryItemIds.contains(item.itemId),
              isTrue,
              reason: 'Missing dedicated accessory icon for ${item.itemId}',
            );
          case null:
            fail('Equipment item ${item.itemId} has null equipSlot');
        }
      }

      const pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
      var totalHeroBytes = 0;
      for (final path in HeroAppearance.allManifestAssetPaths()) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing pixel asset: $path');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(24), reason: 'Truncated PNG: $path');
        expect(
          bytes.sublist(0, 8),
          pngSignature,
          reason: 'Invalid PNG signature: $path',
        );
        totalHeroBytes += bytes.length;
        final header = ByteData.sublistView(bytes, 16, 24);
        final w = header.getUint32(0, Endian.big);
        final h = header.getUint32(4, Endian.big);
        if (path == HeroAppearance.stageBackdropAsset) {
          expect(w, 240, reason: 'Unexpected backdrop width in $path');
          expect(h, 320, reason: 'Unexpected backdrop height in $path');
        } else if (path == HeroAppearance.portraitAsset ||
            path == HeroAppearance.femalePortraitAsset) {
          expect(w, 128, reason: 'Unexpected portrait width in $path');
          expect(h, 128, reason: 'Unexpected portrait height in $path');
        } else if (path == HeroAppearance.showcaseIllustrationAsset ||
            path == HeroAppearance.femaleShowcaseIllustrationAsset) {
          expect(w, 256, reason: 'Unexpected showcase width in $path');
          expect(h, 384, reason: 'Unexpected showcase height in $path');
        } else if (path.startsWith('${HeroAppearance.heroAssetRoot}/chibi_')) {
          expect(w, 48, reason: 'Unexpected chibi width in $path');
          expect(h, 64, reason: 'Unexpected chibi height in $path');
        } else if (path.startsWith('${HeroAppearance.iconAssetRoot}/')) {
          expect(w, 24, reason: 'Unexpected icon width in $path');
          expect(h, 24, reason: 'Unexpected icon height in $path');
        } else {
          expect(w, 64, reason: 'Unexpected hero sprite width in $path');
          expect(h, 96, reason: 'Unexpected hero sprite height in $path');
        }
      }
      expect(totalHeroBytes, lessThan(1 * 1024 * 1024));
    });

    test('world_map.json covers all 9 zones, 1-to-1 POIs, story gate isolation, and lore guardrails', () {
      final rawWorldMap = _readJsonMap('assets/data/world_map.json');
      final worldMap = WorldMapDefinition.fromJson(rawWorldMap);

      _expectSnakeCase(worldMap.mapId, 'world_map.json');
      expect(worldMap.visionRadius, 2);
      expect(
        worldMap.zones.map((MapZone z) => z.zoneId).toSet(),
        region1NodeIds.toSet(),
      );
      expect(worldMap.tiles.length, worldMap.tilesByKey.length);
      expect(worldMap.pois.length, worldMap.poisById.length);

      for (final zone in worldMap.zones) {
        _expectSnakeCase(zone.zoneId, 'world_map.json:zones');
        expect(zone.restCost, greaterThan(0), reason: 'Zone ${zone.zoneId} must declare rest_cost > 0');
        expect(zone.restName.isNotEmpty, isTrue, reason: 'Zone ${zone.zoneId} must declare rest_name');
        final restPois = worldMap.findPois(
          type: MapPoiType.rest,
          zoneId: zone.zoneId,
        );
        expect(restPois.length, 1, reason: 'Zone ${zone.zoneId} must have exactly 1 rest POI');
        final spawnTile = worldMap.tilesByKey[zone.spawn.key];
        expect(spawnTile, isNotNull, reason: 'Missing spawn tile for ${zone.zoneId}');
        expect(spawnTile!.walkable, isTrue, reason: 'Spawn not walkable for ${zone.zoneId}');
        final lower = '${zone.name} ${zone.restName}'.toLowerCase();
        for (final kw in _alwaysForbiddenLoreKeywords) {
          expect(lower.contains(kw), isFalse);
        }
        if (zone.zoneId != 'node_09_hoang_that_mat_that') {
          for (final kw in _node1To8ForbiddenLoreKeywords) {
            expect(lower.contains(kw), isFalse);
          }
        }
      }

      // 1-to-1 POI coverage for NPCs, gathers, enemies, stations, hidden_sites (0 encounters)
      for (final npc in npcs) {
        final matches = worldMap.pois
            .where((MapPoi p) => p.type == MapPoiType.npc && p.targetId == npc.npcId && p.zoneId == npc.nodeId)
            .toList();
        expect(matches.length, 1, reason: 'NPC ${npc.npcId} must have exactly 1 POI in ${npc.nodeId}');
      }
      for (final node in nodes) {
        for (final g in node.gatherActivities) {
          final matches = worldMap.pois
              .where((MapPoi p) => p.type == MapPoiType.gather && p.targetId == g.activityId && p.zoneId == node.nodeId)
              .toList();
          expect(matches.length, 1, reason: 'Gather ${g.activityId} must have 1 POI in ${node.nodeId}');
          final gTile = worldMap.tilesByKey[matches.single.tileKey]!;
          if (g.activityId.startsWith('gather_fish_')) {
            expect(gTile.terrain, HexTerrain.water, reason: 'Fishing POI ${g.activityId} must sit on water');
          } else if (g.activityId.startsWith('gather_herbs_')) {
            expect(
              const <HexTerrain>{HexTerrain.grass, HexTerrain.villageGround, HexTerrain.forest, HexTerrain.bamboo},
              contains(gTile.terrain),
              reason: 'Herb POI ${g.activityId} must sit on earth/grass/forest',
            );
          } else if (g.activityId.startsWith('gather_wood_')) {
            expect(
              const <HexTerrain>{HexTerrain.forest, HexTerrain.bamboo, HexTerrain.grass, HexTerrain.villageGround},
              contains(gTile.terrain),
              reason: 'Wood POI ${g.activityId} must sit on forest/grass/earth',
            );
          } else if (g.activityId.startsWith('gather_ore_')) {
            expect(
              const <HexTerrain>{HexTerrain.stone, HexTerrain.townGround, HexTerrain.tombFloor, HexTerrain.path},
              contains(gTile.terrain),
              reason: 'Ore POI ${g.activityId} must sit on rocky/stone ground',
            );
          }
        }
        // Exact 1-to-1 enemy POI for EVERY enemy (both normal creeps and Bosses; zero random hunt_pool)
        final rawPois = (rawWorldMap['pois'] as List<dynamic>).cast<Map<String, dynamic>>();
        expect(
          rawPois.any((Map<String, dynamic> p) => p['type'] == 'hunt_pool'),
          isFalse,
          reason: 'Random hunt_pool POIs must not exist in v2.3 world_map.json',
        );
        for (final enemyId in node.enemyIds) {
          final matches = worldMap.pois
              .where((MapPoi p) => p.type == MapPoiType.enemy && p.targetId == enemyId && p.zoneId == node.nodeId)
              .toList();
          expect(matches.length, 1, reason: 'Enemy $enemyId must have exact 1 dedicated POI in ${node.nodeId}');
        }
        for (final station in node.availableStations) {
          final matches = worldMap.pois
              .where((MapPoi p) => p.type == MapPoiType.station && p.targetId == station.jsonValue && p.zoneId == node.nodeId)
              .toList();
          expect(matches.length, 1, reason: 'Station ${station.jsonValue} must have 1 POI in ${node.nodeId}');
        }
        for (final ev in node.secretEvents) {
          final matches = worldMap.pois
              .where((MapPoi p) => p.type == MapPoiType.hiddenSite && p.targetId == ev.eventId)
              .toList();
          if (ev.triggerMode == SecretEventTriggerMode.hiddenSite) {
            expect(matches.length, 1, reason: 'Hidden site ${ev.eventId} must have 1 POI');
            expect(matches.single.zoneId, node.nodeId);
          } else {
            expect(matches, isEmpty, reason: 'Encounter ${ev.eventId} must NOT have a map POI');
          }
        }
      }

      // BFS reachability: locked vs all flags
      const dirs = <HexCoord>[
        HexCoord(1, 0),
        HexCoord(1, -1),
        HexCoord(0, -1),
        HexCoord(-1, 0),
        HexCoord(-1, 1),
        HexCoord(0, 1),
      ];
      Set<String> bfs(HexCoord start, Set<String> flags) {
        final visited = <String>{start.key};
        final queue = Queue<HexCoord>()..add(start);
        while (queue.isNotEmpty) {
          final cur = queue.removeFirst();
          for (final d in dirs) {
            final next = HexCoord(cur.q + d.q, cur.r + d.r);
            if (visited.contains(next.key)) continue;
            final tile = worldMap.tilesByKey[next.key];
            if (tile == null || !tile.walkable) continue;
            if (tile.gateRequiredFlags.any((String f) => !flags.contains(f))) {
              continue;
            }
            visited.add(next.key);
            queue.add(next);
          }
        }
        return visited;
      }

      final startSpawn = worldMap.zonesById[region1NodeIds.first]!.spawn;
      final emptyReach = bfs(startSpawn, <String>{});
      for (final id in region1NodeIds.skip(1)) {
        final otherSpawn = worldMap.zonesById[id]!.spawn;
        expect(
          emptyReach.contains(otherSpawn.key),
          isFalse,
          reason: 'Story gate bypass: $id reachable without flags',
        );
      }

      final allFlags = <String>{
        for (final n in nodes) ...n.requiredFlags,
      };
      final fullReach = bfs(startSpawn, allFlags);
      for (final zone in worldMap.zones) {
        expect(
          fullReach.contains(zone.spawn.key),
          isTrue,
          reason: 'Zone ${zone.zoneId} spawn unreachable with all flags',
        );
      }
      for (final poi in worldMap.pois) {
        final poiTile = worldMap.tilesByKey[poi.tileKey];
        expect(poiTile, isNotNull, reason: 'Missing tile for POI ${poi.poiId}');
        if (poi.isAdjacentWaterInteraction) {
          expect(poiTile!.terrain, HexTerrain.water, reason: 'Fishing POI ${poi.poiId} must sit on water');
          expect(poiTile.walkable, isFalse, reason: 'Fishing POI ${poi.poiId} water tile must be non-walkable');
          final hasReachableShore = dirs.any((HexCoord d) {
            final nk = '${poi.q + d.q},${poi.r + d.r}';
            final nt = worldMap.tilesByKey[nk];
            return nt != null &&
                nt.zoneId == poi.zoneId &&
                nt.walkable &&
                nt.terrain != HexTerrain.water &&
                fullReach.contains(nk);
          });
          expect(
            hasReachableShore,
            isTrue,
            reason: 'Fishing POI ${poi.poiId} (${poi.tileKey}) must border a reachable same-zone land tile',
          );
        } else {
          expect(poiTile!.walkable, isTrue, reason: 'POI ${poi.poiId} tile must be walkable');
          expect(
            fullReach.contains(poi.tileKey),
            isTrue,
            reason: 'POI ${poi.poiId} tile (${poi.tileKey}) must be directly reachable for hexDistance == 0',
          );
        }
      }
    });

    test('world PNG tileset, resource sprites, and world_map.json exist, are valid PNGs, and stay under 2 MB total', () {
      const pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
      const expectedFiles = <String>[
        'terrain_grass.png',
        'terrain_path.png',
        'terrain_water.png',
        'terrain_bridge.png',
        'terrain_forest.png',
        'terrain_bamboo.png',
        'terrain_mountain.png',
        'terrain_stone.png',
        'terrain_village_ground.png',
        'terrain_town_ground.png',
        'terrain_palace_floor.png',
        'terrain_tomb_floor.png',
        'terrain_mist_wall.png',
        'prop_pine_tree.png',
        'prop_bamboo_clump.png',
        'prop_house_thatch.png',
        'prop_house_tile.png',
        'prop_lantern.png',
        'prop_rock.png',
        'prop_gate_wood.png',
        'prop_gate_stone.png',
        'prop_well.png',
        'prop_tomb_pillar.png',
        'prop_bridge_rail.png',
        'poi_rest_house.png',
        'poi_station_y_quan.png',
        'poi_station_tiem_ren.png',
        'poi_hidden_shrine.png',
        'poi_npc_villager.png',
        'poi_npc_martial.png',
        'poi_npc_scholar.png',
        'badge_quest_available.png',
        'badge_quest_ready.png',
        'badge_boss_crown.png',
      ];

      var totalBytes = File('assets/data/world_map.json').lengthSync();
      for (final name in expectedFiles) {
        final file = File('assets/images/world/$name');
        expect(file.existsSync(), isTrue, reason: 'Missing world tile: $name');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(24), reason: 'Truncated PNG: $name');
        expect(bytes.sublist(0, 8), pngSignature, reason: 'Invalid PNG: $name');
        totalBytes += bytes.length;
      }

      // Every gather activity's loot item must have a dedicated 32x32 resource PNG
      for (final node in nodes) {
        for (final act in node.gatherActivities) {
          for (final drop in act.lootTable) {
            expect(
              ResourceAppearance.dedicatedResourceItemIds.contains(drop.itemId),
              isTrue,
              reason: 'Missing resource sprite mapping for ${drop.itemId} (${act.activityId})',
            );
          }
        }
      }
      for (final woodId in const <String>[
        'item_mat_go_thong',
        'item_mat_go_lim',
        'item_mat_go_thiet_moc',
        'item_mat_go_huyen_moc',
      ]) {
        expect(catalog.itemsById.containsKey(woodId), isTrue, reason: 'Missing wood item $woodId');
      }
      for (var i = 1; i <= 8; i++) {
        final woodActId = 'gather_wood_node_0$i';
        expect(
          nodes.any((NodeDefinition n) => n.gatherActivities.any((GatherActivity a) => a.activityId == woodActId && a.apCost == 1)),
          isTrue,
          reason: 'Missing 1-AP woodcutting activity $woodActId',
        );
      }
      for (final path in ResourceAppearance.allManifestAssetPaths()) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing resource sprite: $path');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(24), reason: 'Truncated PNG: $path');
        expect(bytes.sublist(0, 8), pngSignature, reason: 'Invalid PNG: $path');
        final header = ByteData.sublistView(bytes, 16, 24);
        expect(header.getUint32(0, Endian.big), 32, reason: 'Width != 32 in $path');
        expect(header.getUint32(4, Endian.big), 32, reason: 'Height != 32 in $path');
        totalBytes += bytes.length;
      }

      // Must stay well under 2 MB budget
      expect(totalBytes, lessThan(2 * 1024 * 1024));
    });

    test('covers all 18 Region 1 enemies plus fallback with valid 32x32 PNG sprites under 2 MB budget', () {
      const pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
      for (final enemy in enemies) {
        expect(
          EnemyAppearance.dedicatedEnemyIds.contains(enemy.enemyId),
          isTrue,
          reason: 'Missing dedicated pixel sprite for ${enemy.enemyId}',
        );
      }

      var totalEnemyBytes = 0;
      for (final path in EnemyAppearance.allManifestAssetPaths()) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing enemy sprite: $path');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(24), reason: 'Truncated PNG: $path');
        expect(bytes.sublist(0, 8), pngSignature, reason: 'Invalid PNG: $path');
        final header = ByteData.sublistView(bytes, 16, 24);
        expect(header.getUint32(0, Endian.big), 32, reason: 'Width != 32 in $path');
        expect(header.getUint32(4, Endian.big), 32, reason: 'Height != 32 in $path');
        totalEnemyBytes += bytes.length;
      }
      expect(totalEnemyBytes, lessThan(512 * 1024));
    });
  });
}
