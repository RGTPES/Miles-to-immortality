# Thiết Kế Kỹ Thuật: Bản Đồ Lục Giác 2D Pixel & Tab Nhiệm Vụ Độc Lập (Vùng 1)

**Ngày lập:** 2026-12-29  
**Trạng thái:** Chờ duyệt (Design Spec — trước khi cập nhật `AGENTS.md`, `SRS.md` v2.0, `PLAN.md`)  
**Phạm vi:** MVP Phase 2 — Thay thế màn danh sách 9 thẻ (`RegionMapScreen`) bằng bản đồ lục giác 2D pixel liền mạch toàn Vùng 1 (*Biên Hoang Chi Địa*) có di chuyển tự do bằng Bước Chân (`Step Bank`), sương mù 3 lớp, Semantic Zoom 2 tầng, và tách riêng tab **Nhiệm Vụ** độc lập (bắt buộc quay lại gặp NPC trên bản đồ để Nhận/Trả nhiệm vụ).

---

## 1. Tổng Quan & Mục Tiêu (Intent & Why)

1. **Bản đồ thật có nhân vật di chuyển:** Thay thế danh sách thẻ văn bản bằng **bản đồ lưới lục giác (Pointy-Top Axial Hex Grid)** liền mạch toàn Vùng 1 (*Biên Hoang Chi Địa*). Nhân vật chính `HeroPixelAvatar` (`32×48`) đứng và đi bộ trực tiếp trên các ô hex giữa suối, cầu gỗ, rừng trúc, đường mòn, thị trấn, võ phủ, kinh thành và cổ lăng.
2. **Gắn trực tiếp bước chân ngoài đời với khám phá:** Ngoài việc đổi ra Hành Lực (`AP`) và mốc Tu Vi `1k/2k`, mỗi bước chân từ Health Connect tích lũy vào **Quỹ Bước Chân (`step_bank`)** để đi từng ô lục giác và vén sương mù theo tầm nhìn quanh nhân vật.
3. **Phân vùng 9 khu vực & Zoom 2 tầng (Semantic Zoom):** Khi thu nhỏ (hoặc bấm nút `[🗺️]`), bản đồ chuyển sang chế độ **Toàn Cảnh** phẳng tối giản có đường biên giới vàng đồng phân tách 9 khu vực và nhãn tên riêng của từng thành trấn / vùng hoang dã.
4. **Tách riêng tab Nhiệm Vụ:** Đưa toàn bộ danh sách & tiến độ nhiệm vụ ra một tab **Nhiệm Vụ** độc lập (kèm chấm đỏ `!`), không gộp vào giao diện tương tác trên bản đồ nữa. Để **Nhận** hoặc **Trả nhiệm vụ**, người chơi bắt buộc phải **đi bộ tới đúng vị trí NPC trên bản đồ** (`hexDistance <= 1`).
5. **Mục tiêu dung lượng:** Giữ tổng APK release gọn trong khoảng **`25–45 MB`** (thấp hơn rất xa giới hạn `< 1 GB`); bộ assets tileset bản đồ mới ước tính **`< 2 MB`**.

---

## 2. Phạm Vi, Non-goals & Anti-goals

### Goals (Trong phạm vi)
- Bản đồ hex pixel liền mạch toàn Vùng 1 (`node_01_thanh_khe_thon` → `node_09_hoang_that_mat_that`) lưu tại `assets/data/world_map.json`.
- Kinh tế **Step Bank** chạy song song **Hành Lực (`AP`)** từ cùng dữ liệu bước chân Health Connect (bình `8.000 bước`, ô chưa mở `150 bước`, ô đã mở `25 bước` — Cách 1B).
- Sương mù (fog-of-war) 3 lớp: `revealed`, `shrouded`, `unseen`; tầm nhìn vén sương mù `visionRadius = 2`.
- Semantic Zoom 2 chế độ: **Cận Cảnh** (`scale >= 0.72`) và **Toàn Cảnh** (`scale < 0.72`), có nút `[🗺️]` chuyển đổi và nút `[🎯]` về nhân vật.
- Thanh điều hướng 4 tab: `Nhiệm Vụ` | `Bản Đồ` | `Động Phủ` | `Nhân Vật`.
- Bắt buộc kiểm tra khoảng cách `hexDistance <= 1` ở tầng logic trước khi cho tương tác POI (NPC, thu thập, quái/Boss, trạm chế tác, bí cảnh ẩn).
- Bảo toàn 100% cơ chế `AP` (thu thập `1 AP`, bí cảnh ẩn `2–3 AP`, lựa chọn kỳ ngộ `0–3 AP`, bế quan `1–5 AP`, NPC/quest/đánh quái/chế tác `0 AP`), công thức chiến đấu, đột phá, `EncounterModal`, và bộ sprite `HeroPixelAvatar`.
- Migration an toàn cho save v1.2 cũ.

