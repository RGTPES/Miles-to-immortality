# SRS — Software Requirements Specification (MVP Phase 2 - v2.0)
**Tên dự án:** Miles to Immortality (Walking RPG Tu Tiên Offline)  
**Phạm vi phiên bản:** MVP 2.0 — Bản đồ lục giác 2D pixel toàn Vùng 1 (Biên Hoang Chi Địa) & Tab Nhiệm Vụ độc lập  
**Nền tảng mục tiêu:** Android Mobile (`minSdk = 26`, `targetSdk = 34+`), phát triển bằng Flutter / Dart.

---

## 1. Mục tiêu & Ràng buộc Hệ thống
- **Mô hình vận hành:** Game nhập vai cốt truyện chạy thuần Offline, không yêu cầu tài khoản, không kết nối máy chủ, không dùng bản đồ GPS thực tế.
- **Nguồn dữ liệu đầu vào:** Đọc tổng số bước chân hằng ngày từ **Android Health Connect** (`ACTIVITY_RECOGNITION` và `android.permission.health.READ_STEPS`).
- **Kiến trúc tách biệt dữ liệu:** Toàn bộ thông số chỉ số, vật phẩm, công thức, quái vật và kịch bản phải nạp từ các tệp JSON tĩnh trong `assets/data/`, không viết cứng (hardcode) trong mã nguồn giao diện.

---

## 2. Yêu cầu Chức năng (Functional Requirements)

### FR-01: Đồng bộ Bước chân & Kinh tế Hành Lực (`HealthStepService`)
- **FR-01.1 (Mốc Tu Vi hằng ngày):** Mỗi ngày lịch (00:00 – 23:59), khi người chơi đạt mốc **1.000 bước** và **2.000 bước**, hệ thống mở khóa phần thưởng `cultivation_exp` cố định (đọc từ `stats_progression.json`). Mỗi mốc chỉ nhận một lần mỗi ngày (`claimed_daily_milestones`).
- **FR-01.2 (Quy đổi Hành Lực - AP):** Quy đổi theo tỷ lệ `1.000 bước = 1 AP`.
  - Số bước dư (`steps % 1000`) được bảo lưu vào `saved_remainder_steps` để cộng dồn sang ngày tiếp theo.
  - Giới hạn nhận tối đa **12 AP / ngày** (tương đương 12.000 bước/ngày) và tổng bình chứa tối đa **100 AP** (`max_action_points = 100`).
- **FR-01.3 (Bù trừ Offline qua nhiều ngày):** Khi người chơi mở ứng dụng sau nhiều ngày vắng mặt, hệ thống tự động truy vấn lịch sử bước chân tối đa 14 ngày gần nhất từ Health Connect để tính bù phần thưởng mốc 1k/2k của các ngày chưa nhận và tích lũy AP còn trống trong bình chứa.
- **FR-01.4 (Tự động phát hiện sang ngày lịch mới):** Ứng dụng tự động phát hiện khi bước sang ngày lịch mới (khi khởi động, quay lại từ nền `AppLifecycleState.resumed`, quay về tab **Động Phủ**, hoặc qua `00:00`) để âm thầm đồng bộ Health Connect và tự động đặt lại phần hiển thị trong ngày (`0 bước`, `0 / 12 AP/ngày`, mốc `1k/2k` về chưa đạt) mà **không** ghi đè `last_synced_date` khi Offline, nhằm bảo toàn nguyên vẹn lịch sử bù trừ 14 ngày khi có Health Connect trở lại.
- **FR-01.5 (Quỹ Bước Chân di chuyển — `step_bank`):** Chạy song song cùng `AP` và mốc `1k/2k` từ cùng `deltaSteps`: mỗi ngày lịch sử xử lý trong tối đa 14 ngày bù trừ cộng trực tiếp `deltaSteps` vào `step_bank` (chỉ giới hạn bình chứa `max_step_bank = 8000`, **không** có trần ngày và **không** phụ thuộc trần `12 AP/ngày` hay `100 AP`). Nhân vật mới và save v1.2 migrate khởi đầu với `initial_step_bank = 500`.

