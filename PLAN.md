# PLAN.md — Lộ Trình Triển Khai MVP Phase 1 (Vùng 1: Biên Hoang Chi Địa)

Bám sát nguồn chân lý tại [AGENTS.md](AGENTS.md) và đặc tả tại [SRS.md](SRS.md) (v1.1).

---

## Phase 0 — Git Baseline, Harness & Quy Tắc Điều Phối
- [x] Khởi tạo Git nhánh `main`, cấu hình remote `origin`, tạo baseline commit (`chore: bootstrap flutter project and v1.1 specs`).
- [x] Tạo `PLAN.md` theo lộ trình Phase 0–5.
- [x] Thiết lập thư mục `.agents/` gồm `mechanic.md`, `story.md`, `code.md`, `reviewer.md`.
- [x] Tạo Verify Harness `scripts/verify.ps1` và `scripts/verify.sh` (hỗ trợ `-CodeOnly` / `--code-only`).
- [x] Nâng cấp `analysis_options.yaml` (`strict-casts`, `strict-inference`, `strict-raw-types`, các lint thiết yếu).
- [x] Tạo khung thư mục `.gitkeep` cho `lib/domain/models/`, `lib/domain/engines/`, `lib/data/`, `lib/presentation/`, `test/domain/`, `test/data/`.
- [x] Chạy `.\scripts\verify.ps1 -CodeOnly` vượt qua sạch lỗi.

## Phase 1 — Domain Models & Pure Dart Engines (TDD)
- [x] Chốt schema JSON cho `nodes.json -> secret_events` và bổ sung vào `SRS.md`.
- [x] Xây dựng `lib/domain/models/` thuần Dart (immutable, `fromJson`/`toJson`, `copyWith`) khớp:
  - `PlayerState` (mục 4 `SRS.md`)
  - 7 JSON schemas (mục 3 `SRS.md`: `items`, `recipes`, `stats_progression`, `nodes`, `enemies`, `npcs`, `quests`)
- [x] Xây dựng `lib/domain/engines/` thuần Dart (không import Flutter UI/plugin) theo chu trình TDD (Red -> Green -> Refactor):
  - [x] `HealthStepCalculator` (mốc 1k/2k, quy đổi `1000 bước = 1 AP`, bảo lưu `saved_remainder_steps`, trần `12 AP/ngày`, bình chứa `100 AP`, bù trừ tối đa 14 ngày)
  - [x] `CultivationEngine` (thuộc tính gốc & thực chiến, `spi = 0` Lv 1–8 / `spi = 5` Lv 9, cộng điểm tiềm năng, bế quan `1–5 AP`, đột phá chắc chắn khi đủ `required_exp` + `required_items`)
  - [x] `CombatEngine` (tốn `0 AP`, ưu tiên `spd` cao hơn hoặc hòa thì người chơi trước, `damage = max(1, atk - def)`, crit `x1.5` floor, thắng nhận loot + pity + bạc + exp, thua giữ tiến độ và hồi `ceil(30% max_hp)` tối thiểu `1 HP`)
  - [x] `ExplorationEngine` (9 điểm nút `locked`/`unlocked`/`cleared`, mở nút tốn `1–2 AP` theo điều kiện `lv`/`story_flags`, kích hoạt `secret_events` tốn `2–3 AP`, thu thập `1 AP/lượt` + pity)
  - [x] `CraftingEngine` (Y Quán `y_quan` / Tiệm Rèn `tiem_ren`, tiêu hao Bạc + Nguyên liệu, bắt buộc `0 AP`)
  - [x] `InventoryEngine` (stack `material`/`consumable`, tách riêng `equipment`, dùng `consumable` ngoài trận, bán đồ trừ `quest_item`, mặc/tháo 3 ô `weapon`/`armor`/`accessory` theo `lv`/`str`/`dex`)
  - [x] `QuestEngine` (hội thoại phân nhánh `required_flags`/`forbidden_flags`/`set_flags` tốn `0 AP`, nhận/cập nhật/trả nhiệm vụ 4 loại `gather`/`kill`/`talk`/`reach_lv`)