### Non-goals (Ngoài phạm vi)
- Không dùng GPS, vị trí thực tế hay bản đồ địa lý đời thực.
- Không online, đăng nhập, bạn bè, bang hội, giao dịch, bảng xếp hạng.
- Không làm hệ thống Party nhiều nhân vật (giữ duy nhất 1 nhân vật chính `HeroPixelAvatar`).
- Không mở rộng Vùng 2+ hoặc thay đổi công thức `CombatEngine` / `CultivationEngine` / `CraftingEngine` (`recipes.json` vẫn cấm `ap_cost`).

### Anti-goals (Tuyệt đối tránh)
- Không cho đi vòng hoặc vượt rào cốt truyện (nhân vật Lv 1 không được xuyên qua cổng `story_flags` sang khu vực sau).
- Không soft-lock người chơi nếu cạn `step_bank` (luôn cho phép thao tác tại chỗ với POI trong bán kính `hexDistance <= 1`, vào tab `Động Phủ` Bế quan, hoặc chờ đồng bộ bước chân mới / dùng `DebugStepSimulator` ở bản Debug).
- Không phá hỏng dữ liệu người chơi từ save v1.2.
- Không vi phạm **Lore Guardrails Vùng 1**: cấm tuyệt đối *Thiên Lô*, *Mệnh Tủy*, *Đại Kiếp Thu Hoạch*, *Trái Đất* trên cả 9 khu vực; cấm từ khóa tiên gia/chuyển sinh ở Khu 1–8.
- Không import `package:flutter/material.dart` (bắt buộc `package:material_ui/material_ui.dart`).
- Không hardcode text hay thông số gameplay trong `lib/presentation/` (mọi chuỗi UI đặt tại `lib/core/constants/game_messages.dart`); 0 `// TODO`, 0 `print(`.

---

## 3. Phương Án Kỹ Thuật Đã Đánh Giá & Lựa Chọn (Approaches)

| Phương án | Mô tả | Đánh đổi | Dung lượng ước tính | Kết luận |
| :--- | :--- | :--- | :--- | :--- |
| **Phương án 1: Custom Flutter Hex Canvas + Tileset Pixel sinh bằng script** | Dựng `CustomPainter` + `InteractiveViewer` thuần Flutter; toàn bộ toán lưới hex, A*, fog-of-war, Step Bank thuần Dart trong `lib/domain/`; bộ tileset PNG pixel art Thủy Mặc Cổ Phong sinh deterministic qua `tool/generate_world_tiles.dart`; dữ liệu bản đồ ở `assets/data/world_map.json`. | Không có sẵn hệ thống particle/shader của game engine chuyên dụng. Bù lại: không thêm dependency nặng, đồng bộ 100% bảng màu & pipeline với `tool/generate_hero_sprites.dart` (`FilterQuality.none`), kết nối sạch `Riverpod` + `material_ui`, test đơn vị & widget cực nhanh và ổn định. | Assets mới `< 2 MB`, tổng APK release ~`25–45 MB` (`<< 1 GB`). | **ĐÃ CHỌN** |
| **Phương án 2: Nhúng Flame Engine (`flame`)** | Dùng `FlameGame` cho màn bản đồ để có game loop, camera và hiệu ứng hạt sẵn có. | Thêm dependency lớn, phức tạp hóa lifecycle khi phối hợp với Health Connect, `Riverpod`, `material_ui` modal và dễ gây flaky test trong `flutter test`. | Lớn hơn phương án 1, tăng rủi ro bảo trì & test. | **LOẠI** |

---

## 4. Luật Chơi Mới: Kinh Tế Bước Chân (`Step Bank`) & Hành Lực (`AP`)

### 4.1. Nguồn bước chân duy nhất
- Android Health Connect (`health` + `permission_handler`, tối đa bù trừ `14 ngày` gần nhất) — cấm GPS.
- `DebugStepSimulator` (`+1.000` / `+5.000` bước, công tắc QA bỏ trần `12 AP/ngày`) — bắt buộc bọc chặt trong `kDebugMode`.