### FR-02: Bản Đồ Lục Giác 2D Pixel & Semantic Zoom (`ExplorationEngine` / `WorldMapScreen`)
- **FR-02.1 (Bản đồ hex liền mạch & 9 khu vực):** Nạp từ `assets/data/world_map.json` theo hệ tọa độ Pointy-Top Axial `(q, r)` (`38×30` thoáng đãng, cầu/cổng rộng 2 ô) chia thành 9 `zones` khớp 1-1 với `nodes.json` (4 Hub: `node_01`, `04`, `06`, `07`; 5 vùng hoang dã/chiến địa). Mỗi `zone` khai báo `rest_cost` và `rest_name` cho **1 Nhà Nghỉ / Khách Điếm (`rest`)**. Mọi NPC, hoạt động thu thập, **mỗi quái thường & Boss (`enemy`, đúng 1-1 theo `enemy_ids`, không còn bãi săn ngẫu nhiên `hunt_pool`)**, trạm chế tác (`y_quan`, `tiem_ren`), **Nhà Nghỉ (`rest`)** và `hidden_site` đều có đúng 1 POI trên bản đồ. Địa hình đặt điểm thu thập khớp thực tế: `gather_fish_*` nằm trên ô `water` (`walkable: false`, bắt buộc giáp ít nhất 1 ô đất `walkable` cùng khu), `gather_herbs_*` & `gather_wood_*` nằm trên đất/cỏ/rừng tự nhiên (`grass`, `village_ground`, `forest`, `bamboo`), `gather_ore_*` nằm trên đá (`stone`, `town_ground`, `tomb_floor`, `path`).
- **FR-02.2 (Di chuyển đa ô tự do bằng Bước Chân, A* & Cổng cốt truyện):**
  - Bước vào **ô chưa vén sương mù** tốn **`150 bước/ô`** và tự vén sương mù theo **BFS giới hạn `depth <= 2`** (`vision_radius = 2`, hiển thị ô rào chắn nhưng **không duyệt xuyên qua** `mist_wall` hay cổng `gate_required_flags` đang khóa).
  - Bước vào **ô đã vén sương mù** tốn **`25 bước/ô`**. Không còn dịch chuyển tức thời `0 AP` trong luồng chơi chính.
  - Ranh giới giữa khu `N` và `N+1` khóa bằng ô cổng `gate_required_flags` khớp `nodes.json -> required_flags`. Khi đủ cờ, cổng tự thông đường đi qua bằng Bước Chân (**không** thu thêm `unlock_ap_cost`; trường này trong `nodes.json` được đánh dấu `deprecated`).
  - Tìm đường A* cho phép đi đa ô tới **mọi ô `walkable` không bị cổng khóa chặn** (kể cả ô chưa vén sương mù để bản đồ không bị tù); chi phí preview được mô phỏng tuần tự từng bước kèm vén sương mù `150`/`25`.
- **FR-02.3 (Sương mù mở 3 lớp, Thẻ Thông Tin Ô & Semantic Zoom 2 tầng):**
  - 3 trạng thái ô: `revealed` (sáng rõ, hiện POI), `shrouded` (viền tối mờ nhẹ), `unseen` (vẫn hiện dáng địa hình & đường mòn phủ màn sương tối sâu giống ảnh tham chiếu, ẩn POI cho tới khi vén sương).
  - **Thẻ xem trước ô (`TileInspectCard`):** Chạm bất kỳ ô nào (xa hay gần, ô trống, địa hình chặn, cổng khóa hay POI) đều hiển thị thông tin cơ bản của ô (tên địa hình + khu vực, trạng thái NPC/nhiệm vụ, bậc & số công thức chế được tại trạm, tài nguyên thu thập kèm số lượt còn lại & cấp kỹ năng, hoặc ảnh pixel & chỉ số chính xác của quái/Boss tại ô đó) kèm nút **`Đi tới (-X bước)`**.
  - **Cận Cảnh (`scale >= 0.72`):** Tileset lục giác 2.5D liền khít `64×88` (vách đất phân tầng, mặt đá lát rãnh nhẹ) khớp chính xác `HexLayout.hexRadius = 36.0` (`FilterQuality.none`), lòng sông hạ thấp có bọt sóng ven bờ & gợn lấp lánh nhẹ theo `Timer.periodic`, đường đất uốn lượn sạch tam giác nối liền giữa các ô `path`/`bridge`, **quầng ánh đèn lồng ấm** quanh công trình Hub, vignette tối nhẹ viền màn hình, sương mù xanh lam hoàng hôn có viền sáng vàng đồng 2 lớp quanh vùng đã mở, **mô hình nhân vật toàn thân di chuyển (`HeroMapWalker`)** có hoạt ảnh 4 khung bước đi + lật hướng trái/phải + bóng đổ tách rời độ nhún trên vòng định vị ngọc/vàng đồng, HUD nổi **Hybrid B+C** (pill khu vực gọn trên trái + nút la bàn tròn bám mép phải + dock tài nguyên 1 hàng gộp dưới đáy bọc `CarvedBronzeFrame` với chân dung `hero_portrait.png` tròn), và `TileInspectCard` gắn ấn triện chi phí/phần thưởng. Các ô POI & tài nguyên chủ lực sử dụng **bộ sprite pixel Hybrid** chuẩn hóa trong suốt đúng kích thước `WorldTileAtlas` (giữ nguyên hiển thị `FilterQuality.none`, dự phòng fallback khi thiếu asset). Màn **Nhân Vật** sử dụng khung gỗ đồng chạm góc `CarvedBronzeFrame` và sân khấu đình viện núi trăng Thủy Mặc Cổ Phong (`stage_backdrop.png` `240×320`).
  - **Toàn Cảnh (`scale < 0.72`):** Bản đồ phẳng tối giản, **đường biên giới vàng đồng (`#C2A36B`)** giữa các khu vực kèm nét đứt nối các Hub, nhãn tên 4 Hub kiểu `──◆──` và 5 vùng hoang dã in hoa giãn chữ. Nút la bàn chuyển đổi mượt giữa 2 mức zoom.
