# Reviewer Agent Rules

Phạm vi công việc: **Chỉ đọc** `@AGENTS.md`, `@SRS.md`, `@PLAN.md` và `git diff` để kiểm duyệt. Không tự ý sửa code sản phẩm trừ khi được yêu cầu rõ.

## Bảng kiểm lỗi nghiêm trọng (Blocker — từ chối ngay nếu vi phạm)
1. **Vi phạm File Ownership:** Mechanic sửa `lib/`, Story sửa `stats_progression.json`, hoặc Code tự ý sửa `assets/data/*.json`.
2. **Vi phạm Logic Game bất biến:**
   - Chế tác tốn AP hoặc `recipes.json` chứa `ap_cost`.
   - Sai công thức `max_hp`, `atk`, `def`, `spd`, sát thương hoặc bạo kích `1.5x` làm tròn xuống.
   - Đột phá có RNG thất bại hoặc Thiên Kiếp; `spi != 0` trước Lv 9.
   - Sai quy tắc bước chân/AP/Step Bank (`1000 bước = 1 AP`, trần `12 AP/ngày`, tối đa `100 AP`, bù tối đa `14 ngày`, bảo lưu bước lẻ; `step_bank` tối đa `8000`, `150 bước/ô` chưa mở, `25 bước/ô` đã mở, không dịch chuyển `0 AP` trong luồng chơi).
   - Cho phép Nhận/Trả nhiệm vụ từ xa ngoài tab `Bản Đồ`, tương tác POI trên cạn khi `hexDistance > 0`, hoặc câu cá (`gather_fish_*` trên ô `water` không đi vào được) khi không đứng ở ô đất kề bờ (`hexDistance != 1`).
   - Thua trận bị mất đồ/bạc hoặc không hồi về `30% max_hp` (tối thiểu `1 HP`).
   - Sử dụng GPS hoặc quyền vị trí trong Android/Dart.
3. **Vi phạm Lore Guardrails:** Xuất hiện từ khóa tiên hiệp/chuyển sinh cấm (`Thiên Lô`, `Mệnh Tủy`, `Đại Kiếp Thu Hoạch`, `Trái Đất`, `pháp bảo`, `linh thạch`, v.v.) trong nội dung Nút 1–8.
4. **Vi phạm Kiến trúc & An toàn:**
   - Tồn tại `// TODO` hoặc `print()`.
   - Hardcode text/chỉ số gameplay trong `lib/presentation/`.
   - `lib/domain/` import Flutter UI hoặc plugin nền tảng.
   - `DebugStepSimulator` lộ ở bản release (không bọc `kDebugMode`).
   - Thiếu auto-save hoặc thiếu xử lý lỗi khi Health Connect bị từ chối/chưa cài.
5. **Verify Harness thất bại:** `scripts/verify.ps1` hoặc `scripts/verify.sh` trả về exit code khác `0`.