### 4.2. Ba luồng song song từ cùng `deltaSteps` trong `HealthStepCalculator.syncDailySteps`
Khi đồng bộ bước chân của một ngày lịch, phần bước mới tăng thêm `deltaSteps = max(0, safeSteps - syncedStepsToday)` nuôi đồng thời 3 luồng:
1. **Mốc Tu Vi hằng ngày (giữ nguyên):** Đạt `1.000` và `2.000` bước nhận `cultivation_exp` cố định (từ `stats_progression.json`), mỗi mốc nhận 1 lần/ngày.
2. **Hành Lực `AP` (giữ nguyên):** Quy đổi `1.000 bước = 1 AP`, bảo lưu bước lẻ `saved_remainder_steps`, trần `12 AP/ngày`, bình chứa tối đa `100 AP`. Dùng cho Thu thập (`1 AP`), Bí cảnh ẩn (`2–3 AP`), lựa chọn Kỳ ngộ (`0–3 AP`), Bế quan tu luyện (`1–5 AP`). Đối thoại NPC, nhận/trả nhiệm vụ, đánh quái/Boss và chế tác tại Y Quán/Tiệm Rèn vẫn tốn **`0 AP`**.
3. **Quỹ Bước Chân `step_bank` (MỚI):**
   - Công thức nạp: `step_bank = min(maxStepBank, step_bank + deltaSteps)`.
   - Bình chứa tối đa: **`maxStepBank = 8000`** bước.
   - **Bù trừ nhiều ngày & không giới hạn ngày** *(Quyết định đề xuất của Lead)*: Khi `syncDailySteps` duyệt tối đa 14 ngày lịch sử (`sortedKeys`), `deltaSteps` của **mỗi ngày** đều cộng vào `step_bank` (chỉ chặn trần bình `8.000`). `step_bank` **không** có trần ngày và **không** bị dừng khi đã chạm trần `12 AP/ngày` hay bình `100 AP` (công tắc QA `ignoreDailyApCap` chỉ ảnh hưởng tới `AP`).
   - Quỹ bước khởi đầu cho nhân vật mới (và khi migrate save v1.2 chưa có `step_bank`): **`initialStepBank = 500`** bước *(Quyết định đề xuất của Lead — đủ để người chơi mới bước thử 3–4 ô quanh Thanh Khê Thôn ngay cả trước lần đi bộ đầu tiên)*.

### 4.3. Chi phí di chuyển từng ô Hex (Cách 1B — Đã chốt)
- **Bước vào ô chưa vén sương mù** (`!revealed`): **`150 bước / ô`**. Ngay khi nhân vật đặt chân vào ô đó, hệ thống tự động vén sương mù (`revealed`) theo quy tắc tầm nhìn có chắn cửa ở mục 4.4 (`visionRadius = 2`).
- **Bước vào ô đã vén sương mù** (`revealed`): **`25 bước / ô`**.
- **Không dịch chuyển tức thời `0 AP`** *(Quyết định đề xuất của Lead — khớp Cách 1B)*: `travelToNode` (dịch chuyển miễn phí giữa các vùng đã mở trong v1.2) được gỡ khỏi luồng gameplay chính; mọi chuyến quay lại Hub hoặc về gặp NPC đều phải đi bộ từng ô dọc lưới hex với chi phí `25 bước/ô` (trên ô đã mở). Nếu muốn, người chơi vẫn có thể giữ hàm thuần ở engine cho migration/test nội bộ nhưng UI và luồng người chơi không cho phép dịch chuyển tắt.
- **Không cho phép bước vào** ô có `walkable == false` hoặc ô cổng (`gate_required_flags`) mà `player.storyFlags` chưa chứa đầy đủ cờ yêu cầu.

### 4.4. Quy tắc sương mù 3 lớp (Fog-of-War) & chắn tầm nhìn
- **Phạm vi vén sương mù (Vision Reveal — `visionRadius = 2`)** *(Quyết định đề xuất của Lead)*: Dùng duyệt **BFS giới hạn tối đa 2 bước** (`depth <= 2`) xuất phát từ ô nhân vật đứng. Mọi ô chạm tới (kể cả ô `mist_wall`, `mountain`, hay ô cổng `gate_required_flags` đang khóa) đều được mở sang `revealed` để người chơi nhìn thấy rào cản, nhưng **không duyệt xuyên qua** `terrain == "mist_wall"` hoặc ô cổng có `gate_required_flags` chưa thỏa mãn (đảm bảo không lộ địa hình hay POI phía sau cổng khóa hoặc sau bức tường sương trắng bắc Thanh Khê Thôn).
- **`revealed`:** Ô nằm trong `player.revealedTiles`. Hiển thị đầy đủ địa hình, prop, POI và cho phép làm đích di chuyển.
- **`shrouded`:** Ô chưa nằm trong `revealedTiles`, nhưng có ít nhất 1 ô láng giềng `hexDistance == 1` thuộc `revealedTiles` mà không bị chắn bởi `mist_wall` hay cổng đang khóa (tức viền sương mù ngay sát vùng đã sáng, nhìn thấy thấp thoáng địa hình như ảnh mẫu). Cho phép chọn làm đích di chuyển nếu `walkable` và không bị cổng khóa.
- **`unseen`:** Toàn bộ các ô còn lại. Che phủ tối hoàn toàn, **không** cho chọn làm đích di chuyển và **không** cho A* đi xuyên qua.

