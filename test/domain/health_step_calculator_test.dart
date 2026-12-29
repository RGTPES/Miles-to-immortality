import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/domain/engines/health_step_calculator.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

void main() {
  const rewards = StepRewardsConfig(
    milestone1000Exp: 30,
    milestone2000Exp: 50,
    secludedCultivationExpPerAp: 25,
  );
  const calculator = HealthStepCalculator();

  group('HealthStepCalculator', () {
    test('saves remainder steps below 1000 and rolls over next day', () {
      var state = PlayerState.initial(initialDate: '2026-12-16');

      final day1 = calculator.syncDailySteps(
        state: state,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-16', steps: 999),
        ],
        todayDateKey: '2026-12-16',
        rewardsConfig: rewards,
      );
      expect(day1.state.currentAp, 0);
      expect(day1.state.savedRemainderSteps, 999);
      expect(day1.state.currentExp, 0);
      expect(day1.apGained, 0);

      final day2 = calculator.syncDailySteps(
        state: day1.state,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 1),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(day2.state.currentAp, 1);
      expect(day2.state.savedRemainderSteps, 0);
      expect(day2.apGained, 1);
      expect(day2.state.dailyApEarnedToday, 1);
    });

    test('claims 1000 and 2000 step milestones once per day and handles same-day re-sync', () {
      final state = PlayerState.initial(initialDate: '2026-12-17');

      final firstSync = calculator.syncDailySteps(
        state: state,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 1200),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(firstSync.state.currentExp, 30);
      expect(firstSync.state.currentAp, 1);
      expect(firstSync.state.savedRemainderSteps, 200);
      expect(firstSync.state.claimedDailyMilestones, <String>['2026-12-17_1000']);

      final secondSync = calculator.syncDailySteps(
        state: firstSync.state,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 2500),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(secondSync.state.currentExp, 80); // 30 + 50, no double 1k claim
      expect(secondSync.state.currentAp, 2);
      expect(secondSync.state.savedRemainderSteps, 500);
      expect(
        secondSync.state.claimedDailyMilestones,
        <String>['2026-12-17_1000', '2026-12-17_2000'],
      );
    });

    test('caps AP earned per day at 12 and total AP capacity at 100', () {
      final fresh = PlayerState.initial(initialDate: '2026-12-17');
      final dailyCapResult = calculator.syncDailySteps(
        state: fresh,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 15000),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(dailyCapResult.state.currentAp, 12);
      expect(dailyCapResult.state.dailyApEarnedToday, 12);

      final nearFull = fresh.copyWith(currentAp: 95);
      final tankCapResult = calculator.syncDailySteps(
        state: nearFull,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 12000),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(tankCapResult.state.currentAp, 100);
      expect(tankCapResult.apGained, 5);
    });

    test('backfills at most 14 recent days when returning offline', () {
      final state = PlayerState.initial(initialDate: '2026-11-20');
      final records = <DailyStepRecord>[
        for (var day = 1; day <= 20; day++)
          DailyStepRecord(
            dateKey: '2026-12-${day.toString().padLeft(2, '0')}',
            steps: 2000,
          ),
      ];

      final result = calculator.syncDailySteps(
        state: state,
        dailyRecords: records,
        todayDateKey: '2026-12-20',
        rewardsConfig: rewards,
      );

      // 14 recent days: Dec 7 .. Dec 20 (each 2000 steps => 2 AP and 80 exp)
      expect(result.daysProcessed, 14);
      expect(result.state.currentAp, 28);
      expect(result.state.currentExp, 14 * 80);
      expect(result.state.lastSyncedDate, '2026-12-20');
      expect(
        result.state.claimedDailyMilestones.contains('2026-12-06_1000'),
        isFalse,
      );
      expect(
        result.state.claimedDailyMilestones.contains('2026-12-07_1000'),
        isTrue,
      );
    });

    test('applies simulated steps inside current day respecting caps', () {
      final state = PlayerState.initial(initialDate: '2026-12-17');
      final sim1 = calculator.applySimulatedSteps(
        state: state,
        addedSteps: 1000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(sim1.state.currentAp, 1);
      expect(sim1.state.currentExp, 30);
      expect(sim1.state.syncedStepsToday, 1000);

      final sim2 = calculator.applySimulatedSteps(
        state: sim1.state,
        addedSteps: 5000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(sim2.state.currentAp, 6);
      expect(sim2.state.currentExp, 80);
      expect(sim2.state.syncedStepsToday, 6000);
    });

    test('preserves savedRemainderSteps when AP tank is full (100 AP) and still grants milestones during 14-day backfill', () {
      final fullTank = PlayerState.initial(initialDate: '2026-12-15').copyWith(
        currentAp: 100,
        savedRemainderSteps: 450,
      );

      final result = calculator.syncDailySteps(
        state: fullTank,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-16', steps: 2500),
          DailyStepRecord(dateKey: '2026-12-17', steps: 2300),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );

      expect(result.state.currentAp, 100);
      expect(result.apGained, 0);
      expect(result.state.savedRemainderSteps, 450);
      expect(result.expGained, 160);
    });

    test('resets savedRemainderSteps to 0 when hitting the 12 AP daily cap', () {
      final fresh = PlayerState.initial(initialDate: '2026-12-17');
      final result = calculator.syncDailySteps(
        state: fresh,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 12900),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );

      expect(result.state.currentAp, 12);
      expect(result.state.dailyApEarnedToday, 12);
      expect(result.state.savedRemainderSteps, 0);
    });

    test('handles negative, duplicate, and future-dated records safely', () {
      final initial = PlayerState.initial(initialDate: '2026-12-17');
      final result = calculator.syncDailySteps(
        state: initial,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: -500),
          DailyStepRecord(dateKey: '2026-12-17', steps: 1400),
          DailyStepRecord(dateKey: '2026-12-17', steps: 1000),
          DailyStepRecord(dateKey: '2026-12-18', steps: 5000), // future date ignored
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );

      expect(result.daysProcessed, 1);
      expect(result.state.currentAp, 1);
      expect(result.state.savedRemainderSteps, 400);
      expect(result.state.currentExp, 30);
    });

    test('checks claimed milestone via isMilestoneClaimed helper', () {
      final state = PlayerState.initial(initialDate: '2026-12-17').copyWith(
        claimedDailyMilestones: const <String>['2026-12-17_1000'],
      );
      expect(
        calculator.isMilestoneClaimed(
          state: state,
          dateKey: '2026-12-17',
          milestoneSteps: 1000,
        ),
        isTrue,
      );
      expect(
        calculator.isMilestoneClaimed(
          state: state,
          dateKey: '2026-12-17',
          milestoneSteps: 2000,
        ),
        isFalse,
      );
    });

    test('bypasses 12 AP/day cap when ignoreDailyApCap is true while still respecting 100 AP tank capacity and preserving remainder', () {
      final initial = PlayerState.initial(initialDate: '2026-12-17');

      final sim1 = calculator.applySimulatedSteps(
        state: initial,
        addedSteps: 5000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      final sim2 = calculator.applySimulatedSteps(
        state: sim1.state,
        addedSteps: 5000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      final sim3 = calculator.applySimulatedSteps(
        state: sim2.state,
        addedSteps: 5000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      expect(sim3.state.currentAp, 15);
      expect(sim3.state.dailyApEarnedToday, 15);
      expect(sim3.state.syncedStepsToday, 15000);

      // Remainder steps above 12 AP are preserved when ignoreDailyApCap is true
      final withRemainder1 = calculator.syncDailySteps(
        state: initial,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 12500),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      expect(withRemainder1.state.currentAp, 12);
      expect(withRemainder1.state.savedRemainderSteps, 500);

      final withRemainder2 = calculator.applySimulatedSteps(
        state: withRemainder1.state,
        addedSteps: 500,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      expect(withRemainder2.state.currentAp, 13);
      expect(withRemainder2.state.savedRemainderSteps, 0);

      // Tank cap (100 AP) is still enforced, and spending AP allows refilling past 12 AP/day
      final nearFull = initial.copyWith(currentAp: 95, dailyApEarnedToday: 12);
      final clampedToTank = calculator.applySimulatedSteps(
        state: nearFull,
        addedSteps: 10000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      expect(clampedToTank.state.currentAp, 100);
      expect(clampedToTank.apGained, 5);

      final afterSpending = clampedToTank.state.copyWith(currentAp: 90);
      final refill = calculator.applySimulatedSteps(
        state: afterSpending,
        addedSteps: 5000,
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
        ignoreDailyApCap: true,
      );
      expect(refill.state.currentAp, 95);
      expect(refill.apGained, 5);
    });

    test('still enforces 12 AP/day cap by default on syncDailySteps and applySimulatedSteps', () {
      final initial = PlayerState.initial(initialDate: '2026-12-17');

      final syncResult = calculator.syncDailySteps(
        state: initial,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 15000),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(syncResult.state.currentAp, 12);
      expect(syncResult.state.dailyApEarnedToday, 12);
      expect(syncResult.state.savedRemainderSteps, 0);

      var simState = initial;
      for (var i = 0; i < 3; i++) {
        simState = calculator
            .applySimulatedSteps(
              state: simState,
              addedSteps: 5000,
              todayDateKey: '2026-12-17',
              rewardsConfig: rewards,
            )
            .state;
      }
      expect(simState.currentAp, 12);
      expect(simState.dailyApEarnedToday, 12);
      expect(simState.syncedStepsToday, 15000);
    });

    test('accumulates step_bank across 14-day backfill independently of 12 AP/day and 100 AP caps and caps at 8000', () {
      final nearApFull = PlayerState.initial(initialDate: '2026-12-01').copyWith(
        currentAp: 100,
        stepBank: 500,
      );
      final records = <DailyStepRecord>[
        for (var d = 10; d <= 12; d++)
          DailyStepRecord(dateKey: '2026-12-$d', steps: 3000),
      ];
      final res = calculator.syncDailySteps(
        state: nearApFull,
        dailyRecords: records,
        todayDateKey: '2026-12-12',
        rewardsConfig: rewards,
      );
      // 3 days x 3000 = 9000 steps -> capped at 8000 (added 7500) even though AP tank is full at 100
      expect(res.state.currentAp, 100);
      expect(res.state.stepBank, 8000);
      expect(res.stepsAddedToBank, 7500);
    });

    test('step_bank still fills after reaching 12 AP/day cap', () {
      final initial = PlayerState.initial(initialDate: '2026-12-17');
      final res = calculator.syncDailySteps(
        state: initial,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-17', steps: 15000),
        ],
        todayDateKey: '2026-12-17',
        rewardsConfig: rewards,
      );
      expect(res.state.currentAp, 12);
      expect(res.state.stepBank, 8000);
    });

    test('new calendar day clears gatherChargesUsed and gatherRespawnSteps', () {
      final depleted = PlayerState.initial(initialDate: '2026-12-28').copyWith(
        gatherChargesUsed: const <String, int>{'gather_wood_node_01': 3},
        gatherRespawnSteps: const <String, int>{'gather_wood_node_01': 120},
      );
      final nextDay = calculator.syncDailySteps(
        state: depleted,
        dailyRecords: const <DailyStepRecord>[
          DailyStepRecord(dateKey: '2026-12-29', steps: 500),
        ],
        todayDateKey: '2026-12-29',
        rewardsConfig: rewards,
      );
      expect(nextDay.state.gatherChargesUsed, isEmpty);
      expect(nextDay.state.gatherRespawnSteps, isEmpty);
    });
  });
}
