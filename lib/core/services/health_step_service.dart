import 'package:health/health.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/engines/health_step_calculator.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:permission_handler/permission_handler.dart';

/// Outcome status for Health Connect synchronization.
enum HealthSyncStatus {
  synced,
  healthConnectUnavailable,
  permissionDenied,
  error,
}

/// Result returned by [HealthStepService.syncSteps].
class HealthSyncOutcome {
  const HealthSyncOutcome({
    required this.status,
    required this.state,
    required this.apGained,
    required this.expGained,
    this.errorMessage,
    this.dailyRecords = const <DailyStepRecord>[],
  });

  final HealthSyncStatus status;
  final PlayerState state;
  final int apGained;
  final int expGained;
  final String? errorMessage;
  final List<DailyStepRecord> dailyRecords;
}

/// Abstraction over Android ACTIVITY_RECOGNITION runtime permission.
abstract interface class ActivityPermissionClient {
  Future<bool> isActivityRecognitionGranted();
  Future<bool> requestActivityRecognition();
}

/// Abstraction over `health` plugin calls for defensive handling and testability.
abstract interface class HealthPlatformClient {
  Future<void> configure();
  Future<bool> isHealthConnectAvailable();
  Future<bool> hasStepsPermission();
  Future<bool> requestStepsPermission();
  Future<int> getTotalStepsInInterval(DateTime start, DateTime end);
}

/// Default `permission_handler` implementation for ACTIVITY_RECOGNITION.
class PermissionHandlerActivityClient implements ActivityPermissionClient {
  const PermissionHandlerActivityClient();

  @override
  Future<bool> isActivityRecognitionGranted() async {
    return Permission.activityRecognition.isGranted;
  }

  @override
  Future<bool> requestActivityRecognition() async {
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }
}

/// Default `health` plugin implementation reading only step intervals (no GPS).
class FlutterHealthPlatformClient implements HealthPlatformClient {
  FlutterHealthPlatformClient({Health? health}) : _health = health ?? Health();

  final Health _health;
  static const List<HealthDataType> _stepTypes = <HealthDataType>[
    HealthDataType.STEPS,
  ];
  static const List<HealthDataAccess> _readAccess = <HealthDataAccess>[
    HealthDataAccess.READ,
  ];

  @override
  Future<void> configure() => _health.configure();

  @override
  Future<bool> isHealthConnectAvailable() => _health.isHealthConnectAvailable();

  @override
  Future<bool> hasStepsPermission() async {
    final granted = await _health.hasPermissions(
      _stepTypes,
      permissions: _readAccess,
    );
    return granted ?? false;
  }

  @override
  Future<bool> requestStepsPermission() {
    return _health.requestAuthorization(
      _stepTypes,
      permissions: _readAccess,
    );
  }

  @override
  Future<int> getTotalStepsInInterval(DateTime start, DateTime end) {
    return _health.getTotalStepsInInterval(start, end);
  }
}

/// Defensive Health Connect service synchronizing up to 14 days of step counts into AP and EXP.
class HealthStepService {
  HealthStepService({
    HealthPlatformClient? healthClient,
    ActivityPermissionClient? permissionClient,
    HealthStepCalculator? calculator,
  })  : _healthClient = healthClient ?? FlutterHealthPlatformClient(),
        _permissionClient =
            permissionClient ?? const PermissionHandlerActivityClient(),
        _calculator = calculator ?? const HealthStepCalculator();

  final HealthPlatformClient _healthClient;
  final ActivityPermissionClient _permissionClient;
  final HealthStepCalculator _calculator;

  /// Requests permissions if [requestPermissionsIfNeeded] is true, then syncs up to 14 recent days.
  Future<HealthSyncOutcome> syncSteps({
    required PlayerState state,
    required StepRewardsConfig rewardsConfig,
    bool requestPermissionsIfNeeded = true,
    DateTime? now,
  }) async {
    try {
      await _healthClient.configure();
      final available = await _healthClient.isHealthConnectAvailable();
      if (!available) {
        return HealthSyncOutcome(
          status: HealthSyncStatus.healthConnectUnavailable,
          state: state,
          apGained: 0,
          expGained: 0,
          errorMessage: GameMessages.healthConnectUnavailable,
        );
      }

      var activityGranted =
          await _permissionClient.isActivityRecognitionGranted();
      if (!activityGranted && requestPermissionsIfNeeded) {
        activityGranted =
            await _permissionClient.requestActivityRecognition();
      }
      if (!activityGranted) {
        return HealthSyncOutcome(
          status: HealthSyncStatus.permissionDenied,
          state: state,
          apGained: 0,
          expGained: 0,
          errorMessage: GameMessages.healthPermissionDenied,
        );
      }

      var stepsGranted = await _healthClient.hasStepsPermission();
      if (!stepsGranted && requestPermissionsIfNeeded) {
        stepsGranted = await _healthClient.requestStepsPermission();
      }
      if (!stepsGranted) {
        return HealthSyncOutcome(
          status: HealthSyncStatus.permissionDenied,
          state: state,
          apGained: 0,
          expGained: 0,
          errorMessage: GameMessages.healthPermissionDenied,
        );
      }

      final currentNow = now ?? DateTime.now();
      final todayStart = DateTime(
        currentNow.year,
        currentNow.month,
        currentNow.day,
      );
      final backfillStart = DateTime(
        currentNow.year,
        currentNow.month,
        currentNow.day - (HealthStepCalculator.maxOfflineBackfillDays - 1),
      );
      final parsedLastSynced = _parseLocalDate(state.lastSyncedDate);
      final queryStart = parsedLastSynced != null &&
              parsedLastSynced.isAfter(backfillStart) &&
              !parsedLastSynced.isAfter(todayStart)
          ? parsedLastSynced
          : backfillStart;

      final records = <DailyStepRecord>[];
      var cursor = queryStart;
      while (!cursor.isAfter(todayStart)) {
        final isToday = cursor.year == todayStart.year &&
            cursor.month == todayStart.month &&
            cursor.day == todayStart.day;
        final intervalEnd = isToday
            ? currentNow
            : DateTime(cursor.year, cursor.month, cursor.day, 23, 59, 59, 999);
        final steps = await _healthClient.getTotalStepsInInterval(
          cursor,
          intervalEnd,
        );
        records.add(
          DailyStepRecord(dateKey: formatDateKey(cursor), steps: steps),
        );
        cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
      }

      final calcResult = _calculator.syncDailySteps(
        state: state,
        dailyRecords: records,
        todayDateKey: formatDateKey(todayStart),
        rewardsConfig: rewardsConfig,
      );

      return HealthSyncOutcome(
        status: HealthSyncStatus.synced,
        state: calcResult.state,
        apGained: calcResult.apGained,
        expGained: calcResult.expGained,
        dailyRecords: List<DailyStepRecord>.unmodifiable(records),
      );
    } catch (error) {
      return HealthSyncOutcome(
        status: HealthSyncStatus.error,
        state: state,
        apGained: 0,
        expGained: 0,
        errorMessage: error.toString(),
      );
    }
  }

  /// Formats a [DateTime] into `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime? _parseLocalDate(String key) {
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
    return DateTime(year, month, day);
  }
}