### 4.5. Tìm đường A*, tính chi phí mô phỏng & luồng chạm di chuyển
- Thuật toán A* thuần Dart tìm đường ngắn nhất đi qua tập ô `walkable` ∈ (`revealed` ∪ `shrouded`) và không bị `gate_required_flags` chặn.
- **Tính chi phí đa bước (Multi-step Path Cost Simulation):** Sau khi có đường đi `[h_1, h_2, ..., h_k]` (không tính ô đứng hiện tại `h_0`), duyệt tuần tự từ `h_1` tới `h_k` trên một bản sao `simulatedRevealed = Set.from(player.revealedTiles)`:
  - Nếu `h_i` ∈ `simulatedRevealed`: cộng `25` bước.
  - Nếu `h_i` ∉ `simulatedRevealed`: cộng `150` bước, rồi thêm mọi ô thuộc kết quả **BFS tầm nhìn `visionRadius = 2`** (mục 4.4, dừng tại `mist_wall` và cổng khóa) xuất phát từ `h_i` vào `simulatedRevealed`.
  - Nhờ đó, tổng chi phí preview luôn **trùng khớp 100%** với chi phí thực tế khi bước từng ô.
- **Trạng thái tương tác trên bản đồ:**
  - **Chạm ô trống hợp lệ (lần 1):** Highlight đường preview chấm vàng đồng + hiện thanh xác nhận gọn (`Đi tới · X bước`, chuyển màu chu sa `#C84B31` và vô hiệu hóa nút xác nhận nếu `stepBank < X`).
  - **Chạm lại đúng ô đang chọn (lần 2) hoặc bấm nút `"Đi tới (-X bước)"`:** Kiểm tra lại điều kiện tại engine, trừ `stepBank`, chạy animation nhân vật bước từng ô dọc path (`160–220ms/ô`), cập nhật `playerHexQ/R`, `revealedTiles`, `currentNodeId`, `nodeStates` và **auto-save** ngay lập tức.
  - **Chạm ô có POI:**
    - Nếu `hexDistance(playerHex, poiHex) <= 1`: mở ngay modal tương tác của POI đó (`0 bước`).
    - Nếu `hexDistance(playerHex, poiHex) > 1`: tìm ô đi được gần nhất kề POI (`hexDistance(candidate, poiHex) <= 1`) có tổng chi phí đường đi nhỏ nhất; hiện preview đường + nút xác nhận. Khi nhân vật hoàn tất di chuyển tới ô đó, tự động mở modal tương tác của POI.
- **Đồng bộ `currentNodeId` và `nodeStates`:** Khi nhân vật bước chân vào ô có `zone_id` mới, tự động cập nhật `currentNodeId = tile.zoneId` và đổi `nodeStates[zoneId]` từ `locked` → `unlocked` (nếu đã hạ Boss cốt truyện của khu đó, logic hiện hữu vẫn chuyển sang `cleared`).

---

## 5. Bản Đồ Lục Giác Vùng 1 (`assets/data/world_map.json`) & Phân Vùng 9 Khu Vực

### 5.1. Hệ tọa độ & quy mô
- **Hệ tọa độ:** Pointy-top Axial `(q, r)`, khóa lưu trữ dạng chuỗi `"q,r"`.
- **Quy mô dự kiến:** Lưới khoảng **`34 × 30`**, gồm **`300–360` ô đi được** cùng các vành đai tự nhiên (`water`, `mountain`, `mist_wall`) bao quanh. Rìa bắc `Thanh Khê Thôn` có **vách sương trắng (`mist_wall`)** để giữ đúng cài cắm ẩn ý của Lore Vùng 1.

### 5.2. Danh sách 9 khu vực (`zones`) ánh xạ 1-1 với `nodes.json`

| `zone_id` (khớp `node_id`) | Tên hiển thị | Loại | Trạm chế tác | Cờ mở cổng vào khu |
| :--- | :--- | :--- | :--- | :--- |
| `node_01_thanh_khe_thon` | Thanh Khê Thôn | **Hub** (`is_hub: true`) | `y_quan` (T2) | *(mở sẵn từ đầu)* |
| `node_02_bo_suoi_thanh_khe` | Bờ Suối Thanh Khê | Hoang dã | — | `flag_met_village_hunter` |
| `node_03_rung_sau_ngoai_vi` | Rừng Sâu Ngoại Vi | Hoang dã | — | `flag_quest_main_02_done` |
| `node_04_hac_thach_tran` | Hắc Thạch Trấn | **Hub** (`is_hub: true`) | `y_quan`, `tiem_ren` (T4) | `flag_quest_main_03_done` |
| `node_05_trai_son_tac` | Trại Sơn Tặc Thanh Phong | Hoang dã | — | `flag_quest_main_04_done` |
| `node_06_lac_nhat_vo_phu` | Lạc Nhật Võ Phủ | **Hub** (`is_hub: true`) | `y_quan`, `tiem_ren` (T6) | `flag_quest_main_05_done` |
| `node_07_hoang_do_thien_khai` | Hoàng Đô Thiên Khải | **Hub** (`is_hub: true`) | `y_quan`, `tiem_ren` (T8) | `flag_quest_main_06_done` |
| `node_08_hoang_lang_cam_dia` | Hoàng Lăng Cấm Địa | Hoang dã | — | `flag_quest_main_07_done` |
| `node_09_hoang_that_mat_that` | Hoàng Thất Mật Thất | Hoang dã | — | `flag_quest_main_08_done` |

