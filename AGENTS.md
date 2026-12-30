# AGENTS.md — Quy Định Chung & Kiến Trúc Dự Án

Tài liệu này là nguồn chân lý duy nhất (Single Source of Truth) cho mọi AI Agent tham gia phát triển dự án **Miles to Immortality (Walking RPG Tu Tiên Offline)**. Mọi mã nguồn, dữ liệu JSON và nội dung kịch bản sinh ra **BẮT BUỘC** tuân thủ các quy tắc dưới đây.

## 1. Tổng Quan Dự Án & Phạm Vi Hiện Tại (MVP Phase 1)
- **Thể loại:** Walking RPG Tu Tiên kết hợp đếm bước chân ngoài đời thực (thuần cảm biến bước chân, **KHÔNG** dùng GPS hay bản đồ thực tế).
- **Nền tảng:** Android Mobile App (`minSdk = 26`, `targetSdk = 34+`).
- **Tech Stack:** Flutter / Dart (strict null-safety), Android Health Connect (`health` + `permission_handler`), lưu trữ Offline (`Hive` / `SharedPreferences`), State Management (`Riverpod`).
- **Phạm vi bản dựng hiện tại (MVP):** Vận hành thuần Offline (chưa triển khai đăng nhập, bạn bè, giao dịch, bang hội, bảng xếp hạng). Nội dung gói gọn trong **Vùng 1: Biên Hoang Chi Địa** (9 điểm nút), đi từ `Lv 1 (Phàm Nhân)` đến đỉnh phong `Lv 8 (Đại Tông Sư)` và kết thúc bằng sự kiện tái tạo linh căn để bước vào `Lv 9 (Khai Linh Tầng 1)`.

## 2. Phân Vai Multi-Agent & Luồng Dữ Liệu
1. **Mechanic & Economy Agent:** Tính toán chỉ số, công thức chiến đấu, tỷ lệ rơi đồ, công thức chế tác (chi phí Bạc + nguyên liệu) và thông số trang bị. Xuất khung JSON (`stats_progression.json`, `enemies.json`, `items.json`, `recipes.json`).
2. **Story Agent:** Viết kịch bản nhiệm vụ, hội thoại NPC, kỳ ngộ, mô tả bối cảnh và điền tên/mô tả vật phẩm theo đúng Lore. Xuất `nodes.json`, `npcs.json`, `quests.json` và hoàn thiện trường text của `items.json`.
3. **Code Agent:** Khởi tạo và lập trình toàn bộ ứng dụng Flutter/Dart, cấu hình Android Health Connect, xây dựng tầng Engine/UI và viết Unit Test kiểm tra chéo tính toàn vẹn dữ liệu JSON.

## 3. Quy Luật Logic Game Bất Biến (Core Engine Specs)

### A. Cơ chế Bước Chân & Hành Lực (`HealthStepService`)
1. **Luồng 1 – Mốc bước chân nhận Tu Vi hằng ngày:**
   - Đạt mốc **1.000 bước** và **2.000 bước** trong ngày nhận phần thưởng `cultivation_exp` cố định.
   - **Bù trừ Offline:** Khi người chơi mở app sau nhiều ngày vắng mặt, hệ thống truy vấn lịch sử bước chân trong Health Connect (tối đa 14 ngày gần nhất) để cộng bù phần thưởng mốc 1k/2k của các ngày chưa nhận.
2. **Luồng 2 – Quỹ Hành Lực (Action Points - AP):**
   - **Tỷ lệ quy đổi:** `1.000 bước = 1 Hành Lực`.
   - **Bảo lưu bước lẻ:** Phần dư (`steps % 1000`) được lưu vào `saved_remainder_steps` và cộng dồn sang ngày hôm sau.
   - **Giới hạn:** Tối đa nhận **12 Hành Lực / ngày** (tương đương 12.000 bước/ngày) và tổng bình chứa tối đa **100 Hành Lực** (`max_action_points = 100`).
3. **Luồng 3 – Quỹ Bước Chân di chuyển (`step_bank` — v2.0):**
   - Mọi `deltaSteps` trong tối đa 14 ngày bù trừ cộng trực tiếp vào `step_bank` (không có trần ngày, độc lập với trần `12 AP/ngày` và bình `100 AP`).
   - Bình chứa tối đa **`8.000 bước`** (`max_step_bank = 8000`); khởi đầu nhân vật mới / migration save v1.2 nhận **`500 bước`** (`initial_step_bank = 500`).
