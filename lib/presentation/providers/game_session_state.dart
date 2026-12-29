import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/domain/engines/engines.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Camera focus target passed from `QuestsScreen` to `WorldMapScreen`.
class MapFocusTarget {
  const MapFocusTarget({
    required this.sequence,
    required this.zoneId,
    required this.label,
    this.coord,
    this.forceOverview = false,
  });

  final int sequence;
  final String zoneId;
  final String label;
  final HexCoord? coord;
  final bool forceOverview;
}

/// Immutable UI-facing state combining static catalog, persistent player state, and latest action feedback.
class GameSessionState {
  const GameSessionState({
    required this.catalog,
    required this.player,
    required this.derivedStats,
    required this.activeDateKey,
    this.debugIgnoreDailyApCap = false,
    this.lastMessage,
    this.lastSyncStatus,
    this.lastCombatResult,
    this.lastDialogueResult,
    this.lastSecretEventResult,
    this.lastGatherDrops = const <ItemQuantity>[],
    this.lastGatherSequence = 0,
    this.pendingEncounter,
    this.mapFocusTarget,
    this.actionSequence = 0,
    this.shouldShowSnackbar = false,
  });

  final GameCatalog catalog;
  final PlayerState player;
  final DerivedStats derivedStats;
  final String activeDateKey;
  final bool debugIgnoreDailyApCap;
  final String? lastMessage;
  final HealthSyncStatus? lastSyncStatus;
  final CombatResult? lastCombatResult;
  final DialogueResult? lastDialogueResult;
  final SecretEventResult? lastSecretEventResult;
  final List<ItemQuantity> lastGatherDrops;
  final int lastGatherSequence;
  final SecretEventDefinition? pendingEncounter;
  final MapFocusTarget? mapFocusTarget;
  final int actionSequence;
  final bool shouldShowSnackbar;

  GameSessionState copyWith({
    GameCatalog? catalog,
    PlayerState? player,
    DerivedStats? derivedStats,
    String? activeDateKey,
    bool? debugIgnoreDailyApCap,
    String? lastMessage,
    HealthSyncStatus? lastSyncStatus,
    CombatResult? lastCombatResult,
    DialogueResult? lastDialogueResult,
    SecretEventResult? lastSecretEventResult,
    List<ItemQuantity>? lastGatherDrops,
    int? lastGatherSequence,
    SecretEventDefinition? pendingEncounter,
    bool clearPendingEncounter = false,
    MapFocusTarget? mapFocusTarget,
    bool clearMapFocusTarget = false,
    int? actionSequence,
    bool? shouldShowSnackbar,
  }) {
    return GameSessionState(
      catalog: catalog ?? this.catalog,
      player: player ?? this.player,
      derivedStats: derivedStats ?? this.derivedStats,
      activeDateKey: activeDateKey ?? this.activeDateKey,
      debugIgnoreDailyApCap:
          debugIgnoreDailyApCap ?? this.debugIgnoreDailyApCap,
      lastMessage: lastMessage ?? this.lastMessage,
      lastSyncStatus: lastSyncStatus ?? this.lastSyncStatus,
      lastCombatResult: lastCombatResult ?? this.lastCombatResult,
      lastDialogueResult: lastDialogueResult ?? this.lastDialogueResult,
      lastSecretEventResult:
          lastSecretEventResult ?? this.lastSecretEventResult,
      lastGatherDrops: lastGatherDrops ?? this.lastGatherDrops,
      lastGatherSequence: lastGatherSequence ?? this.lastGatherSequence,
      pendingEncounter: clearPendingEncounter
          ? null
          : (pendingEncounter ?? this.pendingEncounter),
      mapFocusTarget: clearMapFocusTarget
          ? null
          : (mapFocusTarget ?? this.mapFocusTarget),
      actionSequence: actionSequence ?? this.actionSequence,
      shouldShowSnackbar: shouldShowSnackbar ?? this.shouldShowSnackbar,
    );
  }
}