- **FR-02.4 (Kỳ ngộ đột hiện & Bí cảnh ẩn):** `secret_events` giữ 2 chế độ (`trigger_mode`):
  - `encounter` (**Kỳ ngộ đột hiện**): Không đặt POI trên bản đồ; kích hoạt ngẫu nhiên sau `gather`/`combat` theo `trigger_chance` và `pity_limit`, mở hộp thoại *"Cơ Duyên Đột Hiện!"* (`ap_cost: 0` ở cấp sự kiện, `choice.ap_cost` trong `0..3`, ít nhất 1 lựa chọn `0 AP`).
  - `hidden_site` (**Bí cảnh ẩn**): Đặt làm POI trên bản đồ, ẩn hoàn toàn khỏi giao diện cho tới khi đạt điều kiện (`required_lv`, `required_flags`) hoặc đã hoàn thành, tiêu hao `2 - 3 AP`.

### FR-03: Phát triển Nhân vật & Đột phá (`CultivationEngine`)
- **FR-03.1 (Thuộc tính gốc & Chỉ số thực chiến):**
  - Thuộc tính gốc: `str`, `dex`, `con`, `spi` (`spi` khóa ở mức `0` từ `Lv 1` đến `Lv 8`, mở lên `5` tại `Lv 9`).
  - Công thức quy đổi số nguyên:
    - `max_hp = 10 + (con * 5)`
    - `atk = str + weapon_atk`
    - `def = (con ~/ 2) + armor_def`
    - `spd = dex + equip_spd`
- **FR-03.2 (Phân phối điểm tiềm năng & Bế quan):**
  - Khi lên cấp hoặc sử dụng thuốc rèn thân đặc biệt, người chơi nhận điểm tiềm năng tự do (`stat_points`) để chủ động cộng vào `str`, `dex` hoặc `con`.
  - Tại màn hình Động Phủ, người chơi có thể chọn **Bế quan tu luyện** tiêu hao `1 - 5 AP` để nhận trực tiếp `cultivation_exp` theo hệ số trong `stats_progression.json`.
- **FR-03.3 (Cơ chế đột phá):** Đi từ `Lv 1 (Phàm Nhân)` qua 7 tiểu cảnh giới *Phàm Thể* đến `Lv 8 (Đại Tông Sư)` và kết thúc vùng ở `Lv 9 (Khai Linh Tầng 1)`. Đột phá thành công ngay khi đủ `required_exp` và `required_items` (không có tỷ lệ thất bại hay Thiên Kiếp).

### FR-04: Chiến đấu Theo lượt (`CombatEngine`)
- **FR-04.1 (Chi phí):** Đánh dã thú, sơn tặc và Boss cốt truyện tiêu hao `0 AP`.
- **FR-04.2 (Trình tự lượt đánh):** Bên có `spd` cao hơn ra đòn trước (nếu bằng nhau thì người chơi đi trước).
- **FR-04.3 (Tính sát thương):** `damage = max(1, attacker_atk - defender_def)`. Nếu kích hoạt bạo kích (`crit_rate`), nhân `1.5` và làm tròn xuống.
- **FR-04.4 (Kết quả trận đấu):**
  - **Thắng:** Nhận vật phẩm rơi (`loot_table` có áp dụng bộ đếm chống xui `pity_counters`), nhận Bạc (`silver_reward`), cộng `exp_reward` và cập nhật tiến độ nhiệm vụ.
  - **Thua:** Giữ nguyên tiến độ nhiệm vụ và bản đồ đã mở, không mất Bạc hay vật phẩm; nhân vật hồi phục về **`30% max_hp`** (làm tròn lên, tối thiểu `1 HP`) tại điểm nút hiện tại.

