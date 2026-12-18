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

  // App Shell & Common UI
  static const String appTitle = 'Miles to Immortality';
  static const String appSubtitle = 'Bộ Hành Tu Đạo — Vùng 1: Biên Hoang Chi Địa';
  static const String loadingSession = 'Đang khởi tạo hành trình tu hành...';
  static const String sessionLoadError = 'Không thể nạp dữ liệu trò chơi.';
  static const String retryButton = 'Thử lại';
  static const String closeButton = 'Đóng';

  // Splash & Health Connect Gate
  static const String syncStatusTitle = 'Trạng thái Health Connect';
  static const String syncingSteps = 'Đang đồng bộ dữ liệu bước chân...';
  static const String syncReadyTitle = 'Đã kết nối bước chân';
  static const String syncOfflineTitle = 'Chế độ Thuần Offline';
  static const String offlineModeHint =
      'Bạn vẫn có thể chơi bình thường ở chế độ Offline khi chưa có Health Connect hoặc chưa cấp quyền.';
  static const String enterDongPhuButton = 'Vào Động Phủ';
  static const String continueOfflineButton = 'Tiếp tục chế độ Offline';
  static const String retrySyncButton = 'Thử cấp quyền / Đồng bộ lại';

  // Bottom Navigation Shell
  static const String tabDongPhu = 'Động Phủ';
  static const String tabRegionMap = 'Bản Đồ';
  static const String tabNodeAction = 'Khu Vực';
  static const String tabCharacter = 'Nhân Vật';
  static const String tabBatch4bPlaceholderTitle = 'Đang hoàn thiện ở Đợt 4B';
  static const String tabBatch4bPlaceholderBody =
      'Màn hình này sẽ được kết nối đầy đủ ở Đợt 4B.';

  // Debug Step Simulator (kDebugMode only)
  static const String debugSimulatorTitle = 'Giả lập bước chân (Debug)';
  static const String debugSimulatorHint =
      'Chỉ hiển thị trong bản dựng Debug để kiểm thử quy đổi Hành Lực và Tu Vi.';

  static String debugAddStepsButton(int steps) {
    return '+$steps bước';
  }

  // Home Dashboard (Động Phủ)
  static const String realmSectionTitle = 'Cảnh Giới & Tu Vi';
  static const String stepEconomySectionTitle = 'Bước Chân & Hành Lực';
  static const String secludedSectionTitle = 'Bế Quan Tu Luyện';
  static const String secludedDescription =
      'Dùng Hành Lực tích lũy để trực tiếp chuyển hóa thành Tu Vi.';
  static const String syncStepsButton = 'Đồng bộ bước chân';
  static const String syncingStepsButton = 'Đang đồng bộ...';
  static const String maxRealmReachedLabel = 'Đã đạt đỉnh phong Vùng 1';
  static const String milestoneClaimedLabel = 'Đã nhận';
  static const String milestonePendingLabel = 'Chưa đạt';
  static const String dailyMilestonesTitle = 'Mốc bước chân hằng ngày';

  static String levelBadge(int lv) => 'Lv $lv';

  static String currentLocationLabel(String nodeName) => 'Vị trí: $nodeName';

  static String hpBarLabel(int current, int max) => 'Sinh Lực: $current / $max';

  static String expBarLabel(int current, int required) =>
      'Tu Vi: $current / $required';

  static String expCurrentOnlyLabel(int current) => 'Tu Vi hiện tại: $current';

  static String apTankLabel(int current, int max) => 'Hành Lực: $current / $max';

  static String silverBadge(int silver) => '$silver Bạc';

  static String statPointsBadge(int points) => '$points Điểm tiềm năng';

  static String stepsTodayLabel(int steps) => 'Bước hôm nay: $steps';

  static String milestoneRowLabel(int steps, int expReward) {
    return 'Mốc $steps bước (+$expReward Tu Vi)';
  }

  static String dailyApCapLabel(int earned, int cap) {
    return 'Nhận hôm nay: $earned / $cap AP/ngày';
  }

  static String remainderStepsLabel(int remainder, int perAp) {
    return 'Bước lẻ bảo lưu: $remainder / $perAp';
  }

  static String secludedApChip(int ap) => '$ap AP';

  static String secludedPreviewExp(int exp) => 'Dự kiến nhận: +$exp Tu Vi';

  static String secludedActionButton(int ap) => 'Bế quan (-$ap AP)';

  // Region Map
  static const String regionMapTitle = 'Biên Hoang Chi Địa (9 Điểm Nút)';
  static const String nodeStatusLocked = 'Phủ sương mù';
  static const String nodeStatusUnlocked = 'Đã mở';
  static const String nodeStatusCleared = 'Đã thông quan';
  static const String currentNodeBadge = 'Đang ở đây';
  static const String travelCostFreeBadge = 'Di chuyển: 0 AP';
  static const String enterNodeButton = 'Vào khu vực hiện tại';
  static const String travelAndEnterButton = 'Di chuyển (0 AP)';
  static const String nodeLockedReasonAdjacent =
      'Cần khai thông khu vực liền kề trước.';
  static const String nodeLockedReasonStory =
      'Chưa đáp ứng điều kiện cốt truyện để tiến vào.';

  static String regionProgressLabel(int unlockedCount, int totalCount) {
    return 'Đã mở: $unlockedCount / $totalCount điểm nút';
  }

  static String recommendedLvBadge(int lv) => 'Đề xuất Lv $lv';

  static String unlockCostBadge(int apCost) => 'Mở sương mù: $apCost AP';

  static String unlockFogButton(int apCost) => 'Mở Sương Mù (-$apCost AP)';

  static String nodeLockedReasonAp(int requiredAp, int currentAp) {
    return 'Cần $requiredAp AP để mở sương mù (hiện có $currentAp AP).';
  }

  static String connectedNodesLabel(String names) => 'Thông với: $names';

  static String nodeOrderLabel(int index) => 'Nút $index';
}
