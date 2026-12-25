# SAVE THE SHIP! — START HERE

**Stage:** `V2.1–V2.4 + R1–R3B STUDIO-FIRST MIGRATION COMPLETE — READY FOR V2.5 BLENDER BATCH & V2.6 MAP REBUILD`  
**GAME IMPLEMENTATION:** `V2.0 VERTICAL SLICE COMPLETE (EXTRACTION FISHING × MARITIME SURVIVAL)`  
**Last Updated:** 2026-12-25 (`main` @ `abad0bc`)  
**Next Exact Step:** `V2.5 PILOT (1 FISH + 1 ROD) -> V2.5 BLENDER BATCH (8 RODS + 25 FISH) -> V2.6 VISUAL MAP REBUILD (VantaSea_Free)`

---

## 1. Current Project State

- **v2.0 Extraction Fishing & Studio-First Refactor (`V2.1–V2.4` + `R1–R3B` on `main` @ `abad0bc`):**
  - **V2.1–V2.4 (`STS_V2_EXTRACTION_FISHING_BLUEPRINT.md` v2.2):** `DataStoreProfileService` v2 (`SchemaVersion = 2`, atomic `BankSectorAndAward`, `ReleaseSession(): boolean`), `FishCatalog` (25 Vanta species + `Secret` Order `7`), `RodCatalog` (10 tiers), `SectorConfig` / `LiveOpsConfig`, Moving-Ship `VantaFishing` Mode `"Tap"` + Slot `[3]` + Unlimited `VoyageCatchBag` + Stern Trawl Net, Helm Bow Cannon & Flare Spotter (`<= 31` Highlight), `PORT_PITSTOP` walkable dock (`Individual Cash-Out`, `AdvanceSector` S1→S3), & `LobbyFishingClient` (No-Cast Total).
  - **R1–R3B Studio-First Migration (`19c4dc6`..`abad0bc`):** Zero procedural UI in `StarterPlayer/` (100% bound/cloned from `StarterGui`), zero procedural 3D ship/world geometry (`SS_Mayday`, `MapKit`, `ShipProps`, `Cosmetics`, `WorldUI` in `ReplicatedStorage.Assets.*`), and strict `Workspace.Gameplay` (`PortPitstopDock`, `Markers`, `CorridorBounds`, `LightingPresets`, `Origin`) isolation from pure-visual `Workspace.MaritimeWorld`.
- **Active Execution Blueprints:** [`docs/roadmap/STS_V2_EXTRACTION_FISHING_BLUEPRINT.md`](docs/roadmap/STS_V2_EXTRACTION_FISHING_BLUEPRINT.md) (**v2.2 LOCKED**), [`docs/roadmap/STS_V2_PRODUCT_ROADMAP.md`](docs/roadmap/STS_V2_PRODUCT_ROADMAP.md), [`docs/registers/ASSET_PLACEHOLDER_MAP.md`](docs/registers/ASSET_PLACEHOLDER_MAP.md), & [`docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md).
- **Game Design Baseline:** Seluruh **48 keputusan (`GDI-L1-Q01` .. `GDI-L5-Q08`)** `LOCKED` di [`DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md), bersama [`MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md) dan [`GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md).
- **Track 1 (`VS-10` Steps 0–6) Milestone Commits on `main`:**
  - **Step 0 (`80bf404`):** Rojo Hygiene & Studio Cleanup Gate (`0` dupes, `$ignoreUnknownInstances = false` on 4 Git-owned leaf folders, legacy `LobbyPartyService` & `ReplicatedStorage.Monsters` removed).
  - **Step 1 (`6e8bc95`):** Gameplay Critical Fixes (MemoryStore `ClearAllSessions()`, live server bootstrap decoupled from `StudioDevStartEnabled`, 18s Helm AFK + `Vote Mutiny`, `[F] -> [E]` `BoilerVentPrompt`, third-person `18–22` stud zoom).
  - **Step 2 (`659e373`):** Surfacing & Mobile UX (left-side Sprint toggle + `"SLIPPERY!"` wet-deck cue, `[M] MAP` badge, early Zone 1–2 `SeaMines`/`SupplyBarrels`, cascade telegraphs, `35%–68%` Kraken window).
  - **Step 3 (`1daad70`, `ea64d51`):** Map Contract v2 (`Standard 6,800` studs, multi-segment `CorridorBounds` `LeftWall_1..N`/`RightWall_1..N`, `CollisionProxy`, Hybrid Studio-Editable `LightingPresets`, dynamic `Markers`).
  - **Step 4 (`fac113c`):** SFX Tier 1 (`3` `SoundGroup`s, 3D spatial rolloff, `pitchVary = 0.08`, 10 arcade roles split/replaced) & VFX mobile particle budget (`<= 400/s` normal, `<= 180/s` low).
  - **Step 5A (`03b545a`, `c70fe1b`):** Full-Body Abyssal Kraken Blender rebuild (`8,480` tris, `47` bones, `3` 1K PBR materials, `0` QA errors) + 6 bone-tracked `HitboxProxies` in `MonsterEventService.luau`.
  - **Step 5B (`944cdca`):** Priority 1 player animations (`Anim_Helm_Steer` + dynamic `Motor6D` steer, 4 tool polish, 2 pistol polish preserving `-84°` `RightHand`) & 5 Kraken action poses in `AbyssalKraken_FullBody.glb`.
  - **Step 6 (`0b99a88`):** Unified Lobby (4 identical berths `Berth_1..4`, `PUBLIC` default, anti-griefing `LOCK PARTY`, `SMART QUICK PLAY`, `SOLO CHALLENGE`, `Btn_Leave` step-out + grace cooldown) & `VS09_LobbyHUD` `UIManager` + Nautical Chunky Stud migration.