- [x] Hoàn thiện Unit Tests tương ứng trong `test/domain/` và vượt qua `.\scripts\verify.ps1 -CodeOnly`.

## Phase 2 — Data Layer, Offline Storage, Health Connect & App Shell
- [x] Xây dựng `lib/data/repositories/AssetDataRepository` nạp 7 tệp JSON từ `assets/data/`.
- [x] Xây dựng `lib/data/repositories/SaveManager` dùng `Hive` hỗ trợ auto-save `PlayerState` sau mỗi hành động thay đổi trạng thái.
- [x] Xây dựng `lib/core/services/HealthStepService` dùng `health` + `permission_handler` (defensive coding nếu thiếu Health Connect hoặc từ chối quyền, tuyệt đối không dùng GPS).
- [x] Xây dựng `DebugStepSimulator` (`+1.000` / `+5.000` bước) bọc chặt trong `kDebugMode`.
- [x] Viết unit tests cho tầng data trong `test/data/` (mock `AssetBundle`, Hive in-memory/temp, defensive Health Connect).
- [x] Thay `lib/main.dart` và `test/widget_test.dart` sang App Shell dùng `ProviderScope` (Riverpod) + Theme Thủy Mặc Cổ Phong.

## Phase 3 — Kiểm Tra Toàn Vẹn Dữ Liệu JSON & Riverpod Providers
- [x] Viết `test/data_integrity_test.dart` kiểm tra chéo toàn bộ 7 file JSON trong `assets/data/`:
  - Khớp 9 `node_id` chuẩn và liên kết `connected_nodes` hợp lệ.
  - Tham chiếu ID chéo (`item_id`, `enemy_id`, `npc_id`, `giver_npc_id`, `result_item_id`, `target_id`) không lỗi.
  - Cấm trường `ap_cost` trong `recipes.json`.
  - Khớp bảng chỉ số nền Lv 1–9 trong `stats_progression.json`.
  - Kiểm tra từ khóa Lore cấm xuất hiện trong nội dung Nút 1–8.
- [x] Xây dựng bộ Riverpod Providers trong `lib/presentation/providers/` nối Engine + Repository + SaveManager (auto-save mỗi lần cập nhật state).
- [x] Chạy kiểm tra đầy đủ `.\scripts\verify.ps1` (không `-CodeOnly`) vượt qua sạch lỗi.

## Phase 4 — Giao Diện Thủy Mặc Cổ Phong (`lib/presentation/`)
- [x] Thiết lập bảng màu & Typography thống nhất (`#121417`, `#1E1C1A`, `#8C734B`, `#3AAFA9`, `#C84B31`, `#EAE0D5`), 0 hardcode text/chỉ số gameplay trong `presentation/`.
- [x] Hoàn thiện 6 màn hình MVP:
  - [x] 1. Splash & Permission Gate (kèm Debug Step Simulator chỉ hiện khi `kDebugMode`).
  - [x] 2. Home Dashboard / Động Phủ (mốc 1k/2k bước, bình `AP/100`, Bạc, Bế quan tu luyện).
  - [x] 3. Region Map (sơ đồ 9 điểm nút Vùng 1: `locked` / `unlocked` / `cleared`).
  - [x] 4. Node Action View (NPC, Thu thập, Săn thú, Chế tác Y Quán / Tiệm Rèn, Kỳ ngộ).
  - [x] 5. Turn-based Combat Modal (hiển thị lượt đánh theo `spd`, log chi tiết, thưởng/thua).
  - [x] 6. Character & Inventory (cộng điểm tiềm năng, 3 ô trang bị, dùng/bán vật phẩm, đột phá cảnh giới).

## Phase 5 — Widget/Integration Tests & Kiểm Duyệt Cuối
- [x] Bổ sung Widget & Integration tests cho 6 màn hình và luồng chơi chính trong `test/`.
- [x] Rà soát toàn bộ thay đổi theo checklist `.agents/reviewer.md`.
- [x] Chạy `.\scripts\verify.ps1` đầy đủ (exit code `0`) trước khi đóng gói MVP Phase 1.

