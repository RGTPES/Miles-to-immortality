import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/quest_engine.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  const npc = NpcDefinition(
    npcId: 'npc_truong_thon',
    name: 'Trưởng Thôn',
    nodeId: 'node_01_thanh_khe_thon',
    dialogues: <NpcDialogue>[
      NpcDialogue(
        dialogueId: 'dlg_01',
        requiredFlags: <String>[],
        forbiddenFlags: <String>['flag_met_truong_thon'],
        text: 'Ngươi tỉnh rồi sao?',
        setFlags: <String>['flag_met_truong_thon'],
      ),
      NpcDialogue(
        dialogueId: 'dlg_02',
        requiredFlags: <String>['flag_met_truong_thon'],
        forbiddenFlags: <String>[],
        text: 'Hãy đi tìm A Sơn.',
        setFlags: <String>[],
      ),
    ],
  );

  const quest = QuestDefinition(
    questId: 'quest_main_01',
    title: 'Thử Thách Đầu Tiên',
    type: QuestType.main,
    giverNpcId: 'npc_truong_thon',
    requiredLv: 1,
    requiredFlags: <String>['flag_met_truong_thon'],
    objectives: <QuestObjective>[
      QuestObjective(
        type: QuestObjectiveType.talk,
        targetId: 'npc_truong_thon',
        requiredCount: 1,
      ),
      QuestObjective(
        type: QuestObjectiveType.gather,
        targetId: 'item_mat_co_chi_huyet',
        requiredCount: 2,
      ),
      QuestObjective(
        type: QuestObjectiveType.kill,
        targetId: 'enemy_ran_luc_suoi',
        requiredCount: 1,
      ),
      QuestObjective(
        type: QuestObjectiveType.reachLv,
        targetId: '2',
        requiredCount: 2,
      ),
    ],
    rewards: QuestRewards(
      exp: 50,
      silver: 20,
      items: <ItemQuantity>[
        ItemQuantity(itemId: 'item_wpn_dao_san_cu', quantity: 1),
      ],
      setFlags: <String>['flag_quest_main_01_done'],
    ),
    description: 'Hoàn thành cả 4 loại mục tiêu.',
  );

  const itemsById = <String, ItemDefinition>{
    'item_wpn_dao_san_cu': ItemDefinition(
      itemId: 'item_wpn_dao_san_cu',
      name: 'Dao Săn Cũ',
      category: ItemCategory.equipment,
      equipSlot: EquipSlot.weapon,
      requirements: ItemRequirements(lv: 1, reqStr: 2, reqDex: 2),
      statsBonus: StatsBonus(atk: 1, def: 0, maxHp: 0, spd: 0),
      consumableEffect: null,
      sellPrice: 8,
      description: 'Dao.',
    ),
  };

  const engine = QuestEngine();

  group('QuestEngine', () {
    test('selects branching NPC dialogue based on flags and sets new flags for 0 AP', () {
      final state = PlayerState.initial(initialDate: '2026-12-17')
          .copyWith(currentAp: 0);

      final firstTalk = engine.talkToNpc(state: state, npc: npc);
      expect(firstTalk.dialogue?.dialogueId, 'dlg_01');
      expect(firstTalk.state.storyFlags, contains('flag_met_truong_thon'));
      expect(firstTalk.state.currentAp, 0);

      final secondTalk = engine.talkToNpc(state: firstTalk.state, npc: npc);
      expect(secondTalk.dialogue?.dialogueId, 'dlg_02');
    });

    test('tracks gather, kill, talk, reach_lv objectives and completes quest cleanly', () {
      var state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        storyFlags: const <String>['flag_met_truong_thon'],
      );

      final accepted = engine.acceptQuest(state: state, quest: quest);
      expect(accepted.success, isTrue);
      state = accepted.state;

      // Not ready yet
      expect(engine.canCompleteQuest(state: state, quest: quest), isFalse);

      // Update talk, kill, gather, reach_lv
      state = engine.talkToNpc(state: state, npc: npc).state;
      state = engine.recordKill(state: state, enemyId: 'enemy_ran_luc_suoi');
      state = state.copyWith(
        lv: 2,
        inventory: const <InventoryEntry>[
          InventoryEntry(
            instanceId: 'stack_herb',
            itemId: 'item_mat_co_chi_huyet',
            quantity: 2,
          ),
        ],
      );

      expect(engine.canCompleteQuest(state: state, quest: quest), isTrue);

      final completed = engine.completeQuest(
        state: state,
        quest: quest,
        itemsById: itemsById,
      );
      expect(completed.success, isTrue);
      expect(completed.state.currentExp, 50);
      expect(completed.state.silver, 20);
      expect(
        completed.state.completedQuestIds,
        contains('quest_main_01'),
      );
      expect(
        completed.state.activeQuests.containsKey('quest_main_01'),
        isFalse,
      );
      expect(
        completed.state.storyFlags,
        contains('flag_quest_main_01_done'),
      );
      expect(
        completed.state.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_wpn_dao_san_cu',
        ),
        isTrue,
      );
      expect(
        completed.state.inventory.any(
          (InventoryEntry e) => e.itemId == 'item_mat_co_chi_huyet',
        ),
        isFalse,
      );
    });

    test('isNpcVisible checks requiredFlags and forbiddenFlags', () {
      const hiddenNpc = NpcDefinition(
        npcId: 'npc_rescued',
        name: 'Tiêu Sư',
        nodeId: 'node_05_trai_son_tac',
        requiredFlags: <String>['flag_boss_done'],
        forbiddenFlags: <String>['flag_npc_departed'],
        dialogues: <NpcDialogue>[],
      );

      final initial = PlayerState.initial(initialDate: '2026-12-28');
      expect(engine.isNpcVisible(state: initial, npc: hiddenNpc), isFalse);

      final unlocked = initial.copyWith(
        storyFlags: const <String>['flag_boss_done'],
      );
      expect(engine.isNpcVisible(state: unlocked, npc: hiddenNpc), isTrue);

      final departed = initial.copyWith(
        storyFlags: const <String>['flag_boss_done', 'flag_npc_departed'],
      );
      expect(engine.isNpcVisible(state: departed, npc: hiddenNpc), isFalse);
    });
  });
}