### 5.3. Cổng chặn cốt truyện (`story_gates`) & quan hệ với `unlock_ap_cost`
- Giữa khu `N` và khu `N+1`, mọi lối đi qua biên giới đều đi qua 1–2 ô cổng/cầu/đèo khai báo `gate_required_flags` khớp với `nodes.json -> required_flags`.
- Khi chưa đủ cờ, A* coi ô cổng là vật cản; chạm vào hiện thông báo lý do cốt truyện (chưa hoàn thành nhiệm vụ/hội thoại cần thiết).
- **Thay đổi luật cũ:** Khi đã đủ cờ cốt truyện, cổng tự mở thông để người chơi bước qua bằng `step_bank`, **không thu thêm `unlock_ap_cost` bằng AP nữa** (vì người chơi đã tốn Bước Chân để vén sương mù từng ô). Trường `unlock_ap_cost` trong `nodes.json` được giữ nguyên giá trị để tương thích ngược schema cũ và đánh dấu `deprecated` trong `SRS.md` v2.0.

### 5.4. Schema JSON cho `assets/data/world_map.json`
```json
{
  "map_id": "region_01_bien_hoang",
  "region_name": "Biên Hoang Chi Địa",
  "vision_radius": 2,
  "zones": [
    {
      "zone_id": "node_01_thanh_khe_thon",
      "name": "Thanh Khê Thôn",
      "is_hub": true,
      "label_q": 0,
      "label_r": 0,
      "spawn_q": 0,
      "spawn_r": 1,
      "required_flags": []
    }
  ],
  "tiles": [
    {
      "q": 0,
      "r": 1,
      "zone_id": "node_01_thanh_khe_thon",
      "terrain": "path",
      "walkable": true,
      "prop": null,
      "gate_required_flags": []
    }
  ],
  "pois": [
    {
      "poi_id": "poi_npc_truong_thon",
      "type": "npc",
      "target_id": "npc_truong_thon_thanh_khe",
      "zone_id": "node_01_thanh_khe_thon",
      "q": -1,
      "r": 0
    }
  ]
}
```
- Tập giá trị `terrain`: `grass`, `path`, `water`, `bridge`, `forest`, `bamboo`, `mountain`, `stone`, `village_ground`, `town_ground`, `palace_floor`, `tomb_floor`, `mist_wall`.
- Tập giá trị `poi.type`: `npc`, `gather`, `enemy`, `station`, `hidden_site`.
- Trường `prop` (tùy chọn, thuần trang trí): `pine_tree`, `bamboo_clump`, `house_thatch`, `house_tile`, `lantern`, `rock`, `gate_wood`, `gate_stone`, `well`, `tomb_pillar`, `bridge_rail`, hoặc `null`.

### 5.5. Ràng buộc kiểm tra toàn vẹn (`test/data_integrity_test.dart`)
- Đủ 9 `zones` khớp 1-1 với `region1NodeIds` trong `nodes.json`.
- Mọi `npc_id` trong `npcs.json`, mọi `gather_activities[].activity_id` trong `nodes.json`, mọi `enemy_id` trong `nodes.json`, mọi trạm `available_stations` ở 4 Hub (`y_quan`, `tiem_ren`), và mọi `secret_events` có `trigger_mode == "hidden_site"` đều phải có **đúng 1 POI** trong `world_map.json` và đúng `zone_id`.
- Các `secret_events` dạng `encounter` **không** đặt POI trên map (vẫn kích hoạt ngẫu nhiên qua `EncounterModal` sau `gather`/`combat`).
- Tất cả `spawn` và ít nhất 1 ô đi được liền kề (`hexDistance <= 1`) của mọi POI đều phải liên thông từ `spawn` của `node_01_thanh_khe_thon` khi mở đủ `story_flags`.

---

## 6. Giao Diện Bản Đồ (`WorldMapScreen`) & Semantic Zoom 2 Tầng

### 6.1. Ngưỡng chuyển chế độ
- **Cận Cảnh (Detail Mode):** `scale >= 0.72` (mặc định khi vào màn `1.0x`).
- **Toàn Cảnh (Overview Mode):** `scale < 0.72` (nút `[🗺️]` chuyển nhanh mượt giữa `1.0x` ↔ `0.42x`).

