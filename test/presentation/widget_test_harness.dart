import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';
import 'package:miles_to_immortality/data/repositories/save_manager.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async {
    final content = _files[key];
    if (content == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(content));
  }
}

class InMemorySaveManager implements SaveManager {
  InMemorySaveManager([PlayerState? initial])
      : _storedJson = initial == null ? null : jsonEncode(initial.toJson());

  String? _storedJson;

  @override
  Future<void> save(PlayerState state) async {
    _storedJson = jsonEncode(state.toJson());
  }

  @override
  PlayerState? load() {
    final raw = _storedJson;
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return PlayerState.fromJson(decoded);
  }

  @override
  PlayerState loadOrCreateDefault({required String initialDate}) {
    return load() ?? PlayerState.initial(initialDate: initialDate);
  }

  @override
  Future<void> clear() async {
    _storedJson = null;
  }
}

class FakeActivityPermissionClient implements ActivityPermissionClient {
  FakeActivityPermissionClient({required this.granted});

  final bool granted;
  int requestCalls = 0;

  @override
  Future<bool> isActivityRecognitionGranted() async => granted;

  @override
  Future<bool> requestActivityRecognition() async {
    requestCalls++;
    return granted;
  }
}

class FakeHealthPlatformClient implements HealthPlatformClient {
  FakeHealthPlatformClient({
    this.available = true,
    this.stepsPermissionGranted = true,
    this.stepsByDay = const <String, int>{},
    this.throwOnConfigure = false,
  });

  bool available;
  final bool stepsPermissionGranted;
  final Map<String, int> stepsByDay;
  final bool throwOnConfigure;
  int configureCalls = 0;
  int requestPermissionCalls = 0;

  @override
  Future<void> configure() async {
    configureCalls++;
    if (throwOnConfigure) {
      throw StateError('Simulated Health Connect failure');
    }
  }

  @override
  Future<bool> isHealthConnectAvailable() async => available;

  @override
  Future<bool> hasStepsPermission() async => stepsPermissionGranted;

  @override
  Future<bool> requestStepsPermission() async {
    requestPermissionCalls++;
    return stepsPermissionGranted;
  }

  @override
  Future<int> getTotalStepsInInterval(DateTime start, DateTime end) async {
    final key = HealthStepService.formatDateKey(start);
    return stepsByDay[key] ?? 0;
  }
}

class _FixedRandom implements Random {
  const _FixedRandom(this._value);

  final double _value;

  @override
  bool nextBool() => _value < 0.5;

  @override
  double nextDouble() => _value;

  @override
  int nextInt(int max) => 0;
}

class WidgetTestHarness {
  WidgetTestHarness._({
    required this.saveManager,
    required this.healthClient,
    required this.fixedNow,
    required this.clock,
    required this.fixedRandomDouble,
    required this.activityGranted,
  });

  final SaveManager saveManager;
  final FakeHealthPlatformClient healthClient;
  final DateTime fixedNow;
  final DateTime Function() clock;
  final double fixedRandomDouble;
  final bool activityGranted;

  static Future<WidgetTestHarness> create({
    bool hcAvailable = true,
    bool activityGranted = true,
    bool stepsPermissionGranted = true,
    bool throwOnConfigure = false,
    Map<String, int> stepsByDay = const <String, int>{},
    PlayerState? seedPlayer,
    DateTime? now,
    DateTime Function()? clock,
    double fixedRandomDouble = 0.99,
  }) async {
    final resolvedNow = now ?? DateTime(2026, 12, 18, 9, 30);
    return WidgetTestHarness._(
      saveManager: InMemorySaveManager(seedPlayer),
      healthClient: FakeHealthPlatformClient(
        available: hcAvailable,
        stepsPermissionGranted: stepsPermissionGranted,
        stepsByDay: stepsByDay,
        throwOnConfigure: throwOnConfigure,
      ),
      fixedNow: resolvedNow,
      clock: clock ?? () => resolvedNow,
      fixedRandomDouble: fixedRandomDouble,
      activityGranted: activityGranted,
    );
  }

