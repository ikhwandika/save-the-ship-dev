# AI Agent Contract — SAVE THE SHIP!

**READ FIRST:** [`README_START_HERE.md`](README_START_HERE.md), [`docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md), [`docs/governance/AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md), [`docs/design/MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md), and [`docs/registers/DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md).

---

## Non-Negotiable Rules

1. **Active Execution Authority:** Track 1 & Track 2 Soft Launch v1.0 (`Steps 0–9.8B` + `f18c8c5` / `ba1400a`) are **CODE COMPLETE & AUDIT-HARDENED (`0 P0 / 0 P1`)** on `main`. All remaining Soft Launch gates follow [`docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md) and explicit Owner approvals.
2. **Owner is final authority.** All 48 `GDI-L1-Q01..GDI-L5-Q08` decisions are `LOCKED`. Any change to a locked decision requires a formal Owner Change Request (`AI_GOVERNANCE.md §6`).
3. **Archive Firewall:** All files in `docs/archive/` are `SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY`. Never import legacy `SYS-01` assumptions into active work.
4. **Reference Repo Isolation:** `ikhwandika/dont-wake-the-baby-dev` is **STRICTLY READ-ONLY**. Never modify, branch, commit, PR, or copy game code/assets from it.
5. **Rojo Sync, `$ignoreUnknownInstances`, & Place Isolation:** Always edit Luau scripts in `src/` and sync to Roblox Studio via **Rojo** (never hand-edit Git-owned scripts in Studio via MCP).
   - Keep `$ignoreUnknownInstances = false` on the **4 Git-owned leaf folders** (`ReplicatedStorage.Shared`, `ReplicatedStorage.VFX`, `ServerScriptService`, `StarterPlayerScripts`) in both `default.project.json` and `lobby.project.json` so duplicate/orphan scripts cannot recur.
   - Maintain strict place isolation:
     - **Gameplay** (`SaveTheShip_Permainan`, `placeId: 86179772544852`) → `rojo serve default.project.json` (port `34872`, `servePlaceIds: [86179772544852]`).
     - **Lobby** (`Selamatkan Kapal`, `placeId: 138030655940625`) → `rojo serve lobby.project.json` (port `34873`, `servePlaceIds: [138030655940625]`).
     Never sync `default.project.json` into the Lobby place or `lobby.project.json` into the Gameplay place; always verify the target `placeId` before syncing or running MCP commands.
6. **Studio-Edit UI Compliance (PR #22) & No `AnojKit` Runtime:** `StarterGui` assets are authored/edited in Studio Edit mode and bound by client scripts via `UIManager.RegisterScreenGui()` (`DeviceSafeInsets` + `1920×1080` `UIScale`) and `UITheme.luau` (Nautical Chunky Stud visual language). Do **not** install `AnojKit` runtime/framework.
7. **Map Contract v2 (`Standard 6,800`):** Preserve `RouteLength = 6800`, multi-segment `CorridorBounds` (`LeftWall_1..N` / `RightWall_1..N`), `CollisionProxy` attribute rules, Hybrid Studio-Editable `LightingPresets`, and `Workspace.MaritimeWorld.Markers` in Gameplay, plus `Workspace.LobbyBerths` (`Berth_1..4`) and `StreamingEnabled = false` in Lobby.