### 6.2. Chế độ Cận Cảnh (Detail Mode)
- Vẽ bằng `CustomPainter` với sprite pixel `FilterQuality.none`, bảng màu **Thủy Mặc Cổ Phong** (`#121417`, `#1E1C1A`, `#8C734B`, `#3AAFA9`, `#C84B31`, `#EAE0D5`) và kiến trúc võ lâm phương Đông (ngói âm dương, đèn lồng, cầu gỗ, bụi trúc, bia đá cổ).
- **3 lớp sương mù:** `revealed` (sáng rõ), `shrouded` (phủ lớp màn mực tối mờ, vẫn thấy đường nét địa hình/đường mòn), `unseen` (tối đen `#121417`).
- **Nhân vật chính:** `HeroPixelAvatar` (`32×48`, đứng yên thở nhẹ 4 nhịp; đổi lớp giáp/vũ khí đúng theo trang bị đang mặc) di chuyển dọc từng ô path bằng tween mượt.
- **Bubble icon POI nổi trên ô (chỉ hiện ở ô `revealed`, riêng `hidden_site` còn phải thỏa điều kiện `visibleHiddenEvents`):**
  - `npc`: Chỉ hiện nếu `QuestEngine.isNpcVisible(...) == true`. Icon trạng thái ưu tiên: **`?` vàng** (có nhiệm vụ sẵn sàng trả tại NPC này) → **`!` vàng** (có nhiệm vụ mới đủ điều kiện nhận tại NPC này) → **`...`** (còn hội thoại mới set flag) → icon chat xám nhẹ.
  - `gather`: Biểu tượng hái thuốc / khai khoáng / câu cá (chi phí `1 AP` khi mở modal).
  - `enemy`: Biểu tượng kiếm/dã thú (Boss có viền chu sa `#C84B31`; chiến đấu `0 AP`).
  - `station`: Hồ lô (`y_quan`) / đe búa (`tiem_ren`), chế tác `0 AP`.
  - `hidden_site`: Tinh ấn cổ (`2–3 AP`).

### 6.3. Chế độ Toàn Cảnh (Overview Mode)
- Tô màu phẳng theo nhóm địa hình cho từng ô `revealed` / `shrouded` / `unseen` (giống độ tương phản tối giản của ảnh mẫu 2).
- Vẽ **đường biên giới vàng đồng (`#C2A36B`)** dọc các cạnh hex giữa hai ô khác `zone_id`.
- Vẽ nhãn tên cho các khu vực có ít nhất 1 ô `revealed` (hoặc khu đã có ô kề được hé mở):
  - **4 Hub (`is_hub: true`):** Nhãn chữ sáng (`#EAE0D5`) kèm gạch ngang + hình thoi `──◆──` màu vàng đồng.
  - **5 Vùng hoang dã:** Nhãn chữ **IN HOA giãn chữ** màu vàng đồng nhạt (`#C2A36B`).
- Hiển thị chấm tròn sáng đánh dấu vị trí nhân vật và vòng ghim nhấp nháy khi người chơi bấm **"Định vị trên Bản Đồ"** từ tab `Nhiệm Vụ`.
- Chạm vào một khu vực đã có ô `revealed` ở Toàn Cảnh → zoom mượt về Cận Cảnh tại tâm khu vực đó.

### 6.4. HUD Nổi (An toàn màn `360×800` và `800×360`)
```text
[Trên trái]   Thanh Khê Thôn · Lv 1          [Nút nhỏ phía trên thẻ Steps]
              (1 dòng mục tiêu quest chính)           [🎯]  [🗺️]

[Đáy trái]                              [Đáy phải]
┌──────────────────────┐                ┌──────────────────────────┐
│ [Avatar]  HP  20/20  │                │ Bước     500 / 8.000     │
│ (chân     EXP  0/120 │                │ Hành Lực   0 / 100       │
│  dung)    Bạc   0    │                │   [Đồng Bộ]  [+1k QA*]   │
└──────────────────────┘                └──────────────────────────┘
(* chỉ hiển thị trong kDebugMode)
```
- Bố cục dùng `LayoutBuilder` / kích thước thích ứng để không tràn ở màn dọc `360×800` lẫn màn ngang `800×360`.

### 6.5. Modal Tương Tác POI (Tái sử dụng component có sẵn)
- Chạm POI (khi ở `hexDistance <= 1`) mở Bottom Sheet tương ứng thay cho `NodeActionScreen` cũ:
  - `npc`: Hội thoại phân nhánh + danh sách **Nhận / Trả nhiệm vụ của đúng NPC đó** (tái sử dụng logic từ `npc_quest_tab.dart`, `0 AP`).
  - `gather`: Nút thực hiện thu thập (`1 AP`) + kết quả rơi đồ + tự động kiểm tra `EncounterModal` nếu kích hoạt Kỳ ngộ.
  - `enemy`: Thông tin quái/Boss + nút **Chiến đấu (`0 AP`)** mở `CombatModal` + kiểm tra `EncounterModal` khi thắng.
  - `station`: Mở giao diện chế tác lọc đúng `station` (`y_quan` hoặc `tiem_ren`) và `required_tier <= node.maxCraftTier` (`0 AP`, tái sử dụng logic từ `crafting_tab.dart`).
  - `hidden_site`: Mở bí cảnh ẩn (`2–3 AP`, tái sử dụng logic từ `secret_events_tab.dart`).