### FR-05: Thu thập, Chế tác, Túi đồ & Trang bị (`Crafting & Equipment`)
- **FR-05.1 (Thu thập, Giới hạn lượt & Cấp Kỹ Năng Thu Thập):** Thực hiện hái thuốc, khai khoáng, câu cá, **chặt gỗ** tại các nút tương ứng với chi phí `1 AP / lượt`.
  - **Giới hạn `2–3` lượt/điểm (`max_charges`):** Nút 1–4 có `3 lượt`, Nút 5–8 có `2 lượt`. Khi dùng hết sẽ chuyển sang trạng thái **Đã cạn kiệt** (không trừ AP khi bấm) và tự hồi lại khi đi bộ đủ **`150 bước`** trên bản đồ, nghỉ tại **Nhà Nghỉ**, hoặc bước sang **ngày lịch mới**.
  - **Kỹ năng Thu thập (`Lv 1–8`):** Gồm 4 kỹ năng riêng biệt: `herbalism` (*Hái Lượm*), `mining` (*Đào Quặng*), `woodcutting` (*Chặt Gỗ*), `fishing` (*Câu Cá*). Điểm thu thập yêu cầu `required_skill_lv` (`1` ở Nút 1–2, `2` ở Nút 3–4, `3` ở Nút 5–6, `4` ở Nút 7–8). Mỗi cấp vượt trên cấp 1 cộng `+(lv - 1) * 5%` tỷ lệ rơi đồ; khi cao hơn cấp yêu cầu từ **`+2` cấp** trở lên nhận chắc chắn **`+1` sản lượng**.
  - Sau mỗi lượt thu thập, hệ thống hiển thị rõ tên và số lượng từng vật phẩm thực tế nhận được kèm kinh nghiệm kỹ năng & thông báo lên cấp (ví dụ: `Thu thập được: Cỏ Chỉ Huyết x2 (+15 KN Hái Lượm).`).
- **FR-05.2 (Chế tác theo Hub, Bậc công thức & Gỗ phân bậc):** Tiêu hao nguyên liệu (gồm **4 bậc gỗ phàm giới phân cấp rõ ràng**: *Gỗ Thông* T1–2, *Gỗ Lim* T3–4, *Gỗ Thiết Mộc* T5–6, *Gỗ Huyền Mộc* T7–8) + Bạc (`silver_cost`) tại Y Quán (`y_quan`) hoặc Tiệm Rèn (`tiem_ren`) để tạo thuốc hồi phục, thuốc rèn thân và trang bị. Chế tác luôn tốn **`0 AP`**.
  - Các công thức `tiem_ren` bắt buộc tiêu hao loại gỗ đúng bậc tương ứng (vũ khí `2`, giáp/phụ kiện `1`). Công thức nấu nướng cơ bản (*Cá Suối Nướng*) cũng dùng *Gỗ Thông* làm củi.
  - Chỉ các điểm nút Hub có khai báo `available_stations` mới mở trạm chế tác tương ứng và chỉ hiển thị công thức có `required_tier <= node.max_craft_tier`: `node_01` (`y_quan`, bậc `2`), `node_04` (`y_quan` + `tiem_ren`, bậc `4`), `node_06` (`y_quan` + `tiem_ren`, bậc `6`), `node_07` (`y_quan` + `tiem_ren`, bậc `8`). Các nút hoang dã/chiến địa (`node_02`, `03`, `05`, `08`, `09`) không có trạm chế tác (`available_stations: []`, `max_craft_tier: 0`) và ẩn tab Chế tác.
- **FR-05.3 (Quy tắc Túi đồ & Mua/Bán):**
  - Vật phẩm thuộc nhóm `material` và `consumable` tự động cộng dồn `quantity` trong cùng một ô túi đồ. Vật phẩm `equipment` lưu từng món riêng biệt.
  - Người chơi có thể sử dụng vật phẩm `consumable` ngoài trận đánh để hồi `HP`, nhận `EXP` hoặc nhận điểm tiềm năng.
  - Người chơi có thể bán vật phẩm không phải `quest_item` để nhận lại số Bạc tương ứng trường `sell_price`.
- **FR-05.4 (3 Ô trang bị cố định):** `weapon`, `armor`, `accessory`. Chỉ cho phép mặc khi thỏa đồng thời `player.lv >= req.lv`, `player.str >= req.req_str` và `player.dex >= req.req_dex`. Khi mặc trang bị mới vào ô đã có đồ, trang bị cũ tự động tháo trả về túi đồ.

