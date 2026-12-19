import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Màn 6: Character stats, deterministic breakthrough, 3 equip slots, and inventory.
class CharacterInventoryScreen extends ConsumerStatefulWidget {
  const CharacterInventoryScreen({super.key});

  @override
  ConsumerState<CharacterInventoryScreen> createState() =>
      _CharacterInventoryScreenState();
}

class _CharacterInventoryScreenState
    extends ConsumerState<CharacterInventoryScreen> {
  ItemCategory? _selectedCategory;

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

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            // Section 1: Realm & Deterministic Breakthrough
            InkCard(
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
                    label: GameMessages.hpBarLabel(
                      player.currentHp,
                      derived.maxHp,
                    ),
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
                          final owned = inventoryEngine.countItem(
                            player,
                            req.itemId,
                          );
                          final itemName =
                              itemsById[req.itemId]?.name ?? req.itemId;
                          final ok = owned >= req.quantity;
                          return Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '• ${GameMessages.breakthroughItemCheck(itemName, owned, req.quantity)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: ok
                                    ? AppColors.jadeAccent
                                    : AppColors.cinnabarAccent,
                              ),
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
            ),
            const SizedBox(height: 14),

            // Section 2: Attributes, Unspent Points & Derived Stats
            InkCard(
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
                    GameMessages.unspentStatPointsLabel(
                      player.unspentStatPoints,
                    ),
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
            ),
            const SizedBox(height: 14),

            // Section 3: 3 Fixed Equipment Slots
            InkCard(
              title: GameMessages.equipmentSectionTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < EquipSlot.values.length; i++) ...<Widget>[
                    Builder(
                      builder: (BuildContext context) {
                        final slot = EquipSlot.values[i];
                        final itemId = player.equippedItems[slot];
                        final item = itemId == null ? null : itemsById[itemId];
                        final bonusText = item?.statsBonus == null
                            ? ''
                            : GameMessages.itemStatsBonusLabel(
                                item!.statsBonus!,
                              );

                        return Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    GameMessages.equipSlotLabel(slot),
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  Text(
                                    item?.name ?? GameMessages.emptySlotLabel,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: item != null
                                          ? AppColors.parchmentText
                                          : AppColors.parchmentText
                                              .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  if (bonusText.isNotEmpty)
                                    Text(
                                      bonusText,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: AppColors.jadeAccent,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (item != null)
                              OutlinedButton(
                                key: Key('unequip_slot_${slot.jsonValue}'),
                                onPressed: () async {
                                  await ref
                                      .read(
                                        gameSessionControllerProvider.notifier,
                                      )
                                      .unequipItem(slot);
                                },
                                child: const Text(GameMessages.unequipButton),
                              ),
                          ],
                        );
                      },
                    ),
                    if (i < EquipSlot.values.length - 1)
                      const Divider(height: 18),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Section 4: Inventory with Category Filter
            InkCard(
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
                              : GameMessages.itemStatsBonusLabel(
                                  item.statsBonus!,
                                );
                          final effectText = item.consumableEffect == null
                              ? ''
                              : GameMessages.itemConsumableEffectLabel(
                                  item.consumableEffect!,
                                );

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.inkBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.bronzeBorder
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          color: AppColors.parchmentText,
                                        ),
                                      ),
                                    ),
                                    if (entry.quantity > 1) ...<Widget>[
                                      StatusPill(
                                        label: GameMessages.itemQuantityBadge(
                                          entry.quantity,
                                        ),
                                        color: AppColors.jadeAccent,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    StatusPill(
                                      label: GameMessages.itemCategoryLabel(
                                        item.category,
                                      ),
                                      color: AppColors.bronzeBorder,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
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
                                if (item.category !=
                                    ItemCategory.questItem) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    GameMessages.itemSellPriceLabel(
                                      item.sellPrice,
                                    ),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                                const SizedBox(height: 10),
                                if (item.category == ItemCategory.questItem)
                                  const Align(
                                    alignment: Alignment.centerLeft,
                                    child: StatusPill(
                                      label:
                                          GameMessages.questItemSellLockedLabel,
                                      icon: Icons.lock_outline,
                                      color: AppColors.bronzeBorder,
                                    ),
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      if (item.category ==
                                          ItemCategory.equipment)
                                        ElevatedButton(
                                          key: Key(
                                            'equip_item_${entry.instanceId}',
                                          ),
                                          onPressed: meetsEquipReqs
                                              ? () async {
                                                  await ref
                                                      .read(
                                                        gameSessionControllerProvider
                                                            .notifier,
                                                      )
                                                      .equipItem(
                                                        entry.instanceId,
                                                      );
                                                }
                                              : null,
                                          child: const Text(
                                            GameMessages.equipButton,
                                          ),
                                        ),
                                      if (item.category ==
                                          ItemCategory.consumable)
                                        ElevatedButton(
                                          key: Key(
                                            'use_item_${entry.instanceId}',
                                          ),
                                          onPressed: () async {
                                            await ref
                                                .read(
                                                  gameSessionControllerProvider
                                                      .notifier,
                                                )
                                                .useConsumable(entry.instanceId);
                                          },
                                          child: const Text(
                                            GameMessages.useItemButton,
                                          ),
                                        ),
                                      OutlinedButton(
                                        key: Key(
                                          'sell_item_${entry.instanceId}',
                                        ),
                                        onPressed: () =>
                                            _handleSellTap(context, entry, item),
                                        child: const Text(
                                          GameMessages.sellItemButton,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                      if (i < filteredInventory.length - 1)
                        const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatProgressBar extends StatelessWidget {
  const _StatProgressBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.parchmentText,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 8,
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