- Màn `NodeActionScreen` cũ được gỡ khỏi thanh điều hướng chính; các widget tab con được tái cấu trúc thành sheet POI gọn nhẹ.

---

## 7. Tab `Nhiệm Vụ` Độc Lập (`QuestsScreen`) & Thanh Điều Hướng

### 7.1. Thanh điều hướng 4 tab (`MainNavigationShell`)
1. **`Nhiệm Vụ`** (`QuestsScreen`, icon sổ/la bàn, **chấm đỏ `!`** khi có ít nhất 1 nhiệm vụ `canCompleteQuest == true` hoặc có nhiệm vụ chính mới `canAcceptQuest == true`).
2. **`Bản Đồ`** (`WorldMapScreen`, **tab mặc định `initialIndex = 1`**).
3. **`Động Phủ`** (`HomeDashboardScreen`, giữ nguyên Bế quan tu luyện `1–5 AP`, mốc `1k/2k` bước, lịch sử 14 ngày, `DebugStepSimulator` trong `kDebugMode`, bổ sung dòng hiển thị `step_bank / 8.000`).
4. **`Nhân Vật`** (`CharacterInventoryScreen`, giữ nguyên sân khấu pixel `32×48`, 3 ô trang bị, Thực Chiến và 3 mục `Túi Đồ | Chỉ Số | Đột Phá`).

### 7.2. Cấu trúc `QuestsScreen`
- **3 bộ lọc:**
  - `Đang làm`: Đưa nhóm **Sẵn sàng trả** lên đầu kèm nhãn `"Quay lại gặp [Tên NPC] tại [Tên Khu]"`; bên dưới là danh sách tiến độ từng mục tiêu (`gather`, `kill`, `talk`, `reach_lv`).
  - `Có thể nhận`: Liệt kê mọi nhiệm vụ thỏa `canAcceptQuest == true`, hiển thị rõ **NPC giao** và **Khu vực**.
  - `Đã xong`: Danh sách nhiệm vụ đã hoàn thành.
- **Không cho Nhận/Trả từ xa:** Tab `Nhiệm Vụ` **tuyệt đối không có nút Nhận hay Trả thưởng**. Thay vào đó, mỗi thẻ nhiệm vụ có nút **"Định vị trên Bản Đồ"** với quy tắc fallback *(Quyết định đề xuất của Lead)*:
  1. Chuyển sang tab `Bản Đồ`.
  2. Xác định ô mục tiêu: với `Có thể nhận` hoặc `Sẵn sàng trả` → ô NPC giao nhiệm vụ; với mục tiêu `kill`/`gather` đang làm → ô quái/bãi thu thập liên quan (ưu tiên ô thuộc `revealed`/`shrouded`).
  3. Nếu ô mục tiêu đang ở trạng thái **`revealed` hoặc `shrouded`**: chuyển/giữ **Cận Cảnh**, lia camera tới đúng ô đó và bật vòng ghim nhấp nháy.
  4. Nếu ô mục tiêu đang nằm trong vùng **`unseen`** (ví dụ NPC giao `quest_main_03..09` ở khu kế tiếp chưa khám phá): **không** lộ tọa độ POI dưới sương mù; thay vào đó chuyển sang **Toàn Cảnh** (nếu khu đích chưa có ô sáng) hoặc lia tới **ô cổng `gate_required_flags` dẫn vào khu đó** và bật vòng ghim nhấp nháy ở cổng/khu vực.

### 7.3. Ràng buộc khoảng cách ở tầng logic
- Bổ sung kiểm tra `hexDistance(playerHex, poiHex) <= 1` ở tầng điều phối (`ExplorationEngine` / `GameSessionController`) cho các hành động tương tác trên bản đồ: `talkToNpc`, `acceptQuest`, `completeQuest`, `gather`, `startCombat`, `craft`, `triggerSecretEvent`.
- Riêng `QuestEngine` giữ thuần túy xử lý điều kiện & chuyển đổi state quest để bảo toàn khả năng unit test độc lập.

---

## 8. Save Schema (`PlayerState`) & Migration Từ v1.2

### 8.1. Các trường mới thêm vào `PlayerState`
- `stepBank` (`step_bank`: `int`) — mặc định `500` (`HealthStepCalculator.initialStepBank`).
- `playerHexQ` (`player_hex_q`: `int`) — tọa độ `q` hiện tại.
- `playerHexR` (`player_hex_r`: `int`) — tọa độ `r` hiện tại.
- `revealedTiles` (`revealed_tiles`: `List<String>`) — danh sách key `"q,r"` đã vén sương mù.

