import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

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
  static const String tooFarToInteract =
      'Hãy di chuyển đứng lên ô mục tiêu để tương tác.';
  static const String stepBankInsufficient =
      'Không đủ bước chân để di chuyển theo lộ trình này.';
  static const String worldMapTitle = 'Bản Đồ Biên Hoang';
  static const String worldMapOverviewButton = 'Toàn cảnh';
  static const String worldMapDetailButton = 'Cận cảnh';
  static const String worldMapRecenterButton = 'Về nhân vật';
  static const String worldMapCancelPath = 'Hủy';
  static const String worldMapConfirmMovePrefix = 'Đi tới';
  static const String worldMapSyncShortButton = 'Đồng bộ';
  static const String worldMapDebugAdd1kButton = '+1k QA';
  static const String worldMapStepBankShortLabel = 'Bước';
  static const String worldMapApShortLabel = 'Hành Lực';
  static const String worldMapHpCompactLabel = 'HP';
  static const String worldMapExpCompactLabel = 'EXP';
  static const String worldMapApCompactLabel = 'AP';
  static const String worldMapRecenterShortLabel = 'Định vị';
  static const String worldMapOverviewShortLabel = 'Toàn Cảnh';
  static const String worldMapDetailShortLabel = 'Cận Cảnh';
  static const String worldMapOverviewSubtitle = '9 khu vực · Toàn cảnh Vùng 1';

  static String worldMapOverviewHeader(int lv) => 'Biên Hoang Chi Địa · Lv $lv';

  static String tileInspectRouteSeal(int stepsCount, int cost) =>
      '$stepsCount ô • $cost bước';
  static const String worldMapGateLockedNotice =
      'Lối đi đang bị phong tỏa. Hoàn thành nhiệm vụ liên quan để mở cổng.';
  static const String worldMapUnseenTileNotice =
      'Ô còn phủ kín sương mù. Hãy tiến lại gần để khai phá trước.';
  static const String worldMapNonWalkableNotice =
      'Không thể đi vào địa hình này.';
  static const String worldMapNotEnoughStepsShort = 'Thiếu bước chân';

  static String worldMapStepBankLabel(int current, int max) =>
      'Quỹ bước di chuyển: $current / $max bước';

  static String worldMapStepCostLine(int revealedCost, int unrevealedCost) =>
      'Ô đã mở: $revealedCost bước • Ô sương mù: $unrevealedCost bước';

  static String worldMapConfirmMoveButton(int cost) =>
      'Đi tới (-$cost bước)';

  static String worldMapFloatingStepCost(int cost) => '$cost bước';

  static String worldMapMovePreviewLabel(int stepsCount, int cost, bool canAfford) {
    final base = '$stepsCount ô • $cost bước';
    return canAfford ? base : '$base ($worldMapNotEnoughStepsShort)';
  }

  static String worldMapZoneHeader(String zoneName, int lv) =>
      '$zoneName · Lv $lv';

  static String worldMapPoiDistanceHint(int cost) =>
      'Cách mục tiêu: Đi tới (-$cost bước)';

  // Dedicated Quests Screen (v2.0)
  static const String tabQuests = 'Nhiệm Vụ';
  static const String questsScreenTitle = 'Nhiệm Vụ';
  static const String questsFilterActive = 'Đang làm';
  static const String questsFilterAvailable = 'Có thể nhận';
  static const String questsFilterCompleted = 'Đã xong';
  static const String questsEmptyActive = 'Hiện chưa có nhiệm vụ nào đang làm.';
  static const String questsEmptyAvailable =
      'Chưa có nhiệm vụ mới đủ điều kiện nhận.';
  static const String questsEmptyCompleted =
      'Chưa hoàn thành nhiệm vụ nào.';
  static const String questsLocateOnMapButton = 'Định vị trên Bản Đồ';
  static const String questsTurnInHintPrefix = 'Quay lại gặp';
  static const String questsAcceptHintPrefix = 'Gặp';

  static String questsTurnInAtNpcLabel(String npcName, String zoneName) =>
      'Sẵn sàng trả — quay lại gặp $npcName tại $zoneName';

  static String questsAcceptAtNpcLabel(String npcName, String zoneName) =>
      'Đến gặp $npcName tại $zoneName để nhận';

  static String questsLocateGateMessage(String zoneName) =>
      'Khu $zoneName chưa khai phá — đã định vị cổng/khu vực trên Bản Đồ.';

  static String questsLocateTargetMessage(String label) =>
      'Đã định vị $label trên Bản Đồ.';

  // v2.1 Tile Inspection & Random Hunt Pools
  static const String tileInspectEmptyRevealed = 'Đã khám phá — có thể đi qua';
  static const String tileInspectEmptyUnrevealed =
      'Chưa khám phá — sẽ tự vén sương mù khi đặt chân tới';
  static const String tileInspectBlockedTerrain =
      'Địa hình tự nhiên — không thể đi vào';
  static const String tileInspectGateLocked =
      'Cổng bị phong tỏa — hoàn thành nhiệm vụ liên quan để mở';
  static const String tileInspectNpcReady = 'Sẵn sàng trả nhiệm vụ (?)';
  static const String tileInspectNpcAvailable = 'Có nhiệm vụ mới (!)';
  static const String tileInspectNpcTalk = 'Có thể đối thoại (0 AP)';
  static const String tileInspectStationCraftZeroAp = 'Chế tác: 0 AP';
  static const String tileInspectGatherHint = 'Thu thập nguyên liệu';
  static const String tileInspectFishingShoreHint = 'Đứng ô đất kề bờ để câu';
  static const String tileInspectHiddenSiteTitle = 'Bí Cảnh Ẩn';
  static const String tileInspectHiddenSiteHint = 'Có thể khám phá cơ duyên';
  static const String tileInspectCurrentPos = 'Vị trí hiện tại của bạn';
  static const String tileInspectOpenNowButton = 'Tương tác ngay';
  static const String tileInspectRouteBlocked = 'Chưa thể đi tới ô này';

  // v2.2 & v2.3 Rest House, Gather Charges & Gather Skills
  static const String gatherSkillsSectionTitle = 'Kỹ Năng Thu Thập';
  static const String gatherDepletedLabel = 'Đã cạn kiệt';
  static const String gatherSkillMaxLabel = 'Đạt cấp tối đa';

  static String gatherSkillName(GatherSkillType skill) {
    switch (skill) {
      case GatherSkillType.herbalism:
        return 'Hái Lượm';
      case GatherSkillType.mining:
        return 'Đào Quặng';
      case GatherSkillType.woodcutting:
        return 'Chặt Gỗ';
      case GatherSkillType.fishing:
        return 'Câu Cá';
    }
  }

  static String gatherChargesLabel(int remaining, int max) =>
      'Còn $remaining/$max lượt';

  static String gatherRespawnHint(int steps) =>
      'Đi bộ thêm $steps bước, nghỉ Nhà Nghỉ hoặc sang ngày mới để hồi lại.';

  static String gatherSkillLevelBadge(String skillName, int lv) =>
      '$skillName · Lv $lv';

  static String gatherSkillRequiredLabel(
    String skillName,
    int requiredLv,
    int currentLv,
  ) =>
      'Cần $skillName Lv $requiredLv (hiện Lv $currentLv)';

  static String gatherSkillExpProgress(int exp, int needed) =>
      'KN: $exp / $needed';

  static String gatherSkillBonusSummary(int dropPct, bool hasBonusQty) =>
      '+$dropPct% tỷ lệ rơi${hasBonusQty ? ' • +1 sản lượng' : ''}';
  static const String restHouseDefaultTitle = 'Nhà Nghỉ';
  static const String restHouseDescription =
      'Thuê phòng nghỉ ngơi để hồi đầy toàn bộ Sinh Lực (0 AP).';
  static const String restHouseAlreadyFullHp =
      'Sinh Lực đã đầy, không cần nghỉ ngơi.';
  static const String restHouseZeroApBadge = 'Nghỉ: 0 AP';
  static const String gatherResultHeader = 'Kết quả thu hoạch';
  static const String gatherEmptyDropLabel =
      'Chưa thu hoạch được nguyên liệu lần này.';

  static String restHouseCostLabel(int silverCost) => '$silverCost Bạc';

  static String restHouseConfirmButton(int silverCost) =>
      'Nghỉ Ngơi Hồi Đầy Máu (-$silverCost Bạc · 0 AP)';

  static String restHouseNotEnoughSilver(int silverCost) =>
      'Không đủ Bạc để nghỉ ngơi (cần $silverCost Bạc).';

  static String restHouseSilverOwnedLabel(int silver) =>
      'Bạc hiện có: $silver Bạc';

  static String tileInspectRestCostSummary(int silverCost) =>
      'Hồi đầy HP · $silverCost Bạc · 0 AP';

  static String terrainDisplayName(HexTerrain terrain) {
    switch (terrain) {
      case HexTerrain.grass:
        return 'Đồng Cỏ';
      case HexTerrain.path:
        return 'Đường Mòn';
      case HexTerrain.water:
        return 'Mặt Nước';
      case HexTerrain.bridge:
        return 'Cầu Gỗ';
      case HexTerrain.forest:
        return 'Rừng Rậm';
      case HexTerrain.bamboo:
        return 'Rừng Trúc';
      case HexTerrain.mountain:
        return 'Vách Núi';
      case HexTerrain.stone:
        return 'Đường Đá';
      case HexTerrain.villageGround:
        return 'Đất Làng';
      case HexTerrain.townGround:
        return 'Phố Trấn';
      case HexTerrain.palaceFloor:
        return 'Sân Võ Phủ';
      case HexTerrain.tombFloor:
        return 'Hành Lang Cổ Lăng';
      case HexTerrain.mistWall:
        return 'Vách Sương Trắng';
    }
  }

  static String tileInspectStepCostTag(int cost) => '$cost bước/ô';

  static String tileInspectCraftableSummary(int craftable, int total) =>
      'Hiện chế được: $craftable / $total công thức';

  static String tileInspectLvRange(int minLv, int maxLv) =>
      minLv == maxLv ? 'Lv $minLv' : 'Lv $minLv–$maxLv';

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

  // Debug Step Simulator (kDebugMode only)
  static const String debugSimulatorTitle = 'Giả lập bước chân (Debug)';
  static const String debugSimulatorHint =
      'Chỉ hiển thị trong bản dựng Debug để kiểm thử quy đổi Hành Lực và Tu Vi.';
  static const String debugIgnoreDailyApCapTitle =
      'Bỏ giới hạn 12 AP/ngày (Test)';
  static const String debugIgnoreDailyApCapSubtitle =
      'Chỉ dành cho bản thử nghiệm Debug; vẫn giữ giới hạn bình chứa 100 AP.';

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

  // Node Action Screen (Màn 4)
  static const String nodeTabNpcQuest = 'NPC & Nhiệm vụ';
  static const String nodeTabGather = 'Thu thập';
  static const String nodeTabHunt = 'Săn thú';
  static const String nodeTabCrafting = 'Chế tác';
  static const String nodeTabSecretEvents = 'Kỳ ngộ';

  static const String npcSectionTitle = 'Nhân vật tại khu vực';
  static const String activeQuestsSectionTitle = 'Nhiệm vụ đang thực hiện';
  static const String noNpcsHere = 'Không có nhân vật nào tại khu vực này.';
  static const String noActiveQuests = 'Hiện chưa có nhiệm vụ nào đang theo dõi.';
  static const String talkNpcButton = 'Đối thoại (0 AP)';
  static const String acceptQuestButton = 'Nhận nhiệm vụ (0 AP)';
  static const String completeQuestButton = 'Trả nhiệm vụ (0 AP)';
  static const String questCompletedBadge = 'Đã hoàn thành';
  static const String questInProgressBadge = 'Đang làm';
  static const String questReadyBadge = 'Có thể trả';

  static String dialogueDialogTitle(String npcName) => npcName;

  static String questTypeLabel(QuestType type) {
    switch (type) {
      case QuestType.main:
        return 'Chính tuyến';
      case QuestType.side:
        return 'Phụ tuyến';
      case QuestType.kyNgo:
        return 'Kỳ ngộ';
    }
  }

  static String questObjectiveLabel(
    String targetName,
    int current,
    int required,
  ) {
    return '$targetName: $current / $required';
  }

  static String questObjectiveReachLv(int currentLv, int targetLv) {
    return 'Đạt Lv $targetLv (hiện Lv $currentLv)';
  }

  static String questObjectiveRequirement(String targetName, int required) {
    return '$targetName x$required';
  }

  static String questObjectiveReachLvRequirement(int targetLv) {
    return 'Đạt Lv $targetLv';
  }

  static String rewardsSummary(int exp, int silver, String itemsText) {
    final parts = <String>[
      if (exp > 0) '+$exp Tu Vi',
      if (silver > 0) '+$silver Bạc',
      if (itemsText.isNotEmpty) itemsText,
    ];
    return parts.isEmpty ? 'Không có phần thưởng' : 'Thưởng: ${parts.join(', ')}';
  }

  // Gather Sub-tab
  static const String noGatherActivities =
      'Khu vực này không có điểm thu thập nguyên liệu.';

  static String gatherDropsLabel(String itemNames) => 'Có thể thu: $itemNames';

  static String gatherActionButton(int apCost) => 'Thu thập (-$apCost AP)';

  // Hunt Sub-tab
  static const String safeZoneNoEnemies =
      'Khu vực an toàn — không có dã thú hay kẻ địch rình rập.';
  static const String bossBadge = 'Boss';
  static const String challengeEnemyButton = 'Khiêu chiến (0 AP)';

  static String enemyLevelBadge(int lv) => 'Lv $lv';

  static String enemyStatsLine(int hp, int atk, int def, int spd) {
    return 'HP: $hp  •  ATK: $atk  •  DEF: $def  •  SPD: $spd';
  }

  static String enemyRewardsLine(int silver, int exp) {
    return 'Thưởng: +$silver Bạc, +$exp Tu Vi';
  }

  // Crafting Sub-tab (0 AP strictly)
  static const String stationYQuan = 'Y Quán';
  static const String stationTiemRen = 'Tiệm Rèn';
  static const String craftingZeroApBanner = 'Chỉ tốn Bạc & Nguyên liệu';
  static const String noRecipesAtStation =
      'Chưa có công thức khả dụng tại trạm này.';
  static const String noCraftableRecipesFiltered =
      'Chưa có công thức nào đủ bạc và nguyên liệu để chế tác.';
  static const String craftFilterCraftableOnly = 'Chỉ hiện đủ nguyên liệu';
  static const String craftActionButton = 'Chế tác';

  static String craftMaxTierBadge(int maxTier) => 'Bậc tối đa: Lv $maxTier';

  static String craftResultLabel(String itemName, int qty) {
    return 'Thành phẩm: $itemName x$qty';
  }

  static String craftSilverCostLabel(int silver) => 'Chi phí: $silver Bạc';

  static String craftIngredientProgress(
    String itemName,
    int owned,
    int required,
  ) {
    return '$itemName: $owned / $required';
  }

  // Secret Events Sub-tab
  static const String noSecretEvents =
      'Hiện chưa phát hiện bí cảnh hay kỳ ngộ tại khu vực này.';
  static const String secretEventCompletedBadge = 'Đã khám phá';
  static const String secretEventUnavailableBadge = 'Chưa đủ điều kiện';
  static const String secretEventReadyBadge = 'Có thể khám phá';

  static String secretEventCostBadge(int apCost) => 'Chi phí: $apCost AP';

  static String secretEventRequiredLvBadge(int lv) => 'Cần Lv $lv';

  static String secretChoiceStatReq(
    String statLabel,
    int minValue,
    int currentValue,
  ) {
    return 'Cần $statLabel >= $minValue (hiện $currentValue)';
  }

  static String secretChoiceHpWarning(int hpDelta) {
    return 'Nguy cơ mất ${hpDelta.abs()} HP';
  }

  static String secretChoiceActionButton(int apCost) {
    return 'Khám phá (-$apCost AP)';
  }

  static String secretOutcomeHpLoss(int hpDelta) {
    return 'Mất ${hpDelta.abs()} Sinh Lực trong quá trình khám phá.';
  }

  static String secretOutcomeDialogTitle(String title) => title;

  // Random Encounter Modal
  static const String encounterModalTitle = 'Cơ Duyên Đột Hiện!';
  static const String encounterDismissButton = 'Rời đi';

  static String encounterChoiceActionButton(int apCost) {
    return apCost <= 0 ? 'Chọn (0 AP)' : 'Thăm dò (-$apCost AP)';
  }

  // Combat Modal (Màn 5)
  static const String combatModalTitle = 'Giao Chiến Theo Lượt';
  static const String combatPlayerLabel = 'Nhân Vật';
  static const String combatLogSectionTitle = 'Nhật ký giao chiến';
  static const String combatCritTag = 'Bạo kích';
  static const String combatVictoryTitle = 'Chiến Thắng';
  static const String combatDefeatTitle = 'Thất Bại';
  static const String combatBossClearedNote =
      'Đã đánh bại thủ lĩnh — khu vực này được đánh dấu đã thông quan!';
  static const String combatRematchButton = 'Tái chiến (0 AP)';
  static const String combatNoResultMessage = 'Chưa có dữ liệu trận đấu.';

  static String combatFirstStrikePlayer(int playerSpd, int enemySpd) {
    return 'Thứ tự ra đòn: Bạn đi trước (SPD $playerSpd ≥ $enemySpd)';
  }

  static String combatFirstStrikeEnemy(int enemySpd, int playerSpd) {
    return 'Thứ tự ra đòn: Địch đi trước (SPD $enemySpd > $playerSpd)';
  }

  static String combatHpRatio(int current, int max) => 'HP: $current / $max';

  static String combatStatsLine(int atk, int def, int spd) {
    return 'ATK: $atk • DEF: $def • SPD: $spd';
  }

  static String combatTurnEntry({
    required int turn,
    required String actorName,
    required int damage,
    required bool isCrit,
    required int remainingHp,
  }) {
    final critSuffix = isCrit ? ' ($combatCritTag)' : '';
    return 'Lượt $turn • $actorName gây $damage sát thương$critSuffix (mục tiêu còn $remainingHp HP)';
  }

  static String combatDefeatRecoveryNote(int recoveredHp) {
    return 'Giữ nguyên bản đồ, nhiệm vụ, Bạc và vật phẩm. Đã hồi phục về $recoveredHp Sinh Lực.';
  }

  static String combatLootLabel(String itemsText) => 'Chiến lợi phẩm: $itemsText';

  // Character & Inventory Screen (Màn 6)
  static const String breakthroughSectionTitle = 'Cảnh Giới & Đột Phá';
  static const String breakthroughRequirementsTitle = 'Điều kiện đột phá kế tiếp';
  static const String breakthroughButton = 'Đột Phá Cảnh Giới';
  static const String attributesSectionTitle = 'Thuộc Tính Gốc & Tiềm Năng';
  static const String derivedStatsSectionTitle = 'Chỉ Số Thực Chiến';
  static const String spiLockedHint = 'Khóa ở phàm cảnh — tự động mở khi chuyển tu';
  static const String derivedHpLabel = 'Sinh Lực tối đa';
  static const String derivedAtkLabel = 'Công Kích';
  static const String derivedDefLabel = 'Phòng Thủ';
  static const String derivedSpdLabel = 'Tốc Độ';
  static const String equipmentSectionTitle = 'Trang Bị (3 Ô Cố Định)';
  static const String emptySlotLabel = 'Trống';
  static const String unequipButton = 'Tháo';
  static const String characterPanelInventory = 'Túi Đồ';
  static const String characterPanelStats = 'Chỉ Số';
  static const String characterPanelBreakthrough = 'Đột Phá';
  static const String characterQuickStatsTitle = 'Thực Chiến';
  static const String characterOpenBagButton = 'Túi Đồ';
  static const String characterTapToEquipHint = 'Chạm để mặc';
  static const String characterQuickAtkLabel = 'ATK';
  static const String characterQuickDefLabel = 'DEF';
  static const String characterQuickSpdLabel = 'SPD';
  static const String inventorySectionTitle = 'Túi Đồ';
  static const String inventoryEmptyLabel = 'Túi đồ hiện đang trống.';
  static const String inventoryFilterAll = 'Tất cả';
  static const String equipButton = 'Mặc';
  static const String useItemButton = 'Dùng';
  static const String sellItemButton = 'Bán';
  static const String questItemSellLockedLabel =
      'Vật phẩm nhiệm vụ (Không thể bán)';
  static const String sellConfirmButton = 'Xác nhận bán';

  static String characterCurrentNodeLine(String nodeName) {
    return 'Đang tại: $nodeName';
  }

  static String characterLevelRealmHeader(int lv, String realmName) {
    return 'Lv. $lv · $realmName';
  }

  static String characterQuickStatCompact(String label, int value) {
    return '$label $value';
  }

  static String breakthroughExpCheck(int current, int required) {
    return 'Tu Vi: $current / $required';
  }

  static String breakthroughItemCheck(
    String itemName,
    int owned,
    int required,
  ) {
    return '$itemName: $owned / $required';
  }

  static String breakthroughSpiUnlockNotice(int fromSpi, int toSpi) {
    return 'Mở khóa Linh Lực (SPI): $fromSpi → $toSpi';
  }

  static String unspentStatPointsLabel(int points) {
    return 'Điểm tiềm năng chưa cộng: $points';
  }

  static String attributeLabel(String key) {
    switch (key) {
      case 'str':
        return 'Sức Mạnh (STR)';
      case 'dex':
        return 'Thân Pháp (DEX)';
      case 'con':
        return 'Căn Cốt (CON)';
      case 'spi':
        return 'Linh Lực (SPI)';
      default:
        return key.toUpperCase();
    }
  }

  static String equipSlotLabel(EquipSlot slot) {
    switch (slot) {
      case EquipSlot.weapon:
        return 'Vũ Khí';
      case EquipSlot.armor:
        return 'Giáp Trụ';
      case EquipSlot.accessory:
        return 'Phụ Kiện';
    }
  }

  static String itemCategoryLabel(ItemCategory category) {
    switch (category) {
      case ItemCategory.equipment:
        return 'Trang bị';
      case ItemCategory.consumable:
        return 'Tiêu hao';
      case ItemCategory.material:
        return 'Nguyên liệu';
      case ItemCategory.questItem:
        return 'Nhiệm vụ';
    }
  }

  static String itemQuantityBadge(int qty) => 'x$qty';

  static String itemSellPriceLabel(int silver) => 'Giá bán: $silver Bạc/món';

  static String itemEquipReqsLabel(int lv, int reqStr, int reqDex) {
    return 'Yêu cầu: Lv $lv • STR $reqStr • DEX $reqDex';
  }

  static String itemStatsBonusLabel(StatsBonus bonus) {
    final parts = <String>[
      if (bonus.atk != 0) 'ATK ${bonus.atk > 0 ? '+' : ''}${bonus.atk}',
      if (bonus.def != 0) 'DEF ${bonus.def > 0 ? '+' : ''}${bonus.def}',
      if (bonus.maxHp != 0) 'HP ${bonus.maxHp > 0 ? '+' : ''}${bonus.maxHp}',
      if (bonus.spd != 0) 'SPD ${bonus.spd > 0 ? '+' : ''}${bonus.spd}',
    ];
    return parts.isEmpty ? '' : parts.join(' • ');
  }

  static String itemConsumableEffectLabel(ConsumableEffect effect) {
    final parts = <String>[
      if (effect.healHp > 0) 'Hồi +${effect.healHp} HP',
      if (effect.grantExp > 0) '+${effect.grantExp} Tu Vi',
      if (effect.grantStatPoints > 0) '+${effect.grantStatPoints} Điểm tiềm năng',
    ];
    return parts.join(' • ');
  }

  static String sellDialogTitle(String itemName) => 'Bán $itemName';

  static String sellDialogQuantityLabel(int qty, int totalSilver) {
    return 'Số lượng: $qty (nhận $totalSilver Bạc)';
  }

  // Character Creation (v3.0 — Male/Female + Naming)
  static const String defaultHeroName = 'Vô Danh Hiệp Khách';
  static const String characterCreationTitle = 'Khởi Tạo Nhân Vật';
  static const String characterCreationSubtitle =
      'Chọn thân phận và lưu danh tại Biên Hoang Chi Địa';
  static const String genderMaleLabel = 'Nam Kiếm Khách';
  static const String genderFemaleLabel = 'Nữ Kiếm Khách';
  static const String genderMaleSubtitle = 'Khí chất trầm ổn, kiếm ý gọn gàng';
  static const String genderFemaleSubtitle =
      'Thân pháp thanh thoát, kiên nghị quả cảm';
  static const String characterCreationNameLabel = 'Đạo Hiệu / Tên Nhân Vật';
  static const String characterCreationNameHint = 'Nhập tên (2–16 ký tự)...';
  static const String characterCreationRandomNameButton = 'Gợi ý tên';
  static const String characterCreationConfirmButton = 'Khởi Hành Nhập Đạo';
  static const String characterCreationNameInvalidError =
      'Tên nhân vật cần từ 2 đến 16 ký tự.';
  static const String characterCreationMapPreviewLabel = 'Dáng đi bản đồ';
  static const String characterCreationFemalePreviewNote =
      'Bóng mực tạm — sẽ thay tranh Nữ HD khi nạp bộ ảnh Nữ';

  static const List<String> maleSuggestedNames = <String>[
    'Lâm Thanh Phong',
    'Trần Mặc Nhiên',
    'Cố Trường An',
    'Lục Hành Vân',
    'Tạ Vô Trần',
    'Thẩm Thanh Huyên',
  ];

  static const List<String> femaleSuggestedNames = <String>[
    'Tô Thanh Y',
    'Liễu Cẩm Nhan',
    'Lâm Nhược Tuyết',
    'Thẩm Vân Khê',
    'Cố Minh Nguyệt',
    'Diệp Sơ Hạ',
  ];

  static String characterNameRealmSubtitle(
    int lv,
    String realmName,
    String nodeName,
  ) =>
      'Lv. $lv · $realmName · $nodeName';
}