## Phase 6 — MVP Phase 2: Bản Đồ Lục Giác 2D Pixel & Tab Nhiệm Vụ Độc Lập (`SRS.md` v2.0)
- [x] Thiết kế & Builder Check spec `docs/superpowers/specs/2026-12-29-hex-world-map-quests-design.md`.
- [x] Task 1: Cập nhật `AGENTS.md`, `SRS.md` v2.0, `PLAN.md`, `.agents/*.md`, `scripts/verify.ps1` & `verify.sh` (8 JSON).
- [x] Task 2: Models (`HexCoord`, `WorldMapDefinition`, `PlayerState` v2), `tool/generate_world_map.dart` -> `assets/data/world_map.json`, test toàn vẹn & liên thông/cổng.
- [x] Task 3: Engines thuần Dart (`HexGridUtils`, `HexPathfinder`, `HealthStepCalculator` `step_bank`, `ExplorationEngine` di chuyển/BFS fog/migration/proximity `<= 1`) + `GameSessionController` + TDD tests.
- [x] Task 4: Script `tool/generate_world_tiles.dart` -> `assets/images/world/*.png` (`< 2 MB`) + Visual QA contact sheet + test asset.
- [x] Task 5: UI `WorldMapScreen` (Cận Cảnh/Toàn Cảnh/HUD nổi/POI sheets), `QuestsScreen` (3 bộ lọc, định vị, cấm trả từ xa), `MainNavigationShell` 4 tab + widget & overflow tests (`360×800`, `800×360`).
- [x] Task 6: `.\scripts\verify.ps1` xanh 100%, Independent Diff Reviewer 0 Blocker, commit sạch.

## Phase 6.1 — Playtest Polish v2.1 (Thẻ Thông Tin Ô, 18 Sprite Quái, Bãi Săn Ngẫu Nhiên & Bản Đồ Thoáng)
- [x] Cập nhật `SRS.md` & `PLAN.md` cho sương mù mở, di chuyển đa ô tự do, `hunt_pool`, `TileInspectCard`, và 18 sprite quái pixel.
- [x] Tạo `tool/generate_enemy_sprites.dart` -> 18 sprite quái/Boss + `enemy_default.png` (`32×32`) + Visual QA + `EnemyAppearance`.
- [x] Mở rộng `tool/generate_world_map.dart` (`38×30`, cầu/cổng 2 ô, bãi săn ngẫu nhiên `hunt_pool`) & mở khóa A*/`moveAlongPath` đa ô xuyên vùng chưa mở (vẫn chặn cổng khóa & `mist_wall`).
- [x] Bổ sung `TileInspectCard`, sương mù mở trong `HexWorldPainter`, `fightRandomNormalEnemy()` & ảnh pixel quái trong `HuntTab` / `CombatModal`.
- [x] Cập nhật toàn bộ test, chạy `.\scripts\verify.ps1`, `Independent Diff Reviewer` 0 Blocker, commit sạch.

## Phase 6.2 — Playtest Overhaul v2.2 (Tương tác đúng ô `== 0`, Báo vật phẩm thu thập, Sprite pixel trên ô, Nhà Nghỉ & Chặt gỗ phân bậc)
- [x] Cập nhật `AGENTS.md`, `SRS.md`, `.agents/reviewer.md`, `PLAN.md` cho luật `hexDistance == 0`, Nhà Nghỉ (`rest`), Chặt gỗ & 4 bậc gỗ phàm giới.
- [x] Bổ sung 4 bậc gỗ vào `items.json`, 8 hoạt động chặt gỗ vào `nodes.json`, gỗ đúng bậc vào `recipes.json`, và 9 Nhà Nghỉ (`rest_cost`, `rest_name`, POI `rest`) vào `world_map.json`.
- [x] Cập nhật domain models/engines (`MapPoiType.rest`, `MapZone.restCost`/`restName`, `ResourceAppearance`, `hexDistance == 0`, thông báo chi tiết thu thập, `restAtInn`, `findApproachPathToCoord` đi tới đúng ô đích).
- [x] Sinh bộ sprite tài nguyên (`assets/images/resources/*.png`) & sprite POI đặt trực tiếp trên ô (`assets/images/world/*.png`), chạy Visual QA contact sheet.
- [x] Cập nhật controller, `GameMessages`, `WorldTileAtlas`, `HexWorldPainter`, `WorldMapScreen`, `TileInspectCard`, `GatherTab`, thêm `RestHouseTab` và nối sheet.
- [x] Cập nhật/mở rộng toàn bộ test, chạy `.\scripts\verify.ps1`, `Independent Diff Reviewer v2.2` 0 Blocker, commit sạch.

