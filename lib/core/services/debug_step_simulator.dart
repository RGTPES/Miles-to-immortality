import 'package:flutter/foundation.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/domain/engines/health_step_calculator.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Emulator/QA step simulator strictly gated behind [kDebugMode].
class DebugStepSimulator {
  const DebugStepSimulator({
    HealthStepCalculator? calculator,
  }) : _calculator = calculator ?? const HealthStepCalculator();

  final HealthStepCalculator _calculator;

  /// Always false in release builds.
  bool get isEnabled => kDebugMode;

  /// Simulates adding [steps] (+1000 / +5000) in debug builds; returns null in release builds.
  StepSyncResult? simulateSteps({
    required PlayerState state,
    required int steps,
    required StepRewardsConfig rewardsConfig,
    DateTime? now,
    bool ignoreDailyApCap = false,
  }) {
    if (!kDebugMode) {
      return null;
    }
    final todayKey = HealthStepService.formatDateKey(now ?? DateTime.now());
    return _calculator.applySimulatedSteps(
      state: state,
      addedSteps: steps,
      todayDateKey: todayKey,
      rewardsConfig: rewardsConfig,
      ignoreDailyApCap: kDebugMode && ignoreDailyApCap,
    );
  }
}
