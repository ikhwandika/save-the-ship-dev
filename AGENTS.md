# AI Agent Contract — SAVE THE SHIP!

**READ FIRST:** [`README_START_HERE.md`](README_START_HERE.md), [`docs/roadmap/STS_V2_EXTRACTION_FISHING_BLUEPRINT.md`](docs/roadmap/STS_V2_EXTRACTION_FISHING_BLUEPRINT.md), [`docs/roadmap/STS_V2_PRODUCT_ROADMAP.md`](docs/roadmap/STS_V2_PRODUCT_ROADMAP.md), [`docs/registers/ASSET_PLACEHOLDER_MAP.md`](docs/registers/ASSET_PLACEHOLDER_MAP.md), [`docs/governance/AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md), [`docs/design/MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md), and [`docs/registers/DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md).

---

## Non-Negotiable Rules

1. **Active Execution Authority:** Extraction Fishing `V2.1–V2.4` and Studio-First Migration `R1–R3B` are **COMPLETE** on `main` (`abad0bc`). Remaining production phases (`V2.5` Blender batch, `V2.6` Visual Map Rebuild) follow [`docs/roadmap/STS_V2_PRODUCT_ROADMAP.md`](docs/roadmap/STS_V2_PRODUCT_ROADMAP.md) and [`docs/roadmap/STS_V2_EXTRACTION_FISHING_BLUEPRINT.md`](docs/roadmap/STS_V2_EXTRACTION_FISHING_BLUEPRINT.md).
2. **Owner is final authority.** All 48 `GDI-L1-Q01..GDI-L5-Q08` decisions are `LOCKED`. Any change to a locked decision requires a formal Owner Change Request (`AI_GOVERNANCE.md §6`).
3. **Archive Firewall:** All files in `docs/archive/` are `SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY`. Never import legacy `SYS-01` assumptions into active work.
4. **Reference Repo Isolation:** `ikhwandika/dont-wake-the-baby-dev` is **STRICTLY READ-ONLY**. Never modify, branch, commit, PR, or copy game code/assets from it.
5. **Rojo Sync, `$ignoreUnknownInstances`, & Place Isolation:** Always edit Luau scripts in `src/` and sync to Roblox Studio via **Rojo** (never hand-edit Git-owned scripts in Studio via MCP).
   - Keep `$ignoreUnknownInstances = false` on the **4 Git-owned leaf folders** (`ReplicatedStorage.Shared`, `ReplicatedStorage.VFX`, `ServerScriptService`, `StarterPlayerScripts`) in both `default.project.json` and `lobby.project.json` so duplicate/orphan scripts cannot recur.
   - Maintain strict place isolation:
     - **Gameplay** (`SaveTheShip_Permainan`, `placeId: 86179772544852`) → `rojo serve default.project.json` (port `34872`, `servePlaceIds: [86179772544852]`).
     - **Lobby** (`Selamatkan Kapal`, `placeId: 138030655940625`) → `rojo serve lobby.project.json` (port `34873`, `servePlaceIds: [138030655940625]`).
     Never sync `default.project.json` into the Lobby place or `lobby.project.json` into the Gameplay place; always verify the target `placeId` before syncing or running MCP commands.
6. **Studio-First UI & 3D Asset Compliance (`R2–R3B`) & No `AnojKit` Runtime:** Client scripts under `src/StarterPlayer/` and `src/lobby/StarterPlayer/` MUST NOT construct procedural UI (`ScreenGui`/`Frame`/`TextLabel`/etc.), and server scripts MUST NOT construct procedural 3D ship/world geometry. All UI templates live in `StarterGui`, all 3D templates live in `ReplicatedStorage.Assets.*`, and scripts only bind or `:Clone()`. Do **not** install `AnojKit` runtime/framework.
7. **Map Contract v2 & `Workspace.Gameplay` Isolation (`Standard 6,800`):** Preserve `RouteLength = 6800`, `Workspace.Gameplay` (`PortPitstopDock`, `Markers`, `CorridorBounds` `LeftWall_1..N` / `RightWall_1..N`, `LightingPresets`, `Origin`) isolated from pure-visual `Workspace.MaritimeWorld`, `CollisionProxy` attribute rules, plus `Workspace.LobbyBerths` (`Berth_1..4`), `Workspace.LobbyFishingStations`, and `StreamingEnabled = false` in Lobby.
