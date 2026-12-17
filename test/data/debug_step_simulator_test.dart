import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/core/services/debug_step_simulator.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  const rewards = StepRewardsConfig(
    milestone1000Exp: 30,
    milestone2000Exp: 50,
    secludedCultivationExpPerAp: 25,
  );

  group('DebugStepSimulator', () {
    test('is gated strictly behind kDebugMode and adds +1000 / +5000 simulated steps', () {
      const simulator = DebugStepSimulator();
      expect(simulator.isEnabled, kDebugMode);

      final initial = PlayerState.initial(initialDate: '2026-12-17');
      final step1k = simulator.simulateSteps(
        state: initial,
        steps: 1000,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 9),
      );
      expect(step1k, isNotNull);
      expect(step1k!.state.currentAp, 1);
      expect(step1k.state.currentExp, 30);

      final step5k = simulator.simulateSteps(
        state: step1k.state,
        steps: 5000,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 9),
      );
      expect(step5k, isNotNull);
      expect(step5k!.state.currentAp, 6);
      expect(step5k.state.currentExp, 80);
    });
  });
}
