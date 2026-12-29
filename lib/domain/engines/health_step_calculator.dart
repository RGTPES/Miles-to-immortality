import 'dart:math';

import 'package:miles_to_immortality/domain/models/models.dart';

/// Daily step total read from Health Connect (or simulated in debug mode).
class DailyStepRecord {
  const DailyStepRecord({
    required this.dateKey,
    required this.steps,
  });

  final String dateKey;
  final int steps;
}

/// Output of synchronizing step records into player AP, milestone EXP, and Step Bank.
class StepSyncResult {
  const StepSyncResult({
    required this.state,
    required this.apGained,
    required this.expGained,
    required this.daysProcessed,
    this.stepsAddedToBank = 0,
  });

  final PlayerState state;
  final int apGained;
  final int expGained;
  final int daysProcessed;
  final int stepsAddedToBank;
}

/// Pure-Dart calculator for step-to-AP conversion, daily milestones, Step Bank, and 14-day backfill.
class HealthStepCalculator {
  const HealthStepCalculator();

  static const int stepsPerAp = 1000;
  static const int milestone1000Steps = 1000;
  static const int milestone2000Steps = 2000;
  static const int maxDailyAp = 12;
  static const int maxApCapacity = 100;
  static const int maxStepBank = 8000;
  static const int initialStepBank = 500;
  static const int maxOfflineBackfillDays = 14;

  /// Returns true if the daily step milestone for [dateKey] and [milestoneSteps] was already claimed.
  bool isMilestoneClaimed({
    required PlayerState state,
    required String dateKey,
    required int milestoneSteps,
  }) {
    return state.claimedDailyMilestones.contains('${dateKey}_$milestoneSteps');
  }