## Phase 6.3 — Playtest Overhaul v2.3 (Giới hạn lượt 2–3x, Kỹ năng thu thập Lv 1–8, Gỗ hình cây, Địa hình khớp thực tế & Quái riêng từng ô)
- [x] Cập nhật `AGENTS.md`, `SRS.md`, `PLAN.md` cho giới hạn lượt, kỹ năng thu thập, bỏ `hunt_pool`, và địa hình cá/thảo dược/cây/quặng.
- [x] Thêm `gather_skills` vào `stats_progression.json`, `skill_type`/`required_skill_lv`/`max_charges` vào `nodes.json`, tái sinh `world_map.json` (1-1 `enemy`, cá trên `water`, thảo dược/cây trên cỏ/rừng, quặng trên đá).
- [x] Cập nhật domain models/engines (`GatherSkillType`, `GatherSkillsConfig`, `PlayerState` v2.3, bỏ `MapPoiType.huntPool`, `LootRoller`, `ExplorationEngine`, `HealthStepCalculator`).
- [x] Vẽ lại 4 sprite gỗ thành hình cây trong `tool/generate_resource_sprites.dart` và Visual QA.
- [x] Cập nhật `GameMessages`, `GameSessionController`, `HexWorldPainter`, `TileInspectCard`, `PoiInteractionSheets`, `HuntTab`, `GatherTab`, `CharacterInventoryScreen`.
- [x] Cập nhật/mở rộng toàn bộ test, chạy `.\scripts\verify.ps1`, `Independent Diff Reviewer v2.3` 0 Blocker, commit sạch.

## Phase 6.4 — World Map Visual Overhaul v2.4 (Gạch lục giác 2.5D liền khít, đường uốn lượn, sương mù hoàng hôn, huy hiệu nhân vật tròn & di chuyển lướt mượt)
- [x] Cập nhật `SRS.md` & `PLAN.md` cho giao diện bản đồ v2.4 và `HeroMapToken`.
- [x] Sửa tỷ lệ tileset `64×88` khớp `HexLayout.hexRadius = 36.0`, hạ lòng sông, tinh chỉnh màu sắc/props trong `tool/generate_world_tiles.dart` + Visual QA diorama `5×4`.
- [x] Tạo `HeroMapToken` (huy hiệu chân dung tròn viền vàng đồng) và cập nhật chân dung tròn trên `WorldMapHud`.
- [x] Nâng cấp `HexWorldPainter`: nối đường đất uốn lượn, viền bọt nước, sương mù hoàng hôn + viền sáng biên, đường chấm phát sáng + thẻ chi phí bước nổi trên ô đích.
- [x] Thêm hoạt ảnh lướt mượt theo từng ô kèm vén sương dần và lia camera nhẹ trong `WorldMapScreen`.
- [x] Kiểm tra `.\scripts\verify.ps1`, `Independent Diff Reviewer v2.4` 0 Blocker, commit sạch.

