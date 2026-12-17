import 'package:flutter_test/flutter_test.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

class _FakePermissionClient implements ActivityPermissionClient {
  _FakePermissionClient({
    required this.granted,
    this.shouldThrow = false,
  });

  bool granted;
  bool shouldThrow;

  @override
  Future<bool> isActivityRecognitionGranted() async {
    if (shouldThrow) {
      throw StateError('permission check failure');
    }
    return granted;
  }

  @override
  Future<bool> requestActivityRecognition() async {
    if (shouldThrow) {
      throw StateError('permission request failure');
    }
    return granted;
  }
}

class _FakeHealthClient implements HealthPlatformClient {
  _FakeHealthClient({
    this.available = true,
    this.hasHealthPermission = true,
    this.stepsByDay = const <String, int>{},
    this.throwOnRead = false,
  });

  final bool available;
  final bool hasHealthPermission;
  final Map<String, int> stepsByDay;
  final bool throwOnRead;
  final List<String> queriedDateKeys = <String>[];
  bool configured = false;

  @override
  Future<void> configure() async {
    configured = true;
  }

  @override
  Future<bool> isHealthConnectAvailable() async => available;

  @override
  Future<bool> hasStepsPermission() async => hasHealthPermission;

  @override
  Future<bool> requestStepsPermission() async => hasHealthPermission;

  @override
  Future<int> getTotalStepsInInterval(DateTime start, DateTime end) async {
    if (throwOnRead) {
      throw Exception('Health Connect unavailable during read');
    }
    final key =
        '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    queriedDateKeys.add(key);
    return stepsByDay[key] ?? 0;
  }
}

void main() {
  const rewards = StepRewardsConfig(
    milestone1000Exp: 30,
    milestone2000Exp: 50,
    secludedCultivationExpPerAp: 25,
  );

  group('HealthStepService', () {
    test('syncs 14-day step history cleanly when Health Connect and permissions are granted', () async {
      final healthClient = _FakeHealthClient(
        stepsByDay: <String, int>{
          '2026-12-16': 2000,
          '2026-12-17': 1500,
        },
      );
      final service = HealthStepService(
        healthClient: healthClient,
        permissionClient: _FakePermissionClient(granted: true),
      );

      final result = await service.syncSteps(
        state: PlayerState.initial(initialDate: '2026-12-15'),
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 10, 30),
      );

      expect(healthClient.configured, isTrue);
      expect(result.status, HealthSyncStatus.synced);
      expect(result.state.currentAp, 3);
      expect(result.state.savedRemainderSteps, 500);
      expect(result.state.currentExp, 110); // 80 (Dec 16) + 30 (Dec 17)
    });

    test('queries at most 14 recent days when lastSyncedDate is more than 14 days old', () async {
      final healthClient = _FakeHealthClient(
        stepsByDay: <String, int>{
          for (var d = 1; d <= 25; d++)
            '2026-12-${d.toString().padLeft(2, '0')}': 1000,
        },
      );
      final service = HealthStepService(
        healthClient: healthClient,
        permissionClient: _FakePermissionClient(granted: true),
      );

      final result = await service.syncSteps(
        state: PlayerState.initial(initialDate: '2026-11-30'),
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 25, 10, 0),
      );

      expect(result.status, HealthSyncStatus.synced);
      expect(healthClient.queriedDateKeys.length, 14);
      expect(healthClient.queriedDateKeys.first, '2026-12-12');
      expect(healthClient.queriedDateKeys.last, '2026-12-25');
      expect(result.state.currentAp, 14);
    });

    test('degrades gracefully without crashing when Health Connect is missing, denied, or throws', () async {
      final initial = PlayerState.initial(initialDate: '2026-12-17');

      final missingHc = HealthStepService(
        healthClient: _FakeHealthClient(available: false),
        permissionClient: _FakePermissionClient(granted: true),
      );
      final missingRes = await missingHc.syncSteps(
        state: initial,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 10),
      );
      expect(missingRes.status, HealthSyncStatus.healthConnectUnavailable);
      expect(missingRes.state.currentAp, 0);

      final deniedPerm = HealthStepService(
        healthClient: _FakeHealthClient(),
        permissionClient: _FakePermissionClient(granted: false),
      );
      final deniedRes = await deniedPerm.syncSteps(
        state: initial,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 10),
      );
      expect(deniedRes.status, HealthSyncStatus.permissionDenied);
      expect(deniedRes.state.currentAp, 0);

      final deniedHealthPerm = HealthStepService(
        healthClient: _FakeHealthClient(hasHealthPermission: false),
        permissionClient: _FakePermissionClient(granted: true),
      );
      final deniedHealthRes = await deniedHealthPerm.syncSteps(
        state: initial,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 10),
      );
      expect(deniedHealthRes.status, HealthSyncStatus.permissionDenied);
      expect(deniedHealthRes.state.currentAp, 0);

      final throwingPerm = HealthStepService(
        healthClient: _FakeHealthClient(),
        permissionClient: _FakePermissionClient(granted: true, shouldThrow: true),
      );
      final throwingPermRes = await throwingPerm.syncSteps(
        state: initial,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 10),
      );
      expect(throwingPermRes.status, HealthSyncStatus.error);

      final throwingHc = HealthStepService(
        healthClient: _FakeHealthClient(throwOnRead: true),
        permissionClient: _FakePermissionClient(granted: true),
      );
      final errorRes = await throwingHc.syncSteps(
        state: initial,
        rewardsConfig: rewards,
        now: DateTime(2026, 12, 17, 10),
      );
      expect(errorRes.status, HealthSyncStatus.error);
      expect(errorRes.state.currentAp, 0);
    });
  });
}
