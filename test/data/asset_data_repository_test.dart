import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async {
    final content = _files[key];
    if (content == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    final bytes = utf8.encode(content);
    return ByteData.sublistView(bytes);
  }
}

void main() {
  group('AssetDataRepository', () {
    test('loads and parses all 8 JSON asset files into GameCatalog', () async {
      final bundle = _FakeAssetBundle(<String, String>{
        'assets/data/stats_progression.json': jsonEncode(<String, dynamic>{
          'step_rewards': <String, dynamic>{
            'milestone_1000_exp': 30,
            'milestone_2000_exp': 50,
            'secluded_cultivation_exp_per_ap': 25,
          },
          'levels': <Map<String, dynamic>>[
            <String, dynamic>{
              'lv': 1,
              'realm_name': 'Phàm Nhân',
              'required_exp': 0,
              'required_items': <Map<String, dynamic>>[],
              'base_stats': <String, dynamic>{
                'str': 2,
                'dex': 2,
                'con': 2,
                'spi': 0,
              },
              'free_stat_points': 0,
            },
          ],
        }),
        'assets/data/nodes.json': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'node_id': 'node_01_thanh_khe_thon',
            'name': 'Thanh Khê Thôn',
            'recommended_lv': 1,
            'unlock_ap_cost': 0,
            'required_flags': <String>[],
            'connected_nodes': <String>[],
            'gather_activities': <Map<String, dynamic>>[],
            'secret_events': <Map<String, dynamic>>[],
            'enemy_ids': <String>[],
            'npc_ids': <String>['npc_truong_thon'],
            'description': 'Làng yên bình.',
          },
        ]),
        'assets/data/quests.json': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'quest_id': 'quest_01',
            'title': 'Khởi Đầu',
            'type': 'main',
            'giver_npc_id': 'npc_truong_thon',
            'required_lv': 1,
            'required_flags': <String>[],
            'objectives': <Map<String, dynamic>>[
              <String, dynamic>{
                'type': 'talk',
                'target_id': 'npc_truong_thon',
                'required_count': 1,
              },
            ],
            'rewards': <String, dynamic>{
              'exp': 10,
              'silver': 5,
              'items': <Map<String, dynamic>>[],
              'set_flags': <String>[],
            },
            'description': 'Nói chuyện với trưởng thôn.',
          },
        ]),
        'assets/data/npcs.json': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'npc_id': 'npc_truong_thon',
            'name': 'Trưởng Thôn',
            'node_id': 'node_01_thanh_khe_thon',
            'dialogues': <Map<String, dynamic>>[],
          },
        ]),
        'assets/data/items.json': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'item_id': 'item_mat_co_chi_huyet',
            'name': 'Cỏ Chỉ Huyết',
            'category': 'material',
            'equip_slot': null,
            'requirements': null,
            'stats_bonus': null,
            'consumable_effect': null,
            'sell_price': 4,
            'description': 'Thảo dược cầm máu.',
          },
        ]),
        'assets/data/recipes.json': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'recipe_id': 'recipe_01',
            'name': 'Sắc thuốc',
            'station': 'y_quan',
            'silver_cost': 5,
            'ingredients': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_mat_co_chi_huyet',
                'quantity': 1,
              },
            ],
            'result_item_id': 'item_mat_co_chi_huyet',
            'result_quantity': 1,
          },
        ]),
        'assets/data/enemies.json': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'enemy_id': 'enemy_ran_luc_suoi',
            'name': 'Rắn Lục',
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
            'loot_table': <Map<String, dynamic>>[],
          },
        ]),
        'assets/data/world_map.json': jsonEncode(<String, dynamic>{
          'map_id': 'region_01_bien_hoang',
          'region_name': 'Biên Hoang Chi Địa',
          'vision_radius': 2,
          'zones': <Map<String, dynamic>>[
            <String, dynamic>{
              'zone_id': 'node_01_thanh_khe_thon',
              'name': 'Thanh Khê Thôn',
              'is_hub': true,
              'label_q': 0,
              'label_r': 0,
              'spawn_q': 0,
              'spawn_r': 0,
              'required_flags': <String>[],
            },
          ],
          'tiles': <Map<String, dynamic>>[
            <String, dynamic>{
              'q': 0,
              'r': 0,
              'zone_id': 'node_01_thanh_khe_thon',
              'terrain': 'village_ground',
              'walkable': true,
              'prop': null,
              'gate_required_flags': <String>[],
            },
          ],
          'pois': <Map<String, dynamic>>[],
        }),
      });

      final repo = AssetDataRepository(bundle: bundle);
      final catalog = await repo.loadCatalog();

      expect(catalog.statsProgression.levels.single.lv, 1);
      expect(catalog.nodesById.containsKey('node_01_thanh_khe_thon'), isTrue);
      expect(catalog.questsById.containsKey('quest_01'), isTrue);
      expect(catalog.npcsById.containsKey('npc_truong_thon'), isTrue);
      expect(catalog.itemsById.containsKey('item_mat_co_chi_huyet'), isTrue);
      expect(catalog.recipesById.containsKey('recipe_01'), isTrue);
      expect(catalog.enemiesById.containsKey('enemy_ran_luc_suoi'), isTrue);
      expect(catalog.worldMap.zonesById.containsKey('node_01_thanh_khe_thon'), isTrue);
    });

    test('throws descriptive DataLoadException when an asset is missing or malformed', () async {
      final incomplete = AssetDataRepository(
        bundle: _FakeAssetBundle(<String, String>{}),
      );

      await expectLater(
        incomplete.loadCatalog(),
        throwsA(isA<DataLoadException>()),
      );

      final invalidSyntax = AssetDataRepository(
        bundle: _FakeAssetBundle(<String, String>{
          AssetDataRepository.statsProgressionPath: '{broken_json',
          AssetDataRepository.nodesPath: '[]',
          AssetDataRepository.questsPath: '[]',
          AssetDataRepository.npcsPath: '[]',
          AssetDataRepository.itemsPath: '[]',
          AssetDataRepository.recipesPath: '[]',
          AssetDataRepository.enemiesPath: '[]',
          AssetDataRepository.worldMapPath: '{"map_id":"x","region_name":"y","vision_radius":2,"zones":[],"tiles":[],"pois":[]}',
        }),
      );
      await expectLater(
        invalidSyntax.loadCatalog(),
        throwsA(isA<DataLoadException>()),
      );

      final wrongRootType = AssetDataRepository(
        bundle: _FakeAssetBundle(<String, String>{
          AssetDataRepository.statsProgressionPath: jsonEncode(<String, dynamic>{
            'step_rewards': <String, dynamic>{
              'milestone_1000_exp': 30,
              'milestone_2000_exp': 50,
              'secluded_cultivation_exp_per_ap': 25,
            },
            'levels': <Map<String, dynamic>>[],
          }),
          AssetDataRepository.nodesPath: '[]',
          AssetDataRepository.questsPath: '[]',
          AssetDataRepository.npcsPath: '[]',
          AssetDataRepository.itemsPath: '{"not": "an array"}',
          AssetDataRepository.recipesPath: '[]',
          AssetDataRepository.enemiesPath: '[]',
          AssetDataRepository.worldMapPath: '{"map_id":"x","region_name":"y","vision_radius":2,"zones":[],"tiles":[],"pois":[]}',
        }),
      );
      await expectLater(
        wrongRootType.loadCatalog(),
        throwsA(isA<DataLoadException>()),
      );
    });
  });
}