### FR-06: Tab Nhiệm Vụ Độc Lập, Tương Tác NPC Tại Chỗ & Lưu trữ Offline (`Quest & SaveManager`)
- **FR-06.1 (Tab `Nhiệm Vụ` độc lập & ràng buộc khoảng cách):** Toàn bộ danh sách/tiến độ nhiệm vụ hiển thị ở tab **`Nhiệm Vụ`** riêng (3 bộ lọc: `Đang làm`, `Có thể nhận`, `Đã xong`, có chấm đỏ `!` trên thanh điều hướng). **Không cho Nhận hoặc Trả nhiệm vụ từ xa**; bắt buộc đi bộ đứng ngay trên ô NPC trên bản đồ (`hexDistance == 0`) mới được đối thoại, Nhận và Trả nhiệm vụ (`0 AP`). Nút **"Định vị trên Bản Đồ"** lia camera tới ô mục tiêu nếu đang ở `revealed`/`shrouded`, hoặc chuyển sang **Toàn Cảnh** / ghim ô cổng dẫn vào khu nếu mục tiêu còn nằm trong `unseen`.
- **FR-06.2 (Kiểm tra khoảng cách mọi POI & Nhà Nghỉ):** Các hành động `talkToNpc`, `acceptQuest`, `completeQuest`, `gather` (trên cạn), `startCombat`, `craftRecipe`, `triggerSecretEvent`, **`restAtCurrentZone`** kiểm tra **`hexDistance(playerHex, poiHex) == 0`** ở tầng điều phối khi bản đồ hex được nạp. Riêng **câu cá (`gather_fish_*` trên ô `water`)** chỉ cần đứng ở **ô đất liền kề bờ (`hexDistance == 1`, `walkable`, không phải `water`)**. Nghỉ ngơi tại Nhà Nghỉ / Khách Điếm tốn `0 AP`, trừ `rest_cost` Bạc (theo `zones[].rest_cost` trong `world_map.json`) và hồi đầy `max_hp` (từ chối khi đã đầy máu hoặc không đủ Bạc).
- **FR-06.3 (Auto-Save):** Tự động ghi toàn bộ `PlayerState` xuống bộ nhớ cục bộ (`Hive` / `SharedPreferences`) ngay sau mỗi thao tác thay đổi tài nguyên, vị trí hex, sương mù, chỉ số, trang bị hoặc nhiệm vụ.

---

## 3. Hợp Đồng Dữ Liệu JSON (Data Contracts cho `assets/data/`)

### 3.1. `items.json` (Mẫu Trang bị & Mẫu Vật phẩm tiêu hao)
```json
[
  {
    "item_id": "item_wpn_hac_thiet_kiem",
    "name": "Hắc Thiết Trọng Kiếm",
    "category": "equipment",
    "equip_slot": "weapon",
    "requirements": {
      "lv": 3,
      "req_str": 6,
      "req_dex": 3
    },
    "stats_bonus": {
      "atk": 4,
      "def": 1,
      "max_hp": 0,
      "spd": -1
    },
    "consumable_effect": null,
    "sell_price": 45,
    "description": "Đúc từ quặng sắt đen ở Hắc Thạch Trấn, thân kiếm nặng nề, cần sức tay vững mới vung nổi."
  },
  {
    "item_id": "item_med_thang_duoc_luyen_bi",
    "name": "Thang Dược Luyện Bì",
    "category": "consumable",
    "equip_slot": null,
    "requirements": null,
    "stats_bonus": null,
    "consumable_effect": {
      "heal_hp": 10,
      "grant_exp": 20,
      "grant_stat_points": 1
    },
    "sell_price": 15,
    "description": "Nước thuốc sắc từ cỏ chỉ huyết và rễ hoàng tinh, dùng ngâm tắm giúp da thịt săn chắc."
  }
]
```
*(Ghi chú: `category` nhận các giá trị `equipment`, `consumable`, `material`, `quest_item`.)*

### 3.2. `recipes.json` (Chế tác tốn Bạc & Nguyên liệu, 0 AP)
```json
[
  {
    "recipe_id": "recipe_wpn_hac_thiet_kiem",
    "name": "Rèn Hắc Thiết Trọng Kiếm",
    "station": "tiem_ren",
    "required_tier": 3,
    "silver_cost": 30,
    "ingredients": [
      { "item_id": "item_mat_sat_tho", "quantity": 3 },
      { "item_id": "item_mat_da_thu", "quantity": 1 }
    ],
    "result_item_id": "item_wpn_hac_thiet_kiem",
    "result_quantity": 1
  }
]
```
*(Ghi chú: `required_tier` nhận giá trị `1..8`, tuyệt đối cấm trường `ap_cost`.)*

### 3.3. `stats_progression.json` (Cấu hình Tu Vi, Kỹ Năng Thu Thập & Bảng Lv 1 – Lv 9)
```json
{
  "step_rewards": {
    "milestone_1000_exp": 30,
    "milestone_2000_exp": 50,
    "secluded_cultivation_exp_per_ap": 25
  },
  "gather_skills": {
    "max_lv": 8,
    "exp_per_gather_base": 15,
    "exp_per_tier_bonus": 5,
    "drop_rate_bonus_per_lv": 0.05,
    "bonus_qty_lv_advantage": 2,
    "respawn_steps": 150,
    "exp_to_next_lv": [30, 60, 100, 150, 220, 300, 400]
  },
  "levels": [
    {
      "lv": 1,
      "realm_name": "Phàm Nhân",
      "required_exp": 0,
      "required_items": [],
      "base_stats": { "str": 2, "dex": 2, "con": 2, "spi": 0 },
      "free_stat_points": 0
    },
    {
      "lv": 2,
      "realm_name": "Phàm Thể - Luyện Bì",
      "required_exp": 150,
      "required_items": [
        { "item_id": "item_med_thang_duoc_luyen_bi", "quantity": 1 }
      ],
      "base_stats": { "str": 3, "dex": 3, "con": 4, "spi": 0 },
      "free_stat_points": 1
    }
  ]
}
```