## Phase 6.5 — World Map Aesthetic Overhaul v2.5 (Hybrid B+C HUD & Hybrid Pixel Assets)
- [x] Tạo bộ thiết kế `DESIGN.md` & 4 mẫu trực quan Stitch Design (Option A/B/C + Overview), chốt **Hybrid B+C** & **Hybrid Asset**.
- [x] Sinh 4 sprite sheet pixel (`image-generator` nền `#FF00FF`) + viết `tool/normalize_pixel_sprites.dart` chuẩn hóa 27 sprite trong suốt (Visual QA sạch viền, `world=46.7 KB`, `resources=9.6 KB`, `enemies=10.2 KB`, tổng `< 2 MB`).
- [x] Nâng cấp terrain `64×88` trong `tool/generate_world_tiles.dart` (`--terrains-only`, vách đất phân tầng, mặt đá lát, Visual QA diorama không khe hở).
- [x] Xây dựng `CarvedBronzeFrame`, nâng cấp `WorldMapHud` (pill trên gọn + nút la bàn tròn + dock tài nguyên 1 hàng), `TileInspectCard` (ấn triện chu sa/ngọc), `PoiInteractionSheets` (tay kéo đồng), `HeroMapToken` (bóng đổ tách rời độ nhún).
- [x] Nâng cấp hiệu ứng `HexWorldPainter` (quầng đèn lồng Hub, gợn lấp lánh nước theo `Timer.periodic`, sương mù hoàng hôn + viền vàng 2 lớp, tuyến nét đứt nối Hub, `dispose()` `TextPainter`) và vignette + camera lia mềm trong `WorldMapScreen`.
- [x] Kiểm tra `.\scripts\verify.ps1`, chống tràn `360×800` & `800×360`, `Independent Diff Reviewer v2.5` 0 Blocker, commit sạch.

## Phase 6.6 — Fishing From Adjacent Shore & Live Emulator Visual Polish (v2.6)
- [x] Cập nhật `AGENTS.md`, `SRS.md` & `PLAN.md` cho luật câu cá từ ô đất kề bờ (`hexDistance == 1`, `water` `walkable: false`).
- [x] Sinh & chuẩn hóa 6 sprite prop bổ sung (`prop_house_thatch`, `prop_house_tile`, `prop_lantern`, `prop_rock`, `prop_gate_wood`, `prop_gate_stone`) qua `image-generator` + `normalize_pixel_sprites.dart`.
- [x] Cập nhật `MapPoi`, `tool/generate_world_map.dart` (tái sinh `world_map.json`), `ExplorationEngine`, `HexPathfinder`, `WorldMapScreen`, `TileInspectCard`.
- [x] Sửa 3 lỗi hiển thị trên máy ảo: ghim nút la bàn mép phải (`WorldMapHud`), căn giữa mặt `HeroMapToken`, làm đường mòn mượt không nối tam giác (`HexWorldPainter`).
- [x] Cập nhật test, chạy `.\scripts\verify.ps1`, `Independent Diff Reviewer v2.6` 0 Blocker, commit sạch & xác minh trực tiếp trên `emulator-5554`.

## Phase 6.7 — Xianxia Character UI & Full-Body Walking Map Model (v2.7)
- [x] Dựng `stage_backdrop.png` (`240×320` đình viện núi trăng Thủy Mặc) và `hero_portrait.png` (`64×64` chân dung cổ phong) bằng `tool/generate_xianxia_stage.dart` + Visual QA sạch lỗi.
- [x] Nâng cấp `tool/generate_hero_sprites.dart` (`--skip-backdrop`, cổ áo ngọc/dải lụa tung bay 4 khung đứng yên, thêm 4 khung đi bộ `body_walk_0..3.png`) + `HeroAppearance` + `HeroPixelAvatar(isWalking, flipHorizontal)`.
- [x] Tạo `HeroMapWalker` thay thế icon tròn trên `WorldMapScreen` (lật hướng theo bước đi, bóng đổ tách rời độ nhún, vòng định vị mặt đất); `HeroMapToken` ở HUD dùng `hero_portrait.png` kèm fallback.
- [x] Tái thiết kế `CharacterInventoryScreen` chuẩn phong cách Tiên Hiệp Thủy Mặc (`CarvedBronzeFrame`, sân khấu núi trăng + vòng ngọc bệ đá + khay trang bị chạm đồng + chuyển tab thẻ bài).
- [x] Cập nhật test, chạy `.\scripts\verify.ps1`, `Independent Diff Reviewer v2.7` 0 Blocker, commit sạch & chụp ảnh nghiệm thu cả Bản Đồ + Nhân Vật trên `emulator-5554`.
