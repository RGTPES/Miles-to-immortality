import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:miles_to_immortality/core/services/debug_step_simulator.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/data/repositories/asset_data_repository.dart';
import 'package:miles_to_immortality/data/repositories/save_manager.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Clock callback provider for deterministic date/time handling in tests.
final Provider<DateTime Function()> clockProvider =
    Provider<DateTime Function()>((Ref ref) => DateTime.now);

/// Random generator provider for deterministic combat/loot testing.
final Provider<Random> randomProvider =
    Provider<Random>((Ref ref) => Random());

/// Pure-Dart domain engine providers.
final Provider<HealthStepCalculator> healthStepCalculatorProvider =
    Provider<HealthStepCalculator>((Ref ref) => const HealthStepCalculator());

final Provider<CultivationEngine> cultivationEngineProvider =
    Provider<CultivationEngine>((Ref ref) => const CultivationEngine());

final Provider<CombatEngine> combatEngineProvider =
    Provider<CombatEngine>((Ref ref) => const CombatEngine());

final Provider<ExplorationEngine> explorationEngineProvider =
    Provider<ExplorationEngine>((Ref ref) => const ExplorationEngine());

final Provider<CraftingEngine> craftingEngineProvider =
    Provider<CraftingEngine>((Ref ref) => const CraftingEngine());

final Provider<InventoryEngine> inventoryEngineProvider =
    Provider<InventoryEngine>((Ref ref) => const InventoryEngine());

final Provider<QuestEngine> questEngineProvider =
    Provider<QuestEngine>((Ref ref) => const QuestEngine());

/// Static JSON asset repository and loaded catalog.
final Provider<AssetDataRepository> assetDataRepositoryProvider =
    Provider<AssetDataRepository>((Ref ref) => AssetDataRepository());

final FutureProvider<GameCatalog> gameCatalogProvider =
    FutureProvider<GameCatalog>((Ref ref) {
  return ref.watch(assetDataRepositoryProvider).loadCatalog();
});

/// Offline Hive save manager.
final FutureProvider<SaveManager> saveManagerProvider =
    FutureProvider<SaveManager>((Ref ref) => SaveManager.open());

/// Android Health Connect step sync service and kDebugMode-only simulator.
final Provider<HealthStepService> healthStepServiceProvider =
    Provider<HealthStepService>((Ref ref) {
  return HealthStepService(
    calculator: ref.watch(healthStepCalculatorProvider),
  );
});

final Provider<DebugStepSimulator> debugStepSimulatorProvider =
    Provider<DebugStepSimulator>((Ref ref) {
  return DebugStepSimulator(
    calculator: ref.watch(healthStepCalculatorProvider),
  );
});