4. **Bảng chi phí di chuyển & Hành Lực:**
   - Di chuyển trên bản đồ lục giác (`world_map.json`): tiêu hao **Bước Chân** từ `step_bank` — bước vào **ô chưa vén sương mù** tốn **`150 bước/ô`** (tự vén tầm nhìn BFS giới hạn `depth <= 2`, dừng tại `mist_wall` và cổng khóa); bước vào **ô đã vén sương mù** tốn **`25 bước/ô`**. Bỏ dịch chuyển tức thời `0 AP` và bỏ `unlock_ap_cost` bằng AP khi qua cổng (chỉ cần đủ `story_flags`).
   - Đối thoại NPC, nhận/trả nhiệm vụ *(phải đứng ngay trên ô NPC `hexDistance == 0`)*, đánh quái/Boss cốt truyện, **chế tác (bào chế thuốc, rèn trang bị)**, **nghỉ ngơi tại Nhà Nghỉ / Khách Điếm** *(tốn Bạc hồi đầy Sinh Lực)*: `0 AP` *(chế tác chỉ tiêu hao Bạc và Nguyên liệu)*.
   - Thu thập (Hái thuốc, Khai khoáng, Câu cá, Chặt gỗ): `1 AP / lượt` *(mỗi điểm thu thập giới hạn **`2–3` lượt** trước khi cạn kiệt; hồi lại khi đi bộ `150 bước`, nghỉ tại Nhà Nghỉ, hoặc sang ngày mới; tích hợp **Cấp Kỹ Năng Thu Thập** `Hái Lượm`, `Đào Quặng`, `Chặt Gỗ`, `Câu Cá` Lv 1–8)*.
   - Khám phá Bí cảnh ẩn: `2 - 3 AP` (Kỳ ngộ đột hiện `0 AP` cấp sự kiện, lựa chọn `0 - 3 AP`).
   - Bế quan tu luyện (tùy chọn đổi trực tiếp lấy Tu Vi): `1 - 5 AP`.

### B. Hệ Thống Chỉ Số Số Nhỏ & Công Thức Chiến Đấu (`CombatEngine`)
- **Thuộc tính gốc (Base Attributes — khởi đầu từ 1 - 2 và tăng dần):**
  - `str` (Sức Mạnh): Tăng sát thương vật lý và điều kiện cầm trang bị nặng.
  - `dex` (Thân Pháp): Tăng tốc độ ra đòn (`spd`), tỷ lệ né tránh/bạo kích và điều kiện dùng trang bị nhẹ.
  - `con` (Căn Cốt): Tăng sinh lực tối đa (`max_hp`) và phòng thủ (`def`).
  - `spi` (Linh Lực): Mặc định bằng `0` suốt Vùng 1 (do vô linh căn), chỉ mở khóa từ `0` lên `5` ở `Lv 9`.
- **Chỉ số thực chiến (Derived Stats — số nguyên đơn giản):**
  - `max_hp = 10 + (con * 5)`
  - `atk = str + weapon_atk`
  - `def = (con ~/ 2) + armor_def`
  - `spd = dex + equip_spd`
  - **Sát thương mỗi lượt:** `damage = max(1, attacker_atk - defender_def)` (bạo kích nhân `1.5` làm tròn xuống).
- **Điểm tiềm năng tự do:** Mỗi lần lên cấp hoặc dùng thuốc rèn thân, người chơi nhận thêm `1 - 2` điểm tiềm năng tự do để tự cộng vào `str`, `dex`, `con` nhằm đủ điều kiện mặc trang bị.

