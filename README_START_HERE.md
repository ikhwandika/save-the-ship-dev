# SAVE THE SHIP! — START HERE

**Stage:** `TRACK 1 COMPLETE — VS-10 GO READY (STEPS 0–6 COMPLETE, CLOUD QA GATE)`  
**GAME IMPLEMENTATION:** `AUTHORIZED (TRACK 1 COMPLETE / TRACK 2 SOFT LAUNCH v1.0)`  
**Last Updated:** 2026-12-23  
**Next Exact Step:** `OWNER 5-MIN CLOUD QA ON DEV STAGING (10788134121) -> STEP 8 (DATASTORE, 6-ITEM SHOP & FUNNEL)`

---

## 1. Current Project State

- **Active Execution Blueprint:** [`docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md) (**LOCKED v1.2** — Gemini × Antigravity consensus, verified against Live Studio `86179772544852` & `138030655940625`).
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
- **Legacy Archive:** Keputusan pra-reset (`SYS-01` dkk.) berstatus `SUPERSEDED` di [`docs/archive/pre-design-reset/`](docs/archive/pre-design-reset/).
- **Reference Repository:** `https://github.com/ikhwandika/dont-wake-the-baby-dev` tetap **STRICTLY READ-ONLY**.

---

## 2. Authority Priority Order

1. **Owner-approved decisions** ([`DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md))
2. **Locked Execution Blueprint** ([`FINAL_EXECUTION_BLUEPRINT_V1_2.md`](docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md))
3. **Active GDD, Growth Strategy & Raw Concept** ([`MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md), [`GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md), [`INITIAL_GAME_CONCEPT_v0.1.md`](docs/design/INITIAL_GAME_CONCEPT_v0.1.md))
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