### 3.4. `nodes.json` (Điểm nút bản đồ)
```json
[
  {
    "node_id": "node_02_bo_suoi_thanh_khe",
    "name": "Bờ Suối Thanh Khê",
    "recommended_lv": 1,
    "unlock_ap_cost": 1,
    "required_flags": ["flag_met_village_hunter"],
    "connected_nodes": ["node_01_thanh_khe_thon", "node_03_rung_sau_ngoai_vi"],
    "gather_activities": [
      {
        "activity_id": "gather_herbs_node_02",
        "name": "Hái thảo dược ven suối",
        "skill_type": "herbalism",
        "required_skill_lv": 1,
        "max_charges": 3,
        "ap_cost": 1,
        "loot_table": [
          { "item_id": "item_mat_co_chi_huyet", "drop_rate": 0.7, "min_qty": 1, "max_qty": 2, "pity_limit": 3 }
        ]
      }
    ],
    "secret_events": [],
    "enemy_ids": ["enemy_ran_luc_suoi"],
    "npc_ids": ["npc_lao_ngu_phu"],
    "available_stations": [],
    "max_craft_tier": 0,
    "description": "Dòng suối trong vắt chảy dọc chân núi, ven bờ mọc nhiều thảo dược cầm máu."
  }
]
```

Mẫu phần tử trong `secret_events` (`trigger_mode`: `hidden_site` tốn `2 - 3 AP`, hoặc `encounter` kích hoạt ngẫu nhiên sau `gather`/`combat`):
```json
{
  "event_id": "event_bi_canh_hang_da_03",
  "title": "Huyệt Đá Cổ Sau Thác",
  "trigger_mode": "hidden_site",
  "trigger_sources": [],
  "trigger_chance": 0.0,
  "pity_limit": 0,
  "ap_cost": 2,
  "required_lv": 2,
  "required_flags": ["flag_met_ngu_phu"],
  "forbidden_flags": ["flag_cleared_event_hang_da_03"],
  "repeatable": false,
  "description": "Phía sau màn nước có khe đá hẹp, trên vách còn hằn vết đao pháp cổ xưa.",
  "choices": [
    {
      "choice_id": "choice_tham_do_vach_da",
      "label": "Quan sát vết đao trên vách (Cần Thân Pháp >= 4)",
      "ap_cost": 0,
      "required_stat": { "stat": "dex", "min_value": 4 },
      "hp_delta": 0,
      "outcome_text": "Ngươi nhận ra quỹ đạo xuất đao, gân cốt chợt thông thoáng.",
      "rewards": {
        "exp": 35,
        "silver": 15,
        "items": [{ "item_id": "item_med_thang_duoc_luyen_bi", "quantity": 1 }],
        "set_flags": ["flag_cleared_event_hang_da_03"]
      }
    }
  ]
}
```
*(Ghi chú: với `hidden_site`, `ap_cost` thuộc `[2, 3]`. Với `encounter`, `ap_cost == 0`, `trigger_sources` là tập con khác rỗng của `["gather", "combat"]`, `trigger_chance` thuộc `(0, 1.0]`, `pity_limit >= 1`, mỗi `choice.ap_cost` thuộc `[0, 3]` và phải có ít nhất 1 lựa chọn `ap_cost == 0`. `required_stat` có thể `null`; `hp_delta` mặc định `0` và có thể âm khi gặp bẫy, clamp tối thiểu `1 HP`.)*

### 3.5. `enemies.json` (Quái vật & Boss)
```json
[
  {
    "enemy_id": "enemy_ran_luc_suoi",
    "name": "Rắn Lục Ven Suối",
    "lv": 1,
    "is_boss": false,
    "stats": {
      "max_hp": 18,
      "atk": 3,
      "def": 1,
      "spd": 3,
      "crit_rate": 0.05
    },
    "silver_reward": 8,
    "exp_reward": 12,
    "loot_table": [
      { "item_id": "item_mat_mat_ran", "drop_rate": 0.4, "min_qty": 1, "max_qty": 1, "pity_limit": 4 }
    ],
    "on_defeat_flags": []
  }
]
```

### 3.6. `npcs.json` (Nhân vật & Hội thoại phân nhánh)
```json
[
  {
    "npc_id": "npc_lao_ngu_phu",
    "name": "Lão Ngư Phủ",
    "node_id": "node_02_bo_suoi_thanh_khe",
    "required_flags": [],
    "forbidden_flags": [],
    "dialogues": [
      {
        "dialogue_id": "dlg_ngu_phu_01",
        "required_flags": [],
        "forbidden_flags": ["flag_met_ngu_phu"],
        "text": "Dòng suối này nhìn êm ả nhưng ven bờ lắm rắn độc, người trẻ tuổi chớ đi sâu nếu chưa có binh khí phòng thân.",
        "set_flags": ["flag_met_ngu_phu"]
      }
    ]
  }
]
```

