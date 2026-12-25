# SAVE THE SHIP! — Technical Architecture Specification (v1.0)

**Status:** `PROPOSED FOR OWNER APPROVAL`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Source Decisions:** [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md) (`48/48 LOCKED`), [`ADR-001`](ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md), [`ADR-002`](ADR_002_MULTI_PLACE_LOBBY_AND_GAMEPLAY.md)

---

## 1. Feature Flag & Environment Isolation (`GDI-L3-Q08`, `GDI-L5-Q05`)

During the entire **Vertical Slice (`VS-01` .. `VS-10`)**, the following flags are strictly **OFF**:
- `FeatureFlags.DataStoreEnabled = false` (VS runs *ephemeral* in-memory session state).
- `FeatureFlags.MonetizationEnabled = false` (no live Robux prompts/receipts until post-VS Fun Gate + DataStore Idempotency QA + Receipt QA PASS).
- `FeatureFlags.PostVSContentEnabled = false` (Quests, Voyage Pass, Shop, Multi-Route).

---

## 2. Modular Service Architecture (`GDI-L3-Q09`)

Each domain is isolated into a single-responsibility service/controller (no monolithic scripts).

### 2.1 Lobby Place — Server Services
| Service | Responsibility |
|---|---|
| `LobbyPartyService` | Party creation/disbanding (1–6p), friend invite bonuses (`L5-Q01`), party state replication |
| `DockMatchmakingService` | Multi-berth <30s departure queues, Solo/Quick Join, `ReserveServer` + `TeleportAsync` retry (`ADR-002`) |
| `GroupAndCodeService` | Roblox Group check + Code Redeem (`L5-Q07`, persistence gated behind `DataStoreEnabled`) |
| *(Post-VS)* `DataStoreProfileService` | Profile persistence, session-lock guard, idempotent currency/cosmetic settlement |
| *(Post-VS)* `MonetizationReceiptService` | `ProcessReceipt` idempotent handler, Gamepass checks, Chaos Trigger cooldowns |
| *(Post-VS)* `QuestAndPassService` | Daily/Weekly Crew Quests & Voyage Pass season track (`L5-Q04`) |

### 2.2 Gameplay Place — Server Services
| Service | Responsibility |
|---|---|
| `VoyageSessionService` | Canonical phase state machine (`WAITING_ARRIVAL` → `VOYAGE` → `PONR_EVACUATION` → `RESOLUTION`), `1-Tap Rematch` reset |
| `CrewRosterAndScalingService` | Closed Round Roster, Reconnect Grace window, AFK detection, Dynamic Crew Scaling (`1..6p` & Solo assist, `L1-Q07`, `L2-Q11`, `L3-Q04`) |
| `ShipNavigationService` | Guided corridor, manual hazard evasion, throttle/speed, route progress & arrival validation (`L2-Q02`) |
| `ShipPhysicsRagdollService` | Moving ship transform/tilt, Full Uncapped Ragdoll triggers, **Anti-Clipping Safety Envelope & OOB Recovery** (`L3-Q03`, `RSK-05`) |
| `HullFloodingService` | Hull breach points, 2-stage Progressive Water Level (inflow vs Bilge Pump/Bucket drainage, `L2-Q05`) |
| `CrisisDirectorService` | Wave/Peaks+Recovery pacing (10–15m), Zero-Text-Wall first incident (`L5-Q02`), 5 crisis spawns, shallow 1–2 step cascades (`L3-Q01`) |
| `RepairMiniGameService` | Server-validated mini-game sessions, cooperative speed boost, distance/state/cooldown checks (`L2-Q06`, `L2-Q08`) |
| `ToolAndRoleService` | Single active tool equip/swap, tool efficiency modifiers, auto-respawn to rack anti-grief (`L1-Q10`, `L3-Q07`) |
| `EvacuationLifeboatService` | Atomic PONR lock, drowning countdown, Shared Lifeboat boarding & auto-launch (`L2-Q09`, `L2-Q10`) |
| `OutcomeAndAwardsService` | Atomic end-state arbitration (Win vs Partial Save vs Lost), Tiered Rating, Fun Slapstick Awards (`L1-Q04`, `L1-Q05`, `L2-Q12`) |
| `AnalyticsTelemetryService` | `AnalyticsService` funnel, balance, quit-minute, device tier, and economy events (`L5-Q08`) |

