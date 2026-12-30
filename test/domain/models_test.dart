import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  group('Domain Models JSON serialization', () {
    test('parses equipment and consumable items accurately', () {
      final equipmentJson = <String, dynamic>{
        'item_id': 'item_wpn_hac_thiet_kiem',
        'name': 'Hắc Thiết Trọng Kiếm',
        'category': 'equipment',
        'equip_slot': 'weapon',
        'requirements': <String, dynamic>{
          'lv': 3,
          'req_str': 6,
          'req_dex': 3,
        },
        'stats_bonus': <String, dynamic>{
          'atk': 4,
          'def': 1,
          'max_hp': 0,
          'spd': -1,
        },
        'consumable_effect': null,
        'sell_price': 45,
        'description': 'Đúc từ quặng sắt đen ở Hắc Thạch Trấn.',
      };

      final equipment = ItemDefinition.fromJson(equipmentJson);
      expect(equipment.itemId, 'item_wpn_hac_thiet_kiem');
      expect(equipment.category, ItemCategory.equipment);
      expect(equipment.equipSlot, EquipSlot.weapon);
      expect(equipment.requirements?.lv, 3);
      expect(equipment.requirements?.reqStr, 6);
      expect(equipment.requirements?.reqDex, 3);
      expect(equipment.statsBonus?.atk, 4);
      expect(equipment.statsBonus?.spd, -1);
      expect(equipment.consumableEffect, isNull);
      expect(equipment.sellPrice, 45);
      expect(equipment.toJson(), equals(equipmentJson));

      final consumableJson = <String, dynamic>{
        'item_id': 'item_med_thang_duoc_luyen_bi',
        'name': 'Thang Dược Luyện Bì',
        'category': 'consumable',
        'equip_slot': null,
        'requirements': null,
        'stats_bonus': null,
        'consumable_effect': <String, dynamic>{
          'heal_hp': 10,
          'grant_exp': 20,
          'grant_stat_points': 1,
        },
        'sell_price': 15,
        'description': 'Nước thuốc sắc từ cỏ chỉ huyết.',
      };

      final consumable = ItemDefinition.fromJson(consumableJson);
      expect(consumable.category, ItemCategory.consumable);
      expect(consumable.equipSlot, isNull);
      expect(consumable.consumableEffect?.healHp, 10);
      expect(consumable.consumableEffect?.grantExp, 20);
      expect(consumable.consumableEffect?.grantStatPoints, 1);
      expect(consumable.toJson(), equals(consumableJson));
    });

    test('parses recipe, stats progression, enemy, npc, quest, and node with secret_events', () {
      final recipeJson = <String, dynamic>{
        'recipe_id': 'recipe_wpn_hac_thiet_kiem',
        'name': 'Rèn Hắc Thiết Trọng Kiếm',
        'station': 'tiem_ren',
        'required_tier': 3,
        'silver_cost': 30,
        'ingredients': <Map<String, dynamic>>[
          <String, dynamic>{'item_id': 'item_mat_sat_tho', 'quantity': 3},
        ],
        'result_item_id': 'item_wpn_hac_thiet_kiem',
        'result_quantity': 1,
      };
      final recipe = RecipeDefinition.fromJson(recipeJson);
      expect(recipe.station, CraftStation.tiemRen);
      expect(recipe.requiredTier, 3);
      expect(recipe.silverCost, 30);
      expect(recipe.ingredients.single.quantity, 3);
      expect(recipe.toJson(), equals(recipeJson));

      // Backward compatibility when optional v1.2 fields are omitted
      final legacyRecipe = RecipeDefinition.fromJson(<String, dynamic>{
        'recipe_id': 'recipe_legacy',
        'name': 'Legacy',
        'station': 'y_quan',
        'silver_cost': 10,
        'ingredients': <Map<String, dynamic>>[
          <String, dynamic>{'item_id': 'item_mat_sat_tho', 'quantity': 1},
        ],
        'result_item_id': 'item_med_a',
        'result_quantity': 1,
      });
      expect(legacyRecipe.requiredTier, 1);

      final statsJson = <String, dynamic>{
        'step_rewards': <String, dynamic>{
          'milestone_1000_exp': 30,
          'milestone_2000_exp': 50,
          'secluded_cultivation_exp_per_ap': 25,
        },
        'gather_skills': GatherSkillsConfig.defaults.toJson(),
        'levels': <Map<String, dynamic>>[
          <String, dynamic>{
            'lv': 1,
            'realm_name': 'Phàm Nhân',
            'required_exp': 0,
            'required_items': <Map<String, dynamic>>[],
            'base_stats': <String, dynamic>{'str': 2, 'dex': 2, 'con': 2, 'spi': 0},
            'free_stat_points': 0,
          },
          <String, dynamic>{
            'lv': 9,
            'realm_name': 'Khai Linh Tầng 1',
            'required_exp': 300,
            'required_items': <Map<String, dynamic>>[
              <String, dynamic>{'item_id': 'item_quest_co_ngoc_dan_linh', 'quantity': 1},
            ],
            'base_stats': <String, dynamic>{'str': 15, 'dex': 15, 'con': 16, 'spi': 5},
            'free_stat_points': 2,
          },
        ],
      };
      final progression = StatsProgressionConfig.fromJson(statsJson);
      expect(progression.stepRewards.milestone1000Exp, 30);
      expect(progression.levelFor(1)?.baseStats.spi, 0);
      expect(progression.levelFor(9)?.baseStats.spi, 5);
      expect(progression.toJson(), equals(statsJson));

      final nodeJson = <String, dynamic>{
        'node_id': 'node_02_bo_suoi_thanh_khe',
        'name': 'Bờ Suối Thanh Khê',
        'recommended_lv': 1,
        'unlock_ap_cost': 1,
        'required_flags': <String>['flag_met_village_hunter'],
        'connected_nodes': <String>['node_01_thanh_khe_thon'],
        'gather_activities': <Map<String, dynamic>>[
          <String, dynamic>{
            'activity_id': 'gather_herbs_node_02',
            'name': 'Hái thảo dược ven suối',
            'skill_type': 'herbalism',
            'required_skill_lv': 1,
            'max_charges': 3,
            'ap_cost': 1,
            'loot_table': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_mat_co_chi_huyet',
                'drop_rate': 0.7,
                'min_qty': 1,
                'max_qty': 2,
                'pity_limit': 3,
              },
            ],
          },
        ],
        'secret_events': <Map<String, dynamic>>[
          <String, dynamic>{
            'event_id': 'event_bi_canh_hang_da_03',
            'title': 'Huyệt Đá Cổ Sau Thác',
            'trigger_mode': 'hidden_site',
            'trigger_sources': <String>[],
            'trigger_chance': 0.0,
            'pity_limit': 0,
            'ap_cost': 2,
            'required_lv': 2,
            'required_flags': <String>['flag_met_ngu_phu'],
            'forbidden_flags': <String>['flag_cleared_event_hang_da_03'],
            'repeatable': false,
            'description': 'Phía sau màn nước có khe đá hẹp.',
            'choices': <Map<String, dynamic>>[
              <String, dynamic>{
                'choice_id': 'choice_tham_do_vach_da',
                'label': 'Quan sát vết đao trên vách',
                'ap_cost': 0,
                'required_stat': <String, dynamic>{'stat': 'dex', 'min_value': 4},
                'hp_delta': 0,
                'outcome_text': 'Ngươi nhận ra quỹ đạo xuất đao.',
                'rewards': <String, dynamic>{
                  'exp': 35,
                  'silver': 15,
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{'item_id': 'item_med_thang_duoc_luyen_bi', 'quantity': 1},
                  ],
                  'set_flags': <String>['flag_cleared_event_hang_da_03'],
                },
              },
            ],
          },
        ],
        'enemy_ids': <String>['enemy_ran_luc_suoi'],
        'npc_ids': <String>['npc_lao_ngu_phu'],
        'available_stations': <String>[],
        'max_craft_tier': 0,
        'description': 'Dòng suối trong vắt.',
      };
      final node = NodeDefinition.fromJson(nodeJson);
      expect(node.secretEvents.single.apCost, 2);
      expect(node.secretEvents.single.choices.single.requiredStat?.stat, 'dex');
      expect(node.toJson(), equals(nodeJson));

      final enemyJson = <String, dynamic>{
        'enemy_id': 'enemy_ran_luc_suoi',
        'name': 'Rắn Lục Ven Suối',
        'lv': 1,
        'is_boss': false,
        'stats': <String, dynamic>{
          'max_hp': 18,
          'atk': 3,
          'def': 1,
          'spd': 3,
          'crit_rate': 0.05,
        },
        'silver_reward': 8,
        'exp_reward': 12,
        'loot_table': <Map<String, dynamic>>[
          <String, dynamic>{
            'item_id': 'item_mat_mat_ran',
            'drop_rate': 0.4,
            'min_qty': 1,
            'max_qty': 1,
            'pity_limit': 4,
          },
        ],
        'on_defeat_flags': <String>[],
      };
      final enemy = EnemyDefinition.fromJson(enemyJson);
      expect(enemy.stats.critRate, 0.05);
      expect(enemy.toJson(), equals(enemyJson));

      final npcJson = <String, dynamic>{
        'npc_id': 'npc_lao_ngu_phu',
        'name': 'Lão Ngư Phủ',
        'node_id': 'node_02_bo_suoi_thanh_khe',
        'required_flags': <String>[],
        'forbidden_flags': <String>[],
        'dialogues': <Map<String, dynamic>>[
          <String, dynamic>{
            'dialogue_id': 'dlg_ngu_phu_01',
            'required_flags': <String>[],
            'forbidden_flags': <String>['flag_met_ngu_phu'],
            'text': 'Ven bờ lắm rắn độc.',
            'set_flags': <String>['flag_met_ngu_phu'],
          },
        ],
      };
      final npc = NpcDefinition.fromJson(npcJson);
      expect(npc.dialogues.single.setFlags, contains('flag_met_ngu_phu'));
      expect(npc.toJson(), equals(npcJson));

      final questJson = <String, dynamic>{
        'quest_id': 'quest_main_01_thoat_khoi_thon',
        'title': 'Dấu Vết Rìa Sương Mù',
        'type': 'main',
        'giver_npc_id': 'npc_truong_thon_thanh_khe',
        'required_lv': 1,
        'required_flags': <String>[],
        'objectives': <Map<String, dynamic>>[
          <String, dynamic>{'type': 'gather', 'target_id': 'item_mat_co_chi_huyet', 'required_count': 3},
          <String, dynamic>{'type': 'kill', 'target_id': 'enemy_ran_luc_suoi', 'required_count': 2},
        ],
        'rewards': <String, dynamic>{
          'exp': 60,
          'silver': 25,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'item_id': 'item_wpn_dao_san_cu', 'quantity': 1},
          ],
          'set_flags': <String>['flag_quest_main_01_done'],
        },
        'description': 'Thu thập cỏ chỉ huyết.',
      };
      final quest = QuestDefinition.fromJson(questJson);
      expect(quest.type, QuestType.main);
      expect(quest.objectives.first.type, QuestObjectiveType.gather);
      expect(quest.toJson(), equals(questJson));
    });

    test('PlayerState round-trip JSON matches SRS v2.0 section 4 schema and migrates v1.2 saves', () {
      final state = PlayerState.initial(initialDate: '2026-12-17');
      expect(state.lv, 1);
      expect(state.currentHp, 20);
      expect(state.currentNodeId, 'node_01_thanh_khe_thon');
      expect(state.nodeStates['node_01_thanh_khe_thon'], NodeStatus.unlocked);
      expect(state.equippedItems[EquipSlot.weapon], isNull);
      expect(state.stepBank, 500);
      expect(state.playerHex, const HexCoord(0, 0));
      expect(state.revealedTiles, isEmpty);

      final roundTrip = PlayerState.fromJson(state.toJson());
      expect(roundTrip.toJson(), equals(state.toJson()));

      // Legacy v1.2 JSON without v2.0 hex/stepBank keys or v2.3 gather skill keys
      final legacyJson = state.toJson()
        ..remove('step_bank')
        ..remove('player_hex_q')
        ..remove('player_hex_r')
        ..remove('revealed_tiles')
        ..remove('gather_skill_levels')
        ..remove('gather_skill_exp')
        ..remove('gather_charges_used')
        ..remove('gather_respawn_steps');
      final migrated = PlayerState.fromJson(legacyJson);
      expect(migrated.stepBank, 500);
      expect(migrated.playerHex, const HexCoord(0, 0));
      expect(migrated.revealedTiles, isEmpty);
      expect(migrated.gatherSkillLevel(GatherSkillType.herbalism), 1);
      expect(migrated.gatherSkillExpFor(GatherSkillType.woodcutting), 0);
      expect(migrated.gatherUsedCharges('gather_wood_node_01'), 0);
      expect(migrated.gatherRemainingRespawnSteps('gather_wood_node_01'), 0);

      // GatherSkillsConfig & GatherActivity defaults/serialization
      const cfg = GatherSkillsConfig.defaults;
      expect(GatherSkillsConfig.fromJson(cfg.toJson()).maxLv, 8);
      expect(cfg.expNeededForNextLevel(1), 30);
      expect(cfg.expNeededForNextLevel(8), 0);
      expect(GatherSkillType.inferFromActivityId('gather_fish_node_01'), GatherSkillType.fishing);
      expect(GatherSkillType.inferFromActivityId('gather_ore_node_02'), GatherSkillType.mining);
      expect(GatherSkillType.inferFromActivityId('gather_wood_node_03'), GatherSkillType.woodcutting);
      expect(GatherSkillType.inferFromActivityId('gather_herbs_node_01'), GatherSkillType.herbalism);
    });

    test('WorldMapDefinition and HexCoord serialize cleanly', () {
      final json = <String, dynamic>{
        'map_id': 'region_01_test',
        'region_name': 'Biên Hoang',
        'vision_radius': 2,
        'zones': <Map<String, dynamic>>[
          <String, dynamic>{
            'zone_id': 'node_01_thanh_khe_thon',
            'name': 'Thanh Khê Thôn',
            'is_hub': true,
            'label_q': 0,
            'label_r': 0,
            'spawn_q': 0,
            'spawn_r': 1,
            'rest_cost': 5,
            'rest_name': 'Nhà Nghỉ Thanh Khê',
            'required_flags': <String>[],
          },
        ],
        'tiles': <Map<String, dynamic>>[
          <String, dynamic>{
            'q': 0,
            'r': 1,
            'zone_id': 'node_01_thanh_khe_thon',
            'terrain': 'village_ground',
            'walkable': true,
            'prop': 'well',
            'gate_required_flags': <String>[],
          },
        ],
        'pois': <Map<String, dynamic>>[
          <String, dynamic>{
            'poi_id': 'poi_npc_a',
            'type': 'npc',
            'target_id': 'npc_a',
            'zone_id': 'node_01_thanh_khe_thon',
            'q': 0,
            'r': 1,
          },
          <String, dynamic>{
            'poi_id': 'poi_rest_a',
            'type': 'rest',
            'target_id': 'node_01_thanh_khe_thon',
            'zone_id': 'node_01_thanh_khe_thon',
            'q': 0,
            'r': 1,
          },
        ],
      };

      final map = WorldMapDefinition.fromJson(json);
      expect(map.toJson(), equals(json));
      expect(map.zonesById['node_01_thanh_khe_thon']?.spawn, const HexCoord(0, 1));
      expect(map.zonesById['node_01_thanh_khe_thon']?.restCost, 5);
      expect(map.zonesById['node_01_thanh_khe_thon']?.restName, 'Nhà Nghỉ Thanh Khê');
      expect(map.tilesByKey['0,1']?.terrain, HexTerrain.villageGround);
      expect(
        map.findPoi(type: MapPoiType.npc, targetId: 'npc_a')?.coord,
        const HexCoord(0, 1),
      );
      expect(
        map.findPoi(type: MapPoiType.rest, targetId: 'node_01_thanh_khe_thon')?.coord,
        const HexCoord(0, 1),
      );
      expect(
        ResourceAppearance.assetFor('item_mat_go_thong'),
        'assets/images/resources/item_mat_go_thong.png',
      );
      expect(
        ResourceAppearance.assetFor('unknown_item'),
        ResourceAppearance.fallbackAsset,
      );
      expect(HexCoord.fromKey('-2,5'), const HexCoord(-2, 5));
    });

    test('RecipeDefinition.fromJson throws FormatException when forbidden ap_cost is present', () {
      expect(
        () => RecipeDefinition.fromJson(<String, dynamic>{
          'recipe_id': 'recipe_invalid',
          'name': 'Invalid',
          'station': 'tiem_ren',
          'ap_cost': 1,
          'silver_cost': 10,
          'ingredients': <Map<String, dynamic>>[],
          'result_item_id': 'item_x',
          'result_quantity': 1,
        }),
        throwsFormatException,
      );
    });

    test('PlayerState serializes gender/name/hasCreatedCharacter and migrates legacy saves cleanly', () {
      final created = PlayerState.initial(initialDate: '2026-12-30').copyWith(
        characterName: 'Lâm Thanh Phong',
        gender: HeroGender.female,
        hasCreatedCharacter: true,
      );
      final roundTrip = PlayerState.fromJson(created.toJson());
      expect(roundTrip.characterName, 'Lâm Thanh Phong');
      expect(roundTrip.gender, HeroGender.female);
      expect(roundTrip.hasCreatedCharacter, isTrue);

      final legacyJson = created.toJson()
        ..remove('character_name')
        ..remove('gender')
        ..remove('has_created_character');
      final migrated = PlayerState.fromJson(legacyJson);
      expect(migrated.characterName, '');
      expect(migrated.gender, HeroGender.male);
      expect(migrated.hasCreatedCharacter, isFalse);
    });
  });
}