  /// Processes daily step records (up to 14 most recent days ending at [todayDateKey]).
  ///
  /// When [ignoreDailyApCap] is true (debug QA mode only), the 12 AP/day limit is
  /// bypassed while [maxApCapacity] (100 AP) continues to be enforced.
  StepSyncResult syncDailySteps({
    required PlayerState state,
    required List<DailyStepRecord> dailyRecords,
    required String todayDateKey,
    required StepRewardsConfig rewardsConfig,
    bool ignoreDailyApCap = false,
  }) {
    final today = _parseDateKey(todayDateKey);
    final lastSynced = _parseDateKey(state.lastSyncedDate);
    if (today == null) {
      return StepSyncResult(
        state: state,
        apGained: 0,
        expGained: 0,
        daysProcessed: 0,
      );
    }

    final backfillStart = today.subtract(
      const Duration(days: maxOfflineBackfillDays - 1),
    );
    final effectiveStart = lastSynced != null && lastSynced.isAfter(backfillStart)
        ? lastSynced
        : backfillStart;

    final dedupedByDate = <String, int>{};
    for (final record in dailyRecords) {
      final recordDate = _parseDateKey(record.dateKey);
      if (recordDate == null ||
          recordDate.isBefore(effectiveStart) ||
          recordDate.isAfter(today)) {
        continue;
      }
      final safeSteps = max(0, record.steps);
      final existing = dedupedByDate[record.dateKey];
      if (existing == null || safeSteps > existing) {
        dedupedByDate[record.dateKey] = safeSteps;
      }
    }

    final sortedKeys = dedupedByDate.keys.toList()..sort();

    var currentAp = state.currentAp;
    var stepBank = state.stepBank;
    var remainder = state.savedRemainderSteps;
    var currentExp = state.currentExp;
    var currentDate = state.lastSyncedDate;
    var dailyApEarned = state.dailyApEarnedToday;
    var syncedStepsToday = state.syncedStepsToday;
    var gatherChargesUsed = state.gatherChargesUsed;
    var gatherRespawnSteps = state.gatherRespawnSteps;
    final claimed = List<String>.from(state.claimedDailyMilestones);

    var totalApGained = 0;
    var totalExpGained = 0;
    var totalStepsAddedToBank = 0;
    var daysProcessed = 0;

    for (final dateKey in sortedKeys) {
      daysProcessed++;
      final safeSteps = dedupedByDate[dateKey]!;
      final isNewDay = dateKey != currentDate;
      if (isNewDay) {
        currentDate = dateKey;
        dailyApEarned = 0;
        syncedStepsToday = 0;
        gatherChargesUsed = const <String, int>{};
        gatherRespawnSteps = const <String, int>{};
      }

      final deltaSteps = max(0, safeSteps - syncedStepsToday);
      final beforeBank = stepBank;
      stepBank = min(maxStepBank, stepBank + deltaSteps);
      totalStepsAddedToBank += stepBank - beforeBank;
      final dailyRemaining = max(0, maxDailyAp - dailyApEarned);
      final tankRemaining = max(0, maxApCapacity - currentAp);

      final int gainedAp;
      if (tankRemaining == 0) {
        gainedAp = 0;
      } else if (!ignoreDailyApCap && dailyRemaining == 0) {
        gainedAp = 0;
        remainder = 0;
      } else {
        final totalPool = remainder + deltaSteps;
        final rawAp = totalPool ~/ stepsPerAp;
        final maxConvertible = ignoreDailyApCap
            ? tankRemaining
            : min(dailyRemaining, tankRemaining);
        if (rawAp <= maxConvertible) {
          gainedAp = rawAp;
          if (!ignoreDailyApCap && dailyApEarned + gainedAp >= maxDailyAp) {
            remainder = 0;
          } else {
            remainder = totalPool % stepsPerAp;
          }
        } else {
          gainedAp = maxConvertible;
          if (!ignoreDailyApCap && dailyRemaining <= tankRemaining) {
            remainder = 0;
          } else {
            remainder = min(
              stepsPerAp - 1,
              totalPool - gainedAp * stepsPerAp,
            );
          }
        }
      }

      currentAp += gainedAp;
      dailyApEarned += gainedAp;
      totalApGained += gainedAp;
      syncedStepsToday = max(syncedStepsToday, safeSteps);

      final m1kKey = '${dateKey}_1000';
      if (safeSteps >= milestone1000Steps && !claimed.contains(m1kKey)) {
        claimed.add(m1kKey);
        currentExp += rewardsConfig.milestone1000Exp;
        totalExpGained += rewardsConfig.milestone1000Exp;
      }

      final m2kKey = '${dateKey}_2000';
      if (safeSteps >= milestone2000Steps && !claimed.contains(m2kKey)) {
        claimed.add(m2kKey);
        currentExp += rewardsConfig.milestone2000Exp;
        totalExpGained += rewardsConfig.milestone2000Exp;
      }
    }

    if (daysProcessed == 0 && todayDateKey.compareTo(currentDate) > 0) {
      currentDate = todayDateKey;
      dailyApEarned = 0;
      syncedStepsToday = 0;
      gatherChargesUsed = const <String, int>{};
      gatherRespawnSteps = const <String, int>{};
    }

    final updated = state.copyWith(
      currentAp: currentAp,
      stepBank: stepBank,
      savedRemainderSteps: remainder,
      currentExp: currentExp,
      lastSyncedDate: currentDate,
      dailyApEarnedToday: dailyApEarned,
      claimedDailyMilestones: claimed,
      syncedStepsToday: syncedStepsToday,
      gatherChargesUsed: gatherChargesUsed,
      gatherRespawnSteps: gatherRespawnSteps,
    );

    return StepSyncResult(
      state: updated,
      apGained: totalApGained,
      expGained: totalExpGained,
      daysProcessed: daysProcessed,
      stepsAddedToBank: totalStepsAddedToBank,
    );
  }

  /// Adds [addedSteps] to the current day and applies normal AP & milestone rules.
  StepSyncResult applySimulatedSteps({
    required PlayerState state,
    required int addedSteps,
    required String todayDateKey,
    required StepRewardsConfig rewardsConfig,
    bool ignoreDailyApCap = false,
  }) {
    final safeAdded = max(0, addedSteps);
    final baseSteps =
        state.lastSyncedDate == todayDateKey ? state.syncedStepsToday : 0;
    return syncDailySteps(
      state: state,
      dailyRecords: <DailyStepRecord>[
        DailyStepRecord(dateKey: todayDateKey, steps: baseSteps + safeAdded),
      ],
      todayDateKey: todayDateKey,
      rewardsConfig: rewardsConfig,
      ignoreDailyApCap: ignoreDailyApCap,
    );
  }

  DateTime? _parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) {
      return null;
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) {
      return null;
    }
    return DateTime.utc(year, month, day);
  }
}