### C. Lộ Trình Cấp Độ & Cảnh Giới Vùng 1 (`CultivationEngine`)
- **Quy tắc đột phá của Nhân vật chính:** Đột phá thành công ngay khi thỏa mãn đủ `required_exp` + `required_items` (không có tỷ lệ RNG thất bại, không sinh Thiên Kiếp).
- **Bảng chỉ số nền (Lv 1 -> Lv 9):**
  - Lv 1 (`Phàm Nhân` - Nút 1): `str: 2, dex: 2, con: 2, spi: 0`
  - Lv 2 (`1. Luyện Bì` - Tam Lưu - Nút 2): `str: 3, dex: 3, con: 4, spi: 0`
  - Lv 3 (`2. Luyện Nhục` - Nhị Lưu - Nút 3): `str: 5, dex: 4, con: 5, spi: 0`
  - Lv 4 (`3. Luyện Cân` - Nhất Lưu - Nút 4): `str: 6, dex: 7, con: 6, spi: 0`
  - Lv 5 (`4. Luyện Cốt` - Hậu Thiên - Nút 5): `str: 9, dex: 8, con: 9, spi: 0`
  - Lv 6 (`5. Luyện Tạng` - Tiên Thiên - Nút 6): `str: 11, dex: 10, con: 12, spi: 0`
  - Lv 7 (`6. Tông Sư` - Nút 7): `str: 14, dex: 13, con: 15, spi: 0`
  - Lv 8 (`7. Đại Tông Sư` - Đỉnh phong - Nút 8 & 9): `str: 18, dex: 17, con: 19, spi: 0`
  - Lv 9 (`Khai Linh Tầng 1` - Tán Công Chuyển Tu - Nút 9): `str: 15, dex: 15, con: 16, spi: 5`

### D. Hệ Thống Trang Bị & Bản Đồ Lục Giác 9 Khu Vực Vùng 1 (`Biên Hoang Chi Địa`)
- **Giới hạn 3 ô trang bị cố định (MVP):** `weapon`, `armor`, `accessory`. Điều kiện mặc: `player.lv >= req.lv`, `player.str >= req.req_str`, `player.dex >= req.req_dex`.
- **9 Khu vực nối liền trên bản đồ hex (`assets/data/world_map.json`):** `node_01_thanh_khe_thon`, `node_02_bo_suoi_thanh_khe`, `node_03_rung_sau_ngoai_vi`, `node_04_hac_thach_tran`, `node_05_trai_son_tac`, `node_06_lac_nhat_vo_phu`, `node_07_hoang_do_thien_khai`, `node_08_hoang_lang_cam_dia`, `node_09_hoang_that_mat_that`.
- **Tương tác POI & Nhiệm Vụ (v2.6):** Mọi thao tác NPC, thu thập trên cạn (hái thuốc, khai khoáng, chặt gỗ), quái/Boss, trạm chế tác, **nhà nghỉ (`rest`)** và bí cảnh ẩn yêu cầu đứng ngay trên ô POI (**`hexDistance == 0`**). Riêng **điểm câu cá (`gather_fish_*` trên ô `water` không đi vào được)** chỉ cần đứng ở **ô đất liền kề bờ (`hexDistance == 1`)** để câu. **Mỗi quái thường và Boss có đúng 1 ô `enemy` riêng trên bản đồ** (bỏ bãi săn ngẫu nhiên `hunt_pool`). Địa hình đặt điểm thu thập khớp thực tế: **cá ở ô `water` ven bờ (`walkable: false`)**, **thảo dược & cây gỗ ở đất/cỏ/rừng tự nhiên**, **quặng ở đất đá**. Danh sách nhiệm vụ tách riêng ở tab `Nhiệm Vụ`, nhưng bắt buộc đi bộ quay lại đứng trên ô NPC trên bản đồ để Nhận/Trả nhiệm vụ.

## 4. Ràng Buộc Thế Giới Quan & Quy Ước Code
- **Lore Guardrails:** Vùng 1 (Nút 1–8) thuần võ lâm phàm tục, cấm đưa tiên gia/pháp bảo vào sớm. NVC là người chuyển sinh từ Trái Đất, bị khóa ký ức kiếp trước và Mệnh Tủy cũ ngủ say; cấm nhắc tới *Thiên Lô*, *Mệnh Tủy*, *Đại Kiếp Thu Hoạch* ở Vùng 1 (chỉ cài cắm ẩn ý qua bức tường sương mù sau làng và thủ ký Tiên Đế ở Nút 9).
- **Quy ước Code:** Toàn bộ ID dùng `snake_case` (`node_01_...`, `npc_...`, `quest_...`, `item_...`, `recipe_...`, `enemy_...`, `flag_...`). Tuyệt đối không hardcode text hay chỉ số trong `presentation/`. Viết defensive coding cho Health Connect và không để lại `// TODO`.