### 3.7. `quests.json` (Nhiệm vụ chính, phụ & Kỳ ngộ)
```json
[
  {
    "quest_id": "quest_main_01_thoat_khoi_thon",
    "title": "Dấu Vết Rìa Sương Mù",
    "type": "main",
    "giver_npc_id": "npc_truong_thon_thanh_khe",
    "required_lv": 1,
    "required_flags": [],
    "objectives": [
      { "type": "gather", "target_id": "item_mat_co_chi_huyet", "required_count": 3 },
      { "type": "kill", "target_id": "enemy_ran_luc_suoi", "required_count": 2 }
    ],
    "rewards": {
      "exp": 60,
      "silver": 25,
      "items": [
        { "item_id": "item_wpn_dao_san_cu", "quantity": 1 }
      ],
      "set_flags": ["flag_quest_main_01_done"]
    },
    "description": "Thu thập cỏ chỉ huyết và dọn dẹp rắn độc ven suối để chuẩn bị thuốc rèn thân."
  }
]
```
*(Ghi chú: `objectives[].type` nhận 4 giá trị chuẩn: `gather` (có đủ vật phẩm trong túi), `kill` (hạ đủ số lượng quái), `talk` (kích hoạt hội thoại NPC), `reach_lv` (đạt cấp độ mục tiêu).)*

### 3.8. `world_map.json` (Bản đồ lục giác Pointy-Top Axial toàn Vùng 1)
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
*(Ghi chú: `terrain` thuộc `{grass, path, water, bridge, forest, bamboo, mountain, stone, village_ground, town_ground, palace_floor, tomb_floor, mist_wall}`; `poi.type` thuộc `{npc, gather, enemy, station, rest, hidden_site}`; với `station`, `target_id` là `"y_quan"` hoặc `"tiem_ren"`; với `rest`, `target_id` là `zone_id`.)*

---

## 4. Cấu Trúc Lưu Trữ Người Chơi (`PlayerState` Save Schema)
Tệp lưu cục bộ (`Hive` / `SharedPreferences`) lưu trữ đầy đủ các trường sau:
- `lv` (int), `current_exp` (int), `current_hp` (int)
- `bonus_str` (int), `bonus_dex` (int), `bonus_con` (int), `unspent_stat_points` (int)
- `character_name` (String — mặc định `""`), `gender` (`"male"` | `"female"` — mặc định `"male"`), `has_created_character` (bool — mặc định `false` để save mới hoặc save cũ nâng cấp lên v3.0 mở `CharacterCreationScreen` 1 lần, giữ nguyên toàn bộ tiến độ/túi đồ/cờ)
- `silver` (int), `current_ap` (int), `saved_remainder_steps` (int), `step_bank` (int — mặc định `500`, tối đa `8000`)
- `last_synced_date` (String `YYYY-MM-DD`), `daily_ap_earned_today` (int), `claimed_daily_milestones` (List<String>), `synced_steps_today` (int)
- `current_node_id` (String), `node_states` (Map<String, String> — `locked` / `unlocked` / `cleared`), `player_hex_q` (int), `player_hex_r` (int), `revealed_tiles` (List<String> dạng `"q,r"`)
- `equipped_items` (Map<String, String?> — khóa `weapon`, `armor`, `accessory`)
- `inventory` (List<{ `instance_id`, `item_id`, `quantity` }>)
- `active_quests` (Map<String, Map<String, int>> — tiến độ từng mục tiêu), `completed_quest_ids` (List<String>)
- `story_flags` (List<String>), `pity_counters` (Map<String, int>)

*(Migration save v1.2 → v2.0: gán `step_bank = 500`, đặt `(player_hex_q, player_hex_r)` tại `spawn` của `current_node_id`, và mở sáng toàn bộ ô thuộc mọi zone đang `unlocked`/`cleared`.)*

---

