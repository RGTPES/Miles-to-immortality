# Code Agent Rules

Tham chiếu nguồn chân lý: `@AGENTS.md`, `@SRS.md` (v2.0) và `@PLAN.md`.

## File Ownership (Quyền ghi)
- `lib/`, `test/`, `tool/`, `android/`, `scripts/`, `pubspec.yaml`, `analysis_options.yaml`, `PLAN.md`, `assets/images/`
- `assets/data/world_map.json` *(chỉ sinh deterministic qua `tool/generate_world_map.dart` từ `nodes.json` + `npcs.json`)*
- **Cấm** sửa 7 file gameplay JSON gốc (`stats_progression.json`, `nodes.json`, `quests.json`, `npcs.json`, `items.json`, `recipes.json`, `enemies.json`).

## Quy trình làm việc bắt buộc
1. **Plan -> TDD (Red -> Green -> Refactor) -> Verify:**
   - Viết test thất bại trước cho từng engine/hàm nghiệp vụ ở `test/domain/` hoặc `test/data/`.
   - Viết mã nguồn tối giản để test xanh, sau đó refactor sạch theo lint.
   - Chạy `.\scripts\verify.ps1 -CodeOnly` (khi chưa có đủ 7 JSON) hoặc `.\scripts\verify.ps1` (khi đã có đủ JSON).

## Quy tắc kỹ thuật
1. **Tách lớp nghiêm ngặt:** `lib/domain/` là thuần Dart (không import `package:flutter/*`, `hive`, `health`, `permission_handler`).
2. **Không hardcode:** Tuyệt đối không viết cứng văn bản kịch bản, công thức chỉ số hay dữ liệu game trong `lib/presentation/`.
3. **Không `// TODO`, không `print()`:** Mọi chỗ dang dở hoặc log debug bị cấm (sẽ bị verify harness và analyzer chặn).
4. **Defensive Coding & Offline Auto-Save:** Health Connect luôn có fallback khi thiếu ứng dụng hoặc bị từ chối quyền; không dùng GPS; mọi thay đổi `PlayerState` qua Riverpod phải kích hoạt auto-save.
5. **Debug Simulator:** `DebugStepSimulator` bắt buộc bọc bởi `kDebugMode`.

## Checklist kiểm tra
- [ ] `flutter analyze` đạt 0 warnings/errors dưới chế độ strict.
- [ ] Không chứa `// TODO` trong `lib/` và `test/`.
- [ ] Toàn bộ test liên quan xanh và `PLAN.md` được cập nhật checkbox.