### 2.3 Client Controllers
| Controller | Responsibility |
|---|---|
| `ContextualHUDController` | Minimal mobile-friendly HUD (move/jump, 1 big contextual action button, 1 tool swap/drop, voyage progress) (`L3-Q05`) |
| `MiniGameUIController` | Compact, non-full-screen, instant-cancel repair mini-game overlays for all 5 crisis types (`L2-Q06`) |
| `Hazard3DIndicatorController` | Always-on 3D world-space hazard icons (guaranteed visible even on Mobile Low-Settings) (`L3-Q05`, `L3-Q06`) |
| `OceanAndGraphicsTierController` | PC-First dynamic ocean/weather/particles + Aggressive Mobile Low-Settings downgrade (`L3-Q06`) |
| `SlapstickFXController` | Expressive character animations, wet-floor slip/bump feedback, camera shake |
| `EndScreenPhotoController` | Clip-worthy crew pose camera & Fun Slapstick Awards overlay (`L5-Q01`, `L2-Q12`) |

---

## 3. Strict Server Authority & Remote Contract (`GDI-L3-Q02`, `GDI-L3-Q07`)

- **Intent-Only Remotes:** Clients never send "damage repaired", "water drained", "ship arrived", or "player rescued". Clients send only:
  - `RequestHelmInput(steer, throttle)` & `RequestAutopilotTrim()` (rate-limited, corridor-clamped)
  - `RequestToolAction(toolRackId)` (distance-checked)
  - `RequestStartRepair(stationId)` / `SubmitMiniGameStep(sessionId, stepToken)` / `CancelRepair(sessionId)` (distance + state + cooldown checked; **station progress preserved across ragdoll interrupts**)
  - `RequestBrace(handleId)` (proximity-checked during Rogue Wave telegraph)
  - `RequestQuickCallout(calloutEnum)` (enum allowlist + rate-limited)
  - `RequestSalvageGrab(crateId)` (proximity + active state checked)
  - `RequestLifeboatBoard()` (only valid in `PONR_EVACUATION` + proximity check)
  - `RequestRematchVote()` (only valid in `RESOLUTION`)
- **Atomic End-State Arbitration:** `OutcomeAndAwardsService` locks terminal resolution exactly once per round with an idempotent `roundTxId` (ready for post-VS DataStore settlement). If PONR triggers before Arrival validation completes, `PONR_EVACUATION` wins; once `RESOLUTION` locks, no hazard or repair can mutate the outcome.

### 3.1 Roblox Multiplayer & Physics Safety Contracts (`ro-engineer` & `multiplayer-game`)
1. **Anti-Clipping & Ragdoll Stability (`RSK-05`):**
   - Ship geometry MUST include a **Thickened Invisible Hull Containment Shell** around exterior walls/decks.
   - `ShipPhysicsRagdollService` runs a **Server OOB Watchdog (`10 Hz`)**: any player detected outside hull containment or below ocean kill-plane is snapped safely back onto the active deck with splash SFX/VFX.
   - **Ragdoll Duration Cap (`1.5–2.5s` `[ASSUMPTION]`):** Ragdoll automatically transitions back to upright control to prevent indefinite stun-locks.
2. **Fixed Simulation Tick & Bandwidth:**
   - Core ship/flooding/director simulation runs on a **fixed `10 Hz` server tick**, separated from event-driven remotes.
   - Clients receive a full state snapshot on join/reconnect and compact state diffs thereafter.
3. **Round-Scoped Lifecycle Cleanup (`Trove/Maid`):**
   - Every round-scoped connection, `task.delay`, active crisis, spawned salvage, tool, and ragdoll state MUST be registered in a round `Trove/Maid` and destroyed cleanly before **1-Tap Rematch** initializes the next round.
4. **Strict Luau Typing & Runtime Validation:**
   - All new ModuleScripts use `--!strict` typed public interfaces; all remote payloads are validated at runtime for `typeof`, finite numbers (`math.isfinite`), enum allowlists, bounds, distance, and rate limits.
5. **Unified Client Game Feel Bus:**
   - `SlapstickFXController` exposes `feedback(tier, pos)` (`Small` / `Medium` / `Large`) driving camera-offset `trauma^2` shake, squash/stretch, SFX, and WCAG-compliant pulsing tints (`<= 3 flashes/s`) honoring player Settings (`ShakeStrength 0..1`, `ReduceFlashing`).

---

## 4. Five Crisis Systems & Shallow 1–2 Step Cascades (`GDI-L2-Q04`, `L3-Q01`)

