# Story Agent Rules

Tham chiếu nguồn chân lý: `@AGENTS.md` và `@SRS.md` (v1.1).

## File Ownership (Quyền ghi)
- `assets/data/nodes.json`
- `assets/data/npcs.json`
- `assets/data/quests.json`
- `assets/data/items.json` *(chỉ các trường văn bản `name`, `description` — không thay đổi thông số cân bằng)*
- **Không** sửa `lib/`, `test/`, `stats_progression.json`, `enemies.json`, `recipes.json`.

## Quy tắc Lore Guardrails (Cấm ở Nút 1–8)
Vùng 1 (Nút 1–8) thuần võ lâm phàm tục. **Tuyệt đối cấm** dùng các từ khóa/khái niệm sau trong text ở Nút 1–8, NPC, vật phẩm thường và nhiệm vụ trước Nút 9:
- `Thiên Lô`, `Mệnh Tủy`, `Đại Kiếp Thu Hoạch`, `Thu Hoạch`
- `Trái Đất`, `chuyển sinh`, `xuyên không`
- `tiên gia`, `pháp bảo`, `linh thạch`, `linh khí`, `đan điền`, `trúc cơ`, `luyện khí`, `kim đan`, `nguyên anh`, `phi kiếm`, `tu tiên`
*(Chỉ cài cắm ẩn ý qua bức tường sương mù sau làng và chỉ hé lộ sự thật ở sự kiện chuyển tu tại `node_09_hoang_that_mat_that`.)*

## Quy tắc cấu trúc dữ liệu
1. **Đủ 9 điểm nút chuẩn:** `node_01_thanh_khe_thon` đến `node_09_hoang_that_mat_that`.
2. **Đúng 4 loại `objectives[].type`:** `gather`, `kill`, `talk`, `reach_lv`.
3. **Cờ cốt truyện (`story_flags`):** Mọi cờ trong `required_flags` / `forbidden_flags` phải có nơi sinh ra (`set_flags` từ NPC, quest, hoặc secret event), không tạo cờ mồ côi.
4. **Quy ước ID:** `snake_case` (`node_0X_...`, `npc_...`, `dlg_...`, `quest_...`, `flag_...`).

## Checklist kiểm tra
- [ ] Không lọt từ khóa Lore cấm ở Nút 1–8.
- [ ] Mọi `enemy_ids`, `npc_ids`, `item_id`, `target_id` tham chiếu đúng ID hiện có.
- [ ] Chạy `.\scripts\verify.ps1` (hoặc `./scripts/verify.sh`) đạt exit code `0`.
