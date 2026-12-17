import 'package:miles_to_immortality/core/services/health_step_service.dart';

/// Centralized system feedback messages used by core services and controllers.
class GameMessages {
  const GameMessages._();

  static const String healthConnectUnavailable =
      'Thiết bị chưa cài đặt hoặc không hỗ trợ Health Connect.';
  static const String healthPermissionDenied =
      'Chưa được cấp quyền đọc bước chân từ Health Connect.';
  static const String healthSyncGenericError =
      'Không thể đồng bộ bước chân lúc này.';
  static const String enemyNotAtCurrentNode =
      'Kẻ địch không xuất hiện tại khu vực hiện tại.';
  static const String npcNotAtCurrentNode =
      'Nhân vật này không có mặt tại khu vực hiện tại.';
  static const String noAvailableDialogue =
      'Hiện không có đoạn hội thoại mới.';

  static String healthSynced(int apGained, int expGained) {
    return 'Đồng bộ bước chân: +$apGained AP, +$expGained Tu Vi.';
  }

  static String healthSyncError(String? detail) {
    if (detail == null || detail.isEmpty) {
      return healthSyncGenericError;
    }
    return '$healthSyncGenericError ($detail)';
  }

  static String syncOutcome(HealthSyncOutcome outcome) {
    switch (outcome.status) {
      case HealthSyncStatus.synced:
        return healthSynced(outcome.apGained, outcome.expGained);
      case HealthSyncStatus.healthConnectUnavailable:
        return outcome.errorMessage ?? healthConnectUnavailable;
      case HealthSyncStatus.permissionDenied:
        return outcome.errorMessage ?? healthPermissionDenied;
      case HealthSyncStatus.error:
        return healthSyncError(outcome.errorMessage);
    }
  }

  static String debugSimulatedSteps(int steps, int apGained, int expGained) {
    return 'Giả lập +$steps bước: +$apGained AP, +$expGained Tu Vi.';
  }

  static String combatVictory(
    String enemyName,
    int silverGained,
    int expGained,
  ) {
    return 'Đánh bại $enemyName! +$silverGained Bạc, +$expGained Tu Vi.';
  }

  static String combatDefeat(String enemyName, int recoveredHp) {
    return 'Thất bại trước $enemyName, đã hồi phục về $recoveredHp Sinh Lực.';
  }
}