- **Steps 7–9.8B + Post-Audit Hardening (`8e47319` .. `f18c8c5` / `ba1400a`):**
  - **Step 7 (`8e47319`):** Full Doc Sync & `PlaceConfig.luau` GameId auto-detect (`VS-10 GO`).
  - **Step 8 (`d7738b2`):** `DataStoreProfileService` (`STS_PlayerProfile_v1`), `300–450` Win / `100–150` Sink payouts, 6-item Mini Coin Shop (`6,730 Coins`), EN/ID Lobby localization, persistent Code Redeem, & 5-step cross-place Onboarding Funnel.
  - **Step 9 (`9e89e2a`):** Monetization v1.0 (3 Gamepasses + 2 DevProducts, additive stacking max `2.35x`, single `ProcessReceipt` handler).
  - **Steps 9.5–9.7 (`025388b` .. `41f51d0`):** Server-only modules isolated to `src/ServerShared/` (`ServerScriptService.SharedServices`), `ReacquireSession` lock recovery, cosmetic/perk runtime activation, `FlarePistol` `Debris` fix, UI/UX Nautical Stud overhaul (`UIManager` registered across all HUDs, `0` busy-state mobile overlaps, `0` `Font.Legacy`, `0` `IgnoreGuiInset = true`).
  - **Full-Codebase Parallel Audit + Steps 9.8A–9.8B (`34d101c`, `d0bd54b`):** `58 / 58` `.luau` files audited (`100%`) → all `7` P0 + `20` P1 + `6` P2 closed (**`0 P0 / 0 P1`**). Experience Inspector Gameplay: **`CONDITIONAL PASS 93/100`** (`0` GAGAL, `0` KRITIS).
  - **Navigation, Physical Pacing & Kraken Live Polish (`526e32e`, `f18c8c5`, `ba1400a`):** 2D OBB world obstacle hitboxes + tighter 3-circle ship capsule (`Bow 14 / Mid 20 / Stern 17`, `reef 0.92×`); invisible Wear-and-Tear & bare Superstorm breach removed (100% physical/systemic damage causes); `AbyssalKrakenFull` imported live (`T_Kraken_Skin_Color` `rbxassetid://95780817987259`, 1 `SurfaceAppearance`, `CanCollide=false`) + 6 published cloud animations (`80431761871729`, `81000346223808`, `107768566011251`, `90969092265742`, `112760893040167`, `126838509925976`).
- **Legacy Archive:** Keputusan pra-reset (`SYS-01`) & draft pra-Soft-Launch (`INITIAL_GAME_CONCEPT_v0.1`, `GAME_DESIGN_INTERVIEW*`, `VS06_MONSTERS_DISASTERS_OVERHAUL_PLAN`, `DOCUMENTATION_RESET_AUDIT_REPORT`) diarsipkan di [`docs/archive/`](docs/archive/README.md).
- **Reference Repository:** `https://github.com/ikhwandika/dont-wake-the-baby-dev` tetap **STRICTLY READ-ONLY**.

---

## 2. Authority Priority Order

1. **Owner-approved decisions** ([`DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md))
2. **Locked Execution Blueprint** ([`FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md))
3. **Active GDD & Growth Strategy** ([`MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md), [`GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md)) *(Raw pitch [`INITIAL_GAME_CONCEPT_v0.1.md`](docs/archive/pre-soft-launch/INITIAL_GAME_CONCEPT_v0.1.md) archived)*
4. **Approved ADRs** ([`ADR_REGISTER.md`](docs/registers/ADR_REGISTER.md))
5. **Project Governance** ([`AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md))
6. **Game Director / Antigravity Recommendations** (advisory only)

---

## 3. Active Documentation Map

| Area | Document | Purpose |
|---|---|---|
| Entry & Rules | [`AGENTS.md`](AGENTS.md) | AI agent operating contract, Rojo isolation, and Studio-Edit UI rules |
| Execution Blueprint | [`docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md) | Locked v1.2 production plan (Steps 0–9, Map Contract v2, Monetization, Polish) |
| Active GDD | [`docs/design/MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md) | Consolidated design baseline v1.0 (48/48 locked) |
| Growth & LiveOps | [`docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md) | Viral loop, multi-place, retention, monetization, LiveOps, analytics |
| Decisions | [`docs/registers/DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md) | Canonical log of 48 Owner-approved decisions |
| Open Gates | [`docs/registers/OPEN_DECISIONS_REGISTER.md`](docs/registers/OPEN_DECISIONS_REGISTER.md) | Active Track 2 Soft Launch v1.0 gates |
| ADRs | [`docs/registers/ADR_REGISTER.md`](docs/registers/ADR_REGISTER.md) | [`ADR-001`](docs/architecture/ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md) & [`ADR-002`](docs/architecture/ADR_002_MULTI_PLACE_LOBBY_AND_GAMEPLAY.md) |
| Tech Arch | [`docs/architecture/TECHNICAL_ARCHITECTURE.md`](docs/architecture/TECHNICAL_ARCHITECTURE.md) | Modular services, server authority, cascades, mobile budget, analytics |
| VS Roadmap | [`docs/roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md`](docs/roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md) | Track 1 (`VS-01`..`VS-10` complete) + Track 2 Soft Launch |
| Risks | [`docs/registers/RISK_REGISTER.md`](docs/registers/RISK_REGISTER.md) | Active governance, technical, and LiveOps risks (`RSK-01`..`RSK-11`) |
| Governance | [`docs/governance/AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md) | Roles, micro-scope protocol, CR rules, PR workflow |
| Changelog | [`docs/governance/DOCUMENTATION_CHANGELOG.md`](docs/governance/DOCUMENTATION_CHANGELOG.md) | Documentation version & PR history |