### 8.2. Migration tự động khi nạp save v1.2 cũ
- Nếu JSON lưu trữ thiếu các trường mới:
  - `stepBank = 500`.
  - Tìm `zone` tương ứng `player.currentNodeId` trong `world_map.json`; gán `(playerHexQ, playerHexR) = (zone.spawnQ, zone.spawnR)`.
  - Với mọi `nodeId` trong `player.nodeStates` có trạng thái `unlocked` hoặc `cleared`, tự động thêm **toàn bộ các ô thuộc `zone` đó** vào `revealedTiles` *(Quyết định đề xuất của Lead — tránh tạo các đảo sáng rời rạc bị `unseen` cắt ngang khiến A\* không đi về được các Hub cũ và buộc người chơi cũ trả lại `150 bước/ô` cho vùng đã hoàn thành)*.
- Sau migration, lần auto-save tiếp theo sẽ ghi schema mới xuống `Hive`.

---

## 9. Phân Quyền Multi-Agent, Lộ Trình Phase & Phần Để Ngỏ Cho Builder

### 9.1. Cập nhật tài liệu chuẩn trước khi viết code
Trước khi bắt đầu triển khai Phase B–D, Lead cập nhật đồng bộ:
- `AGENTS.md`: thêm quy định `Step Bank`, di chuyển hex, khoảng cách NPC `<= 1`, bỏ `unlock_ap_cost` khỏi luồng mở vùng mới.
- `SRS.md` (lên **v2.0**): bổ sung `FR-01.5 (Step Bank)`, cập nhật `FR-02 (Hex Map & Semantic Zoom)`, `FR-06 (Tab Nhiệm Vụ độc lập & trả tại NPC)`, thêm schema `world_map.json` và mở rộng `PlayerState`.
- `PLAN.md`: bổ sung checklist MVP Phase 2.
- `.agents/*.md`: cập nhật quyền sở hữu file `world_map.json` và `tool/generate_world_tiles.dart`.

### 9.2. Lộ trình chia Phase đề xuất
- **Phase A — Tài liệu & Dữ liệu bản đồ (`world_map.json`):** Cập nhật `AGENTS.md`, `SRS.md` v2.0, `PLAN.md`, `.agents/`; thiết kế & xuất `assets/data/world_map.json` cho toàn bộ 9 khu vực + viết test liên thông & toàn vẹn POI.
- **Phase B — Domain Models & Pure Dart Engines (TDD):**
  - Models: `WorldMapDefinition`, `HexCoord`, `HexTile`, `MapPoi`, `MapZone`, mở rộng `PlayerState` + migration.
  - Engines: `HexGridUtils` (distance, neighbors, restricted BFS vision reveal dừng tại `mist_wall`/cổng khóa), `HexPathfinder` (A* + multi-step cost simulation), `HealthStepCalculator` (luồng `step_bank`), `ExplorationEngine` (move, fog reveal, POI proximity), cập nhật `GameSessionController` & `test/domain/`.
- **Phase C — Assets Tileset Pixel (`tool/generate_world_tiles.dart`) + Visual QA:**
  - Sinh tileset lục giác Thủy Mặc Cổ Phong (`assets/images/world/`), prop công trình phương Đông, icon POI (`24×24`), giữ tổng dung lượng `< 2 MB`.
  - Xuất contact sheet `--preview` để duyệt thẩm mỹ trước khi lắp vào UI.
- **Phase D — UI `WorldMapScreen`, `QuestsScreen`, `MainNavigationShell` & Widget Tests:**
  - Hoàn thiện `WorldMapScreen` (Cận Cảnh, Toàn Cảnh, path preview, tween animation, HUD nổi, sheet POI).
  - Hoàn thiện `QuestsScreen` (3 bộ lọc, định vị bản đồ, không cho trả từ xa) + chấm đỏ `!` ở bottom nav.
  - Cập nhật `HomeDashboardScreen` hiện thêm `Step Bank` + test an toàn màn `360×800` & `800×360`.
- **Phase E — Kiểm duyệt cuối:** Chạy `.\scripts\verify.ps1` (xanh 100%, 0 lỗi analyze, 0 `// TODO`, 0 `print(`) + chạy **Tab Reviewer** ngữ cảnh sạch trên toàn bộ `git diff`.

### 9.3. Phần để ngỏ cho Builder (Builder Discretion)
- Cách sắp đặt mỹ thuật chi tiết các prop trang trí (`pine_tree`, `house_tile`, `lantern`, `bamboo_clump`) trên từng khu vực miễn không che khuất đường đi hoặc POI.
- Thời lượng tween bước đi từng ô (`160–220ms/ô`) và curve chuyển mượt giữa Cận Cảnh ↔ Toàn Cảnh.
- Kích thước pixel cụ thể từng hex tile (đề xuất `48×42` hoặc `64×56` PNG nền trong suốt, hiển thị `FilterQuality.none`) và cách đóng gói sprite atlas hay từng file PNG lẻ (miễn tổng dung lượng bộ assets `< 2 MB`).
- Tổ chức cấu trúc thư mục con trong `lib/presentation/widgets/world_map/` và `lib/presentation/widgets/quests/`.
