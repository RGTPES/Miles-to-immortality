import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Sub-tab 4: Crafting at Y Quán / Tiệm Rèn available at [node] (strictly 0 AP — Silver & Ingredients only).
class CraftingTab extends ConsumerStatefulWidget {
  const CraftingTab({
    super.key,
    required this.node,
    this.stationFilter,
  });

  final NodeDefinition node;
  final CraftStation? stationFilter;

  @override
  ConsumerState<CraftingTab> createState() => _CraftingTabState();
}

class _CraftingTabState extends ConsumerState<CraftingTab> {
  CraftStation? _selectedStation;
  bool _craftableOnly = false;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final availableStations = widget.stationFilter != null
        ? widget.node.availableStations
            .where((CraftStation s) => s == widget.stationFilter)
            .toList()
        : widget.node.availableStations;
    if (availableStations.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          InkCard(child: Text(GameMessages.noRecipesAtStation)),
        ],
      );
    }

    final effectiveStation =
        _selectedStation != null && availableStations.contains(_selectedStation)
            ? _selectedStation!
            : availableStations.first;

    final player = session.player;
    final itemsById = session.catalog.itemsById;
    final craftingEngine = ref.read(craftingEngineProvider);
    final inventoryEngine = ref.read(inventoryEngineProvider);
    final theme = Theme.of(context);

    final stationRecipes = craftingEngine.availableRecipesForNode(
      node: widget.node,
      station: effectiveStation,
      allRecipes: session.catalog.recipes,
    );
    final displayedRecipes = _craftableOnly
        ? stationRecipes
            .where(
              (RecipeDefinition r) =>
                  craftingEngine.canCraft(state: player, recipe: r),
            )
            .toList()
        : stationRecipes;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (availableStations.contains(CraftStation.yQuan))
              ChoiceChip(
                key: const Key('station_chip_y_quan'),
                label: const Text(GameMessages.stationYQuan),
                selected: effectiveStation == CraftStation.yQuan,
                onSelected: (bool selected) {
                  if (selected) {
                    setState(() {
                      _selectedStation = CraftStation.yQuan;
                    });
                  }
                },
              ),
            if (availableStations.contains(CraftStation.tiemRen))
              ChoiceChip(
                key: const Key('station_chip_tiem_ren'),
                label: const Text(GameMessages.stationTiemRen),
                selected: effectiveStation == CraftStation.tiemRen,
                onSelected: (bool selected) {
                  if (selected) {
                    setState(() {
                      _selectedStation = CraftStation.tiemRen;
                    });
                  }
                },
              ),
            FilterChip(
              key: const Key('craft_filter_craftable_only'),
              label: const Text(GameMessages.craftFilterCraftableOnly),
              selected: _craftableOnly,
              onSelected: (bool selected) {
                setState(() {
                  _craftableOnly = selected;
                });
              },
            ),
            const StatusPill(
              label: GameMessages.craftingZeroApBanner,
              icon: Icons.verified_outlined,
              color: AppColors.jadeAccent,
              filled: true,
            ),
            StatusPill(
              label: GameMessages.craftMaxTierBadge(widget.node.maxCraftTier),
              color: AppColors.bronzeBorder,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (displayedRecipes.isEmpty)
          InkCard(
            child: Text(
              _craftableOnly
                  ? GameMessages.noCraftableRecipesFiltered
                  : GameMessages.noRecipesAtStation,
            ),
          )
        else
          for (var i = 0; i < displayedRecipes.length; i++) ...<Widget>[
            Builder(
              builder: (BuildContext context) {
                final recipe = displayedRecipes[i];
                final resultItem = itemsById[recipe.resultItemId];
                final hasEnoughSilver = player.silver >= recipe.silverCost;
                final canCraft = craftingEngine.canCraft(
                  state: player,
                  recipe: recipe,
                );

                return InkCard(
                  title: recipe.name,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        GameMessages.craftResultLabel(
                          resultItem?.name ?? recipe.resultItemId,
                          recipe.resultQuantity,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.jadeAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        GameMessages.craftSilverCostLabel(recipe.silverCost),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: hasEnoughSilver
                              ? AppColors.parchmentText
                              : AppColors.cinnabarAccent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final ingredient in recipe.ingredients)
                        Builder(
                          builder: (BuildContext context) {
                            final owned = inventoryEngine.countItem(
                              player,
                              ingredient.itemId,
                            );
                            final ok = owned >= ingredient.quantity;
                            final name = itemsById[ingredient.itemId]?.name ??
                                ingredient.itemId;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                '• ${GameMessages.craftIngredientProgress(name, owned, ingredient.quantity)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: ok
                                      ? AppColors.parchmentText
                                      : AppColors.cinnabarAccent,
                                ),
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        key: Key('craft_btn_${recipe.recipeId}'),
                        onPressed: canCraft
                            ? () async {
                                await ref
                                    .read(gameSessionControllerProvider.notifier)
                                    .craftRecipe(recipe.recipeId);
                              }
                            : null,
                        child: const Text(GameMessages.craftActionButton),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (i < displayedRecipes.length - 1) const SizedBox(height: 12),
          ],
      ],
    );
  }
}