| Crisis | Direct Impact | Allowed 1–2 Step Cascade | Repair Mini-Game + Tool Synergy |
|---|---|---|---|
| **1. Hull Damage** | Opens breach; increases `WaterLevel` inflow | `WaterLevel` rises → slows movement & triggers wet-floor slip risk | Patch Mini-Game (boosted by Hammer/Plank) |
| **2. Flooding / Bilge Pump** | High `WaterLevel` pushes ship toward PONR | Pumps drain water; Manual Bucket assists | Pump/Valve Mini-Game (boosted by Wrench/Bucket) |
| **3. Engine Failure** | Ship speed drops / stalls in corridor | Delays voyage progress; prolongs exposure to storm | Engine Timing Mini-Game (boosted by Wrench) |
| **4. Electrical Failure** | Cuts power to **Bilge Pump** & dims ship lights | **Cascade:** `BilgePump` paused until power restored (clear 3D icon) | Wiring/Breaker Mini-Game (boosted by Insulated Tool) |
| **5. Fire** | Blocks nearby station & damages area | **Cascade:** Blocks Helm/Pump/Engine if unextinguished | Extinguish/Sweep Mini-Game (boosted by Extinguisher) |

---

## 5. PC-First Visuals + Mobile Low-Settings Contract (`GDI-L3-Q06`)

| Element | PC High Tier | Mobile Aggressive Low Tier | Non-Negotiable Rule |
|---|---|---|---|
| Ocean | Skinned mesh waves + foam/spray | Simplified flat/low-poly ocean plane | Never affects server ship wave/collision |
| Fire / Smoke / Sparks | Full layered `ParticleEmitter` + point lights | Reduced particle rate, no dynamic lights, bold billboard/glow | Fire hazard remains 100% visible |
| Flooding Water | Translucent animated water plane + splash | Solid/simple tinted plane | Water height clearly readable |
| 3D Hazard Icons | Full animated icons | Full animated icons (**NEVER disabled**) | Readability never sacrificed |

---

## 6. `AnalyticsService` Instrumentation Schema (`GDI-L5-Q08`)

- **Onboarding Funnel (`LogOnboardingFunnelStepEvent`):** `1:LobbyJoin` → `2:DockBoard` → `3:GameplayArrive` → `4:FirstMiniGameComplete` → `5:FirstVoyageComplete`.
- **Custom Gameplay & Perf Events:** `VoyageOutcome` (Win/Evac/Lost, crewSize, durationSec, rating), `PlayerEarlyQuit` (minuteMark, activeCrises), `CrisisSpawned` / `CrisisResolved`, `DeviceTierDetected` (PC vs MobileLow), *(Post-VS)* `EconomyFlow` & `MonetizationConversion`.

---

## 7. Studio-First Asset & UI Binding Contract (Post-R3)

1. **Zero Procedural UI (`R2`):** Client scripts under `src/StarterPlayer/` and `src/lobby/StarterPlayer/` NEVER construct `ScreenGui`, `Frame`, `TextLabel`, `TextButton`, `ImageLabel`, `ScrollingFrame`, `BillboardGui`, or `SurfaceGui` via `Instance.new`. All UI lives as authored templates in `StarterGui` (`STS_PortHUD`, `STS_LobbyFishingHUD`, `STS_WorldTemplates`, `VS05_ToolHUD`, `VS09_LobbyHUD`, etc.); scripts only bind, `:Clone()` templates, and mutate text/color/visibility.
2. **Zero Procedural Ship / World 3D Geometry (`R3A` + `R3B`):**
   - `ShipBuilderService.BuildVessel()` clones `ReplicatedStorage.Assets.Vehicles.SS_Mayday` (containing `Anchors`, `StormLights`, `BraceRailGlows`, `EmergencyLights`, `EscapeChevrons`, `Colliders`, `BreachPoints`, `FloodWaterVolumes`).
   - `ShipBuilderService.BuildOceanReference()` clones world gameplay props from `ReplicatedStorage.Assets.MapKit.*`.
   - `CosmeticEquipService`, `HullFloodingService`, `MonsterEventService`, and `LifeboatPONRService` clone from `ReplicatedStorage.Assets.{Cosmetics, ShipProps, WorldUI}` and read studio-editable `Anchors/*` & `Seat_1..6`.
3. **Workspace Isolation (`Gameplay` vs `MaritimeWorld`):**
   - All script-dependent world objects in Gameplay live under **`Workspace.Gameplay`** (`PortPitstopDock`, `Markers`, `CorridorBounds`, `LightingPresets`, `Origin`), and Lobby stations live under **`Workspace.LobbyFishingStations`**.
   - `Workspace.MaritimeWorld` is 100% pure visual map art and can be deleted or rebuilt without breaking gameplay scripts.
4. **Placeholder Swap Contract:** Exact dimensions, paths, and non-negotiable binding names/tags/attributes for manual Studio swaps are maintained in [`docs/registers/ASSET_PLACEHOLDER_MAP.md`](../registers/ASSET_PLACEHOLDER_MAP.md).
