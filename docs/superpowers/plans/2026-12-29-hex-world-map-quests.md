# Hex World Map 2D Pixel & Dedicated Quests Tab — Implementation Plan

**Spec:** [2026-12-29-hex-world-map-quests-design.md](file:///d:/FORCODE/Miles%20to%20Immortality/docs/superpowers/specs/2026-12-29-hex-world-map-quests-design.md)  
**Goal:** Replace text-card `RegionMapScreen` & `NodeActionScreen` with a seamless 2D pixel Pointy-Top Axial Hex World Map for Region 1 (*Biên Hoang Chi Địa*) featuring `Step Bank` movement (`150` unrevealed / `25` revealed, `8,000` cap, `500` starter), 3-layer fog-of-war with restricted BFS (`visionRadius = 2`), 2-tier Semantic Zoom (Detail & Overview with bronze zone borders & labels), POI interaction sheets (`hexDistance <= 1`), and a dedicated `Nhiệm Vụ` tab requiring returning to the NPC on the map to accept/complete quests.

## Global Constraints
- Flutter/Dart strict null-safety; `package:material_ui/material_ui.dart` only.
- `lib/domain/` 100% pure Dart.
- ZERO hardcoded Vietnamese text or gameplay formulas in `lib/presentation/` (`GameMessages`).
- ZERO `// TODO`, ZERO `print(` in `lib/` and `test/`.
- All debug step controls guarded by `kDebugMode`.
- Keep AP rules, combat formulas, breakthrough rules, and Region 1 Lore Guardrails intact.
- New assets (`assets/images/world/` + `assets/data/world_map.json`) `< 2 MB` total.
- Do NOT `git push`.

## Tasks
- [x] **Task 1:** Update `AGENTS.md`, `SRS.md` (v2.0), `PLAN.md`, `.agents/*.md`, `scripts/verify.ps1`, `scripts/verify.sh`.
- [x] **Task 2:** Add `HexCoord`, `WorldMapDefinition`, extend `PlayerState` (v2 + migration defaults), `GameCatalog`, `AssetDataRepository`, create `tool/generate_world_map.dart` → `assets/data/world_map.json`, add integrity & connectivity/gate-isolation tests.
- [x] **Task 3:** Implement pure-Dart `HexGridUtils`, `HexPathfinder`, `HealthStepCalculator` (`step_bank`), `ExplorationEngine` (movement, fog reveal, proximity `<= 1`, v1.2 migration), update `GameSessionState`/`GameSessionController` + TDD tests.
- [x] **Task 4:** Create `tool/generate_world_tiles.dart` → `assets/images/world/*.png` (Thủy Mặc Cổ Phong, `< 2 MB`), register in `pubspec.yaml`, run Visual QA on contact sheet, add asset integrity test.
- [x] **Task 5:** Build `WorldTileAtlas`, `HexWorldPainter`, `WorldMapHud`, `PoiInteractionSheets`, `WorldMapScreen`, `QuestsScreen`, update `MainNavigationShell` (4 tabs, red `!` badge), `HomeDashboardScreen` (`Step Bank`), add single-POI filters to node tabs, remove obsolete screens & update/add widget tests (including `360×800` & `800×360`).
- [x] **Task 6:** Run `.\scripts\verify.ps1`, check asset size `< 2 MB`, run clean Independent Diff Reviewer subagent, fix any Blockers, commit cleanly on `main`.