## 5. Luồng Màn hình MVP & Yêu cầu Phi chức năng
- **Thanh điều hướng 4 tab chính:** (1) **Nhiệm Vụ** (`QuestsScreen`, badge đỏ `!`, 3 bộ lọc `Đang làm` / `Có thể nhận` / `Đã xong`, chỉ định vị — không nhận/trả từ xa), (2) **Bản Đồ** (`WorldMapScreen`, mặc định — hex map 2D pixel, Semantic Zoom Cận Cảnh/Toàn Cảnh, HUD nổi ở đáy với `Avatar+HP/EXP` và `Bước/8.000 | AP/100 | Đồng Bộ`, modal tương tác POI), (3) **Động Phủ** (`HomeDashboardScreen`, hiển thị thêm `step_bank / 8.000`, mốc 1k/2k bước, Bế quan tu luyện, `DebugStepSimulator` trong `kDebugMode`), (4) **Nhân Vật** (`CharacterInventoryScreen`, sân khấu HD `HeroShowcaseIllustration` + 3 ô trang bị + 3 mục Túi Đồ / Chỉ Số / Đột Phá). Kèm màn khởi động **Splash & Permission Gate**, màn **Khởi Tạo Nhân Vật (`CharacterCreationScreen`)** (hiện khi `has_created_character == false`: chọn Nam/Nữ + đặt Đạo Hiệu 2–16 ký tự), và **Turn-based Combat Modal**.
- **Assets bản đồ pixel & Quái vật:** Bộ tileset lục giác Thủy Mặc Cổ Phong (`assets/images/world/`, sinh bằng `tool/generate_world_tiles.dart`) cùng **18 sprite quái/Boss `32×32`** (`assets/images/enemies/`, sinh bằng `tool/generate_enemy_sprites.dart`, kèm `enemy_default.png` dự phòng); tổng dung lượng bộ assets bản đồ + quái vật `< 2 MB`.
- **Nhân vật chính 2D Tiên Hiệp (Phương án 3 + Hướng A, hỗ trợ Nam & Nữ):**
  - **Nam Kiếm Khách:** `hero_showcase.png` (`256×384`, PNG nền trong suốt, `FilterQuality.medium`), `hero_portrait.png` (`128×128`, `FilterQuality.medium`), `chibi_idle_0..1.png` & `chibi_walk_0..3.png` (`48×64`, `FilterQuality.none`).
  - **Nữ Kiếm Khách:** `hero_female_showcase.png` (`256×384`), `hero_female_portrait.png` (`128×128`), `chibi_female_idle_0..1.png` & `chibi_female_walk_0..3.png` (`48×64`, `FilterQuality.none`). Tạm thời sử dụng bóng mực cổ phong Thủy Mặc (`tool/generate_female_placeholders.dart`), sẵn sàng thay thế bằng bộ ảnh Nữ HD chỉ với 1 lệnh `dart run tool/normalize_hero_art.dart --gender female --src <dir>`.
  - **Dự phòng đa lớp `64×96` & Icon:** vẫn giữ nguyên bộ sprite đa lớp `64×96` (`body_idle_0..3.png`, `body_walk_0..3.png`, 15 bộ giáp `armor_<item_id>_f0/f1.png`, 15 vũ khí `weapon_<item_id>_f0/f1.png`) và icon `24×24` (`assets/images/hero/icons/`) để bảo toàn tương thích ngược và mở rộng 5 dòng giáp lớn ở giai đoạn tiếp theo.
  - **Quy tắc hiển thị ngoại hình:** Ở giai đoạn hiện tại ưu tiên chốt **1 bộ kiếm khách mặc định + kiếm sắt phàm tục** cực sắc nét (thuần võ lâm Vùng 1, cấm hào quang tiên gia/cánh/pháp bảo); khi mở rộng trang bị chỉ thay đổi theo `armor`/`weapon`, không đổi theo cấp Lv 1–9 hay `accessory`.
  - **Bố cục Trang Nhân Vật:** Thẻ thông tin đầu trang (Cảnh giới, vị trí hiện tại, Bạc, thanh HP/EXP) → sân khấu đình viện Thủy Mặc gồm tranh đứng `HeroShowcaseIllustration` ở giữa, kẹp hai bên là 3 ô trang bị cố định (`Giáp Trụ`, `Vũ Khí`, `Phụ Kiện`) + ô `Thực Chiến` (`ATK/DEF/SPD`) và nút `Túi Đồ →` → 3 nút chuyển mục ở dưới (`Túi Đồ`, `Chỉ Số`, `Đột Phá`).
  - `HeroShowcaseIllustration` tái sử dụng gọn tại **Động Phủ**; `HeroMapToken` (`hero_portrait.png`) dùng tại **HUD Bản Đồ** và **Combat Modal**; `HeroMapWalker` (`chibi_idle/walk`) di chuyển trực tiếp trên **Bản Đồ Lục Giác**.
- **Tự động chuyển ngày:** Khi sang ngày lịch mới (resume từ nền, về tab Động Phủ hoặc qua `00:00`), màn hình Động Phủ tự đồng bộ im lặng và tự làm mới số bước/AP ngày mà không cần người chơi bấm nút "Đồng bộ" thủ công hay làm mất `last_synced_date` khi Offline.
- **Debug Step Simulator (chỉ `kDebugMode`):** Hoàn toàn vô hiệu hóa ở bản dựng Release; ở bản Debug hỗ trợ công tắc QA **"Bỏ giới hạn 12 AP/ngày (Test)"** để nạp nhanh Hành Lực khi kiểm thử trên máy ảo, vẫn giữ trần bình chứa `100 AP`.
- **NFR:** Không crash nếu thiếu Health Connect hoặc từ chối quyền; mọi tham chiếu ID giữa các tệp JSON phải vượt qua bài kiểm tra chéo (`flutter test`).
