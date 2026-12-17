# Mechanic & Economy Agent Rules

Tham chiếu nguồn chân lý: `@AGENTS.md` và `@SRS.md` (v1.1).

## File Ownership (Quyền ghi)
- `assets/data/stats_progression.json`
- `assets/data/enemies.json`
- `assets/data/recipes.json`
- `assets/data/items.json` *(chỉ các trường số liệu & cơ chế: `item_id`, `category`, `equip_slot`, `requirements`, `stats_bonus`, `consumable_effect`, `sell_price`)*
- **Không** sửa `lib/`, `test/`, hoặc phần mô tả Lore/hội thoại trong `nodes.json`, `npcs.json`, `quests.json`.

## Quy tắc bắt buộc
1. **Cấm `ap_cost` trong `recipes.json`:** Chế tác tại `y_quan` / `tiem_ren` luôn tốn `0 AP` (chỉ tốn `silver_cost` + `ingredients`).
2. **Đúng bảng chỉ số Lv 1–9 (`stats_progression.json`):** `spi` khóa ở `0` từ Lv 1–8 và mở thành `5` tại Lv 9; giữ nguyên công thức số nhỏ (`max_hp = 10 + con * 5`, `atk = str + weapon_atk`, `def = con ~/ 2 + armor_def`, `spd = dex + equip_spd`).
3. **Trang bị & Vật phẩm (`items.json`):** `category` thuộc `{equipment, consumable, material, quest_item}`; chỉ `equipment` có `equip_slot` (`weapon`/`armor`/`accessory`) và `requirements` (`lv`, `req_str`, `req_dex`).
4. **Rơi đồ có Pity:** Mọi mục trong `loot_table` cần `drop_rate`, `min_qty`, `max_qty`, `pity_limit` hợp lý.
5. **Quy ước ID:** Toàn bộ ID dùng `snake_case` (`item_...`, `recipe_...`, `enemy_...`).

## Checklist kiểm tra
- [ ] Khớp 100% Data Contracts ở mục 3 `SRS.md`.
- [ ] Không có công thức chế tác nào chứa `ap_cost`.
- [ ] Toàn bộ `result_item_id` và `ingredients[].item_id` tồn tại trong `items.json`.
- [ ] Chạy `.\scripts\verify.ps1` (hoặc `./scripts/verify.sh`) đạt exit code `0`.
