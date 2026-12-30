import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_showcase_illustration.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/carved_bronze_frame.dart';

enum _CharacterSubPanel { inventory, stats, breakthrough }

/// Màn 6: WalkScape-inspired Character Stage with HD Xianxia standing hero,
/// flanking fixed equipment slots (armor / weapon / accessory), and 3 panels
/// (`Túi Đồ`, `Chỉ Số`, `Đột Phá`).
class CharacterInventoryScreen extends ConsumerStatefulWidget {
  const CharacterInventoryScreen({super.key});

  @override
  ConsumerState<CharacterInventoryScreen> createState() =>
      _CharacterInventoryScreenState();
}

class _CharacterInventoryScreenState
    extends ConsumerState<CharacterInventoryScreen> {
  _CharacterSubPanel _activePanel = _CharacterSubPanel.inventory;
  ItemCategory? _selectedCategory;

  void _openBagPanel({ItemCategory? category}) {
    setState(() {
      _activePanel = _CharacterSubPanel.inventory;
      _selectedCategory = category;
    });
  }

  Future<void> _handleSellTap(
    BuildContext context,
    InventoryEntry entry,
    ItemDefinition item,
  ) async {
    if (item.category == ItemCategory.questItem) {
      return;
    }
    if (entry.quantity <= 1) {
      await ref
          .read(gameSessionControllerProvider.notifier)
          .sellItem(entry.instanceId, quantity: 1);
      return;
    }

    final chosenQty = await showDialog<int>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _SellQuantityDialog(
          itemName: item.name,
          unitPrice: item.sellPrice,
          maxQuantity: entry.quantity,
        );
      },
    );
    if (!mounted || chosenQty == null || chosenQty <= 0) {
      return;
    }
    await ref
        .read(gameSessionControllerProvider.notifier)
        .sellItem(entry.instanceId, quantity: chosenQty);
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(gameSessionControllerProvider);
    final theme = Theme.of(context);

    return sessionAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (Object error, StackTrace stackTrace) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: InkCard(
            title: GameMessages.sessionLoadError,
            borderColor: AppColors.cinnabarAccent,
            child: Text(error.toString(), style: theme.textTheme.bodySmall),
          ),
        ),
      ),
      data: (GameSessionState session) {
        final player = session.player;
        final derived = session.derivedStats;
        final progression = session.catalog.statsProgression;
        final itemsById = session.catalog.itemsById;
        final cultivationEngine = ref.read(cultivationEngineProvider);
        final inventoryEngine = ref.read(inventoryEngineProvider);

        final currentLevel =
            progression.levelFor(player.lv) ?? progression.levels.first;
        final nextLevel = progression.nextLevelAfter(player.lv);
        final canBreakthrough = cultivationEngine.canBreakthrough(
          state: player,
          progression: progression,
        );
        final unlocksSpi = nextLevel != null &&
            nextLevel.baseStats.spi > currentLevel.baseStats.spi;
        final currentNodeName =
            session.catalog.nodesById[player.currentNodeId]?.name ??
                player.currentNodeId;

        final hpRatio = derived.maxHp > 0
            ? (player.currentHp / derived.maxHp).clamp(0.0, 1.0)
            : 0.0;
        final expRatio = nextLevel != null && nextLevel.requiredExp > 0
            ? (player.currentExp / nextLevel.requiredExp).clamp(0.0, 1.0)
            : 1.0;

        final filteredInventory = player.inventory.where((InventoryEntry entry) {
          if (_selectedCategory == null) {
            return true;
          }
          return itemsById[entry.itemId]?.category == _selectedCategory;
        }).toList();

        final weaponId = player.equippedItems[EquipSlot.weapon];
        final armorId = player.equippedItems[EquipSlot.armor];
        final accessoryId = player.equippedItems[EquipSlot.accessory];

        return ListView(
          padding: const EdgeInsets.all(12),
          children: <Widget>[
            // 1. Top Cultivation Identity Banner Card (Carved Bronze Thủy Mặc)
            CarvedBronzeFrame(
              borderRadius: 12,
              cornerLength: 7.0,
              backgroundAlpha: 0.96,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        transform: Matrix4.rotationZ(0.785398),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE9C46A),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              player.characterName.trim().isNotEmpty
                                  ? player.characterName.trim()
                                  : GameMessages.characterLevelRealmHeader(
                                      player.lv,
                                      currentLevel.realmName,
                                    ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: AppColors.parchmentText,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              player.characterName.trim().isNotEmpty
                                  ? GameMessages.characterNameRealmSubtitle(
                                      player.lv,
                                      currentLevel.realmName,
                                      currentNodeName,
                                    )
                                  : GameMessages.characterCurrentNodeLine(
                                      currentNodeName,
                                    ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.bronzeBorder,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: GameMessages.silverBadge(player.silver),
                        icon: Icons.monetization_on_outlined,
                        color: AppColors.bronzeBorder,
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _StatProgressBar(
                          label: GameMessages.hpBarLabel(
                            player.currentHp,
                            derived.maxHp,
                          ),
                          value: hpRatio,
                          color: AppColors.cinnabarAccent,
                          compact: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatProgressBar(
                          label: nextLevel != null
                              ? GameMessages.expBarLabel(
                                  player.currentExp,
                                  nextLevel.requiredExp,
                                )
                              : GameMessages.maxRealmReachedLabel,
                          value: expRatio,
                          color: AppColors.jadeAccent,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 2. Grand Xianxia Cultivation Showcase Stage
            CarvedBronzeFrame(
              borderRadius: 14,
              borderWidth: 1.5,
              cornerLength: 8.5,
              backgroundAlpha: 1.0,
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12.5),
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: Image.asset(
                        HeroAppearance.stageBackdropAsset,
                        key: const Key('character_stage_backdrop'),
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              AppColors.inkBackground.withValues(alpha: 0.22),
                              AppColors.inkBackground.withValues(alpha: 0.04),
                              AppColors.inkBackground.withValues(alpha: 0.42),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 14,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          // Left Equipment Column: Armor & Weapon
                          SizedBox(
                            width: 84,
                            child: _EquipmentTrayColumn(
                              children: <Widget>[
                                _EquipSlotTile(
                                  slot: EquipSlot.armor,
                                  itemId: armorId,
                                  item: armorId == null
                                      ? null
                                      : itemsById[armorId],
                                  onTapEmpty: () => _openBagPanel(
                                    category: ItemCategory.equipment,
                                  ),
                                  onUnequip: () async {
                                    await ref
                                        .read(
                                          gameSessionControllerProvider
                                              .notifier,
                                        )
                                        .unequipItem(EquipSlot.armor);
                                  },
                                ),
                                Divider(
                                  height: 14,
                                  color: AppColors.bronzeBorder
                                      .withValues(alpha: 0.45),
                                ),
                                _EquipSlotTile(
                                  slot: EquipSlot.weapon,
                                  itemId: weaponId,
                                  item: weaponId == null
                                      ? null
                                      : itemsById[weaponId],
                                  onTapEmpty: () => _openBagPanel(
                                    category: ItemCategory.equipment,
                                  ),
                                  onUnequip: () async {
                                    await ref
                                        .read(
                                          gameSessionControllerProvider
                                              .notifier,
                                        )
                                        .unequipItem(EquipSlot.weapon);
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),

                          // Center HD Standing Hero on carved stone terrace
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                SizedBox(
                                  height: 224,
                                  child: Stack(
                                    alignment: Alignment.bottomCenter,
                                    children: <Widget>[
                                      Positioned(
                                        bottom: 4,
                                        child: Container(
                                          width: 108,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            borderRadius: const BorderRadius.all(
                                              Radius.elliptical(54, 11),
                                            ),
                                            gradient: RadialGradient(
                                              colors: <Color>[
                                                const Color(0xFFE9C46A)
                                                    .withValues(alpha: 0.24),
                                                AppColors.jadeAccent
                                                    .withValues(alpha: 0.08),
                                                Colors.transparent,
                                              ],
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFE9C46A)
                                                  .withValues(alpha: 0.42),
                                              width: 1.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: HeroShowcaseIllustration(
                                          key: const Key('character_hero_avatar'),
                                          gender: player.gender,
                                          width: 152,
                                          height: 224,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  key: const Key('character_open_bag_button'),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: AppColors.woodCard
                                        .withValues(alpha: 0.94),
                                    foregroundColor: const Color(0xFFE9C46A),
                                    side: const BorderSide(
                                      color: AppColors.bronzeBorder,
                                      width: 1.2,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(0, 34),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () => _openBagPanel(),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Flexible(
                                        child: Text(
                                          GameMessages.characterOpenBagButton,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(Icons.arrow_forward, size: 15),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),

                          // Right Column: Accessory + Quick Combat Stats
                          SizedBox(
                            width: 84,
                            child: _EquipmentTrayColumn(
                              children: <Widget>[
                                _EquipSlotTile(
                                  slot: EquipSlot.accessory,
                                  itemId: accessoryId,
                                  item: accessoryId == null
                                      ? null
                                      : itemsById[accessoryId],
                                  onTapEmpty: () => _openBagPanel(
                                    category: ItemCategory.equipment,
                                  ),
                                  onUnequip: () async {
                                    await ref
                                        .read(
                                          gameSessionControllerProvider
                                              .notifier,
                                        )
                                        .unequipItem(EquipSlot.accessory);
                                  },
                                ),
                                Divider(
                                  height: 14,
                                  color: AppColors.bronzeBorder
                                      .withValues(alpha: 0.45),
                                ),
                                _QuickStatsTile(
                                  atk: derived.atk,
                                  def: derived.def,
                                  spd: derived.spd,
                                  onTap: () {
                                    setState(() {
                                      _activePanel = _CharacterSubPanel.stats;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 3. Three Framed Bottom Switch Buttons
            Row(
              children: <Widget>[
                Expanded(
                  child: _PanelSwitchButton(
                    key: const Key('character_panel_inventory'),
                    label: GameMessages.characterPanelInventory,
                    selected: _activePanel == _CharacterSubPanel.inventory,
                    showDot: false,
                    onTap: () {
                      setState(() {
                        _activePanel = _CharacterSubPanel.inventory;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _PanelSwitchButton(
                    key: const Key('character_panel_stats'),
                    label: GameMessages.characterPanelStats,
                    selected: _activePanel == _CharacterSubPanel.stats,
                    showDot: player.unspentStatPoints > 0,
                    onTap: () {
                      setState(() {
                        _activePanel = _CharacterSubPanel.stats;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _PanelSwitchButton(
                    key: const Key('character_panel_breakthrough'),
                    label: GameMessages.characterPanelBreakthrough,
                    selected: _activePanel == _CharacterSubPanel.breakthrough,
                    showDot: canBreakthrough,
                    onTap: () {
                      setState(() {
                        _activePanel = _CharacterSubPanel.breakthrough;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 4. Active Sub-Panel Content
            switch (_activePanel) {
              _CharacterSubPanel.inventory => _buildInventoryCard(
                  context: context,
                  theme: theme,
                  player: player,
                  derived: derived,
                  itemsById: itemsById,
                  inventoryEngine: inventoryEngine,
                  filteredInventory: filteredInventory,
                ),
              _CharacterSubPanel.stats => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildStatsCard(
                      theme: theme,
                      player: player,
                      derived: derived,
                    ),
                    const SizedBox(height: 12),
                    _buildGatherSkillsCard(
                      theme: theme,
                      player: player,
                      skillsConfig: session.catalog.statsProgression.gatherSkills,
                    ),
                  ],
                ),
              _CharacterSubPanel.breakthrough => _buildBreakthroughCard(
                  theme: theme,
                  player: player,
                  derived: derived,
                  currentLevel: currentLevel,
                  nextLevel: nextLevel,
                  canBreakthrough: canBreakthrough,
                  unlocksSpi: unlocksSpi,
                  hpRatio: hpRatio,
                  expRatio: expRatio,
                  itemsById: itemsById,
                  inventoryEngine: inventoryEngine,
                ),
            },
          ],
        );
      },
    );
  }

  Widget _buildBreakthroughCard({
    required ThemeData theme,
    required PlayerState player,
    required DerivedStats derived,
    required LevelProgression currentLevel,
    required LevelProgression? nextLevel,
    required bool canBreakthrough,
    required bool unlocksSpi,
    required double hpRatio,
    required double expRatio,
    required Map<String, ItemDefinition> itemsById,
    required InventoryEngine inventoryEngine,
  }) {
    return InkCard(
      title: GameMessages.breakthroughSectionTitle,
      trailing: StatusPill(
        label: GameMessages.levelBadge(player.lv),
        color: AppColors.jadeAccent,
        filled: true,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            currentLevel.realmName,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          _StatProgressBar(
            label: GameMessages.hpBarLabel(player.currentHp, derived.maxHp),
            value: hpRatio,
            color: AppColors.cinnabarAccent,
          ),
          const SizedBox(height: 8),
          _StatProgressBar(
            label: nextLevel != null
                ? GameMessages.expBarLabel(
                    player.currentExp,
                    nextLevel.requiredExp,
                  )
                : GameMessages.maxRealmReachedLabel,
            value: expRatio,
            color: AppColors.jadeAccent,
          ),
          if (nextLevel != null) ...<Widget>[
            const Divider(height: 22),
            Text(
              GameMessages.breakthroughRequirementsTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Text(
              '• ${GameMessages.breakthroughExpCheck(player.currentExp, nextLevel.requiredExp)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: player.currentExp >= nextLevel.requiredExp
                    ? AppColors.jadeAccent
                    : AppColors.cinnabarAccent,
              ),
            ),
            for (final req in nextLevel.requiredItems)
              Builder(
                builder: (BuildContext context) {
                  final owned = inventoryEngine.countItem(player, req.itemId);
                  final itemName = itemsById[req.itemId]?.name ?? req.itemId;
                  final ok = owned >= req.quantity;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          ok
                              ? Icons.check_circle_outline
                              : Icons.radio_button_unchecked,
                          size: 14,
                          color: ok
                              ? AppColors.jadeAccent
                              : AppColors.cinnabarAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            GameMessages.breakthroughItemCheck(
                              itemName,
                              owned,
                              req.quantity,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ok
                                  ? AppColors.jadeAccent
                                  : AppColors.cinnabarAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            if (unlocksSpi) ...<Widget>[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusPill(
                  label: GameMessages.breakthroughSpiUnlockNotice(
                    currentLevel.baseStats.spi,
                    nextLevel.baseStats.spi,
                  ),
                  icon: Icons.auto_awesome,
                  color: AppColors.jadeAccent,
                  filled: true,
                ),
              ),
            ],
            const SizedBox(height: 12),
            ElevatedButton(
              key: const Key('breakthrough_button'),
              onPressed: canBreakthrough
                  ? () async {
                      await ref
                          .read(gameSessionControllerProvider.notifier)
                          .attemptBreakthrough();
                    }
                  : null,
              child: const Text(GameMessages.breakthroughButton),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatsCard({
    required ThemeData theme,
    required PlayerState player,
    required DerivedStats derived,
  }) {
    return InkCard(
      title: GameMessages.attributesSectionTitle,
      trailing: StatusPill(
        label: GameMessages.statPointsBadge(player.unspentStatPoints),
        color: player.unspentStatPoints > 0
            ? AppColors.jadeAccent
            : AppColors.bronzeBorder,
        filled: player.unspentStatPoints > 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            GameMessages.unspentStatPointsLabel(player.unspentStatPoints),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          _AttributeRow(
            label: GameMessages.attributeLabel('str'),
            value: derived.str,
            canAllocate: player.unspentStatPoints > 0,
            buttonKey: const Key('allocate_stat_str'),
            onAllocate: () async {
              await ref
                  .read(gameSessionControllerProvider.notifier)
                  .allocateStatPoint(AllocatableAttribute.str);
            },
          ),
          _AttributeRow(
            label: GameMessages.attributeLabel('dex'),
            value: derived.dex,
            canAllocate: player.unspentStatPoints > 0,
            buttonKey: const Key('allocate_stat_dex'),
            onAllocate: () async {
              await ref
                  .read(gameSessionControllerProvider.notifier)
                  .allocateStatPoint(AllocatableAttribute.dex);
            },
          ),
          _AttributeRow(
            label: GameMessages.attributeLabel('con'),
            value: derived.con,
            canAllocate: player.unspentStatPoints > 0,
            buttonKey: const Key('allocate_stat_con'),
            onAllocate: () async {
              await ref
                  .read(gameSessionControllerProvider.notifier)
                  .allocateStatPoint(AllocatableAttribute.con);
            },
          ),
          _AttributeRow(
            label: GameMessages.attributeLabel('spi'),
            value: derived.spi,
            canAllocate: false,
            hint: derived.spi == 0 ? GameMessages.spiLockedHint : null,
          ),
          const Divider(height: 22),
          Text(
            GameMessages.derivedStatsSectionTitle,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              StatusPill(
                label: '${GameMessages.derivedHpLabel}: ${derived.maxHp}',
                color: AppColors.cinnabarAccent,
              ),
              StatusPill(
                label: '${GameMessages.derivedAtkLabel}: ${derived.atk}',
                color: AppColors.bronzeBorder,
              ),
              StatusPill(
                label: '${GameMessages.derivedDefLabel}: ${derived.def}',
                color: AppColors.bronzeBorder,
              ),
              StatusPill(
                label: '${GameMessages.derivedSpdLabel}: ${derived.spd}',
                color: AppColors.jadeAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGatherSkillsCard({
    required ThemeData theme,
    required PlayerState player,
    required GatherSkillsConfig skillsConfig,
  }) {
    return InkCard(
      key: const Key('character_gather_skills_card'),
      title: GameMessages.gatherSkillsSectionTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < GatherSkillType.values.length; i++) ...<Widget>[
            Builder(
              builder: (BuildContext context) {
                final skill = GatherSkillType.values[i];
                final lv = player.gatherSkillLevel(skill);
                final exp = player.gatherSkillExpFor(skill);
                final needed = skillsConfig.expNeededForNextLevel(lv);
                final ratio =
                    needed <= 0 ? 1.0 : (exp / needed).clamp(0.0, 1.0);
                final dropBonusPct =
                    ((lv - 1) * skillsConfig.dropRateBonusPerLv * 100).round();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            GameMessages.gatherSkillLevelBadge(
                              GameMessages.gatherSkillName(skill),
                              lv,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: AppColors.parchmentText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          needed > 0
                              ? GameMessages.gatherSkillExpProgress(exp, needed)
                              : GameMessages.gatherSkillMaxLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.bronzeBorder,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                        backgroundColor: AppColors.inkBackground,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.jadeAccent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      GameMessages.gatherSkillBonusSummary(dropBonusPct, false),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.jadeAccent,
                      ),
                    ),
                  ],
                );
              },
            ),
            if (i < GatherSkillType.values.length - 1)
              const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildInventoryCard({
    required BuildContext context,
    required ThemeData theme,
    required PlayerState player,
    required DerivedStats derived,
    required Map<String, ItemDefinition> itemsById,
    required InventoryEngine inventoryEngine,
    required List<InventoryEntry> filteredInventory,
  }) {
    return InkCard(
      title: GameMessages.inventorySectionTitle,
      trailing: StatusPill(
        label: GameMessages.silverBadge(player.silver),
        icon: Icons.monetization_on_outlined,
        color: AppColors.bronzeBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                ChoiceChip(
                  key: const Key('inventory_filter_all'),
                  label: const Text(GameMessages.inventoryFilterAll),
                  selected: _selectedCategory == null,
                  onSelected: (bool selected) {
                    if (selected) {
                      setState(() {
                        _selectedCategory = null;
                      });
                    }
                  },
                ),
                for (final category in ItemCategory.values) ...<Widget>[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: Key('inventory_filter_${category.jsonValue}'),
                    label: Text(GameMessages.itemCategoryLabel(category)),
                    selected: _selectedCategory == category,
                    onSelected: (bool selected) {
                      if (selected) {
                        setState(() {
                          _selectedCategory = category;
                        });
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (filteredInventory.isEmpty)
            const Text(GameMessages.inventoryEmptyLabel)
          else
            for (var i = 0; i < filteredInventory.length; i++) ...<Widget>[
              Builder(
                builder: (BuildContext context) {
                  final entry = filteredInventory[i];
                  final item = itemsById[entry.itemId];
                  if (item == null) {
                    return const SizedBox.shrink();
                  }

                  final req = item.requirements;
                  final meetsEquipReqs = inventoryEngine.canEquipItem(
                    state: player,
                    item: item,
                    derivedStats: derived,
                  );
                  final bonusText = item.statsBonus == null
                      ? ''
                      : GameMessages.itemStatsBonusLabel(item.statsBonus!);
                  final effectText = item.consumableEffect == null
                      ? ''
                      : GameMessages.itemConsumableEffectLabel(
                          item.consumableEffect!,
                        );
                  final iconAsset = item.equipSlot != null
                      ? HeroAppearance.equipmentIconAsset(
                          slot: item.equipSlot!,
                          itemId: item.itemId,
                        )
                      : null;

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.inkBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.bronzeBorder.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            if (iconAsset != null) ...<Widget>[
                              Container(
                                width: 34,
                                height: 34,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: AppColors.woodCard,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.bronzeBorder
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Image.asset(
                                  iconAsset,
                                  filterQuality: FilterQuality.none,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                item.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: AppColors.parchmentText,
                                ),
                              ),
                            ),
                            if (entry.quantity > 1) ...<Widget>[
                              const SizedBox(width: 4),
                              StatusPill(
                                label: GameMessages.itemQuantityBadge(
                                  entry.quantity,
                                ),
                                color: AppColors.jadeAccent,
                              ),
                            ],
                            const SizedBox(width: 6),
                            StatusPill(
                              label: GameMessages.itemCategoryLabel(
                                item.category,
                              ),
                              color: AppColors.bronzeBorder,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.description,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (req != null) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            GameMessages.itemEquipReqsLabel(
                              req.lv,
                              req.reqStr,
                              req.reqDex,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: meetsEquipReqs
                                  ? AppColors.jadeAccent
                                  : AppColors.cinnabarAccent,
                            ),
                          ),
                        ],
                        if (bonusText.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            bonusText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.jadeAccent,
                            ),
                          ),
                        ],
                        if (effectText.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            effectText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.jadeAccent,
                            ),
                          ),
                        ],
                        if (item.category != ItemCategory.questItem) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            GameMessages.itemSellPriceLabel(item.sellPrice),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (item.category == ItemCategory.questItem)
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: StatusPill(
                              label: GameMessages.questItemSellLockedLabel,
                              icon: Icons.lock_outline,
                              color: AppColors.bronzeBorder,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              if (item.category == ItemCategory.equipment)
                                ElevatedButton(
                                  key: Key('equip_item_${entry.instanceId}'),
                                  onPressed: meetsEquipReqs
                                      ? () async {
                                          await ref
                                              .read(
                                                gameSessionControllerProvider
                                                    .notifier,
                                              )
                                              .equipItem(entry.instanceId);
                                        }
                                      : null,
                                  child: const Text(GameMessages.equipButton),
                                ),
                              if (item.category == ItemCategory.consumable)
                                ElevatedButton(
                                  key: Key('use_item_${entry.instanceId}'),
                                  onPressed: () async {
                                    await ref
                                        .read(
                                          gameSessionControllerProvider
                                              .notifier,
                                        )
                                        .useConsumable(entry.instanceId);
                                  },
                                  child: const Text(GameMessages.useItemButton),
                                ),
                              OutlinedButton(
                                key: Key('sell_item_${entry.instanceId}'),
                                onPressed: () =>
                                    _handleSellTap(context, entry, item),
                                child: const Text(GameMessages.sellItemButton),
                              ),
                            ],
                          ),
                      ],
                    ),
                  );
                },
              ),
              if (i < filteredInventory.length - 1) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _EquipmentTrayColumn extends StatelessWidget {
  const _EquipmentTrayColumn({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CarvedBronzeFrame(
      borderRadius: 10,
      cornerLength: 5.0,
      backgroundAlpha: 0.86,
      borderColor: AppColors.bronzeBorder.withValues(alpha: 0.92),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _EquipSlotTile extends StatelessWidget {
  const _EquipSlotTile({
    required this.slot,
    required this.itemId,
    required this.item,
    required this.onTapEmpty,
    required this.onUnequip,
  });

  final EquipSlot slot;
  final String? itemId;
  final ItemDefinition? item;
  final VoidCallback onTapEmpty;
  final VoidCallback onUnequip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final equipped = item != null;
    final iconPath = HeroAppearance.equipmentIconAsset(
      slot: slot,
      itemId: equipped ? itemId : null,
    );

    return InkWell(
      key: Key('equip_slot_tile_${slot.jsonValue}'),
      borderRadius: BorderRadius.circular(8),
      onTap: equipped ? null : onTapEmpty,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            GameMessages.equipSlotLabel(slot),
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.bronzeBorder,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Container(
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.inkBackground,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: equipped
                    ? AppColors.jadeAccent.withValues(alpha: 0.85)
                    : AppColors.bronzeBorder.withValues(alpha: 0.5),
              ),
            ),
            child: Image.asset(
              iconPath,
              key: Key('equip_slot_icon_${slot.jsonValue}'),
              filterQuality: FilterQuality.none,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item?.name ?? GameMessages.emptySlotLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              height: 1.15,
              color: equipped
                  ? AppColors.jadeAccent
                  : AppColors.parchmentText.withValues(alpha: 0.6),
              fontWeight: equipped ? FontWeight.w600 : FontWeight.w400,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (equipped) ...<Widget>[
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: Key('unequip_slot_${slot.jsonValue}'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  minimumSize: const Size(0, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 10),
                  side: const BorderSide(
                    color: AppColors.bronzeBorder,
                    width: 0.9,
                  ),
                ),
                onPressed: onUnequip,
                child: const Text(GameMessages.unequipButton),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 2),
            Text(
              GameMessages.characterTapToEquipHint,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9,
                color: AppColors.parchmentText.withValues(alpha: 0.45),
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickStatsTile extends StatelessWidget {
  const _QuickStatsTile({
    required this.atk,
    required this.def,
    required this.spd,
    required this.onTap,
  });

  final int atk;
  final int def;
  final int spd;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: const Key('character_quick_stats_tile'),
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.inkBackground,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.bronzeBorder.withValues(alpha: 0.55),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              GameMessages.characterQuickStatsTitle,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.bronzeBorder,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              GameMessages.characterQuickStatCompact(
                GameMessages.characterQuickAtkLabel,
                atk,
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.parchmentText,
                fontSize: 10,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              GameMessages.characterQuickStatCompact(
                GameMessages.characterQuickDefLabel,
                def,
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.parchmentText,
                fontSize: 10,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              GameMessages.characterQuickStatCompact(
                GameMessages.characterQuickSpdLabel,
                spd,
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.jadeAccent,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelSwitchButton extends StatelessWidget {
  const _PanelSwitchButton({
    super.key,
    required this.label,
    required this.selected,
    required this.showDot,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: CarvedBronzeFrame(
          borderRadius: 10,
          cornerLength: 4.5,
          borderWidth: selected ? 1.5 : 1.0,
          backgroundAlpha: selected ? 0.98 : 0.85,
          borderColor:
              selected ? const Color(0xFFE9C46A) : AppColors.bronzeBorder,
          cornerColor: selected ? AppColors.jadeAccent : const Color(0xFFE9C46A),
          showShadow: selected,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? const Color(0xFFE9C46A)
                        : AppColors.parchmentText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showDot) ...<Widget>[
                const SizedBox(width: 4),
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.cinnabarAccent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatProgressBar extends StatelessWidget {
  const _StatProgressBar({
    required this.label,
    required this.value,
    required this.color,
    this.compact = false,
  });

  final String label;
  final double value;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.parchmentText,
                fontSize: compact ? 11 : null,
                fontWeight: FontWeight.w600,
              ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: compact ? 3 : 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: compact ? 6 : 8,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _AttributeRow extends StatelessWidget {
  const _AttributeRow({
    required this.label,
    required this.value,
    required this.canAllocate,
    this.buttonKey,
    this.onAllocate,
    this.hint,
  });

  final String label;
  final int value;
  final bool canAllocate;
  final Key? buttonKey;
  final VoidCallback? onAllocate;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: theme.textTheme.bodyMedium),
                if (hint != null)
                  Text(hint!, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          Text(
            '$value',
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppColors.jadeAccent,
            ),
          ),
          const SizedBox(width: 8),
          if (onAllocate != null)
            IconButton.outlined(
              key: buttonKey,
              onPressed: canAllocate ? onAllocate : null,
              icon: const Icon(Icons.add, size: 18),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _SellQuantityDialog extends StatefulWidget {
  const _SellQuantityDialog({
    required this.itemName,
    required this.unitPrice,
    required this.maxQuantity,
  });

  final String itemName;
  final int unitPrice;
  final int maxQuantity;

  @override
  State<_SellQuantityDialog> createState() => _SellQuantityDialogState();
}

class _SellQuantityDialogState extends State<_SellQuantityDialog> {
  int _quantity = 1;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(GameMessages.sellDialogTitle(widget.itemName)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            GameMessages.sellDialogQuantityLabel(
              _quantity,
              _quantity * widget.unitPrice,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              IconButton.outlined(
                key: const Key('sell_qty_dec'),
                onPressed: _quantity > 1
                    ? () => setState(() => _quantity--)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '$_quantity / ${widget.maxQuantity}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton.outlined(
                key: const Key('sell_qty_inc'),
                onPressed: _quantity < widget.maxQuantity
                    ? () => setState(() => _quantity++)
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(GameMessages.closeButton),
        ),
        ElevatedButton(
          key: const Key('sell_qty_confirm'),
          onPressed: () => Navigator.of(context).pop(_quantity),
          child: const Text(GameMessages.sellConfirmButton),
        ),
      ],
    );
  }
}