  List<dynamic> buildOverrides({bool? activityGranted}) {
    final permissionClient = FakeActivityPermissionClient(
      granted: activityGranted ?? this.activityGranted,
    );
    return <dynamic>[
      clockProvider.overrideWithValue(clock),
      randomProvider.overrideWithValue(_FixedRandom(fixedRandomDouble)),
      assetDataRepositoryProvider.overrideWithValue(buildFakeRepository()),
      saveManagerProvider.overrideWith((Ref ref) async => saveManager),
      healthStepServiceProvider.overrideWithValue(
        HealthStepService(
          healthClient: healthClient,
          permissionClient: permissionClient,
        ),
      ),
    ];
  }

  Widget wrapWithApp(
    Widget child, {
    bool? activityGranted,
  }) {
    return ProviderScope(
      overrides:
          buildOverrides(activityGranted: activityGranted ?? this.activityGranted)
              .cast(),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: child,
      ),
    );
  }

  Future<void> dispose() async {}

  static AssetDataRepository buildFakeRepository() {
    final nodes = <Map<String, dynamic>>[
      for (var i = 0; i < region1NodeIds.length; i++)
        <String, dynamic>{
          'node_id': region1NodeIds[i],
          'name': 'Điểm Nút ${i + 1}',
          'recommended_lv': i + 1,
          'unlock_ap_cost': i == 0 ? 0 : (i < 4 ? 1 : 2),
          'required_flags': i == 1
              ? <String>['flag_met_truong_thon']
              : (i >= 2 ? <String>['flag_unlock_${i + 1}'] : <String>[]),
          'connected_nodes': <String>[
            if (i > 0) region1NodeIds[i - 1],
            if (i < region1NodeIds.length - 1) region1NodeIds[i + 1],
          ],
          'gather_activities': i == 0
              ? <Map<String, dynamic>>[
                  <String, dynamic>{
                    'activity_id': 'gather_herbs_node_01',
                    'name': 'Hái cỏ rìa thôn',
                    'ap_cost': 1,
                    'loot_table': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'item_id': 'item_mat_co_chi_huyet',
                        'drop_rate': 1.0,
                        'min_qty': 2,
                        'max_qty': 2,
                        'pity_limit': 1,
                      },
                    ],
                  },
                ]
              : const <Map<String, dynamic>>[],
          'secret_events': i == 0
              ? <Map<String, dynamic>>[
                  <String, dynamic>{
                    'event_id': 'event_01',
                    'title': 'Bụi Lau Rìa Thôn',
                    'ap_cost': 2,
                    'required_lv': 1,
                    'required_flags': const <String>[],
                    'forbidden_flags': const <String>[],
                    'repeatable': false,
                    'description': 'Bụi lau lạnh lẽo sát bức tường sương.',
                    'choices': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'choice_id': 'choice_con',
                        'label': 'Tiến sâu dò tìm (Cần CON >= 2)',
                        'required_stat': <String, dynamic>{
                          'stat': 'con',
                          'min_value': 2,
                        },
                        'hp_delta': 0,
                        'outcome_text': 'Tìm thấy bạc vụn và dược thảo.',
                        'rewards': <String, dynamic>{
                          'exp': 20,
                          'silver': 15,
                          'items': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'item_id': 'item_mat_co_chi_huyet',
                              'quantity': 1,
                            },
                          ],
                          'set_flags': const <String>['flag_event_01_done'],
                        },
                      },
                      <String, dynamic>{
                        'choice_id': 'choice_hard_str',
                        'label': 'Phá tảng đá cổ (Cần STR >= 5)',
                        'required_stat': <String, dynamic>{
                          'stat': 'str',
                          'min_value': 5,
                        },
                        'hp_delta': 0,
                        'outcome_text': 'Đẩy được tảng đá.',
                        'rewards': <String, dynamic>{
                          'exp': 30,
                          'silver': 20,
                          'items': const <Map<String, dynamic>>[],
                          'set_flags': const <String>['flag_event_01_done'],
                        },
                      },
                      <String, dynamic>{
                        'choice_id': 'choice_risk',
                        'label': 'Liều mình luồn bụi gai',
                        'required_stat': null,
                        'hp_delta': -4,
                        'outcome_text': 'Bị gai cào nhưng nhặt được bạc.',
                        'rewards': <String, dynamic>{
                          'exp': 10,
                          'silver': 8,
                          'items': const <Map<String, dynamic>>[],
                          'set_flags': const <String>['flag_event_01_done'],
                        },
                      },
                    ],
                  },
                ]
              : const <Map<String, dynamic>>[],
          'enemy_ids': i == 1
              ? const <String>[
                  'enemy_ran_luc_suoi',
                  'enemy_boss_mang_xa',
                  'enemy_thu_vuong_bat_bai',
                ]
              : const <String>[],
          'npc_ids':
              i == 0 ? const <String>['npc_truong_thon'] : const <String>[],
          'available_stations': i == 0 || i == 1
              ? const <String>['y_quan', 'tiem_ren']
              : const <String>[],
          'max_craft_tier': i == 0 || i == 1 ? 4 : 0,
          'description': 'Mô tả khu vực ${i + 1}.',
        },
    ];

    return AssetDataRepository(
      bundle: _FakeAssetBundle(<String, String>{
        AssetDataRepository.statsProgressionPath: jsonEncode(<String, dynamic>{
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
              'required_items': const <Map<String, dynamic>>[],
              'base_stats': <String, dynamic>{
                'str': 2,
                'dex': 2,
                'con': 2,
                'spi': 0,
              },
              'free_stat_points': 0,
            },
            <String, dynamic>{
              'lv': 2,
              'realm_name': '1. Luyện Bì',
              'required_exp': 150,
              'required_items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'item_id': 'item_med_thang_duoc_luyen_bi',
                  'quantity': 1,
                },
              ],
              'base_stats': <String, dynamic>{
                'str': 3,
                'dex': 3,
                'con': 4,
                'spi': 0,
              },
              'free_stat_points': 1,
            },
            <String, dynamic>{
              'lv': 3,
              'realm_name': 'Khai Linh',
              'required_exp': 200,
              'required_items': const <Map<String, dynamic>>[],
              'base_stats': <String, dynamic>{
                'str': 5,
                'dex': 5,
                'con': 6,
                'spi': 5,
              },
              'free_stat_points': 2,
            },
          ],
        }),
        AssetDataRepository.nodesPath: jsonEncode(nodes),
        AssetDataRepository.questsPath: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'quest_id': 'quest_main_01',
            'title': 'Dọn Rắn Ven Suối',
            'type': 'main',
            'giver_npc_id': 'npc_truong_thon',
            'required_lv': 1,
            'required_flags': const <String>['flag_met_truong_thon'],
            'objectives': <Map<String, dynamic>>[
              <String, dynamic>{
                'type': 'gather',
                'target_id': 'item_mat_co_chi_huyet',
                'required_count': 2,
              },
              <String, dynamic>{
                'type': 'kill',
                'target_id': 'enemy_boss_mang_xa',
                'required_count': 1,
              },
              <String, dynamic>{
                'type': 'talk',
                'target_id': 'npc_truong_thon',
                'required_count': 1,
              },
              <String, dynamic>{
                'type': 'reach_lv',
                'target_id': 'lv_1',
                'required_count': 1,
              },
            ],
            'rewards': <String, dynamic>{
              'exp': 50,
              'silver': 20,
              'items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'item_id': 'item_acc_bua_go',
                  'quantity': 1,
                },
              ],
              'set_flags': const <String>['flag_quest_01_done'],
            },
            'description': 'Thu thập thảo dược và hạ mãng xà.',
          },
          <String, dynamic>{
            'quest_id': 'quest_future_locked',
            'title': 'Nhiệm Vụ Tương Lai',
            'type': 'main',
            'giver_npc_id': 'npc_truong_thon',
            'required_lv': 5,
            'required_flags': const <String>['flag_future_only'],
            'objectives': <Map<String, dynamic>>[
              <String, dynamic>{
                'type': 'kill',
                'target_id': 'enemy_thu_vuong_bat_bai',
                'required_count': 3,
              },
            ],
            'rewards': <String, dynamic>{
              'exp': 100,
              'silver': 50,
              'items': const <Map<String, dynamic>>[],
              'set_flags': const <String>['flag_future_done'],
            },
            'description': 'Chưa đủ điều kiện mở.',
          },
        ]),
        AssetDataRepository.npcsPath: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'npc_id': 'npc_truong_thon',
            'name': 'Trưởng Thôn',
            'node_id': 'node_01_thanh_khe_thon',
            'dialogues': <Map<String, dynamic>>[
              <String, dynamic>{
                'dialogue_id': 'dlg_01',
                'required_flags': const <String>[],
                'forbidden_flags': const <String>[],
                'text': 'Chào mừng tới Thanh Khê Thôn.',
                'set_flags': const <String>['flag_met_truong_thon'],
              },
            ],
          },
        ]),
        AssetDataRepository.itemsPath: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'item_id': 'item_mat_co_chi_huyet',
            'name': 'Cỏ Chỉ Huyết',
            'category': 'material',
            'equip_slot': null,
            'requirements': null,
            'stats_bonus': null,
            'consumable_effect': null,
            'sell_price': 5,
            'description': 'Thảo dược cầm máu.',
          },
          <String, dynamic>{
            'item_id': 'item_mat_sat_tho',
            'name': 'Sắt Thô',
            'category': 'material',
            'equip_slot': null,
            'requirements': null,
            'stats_bonus': null,
            'consumable_effect': null,
            'sell_price': 6,
            'description': 'Quặng sắt thô.',
          },
          <String, dynamic>{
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
            'description': 'Thuốc rèn bì.',
          },
          <String, dynamic>{
            'item_id': 'item_wpn_dao_san_cu',
            'name': 'Dao Săn Cũ',
            'category': 'equipment',
            'equip_slot': 'weapon',
            'requirements': <String, dynamic>{
              'lv': 1,
              'req_str': 2,
              'req_dex': 2,
            },
            'stats_bonus': <String, dynamic>{
              'atk': 3,
              'def': 0,
              'max_hp': 0,
              'spd': 1,
            },
            'consumable_effect': null,
            'sell_price': 10,
            'description': 'Dao săn quen tay.',
          },
          <String, dynamic>{
            'item_id': 'item_wpn_trong_kiem',
            'name': 'Trọng Kiếm',
            'category': 'equipment',
            'equip_slot': 'weapon',
            'requirements': <String, dynamic>{
              'lv': 2,
              'req_str': 6,
              'req_dex': 3,
            },
            'stats_bonus': <String, dynamic>{
              'atk': 6,
              'def': 1,
              'max_hp': 0,
              'spd': -1,
            },
            'consumable_effect': null,
            'sell_price': 35,
            'description': 'Kiếm nặng khó cầm.',
          },
          <String, dynamic>{
            'item_id': 'item_arm_ao_vai',
            'name': 'Áo Vải Dày',
            'category': 'equipment',
            'equip_slot': 'armor',
            'requirements': <String, dynamic>{
              'lv': 1,
              'req_str': 1,
              'req_dex': 1,
            },
            'stats_bonus': <String, dynamic>{
              'atk': 0,
              'def': 2,
              'max_hp': 5,
              'spd': 0,
            },
            'consumable_effect': null,
            'sell_price': 8,
            'description': 'Áo vải bảo hộ.',
          },
          <String, dynamic>{
            'item_id': 'item_acc_bua_go',
            'name': 'Bùa Gỗ',
            'category': 'equipment',
            'equip_slot': 'accessory',
            'requirements': <String, dynamic>{
              'lv': 1,
              'req_str': 1,
              'req_dex': 1,
            },
            'stats_bonus': <String, dynamic>{
              'atk': 1,
              'def': 1,
              'max_hp': 0,
              'spd': 1,
            },
            'consumable_effect': null,
            'sell_price': 12,
            'description': 'Bùa hộ thân.',
          },
          <String, dynamic>{
            'item_id': 'item_quest_huyet_thu',
            'name': 'Huyết Thư Cổ',
            'category': 'quest_item',
            'equip_slot': null,
            'requirements': null,
            'stats_bonus': null,
            'consumable_effect': null,
            'sell_price': 0,
            'description': 'Di vật nhiệm vụ quan trọng.',
          },
        ]),
        AssetDataRepository.recipesPath: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'recipe_id': 'recipe_thang_duoc',
            'name': 'Sắc Thang Dược Luyện Bì',
            'station': 'y_quan',
            'required_tier': 1,
            'silver_cost': 10,
            'ingredients': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_mat_co_chi_huyet',
                'quantity': 2,
              },
            ],
            'result_item_id': 'item_med_thang_duoc_luyen_bi',
            'result_quantity': 1,
          },
          <String, dynamic>{
            'recipe_id': 'recipe_dao_san',
            'name': 'Rèn Dao Săn Cũ',
            'station': 'tiem_ren',
            'required_tier': 2,
            'silver_cost': 12,
            'ingredients': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_mat_sat_tho',
                'quantity': 2,
              },
            ],
            'result_item_id': 'item_wpn_dao_san_cu',
            'result_quantity': 1,
          },
        ]),
        AssetDataRepository.enemiesPath: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'enemy_id': 'enemy_ran_luc_suoi',
            'name': 'Rắn Lục Ven Suối',
            'lv': 1,
            'is_boss': false,
            'stats': <String, dynamic>{
              'max_hp': 4,
              'atk': 1,
              'def': 0,
              'spd': 1,
              'crit_rate': 0.0,
            },
            'silver_reward': 8,
            'exp_reward': 12,
            'loot_table': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_mat_co_chi_huyet',
                'drop_rate': 1.0,
                'min_qty': 1,
                'max_qty': 1,
                'pity_limit': 1,
              },
            ],
          },
          <String, dynamic>{
            'enemy_id': 'enemy_boss_mang_xa',
            'name': 'Mãng Xà Khe Suối',
            'lv': 1,
            'is_boss': true,
            'stats': <String, dynamic>{
              'max_hp': 4,
              'atk': 1,
              'def': 0,
              'spd': 10,
              'crit_rate': 0.0,
            },
            'silver_reward': 15,
            'exp_reward': 25,
            'loot_table': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'item_mat_sat_tho',
                'drop_rate': 1.0,
                'min_qty': 1,
                'max_qty': 1,
                'pity_limit': 1,
              },
            ],
          },
          <String, dynamic>{
            'enemy_id': 'enemy_thu_vuong_bat_bai',
            'name': 'Thú Vương Bất Bại',
            'lv': 8,
            'is_boss': true,
            'stats': <String, dynamic>{
              'max_hp': 500,
              'atk': 50,
              'def': 20,
              'spd': 20,
              'crit_rate': 0.0,
            },
            'silver_reward': 100,
            'exp_reward': 100,
            'loot_table': const <Map<String, dynamic>>[],
          },
        ]),
        AssetDataRepository.worldMapPath: jsonEncode(<String, dynamic>{
          'map_id': 'test_region_01',
          'region_name': 'Biên Hoang Chi Địa',
          'vision_radius': 2,
          'zones': <Map<String, dynamic>>[
            for (var i = 0; i < region1NodeIds.length; i++)
              <String, dynamic>{
                'zone_id': region1NodeIds[i],
                'name': 'Điểm Nút ${i + 1}',
                'is_hub': i == 0,
                'label_q': i * 3,
                'label_r': 0,
                'spawn_q': i * 3,
                'spawn_r': 0,
                'rest_cost': 5 + i * 5,
                'rest_name': 'Nhà Nghỉ ${i + 1}',
                'required_flags': i == 1
                    ? <String>['flag_met_truong_thon']
                    : (i >= 2 ? <String>['flag_unlock_${i + 1}'] : <String>[]),
              },
          ],
          'tiles': <Map<String, dynamic>>[
            // Node 1 walkable tiles: (-1,0), (-1,1), (0,0), (1,0), (0,-1), (0,1), (1,-1)
            for (final c in const <List<int>>[
              <int>[-1, 0],
              <int>[-1, 1],
              <int>[0, 0],
              <int>[1, 0],
              <int>[0, -1],
              <int>[0, 1],
              <int>[1, -1],
            ])
              <String, dynamic>{
                'q': c[0],
                'r': c[1],
                'zone_id': 'node_01_thanh_khe_thon',
                'terrain': 'village_ground',
                'walkable': true,
                'prop': null,
                'gate_required_flags': const <String>[],
              },
            // Locked gate tile at (2,0) into Node 2
            <String, dynamic>{
              'q': 2,
              'r': 0,
              'zone_id': 'node_01_thanh_khe_thon',
              'terrain': 'bridge',
              'walkable': true,
              'prop': 'bridge_rail',
              'gate_required_flags': const <String>['flag_met_truong_thon'],
            },
            // Node 2 walkable tiles around (3,0)
            for (final c in const <List<int>>[
              <int>[3, 0],
              <int>[4, 0],
              <int>[3, -1],
              <int>[3, 1],
              <int>[2, 1],
              <int>[4, -1],
            ])
              <String, dynamic>{
                'q': c[0],
                'r': c[1],
                'zone_id': 'node_02_bo_suoi_thanh_khe',
                'terrain': 'grass',
                'walkable': true,
                'prop': null,
                'gate_required_flags': const <String>[],
              },
            // Stub spawns for remaining nodes 3..9
            for (var i = 2; i < region1NodeIds.length; i++)
              <String, dynamic>{
                'q': i * 3,
                'r': 0,
                'zone_id': region1NodeIds[i],
                'terrain': 'stone',
                'walkable': true,
                'prop': null,
                'gate_required_flags': <String>['flag_unlock_${i + 1}'],
              },
          ],
          'pois': <Map<String, dynamic>>[
            // Node 1 POIs (all walkable, players must step onto POI tile: hexDistance == 0)
            <String, dynamic>{
              'poi_id': 'poi_npc_truong_thon',
              'type': 'npc',
              'target_id': 'npc_truong_thon',
              'zone_id': 'node_01_thanh_khe_thon',
              'q': -1,
              'r': 0,
            },
            <String, dynamic>{
              'poi_id': 'poi_rest_n1',
              'type': 'rest',
              'target_id': 'node_01_thanh_khe_thon',
              'zone_id': 'node_01_thanh_khe_thon',
              'q': -1,
              'r': 1,
            },
            <String, dynamic>{
              'poi_id': 'poi_gather_herbs_node_01',
              'type': 'gather',
              'target_id': 'gather_herbs_node_01',
              'zone_id': 'node_01_thanh_khe_thon',
              'q': 1,
              'r': 0,
            },
            <String, dynamic>{
              'poi_id': 'poi_station_n1_y_quan',
              'type': 'station',
              'target_id': 'y_quan',
              'zone_id': 'node_01_thanh_khe_thon',
              'q': 0,
              'r': -1,
            },
            <String, dynamic>{
              'poi_id': 'poi_station_n1_tiem_ren',
              'type': 'station',
              'target_id': 'tiem_ren',
              'zone_id': 'node_01_thanh_khe_thon',
              'q': 0,
              'r': 1,
            },
            <String, dynamic>{
              'poi_id': 'poi_hidden_event_01',
              'type': 'hidden_site',
              'target_id': 'event_01',
              'zone_id': 'node_01_thanh_khe_thon',
              'q': 1,
              'r': -1,
            },
            // Node 2 POIs all within distance <= 1 of spawn (3,0)
            <String, dynamic>{
              'poi_id': 'poi_enemy_ran_luc',
              'type': 'enemy',
              'target_id': 'enemy_ran_luc_suoi',
              'zone_id': 'node_02_bo_suoi_thanh_khe',
              'q': 4,
              'r': 0,
            },
            <String, dynamic>{
              'poi_id': 'poi_enemy_boss_mang_xa',
              'type': 'enemy',
              'target_id': 'enemy_boss_mang_xa',
              'zone_id': 'node_02_bo_suoi_thanh_khe',
              'q': 3,
              'r': -1,
            },
            <String, dynamic>{
              'poi_id': 'poi_enemy_thu_vuong',
              'type': 'enemy',
              'target_id': 'enemy_thu_vuong_bat_bai',
              'zone_id': 'node_02_bo_suoi_thanh_khe',
              'q': 3,
              'r': 1,
            },
            <String, dynamic>{
              'poi_id': 'poi_station_n2_y_quan',
              'type': 'station',
              'target_id': 'y_quan',
              'zone_id': 'node_02_bo_suoi_thanh_khe',
              'q': 2,
              'r': 1,
            },
            <String, dynamic>{
              'poi_id': 'poi_station_n2_tiem_ren',
              'type': 'station',
              'target_id': 'tiem_ren',
              'zone_id': 'node_02_bo_suoi_thanh_khe',
              'q': 4,
              'r': -1,
            },
          ],
        }),
      }),
    );
  }
}
