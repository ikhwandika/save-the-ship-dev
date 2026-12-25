# ADR-003 — Lean Domain Architecture & Unified UI/UX System (`AR-1` – `AR-8`)

**Project:** SAVE THE SHIP!  
**Status:** `ACCEPTED — COMPLETE (AR-1..AR-9 & PS-1..PS-5D DONE)`  
**Date:** 2026-12-26  
**Baseline Commit:** `b19356b` (`origin/main`, Wave 1–3B 100% PASS)  
**Scope:** Cross-Place Architecture & UI/UX Refactor (Lobby Place `138030655940625` + Gameplay Place `86179772544852`)

---

## 1. Context & Audit Baseline (`b19356b`)

At baseline `b19356b`, the codebase spans **104 `.luau` files (~43,650 LOC, 103/104 `--!strict`, 0 procedural `ScreenGui`, 0 stray `BindableEvent`, Rojo `7.8.1`)**. While gameplay loops and Studio-First compliance (`R1`–`R3B`) are complete, a pre-staging architectural audit identified six structural debt clusters that must be resolved before Staging Live Playtest:

1. **Multi-Writer `ScreenGui` Chaos:**
   - `VS02_RouteHUD` is mutated by 5 separate client scripts (`VS02RouteHUD`, `VS02HelmClient`, `SignpostingClient`, `VS08SettingsClient`, `VS08WorldMapClient`).
   - `VS05_ToolHUD` is mutated by 4 scripts (`VS05ToolClient`, `V22FishingClient`, `VS06WeaponClient`, `VS08CharacterPhysicsClient`).
   - `VS06_DisasterHUD` (2 writers) and `VS01_DebugHUD` (2 writers).
2. **Client State & Input Contention:**
   - `Humanoid.WalkSpeed` / `JumpPower` and `Camera.CameraType` / `MouseBehavior` / `FieldOfView` are overwritten directly by multiple scripts without a single-owner arbiter.
3. **Server Coupling & Lifecycle Fragmentation:**
   - `VoyageSessionService` fans out across 22 modules and wires 44 lines of manual `_*Cb` callback setters.
   - `PlayerAdded` is scattered across 15 files, `PlayerRemoving` across 28 files, and `CharacterAdded` across 11 files; 845 `WaitForChild` calls exist across the codebase, while `Trove.luau` is only used in 3 files.
4. **Attribute & Remote Sprawl:**
   - 47 `Workspace` attributes (including 2 dead reads `STS_ShipLuckStorm` and `VS08_Forecast`, plus duplicate phase attributes `VS08_VoyagePhase` and `VS01_Phase`).
   - 46–47 `Player` attributes (approaching the 64 Server Authority cap), plus 37 client-side `SetAttribute` calls using server prefixes.
   - 45+ remotes created across 25 locations (22 files) and 49 `SetAttribute` → `FireAllClients` race patterns.
5. **Cross-Place Fishing Duplication:**
   - `LobbyFishingService` vs `FishingService` (~62.7% duplicated logic) and `LobbyFishingClient` vs `V22FishingClient` (~64.9% duplicated logic).
6. **UI/UX, Input & Accessibility Debt:**
   - 7 permanent/semi-permanent `ScreenGui` layers (target `<= 3–4`), duplicate compass (`HUD_VoyageCompass` + `PubgCompassBar`), and a hardcoded `530px` hotbar in `V22FishingClient` overriding `UITheme.Layout.Hotbar`.
   - 11+ `.MouseButton1Click` bindings (should be `.Activated`), Gamepad navigation traps (0 `SelectedObject`/`ButtonB` handling in `V24PortShopClient`, `LobbyClient` 6 modals, `VS07EvacNewspaperClient`).
   - Hardcoded English Port Shop error strings with fragile `string.find` guards; silent `return` on non-captain Lobby berth clicks.
   - `ReducedMotionEnabled` unchecked in `Fishing/Motion.luau` and `VS07EvacNewspaperClient`; legacy `TouchEnabled and not KeyboardEnabled` device checks in 4 files.

---

## 2. Architectural Decision

Adopt a **Custom Lean Domain Architecture** rolled out incrementally via the **Strangler Fig** pattern across 8 atomic phases (`AR-1` – `AR-8`), built on lightweight internal primitives in `ReplicatedStorage.Shared.Core` (`Signal`, `Loader`, `StateSchema`, `ClientState`, `Net`) + `Shared/Trove`.

### Rejected External Frameworks (Non-Negotiable)
- **Knit:** Officially archived/unmaintained; adds unnecessary service-locator indirection over Rojo modules.
- **Flamework / roblox-ts:** Requires a TypeScript toolchain migration incompatible with our pure `--!strict` Luau + Rojo workflow and Strangler Fig incrementalism.
- **Fusion / React-Lua:** Conflicts with our **Strict Studio-First** rule (`StarterGui` templates authored visually in Studio, zero procedural UI construction).
- **jecs / ECS:** Over-engineered for a 1–6 player ship-survival & fishing domain where explicit state machines and domain services are simpler and easier to audit.

---

## 3. Visual, Asset & Game Design Locks (Non-Negotiable)

1. **Visual Lock — Option A (*Modern Maritime Glass, Vanta-Led*):**
   - Unified visual language across Lobby, Gameplay HUD, Port Pitstop, and VantaFishing: dark-navy translucent maritime glass (`DeepSea`) paired with warm brass/gold accents for ship and port surfaces.
2. **Vanta Authored Assets Lock:**
   - All Vanta-authored modules and assets (`FishingKit`, `BagUI`, `Theme`, `UiAssets`, `Merchant.luau`, `Talk`, `HeldTag`, `PortProps`) remain authoritative and intact. Never rewrite VantaFishing from scratch or replace authored UI with generic modals.
3. **Strict Studio-First & Place Isolation:**
   - **Zero** new procedural `ScreenGui` or UI elements via `Instance.new` in scripts (all UI hierarchy lives in `StarterGui`).
   - **Zero** procedural 3D world geometry or hardcoded world coordinates in scripts (all world templates live in `Workspace` / `ReplicatedStorage.Assets`).
   - Strict Rojo place isolation: Gameplay (`default.project.json`, place `86179772544852`, port `34872`) vs Lobby (`lobby.project.json`, place `138030655940625`, port `34873`), with `$ignoreUnknownInstances = false` on all 4 Git-owned leaf folders.
4. **Game Design Locks (Untouched):**
   - **1B (Casual Checkpoint per Port):** Auto-bank at `PORT_PITSTOP`; `SAIL DEEPER` risks only the next sector's unbanked haul.
   - **2A (Lobby Tutorial Pond):** `1.25x` bite-wait, `0.6x` sell value, `0.10x` Uncommon+ weight.

---

## 4. Target Ownership Boundaries

### A. Four Client Arbiters
1. **`CharacterStateController` (AR-2):** Single-writer priority stack for `Humanoid.WalkSpeed`, `JumpPower`, and `JumpHeight`.
2. **`CameraInputController` (AR-3):** Single-writer arbiter for `CameraType`, `MouseBehavior`, and `FieldOfView`, plus reactive `PreferredInput` / `ViewportDisplaySize` observer.
3. **`HUDModeController` (AR-4):** Declarative mode router (`LOBBY | DOCKED | HELM | FISHING | CRISIS | PORT | PONR`) enforcing single-owner `ScreenGui` visibility and layout budgets.
4. **`ClientState` (AR-1):** Local-only reactive key-value store backed by `Shared/Core/Signal`, replacing client-side `Player:SetAttribute` writes.

### B. Event-Driven Server Domains
1. **`Shared/Core/Net` (AR-6):** Centralized registry for all 45+ remotes with state-inclusive payloads to eliminate `SetAttribute` → `FireAllClients` race conditions.
2. **`VoyageStateMachine` (AR-7):** Single authority for `VoyagePhase` transitions emitting typed `PhaseChanged` and `RoundReset` `Signal`s, removing the 44 manual `_*Cb` callbacks and 22-module fan-out from `VoyageSessionService`.
3. **`PlayerLifecycle` (AR-7):** Single owner for `PlayerAdded`, `PlayerRemoving`, and `CharacterAdded` hooks.
4. **`Shared/Trove` (AR-1 & AR-7):** Unified cleanup container supporting `RBXScriptConnection`, `Instance`, `thread`, callbacks, `Signal.Connection` (`:Disconnect()`), nested `Trove` (`:Clean()`), and `:Destroy()` objects.

### C. Cross-Place Shared Fishing Core
- **`ServerShared/FishingEngine.luau` + `Shared/Fishing/FishingClientCore.luau` (AR-8):** Shared server & client engines parameterized by place profile (Gameplay ocean/ship vs Lobby Tutorial Pond `2A`), eliminating ~63–65% code duplication.

### D. Locked Explorer Folder Map (Executed in AR-6 & AR-7)
To keep Rojo sync clean and avoid premature file churn during AR-1..AR-5, physical folder reorganization is locked to two atomic waves:
- **AR-6 (Shared & Client):**
  - `ReplicatedStorage/Shared/{Core, Config, UI, Audio, World, Fishing}`
  - `StarterPlayerScripts/Controllers/{Core, HUD, Ship, Fishing, Combat}`
- **AR-7 (Server):**
  - `ServerScriptService/Services/{Core, Ship, World, Economy, Social}`

---

## 5. Refactor Execution Tracker (`AR-1` – `AR-8`)

| Phase | Scope | Key Deliverables | Status |
| :--- | :--- | :--- | :--- |
| **AR-1** | Core Primitives & ADR (Pure Additive) | `Shared/Core/{Signal,Loader,StateSchema,ClientState}.luau`, `Trove.luau` extension, `ADR_003` | `DONE` |
| **AR-2** | Character Movement Arbiter | `CharacterStateController` (single-writer `WalkSpeed`/`JumpPower`/`JumpHeight` stack) | `DONE` |
| **AR-3** | Camera & Input Arbiter | `CameraInputController` (`CameraType`/`MouseBehavior`/`FOV`, `PreferredInput`/`ViewportDisplaySize`) | `DONE` |
| **AR-4** | HUD Mode Router & Single-Owner UI | `HUDModeController`, single-owner `ScreenGui` cleanup, remove duplicate `PubgCompassBar`, unify `UITheme.Layout` hotbar | `DONE` |
| **AR-5** | UX Clarity, Accessibility & Option A Theme | `.Activated`, Gamepad `SelectedObject`/`ButtonB`, enum Port/Lobby rejection feedback, `ReducedMotionEnabled`, `UITheme` Option A sync | `DONE` |
| **AR-6A** | Centralized Net & Lobby Shop Service | `Shared/Core/Net.luau` (all 45 remotes), extract `LobbyShopService` from `LobbyBootstrap` | `DONE` |
| **AR-6B** | Client Bootstrap (`Loader`) & Explorer Reorg | `ClientBootstrap`/`LobbyClientBootstrap` via `Loader`, Explorer Folder Reorg `Shared/{Config,UI,Audio,World}` & `Controllers/{Core,HUD,Ship,Fishing,Combat}` | `DONE` |
| **AR-7** | Server State Machine & Lifecycle | `VoyageStateMachine` (`PhaseChanged`/`RoundReset` Signals), single `PlayerLifecycle`, enforce `Trove`, `Services/` 5-folder reorg | `DONE` |
| **AR-8** | Cross-Place Fishing Deduplication | `ServerShared/FishingEngine.luau` + `Shared/Fishing/FishingClientCore.luau` | `DONE` |
| **AR-9** | Studio Asset & Workspace Explorer Hygiene | `Shared/Core/AssetRegistry.luau`, Studio `Assets`/`Animations`/`VFX`/`Workspace` Explorer hygiene across Gameplay & Lobby | `DONE` |
| **PS-1** | Pre-Staging Hardening & 2026 API Modernization | 16 High + 24 Medium security/lifecycle/perf/fishing fixes + 4 2026 API modernizations (`PreferredInput`, `ViewportDisplaySize`, `UIManager.FocusModal`, 1-arg `Instance.new`) | `DONE` |
| **PS-1B** | UTF-8 Mojibake Sweep & `PortPitstopDock` Fallback | Full `src/**/*.luau` double-encoded UTF-8 mojibake sweep (0 hits remaining) + `FishingEconomyService` `PortPitstopDock` fallback (`Gameplay` → `MaritimeWorld` → `STS_PortDock` tag) | `DONE` |
| **PS-2A** | Parallel Audit CRITICAL + HIGH Fixes | Fixed `Line.step`/`Hooked.step` sea cast crash & advect, `VS05ToolActionClient` `playerGui` crash, `SignpostingClient` nil-guards, `FishingClientCore` `Unequipped`/mobile touch, `LobbyFishingService` rod cancel, `BagUI.closeAll()`/`TOO_FAR` notice, `MiniGameService` budget, `AssetRegistry` TTL cache, `VS06_ActiveMonsters`, `CashOutPending`, `InLifeboat`, Newspaper `ButtonB`, `STS_FishCount` sync, `WeaponCombatService` race, and Brace cooldown sync | `DONE` |
| **PS-2B** | Parallel Audit MEDIUM Fixes (14 items) | Wired `IronHelmsman` & direct extinguish awards, velocity-based wet-floor slip, server-side `VS05_RepairLoop`, `CustomPromptClient` cutscene/helm/modal guard, Tier 2–4 weapon & crab localization keys, Round 2+ PONR smoke/lobbyBtn reset, Kraken `HitboxProxies` aim-assist, `SignpostingClient` rack/pin hygiene, Co-op Skip hide, Lobby `ButtonB` modal restore, Locked party countdown cancel, `LOBBY_CODE_WAIT` backoff key, and `BagUI` `∞` fix | `DONE` |
| **PS-3.1** | Critical Soft-Locks & Core Regressions | Flattened Lifeboat launch `awayDir` to XZ, `MiniGameService` single-authority `StunClose`/ragdoll/death cleanup + client stun `Cancel`, `CustomPromptClient` `localPlayer` cutscene attr & modal-close prompt restore, `UIManager` non-preemptable `"Newspaper"` + pre-switch `_activeModal` ordering, `showSpinningNewspaper` `stopCutscene()`, Lobby `openModal`/`RoomState` guards, `FishingClientCore` per-touch `castBtnInput` tracking, and `VS06_Bracing` rejection event sync | `DONE` |
| **PS-3.2** | Persistence, Robux/VIP & Lobby Matchmaking | `MatchSessionService` `validateJoiner` coalescing/memoization, multi-service banking wait & post-teleport session clear, `PortPitstopService.IsBankingInFlight` + `TeleportInitFailed` cleanup, `MonetizationService` `ShipWide2xBoost` Lobby/duplicate safety & VIP 600-fish cap sync, `DockMatchmakingService` non-blocking friend checks, `_friendCache` purge, yield re-entrancy guards, unlock `MaxPlayers` reset, stale `_pendingInvites` cleanup, fail-closed `matchMap` & `pcall(launchCrew)` | `DONE` |
| **PS-3.3** | Fishing & VantaFishing Internals | `CatchShow.finish` clears `STS_CatchShowActive`, `FishingClientCore` calls `Fight.advect`/`RodFlex.advect`, displays server cast rejection reasons & clears regular `HookedFish` immediately, `FishingEconomyService` tightened Lobby Merchant match + `"SyncProfile"` pull action, `BagUI` initial sync pull + `Fly.Visible` + `Sfx.play("Sell")`, `WeaponCombatService`+`FishingService.CanEquipRod` slot guards, `FishBody` `"puff"`/`"body"` styles, `FishLook` model wrapper cleanup, and `UiAssets` `"Lantern Snapper"` placeholder icon | `DONE` |
| **PS-3.4** | Port Pitstop & Round/Sector Transitions | `VoyageSessionService` clears crises/minigames/breaches on `PORT_PITSTOP`, re-anchors post-`LifeboatPONRService.Reset` & streams `GetDeckSpawnCFrame`, `PortPitstopService` banking wait/drain gates, `HullRepair` 0% guard & Cash-Out failure/Studio deck return, `V24PortShopClient` double-click lock & timer unlock after `OVERFLOW_SELL_FIRST`, `V22FishingClient` `STS_FishCount` when banked, `VS02RouteHUD` localized storm pill & hide `ArrivalBanner` in Port, and `ToolRoleService.Reset()` closes `ToolRackModal` | `DONE` |
| **PS-3.5** | Ship Physics, Helm, Minigames & Combat/Monsters | `DisasterEventService` & `MonsterEventService` send ship-local `LocalPos` for telegraphs/impacts + fixed Barnacle Crab stair routing, `HullFloodingService` rotational hull velocity & `17.5` st/s slip threshold, `ShipPhysicsRagdollService` pivots before `RecoverRagdoll`, `NavigationService` solo/throttle AFK helm guard, `MiniGameService` unequips rod on repair, `VS06DisasterClient` welded ship-relative rings/scorch & Kraken `HitboxProxies` HP bar + 3x retry, `SignpostingClient` `FullBody` Kraken proxy scan, `VS06WeaponClient` crosshair-dot `HitboxProxies` aim + cutscene block + `VS06_Reloading` hide, `VS05MiniGameClient`/`V22FishingClient` input guards, `VS02HelmClient` `TouchGui` `ChildAdded`, `HelmPrompt`, inverted compass & active mines/barrels, `VS08WorldMapClient` active mines/barrels & `false` nil-inst check | `DONE` |
| **PS-3.6** | Core Arbiters, Audio, Gamepad & LOW Cleanup | `CharacterStateController` `JumpPower`→`JumpHeight` conversion (`ChestCarry = 5.0`), `StateSchema`+`HUDModeController` crisis attrs (`ActiveFires`, `EngineFailed`, `WaterLevel >= 70`, `DisasterActive`), `SoundBank`/`Sfx` `playbackSpeed`, `Fishing/Sfx` & `SignpostingClient` routed to `SoundService.SFX`, `VS07EvacNewspaperClient` reactive `NearMissFooter` & `lobbyReturnPending`/`Interactable`, `VS06DisasterClient` deduped `VS08_LowSettings` & tokenized `inkOverlay` fades, full Gamepad bindings (`Weapon`, `Disaster` brace, `Helm`, `MiniGame`, `CustomPrompt`), `FlareSpotter` `◆` fix, `CrisisSystemsService` sign/crab attr resets, `MonetizationService` belt physics strip, `DockMatchmakingService` solo `STS_InBerth` & `3.5s` depart wait | `DONE` |
| **PS-4.1** | PONR Freeze, Banking Drain & PortPitstop Safety | `NavigationService.FreezeForPONR()`, PONR early-return in `Step` + guards in `VentBoilerHeat`/`CollectSupplyBarrel`/`DetonateSeaMine`, `ShipPhysicsRagdollService` skips crisis/flood/reef-ragdoll during PONR + respawn token increment & `origChar` check, `HullFloodingService.PrepareNextSector` keeps `VS03_WaterLevel` synced, `LifeboatPONRService` unanchored PONR respawn near lifeboat, `DrainBanking`, removed direct `WalkSpeed`/`JumpPower` writes, dead/ragdoll chest grab guard, overboard chest destroy & roundId clear guard, `VoyageSessionService` PONR resets crises/minigames & blocks `PORT_PITSTOP` during PONR, `PortPitstopService` `TeleportInitFailed` recovery, Lock `1B` bank retry before Cash-Out, `_pitstopActive` check & `_upgradeInFlight` double-charge lock | `DONE` |
| **PS-4.2** | Gamepad/Helm/Modal Separation, Pump & Extinguisher Fixes | `VS05MiniGameClient` locks `WalkSpeed` & skips walk-away for Gamepad `Pump`, removes stuck `VS05_Spraying=true` on fire prompt, auto-closes on `VS07_PONRActive`/`VS07_CutsceneActive`, safe HUD restore; `VS05ToolActionClient` full `isSpraying` guards, `[H]` horn guard, `VS05_ElecZapUntil`; `VS01ClientController` disables flood-swim during PONR & honors elec zap; `VS02HelmClient` modal guards on `VS02_HelmKeys`/`InputBegan`/`fDown`, sinks `ButtonR2`/`ButtonL2`, `prevFDown` init, `peekTouchInput`, safe prompt restore, removed redundant `meme_foghorn` speed override; `VS06DisasterClient` removes `ButtonL2` conflict (`E`/`ButtonY`/`DPadDown`) & touch `MouseLeave` guard; `VS06WeaponClient` full modal/helm/lifeboat/cutscene/repair guards & edge-triggered `CameraMaxZoomDistance`; `CustomPromptClient` listeners; `MonsterEventService` continuous `StairMode`, slam interrupt anim stop & ship-local knockback; `DisasterEventService` ship-local knockback; `Localization` `OBJ_LEAK_HELM` `[F]` | `DONE` |
| **PS-4.3** | DataStore, Monetization, Matchmaking, Lobby & Core Arbiters | `DataStoreProfileService` coalescing 20s no-clobber, non-lock kick, `saveProfile` `_released` guard, `BindToClose` lock, `OnPlayerRemoving` fallback cleanup, `MAX_FISH_HARD_SAFETY` auto-sell, `EquippedWeapon` sanitization & `ErasePlayerData` `_released`; `MonetizationService` `_shipBoostPurchaseInFlight` TOCTOU & live GP/Group clobber guards; `MatchSessionService` 3x `GetAsync` retry, `_allSessionsCleared` ghost guard & double-teleport guard; `PlayerLifecycle` `_removingPlayers` Trove guard; `DockMatchmakingService` `warmFriendCache` `ok` guard, `ToggleLock` re-check, `SetMaxPlayers` countdown pause, captain-transfer/decline invite clear, `CheckRejoin` pull & rejoin error feedback; `LobbyClient` `openModal`/preempt restore, `Interactable=false` owned pass, shop Gamepad focus, invite 2s cooldown & `CheckRejoin`; `CameraInputController` `MiniGame` FOV; `CharacterStateController` bi-directional Jump tie-break; `PlaceConfig` `MatchTTLSeconds=1200` | `DONE` |
| **PS-4.4** | Fishing, PortShop, Ship-Relative VFX & LOW Cleanups | `FishingService` blocks fishing in `PORT_PITSTOP`/`STS_CashOutPending`; `FishingEconomyService` fail-closed stations & `STS_CashOutPending` guard; `FishingClientCore` `track` parent check, `Idle` `bobTarget` fly-in, dual-touch cast guard & RichText escaping; `CatchShow` RichText escaping; `V22FishingClient` modal-hidden `MobileCastButton` & Gamepad `DPadLeft`/`DPadRight`/`DPadUp`; `LobbyFishingClient` `CanAcceptInput` guards; `BagUI` separated `_syncBusy`, `NotifyModalOpened` pre-check, Merchant error note & `showCatch` modal check; `V24PortShopClient` decision debounce, `_overflowUnlockToken` resets, `CashOutFailed`, modal/focus/Escape guards; `VS06DisasterClient` `bossStateToken`, startup LowSettings particle cap, ship-relative lightning bolt & welded slam audio; `VS08SettingsClient`/`VS08WorldMapClient` modal return & `Localization.OnChanged`; `Fishing/Sfx` speed clamp; `CrisisSystemsService` stale refs; `WeaponCombatService` point-blank origin; `VS08CharacterPhysicsClient` `bindCharacter` guard | `DONE` |
| **PS-5A** | Server Critical/High/Medium Hardening (Pass-4 Fixes) | `DataStoreProfileService` `rec.ValueCoins` overflow fix, `bankedCount`, `BindToClose` waits `_loading`, safe `OnPlayerRemoving` fallback, `HasProcessedReceipt` non-yielding; `MonetizationService` redelivery-safe `ShipWide2xBoost`; `WeaponCombatService` `VS06_ActiveSlot` sync & full guards; `FishingService`/`FishingEngine`/`LobbyFishingService` `ClearVoyageBagByUids`, `ShouldPreserveVoyageBag`, `CanHoldFish`; `PortPitstopService` `_cashOutTeleportFailed`/`_cashOutBankRetrying`, `sessionWasReleased`, `SAIL_DEEPER` `_bankFailed` retry, Sector 3 upgrade block; `MatchSessionService` `player.Parent` & `_returnInFlight` guards; `VoyageSessionService`/`LifeboatPONRService`/`NavigationService`/`ShipPhysicsRagdollService`/`HullFloodingService`/`CrisisSystemsService`/`MiniGameService` `_resetInFlight`, `VS07_RoundEnding`, `ClearBreachesForPONR`, Sector 2 water cap `85`, `DirectExtinguish` `0.18s`, chest launch drop; `DisasterEventService`/`MonsterEventService` deck-local blast cylinders, `KrakenSlamCancel` & stop all tracks on death; `DockMatchmakingService` lock deny cooldown, `launchCrew` boolean & unlock/multi-berth invite clear; `GroupAndCodeService` `player.Parent`; `Loader` `task.cancel` on Init yield | `DONE` |
| **PS-5B** | Client High/Medium/Low Hardening (Pass-4 Fixes) | `UIManager.WasModalClosedThisFrame()` ButtonB race guard; `VS02HelmClient` modal/ButtonB & R2/L2 analog threshold, removed client `HelmPrompt.Enabled` override, touch-peek multi-finger guard & `updateViewButtonLabel()`; `VS01ClientController` lifeboat ragdoll recovery skip; `VS06DisasterClient` `KrakenSlamTelegraph` brace window + `KrakenSlamCancel`, `findKrakenModel()` roar lookup & welded `BoilerVent`; `SignpostingClient` Touch highlight order favors Fire/Engine/Elec/Pump over Breaches & `crabNearElec` 20-stud gate; `VS08WorldMapClient` route/fork cache per round & side; `VS05MiniGameClient` Pump `OnInputModeChanged` & safe `savedToolBtnVis`/`savedWeaponZoneVis`; `FishingClientCore` `BindCastButton.InputEnded` nil guard & `track` `Model` guard; `V24PortShopClient` `PortOpened`/`OpenDecision` split, `BANK_FAILED_RETRY`, `CashOutFailed` 3.5s banner & Sector 3 disabled upgrades + Gamepad focus restore; `V22FishingClient` keyboard `1/2/3/E` guards; `BagUI` strict `EMPTY`/`TOO_FAR` notes; `VS08CharacterPhysicsClient` `FOVLayer("Sprint")` water-move gate | `DONE` |
| **PS-5C** | Final Pass-5 Adversarial Audit Fixes | `FishingClientCore` fixed multi-return `getCharParts` (`FishingMeter`/`FishingAlert` `Adornee`), non-nil `getCharParts` cache, & `Unequipped` fish-swap guard; `V22FishingClient` `slot ~= "Fish"` cancel guard; `LifeboatPONRService` `_bankFailed` + `ShouldPreserveVoyageBag` wired into `VoyageSessionService` + `AdvanceSector` `_resetInFlight` + solo ready `_autoRestartAt = 0`; `PortPitstopService` prompt gates, synchronous `_cashOutBankRetrying`, per-attempt `_cashOutTeleportFailed` clear & `SAIL_DEEPER` `_bankingInFlight` retry guard; `DataStoreProfileService` in-loop `_released` check, `LoadProfile` `_writeBusy` wait, overflow `existingUids` & async hung-lock cleanup; `MonetizationService` `HasProcessedReceipt` / `not alreadyProcessed` on `ShipWide2xBoost` & post-yield `player.Parent` guards; `DockMatchmakingService` idle auto-unlock invite clear, Rejoin `player.Parent` & `launchCrew` `FireClient` guard; `GroupAndCodeService` post-yield `player.Parent`; `ShipPhysicsRagdollService` `VS07_RoundEnding` OOB skip; `NavigationService` `updatePrompt` blocked/Phase/PlayerAdded sync; `WeaponCombatService`/`VS06WeaponClient` `VS06_SetSlot("Weapon")` & `RESETTING` guards + crosshair hide; `VS06DisasterClient` RogueWave↔KrakenSlam `isBraceActive()`, unconditional round-reset hide, separate expiry cleanup & brace localization; `SignpostingClient` stale-breach clear before Touch cap & 18-stud `VS06_CrabId` parity; `VS08SettingsClient` removed duplicate `ButtonB` listener; `LobbyClient` external-modal overlay hide & ancestor-visible/active `findPrimarySelectable`; `VS02HelmClient` per-touch slider/wheel tracking & modal `prevFDown`; `VS05MiniGameClient` 18-stud walk-away & `Pump` scroll unlock on switch; `V24PortShopClient` `Selectable = false` & `CashOutFailed` focus clear | `DONE` |
| **PS-5D** | Pass-6 Ordering & Scope Fixes | `MonetizationService` checks `_shipBoostPurchaseInFlight` before `HasProcessedReceipt` (prevents premature `PurchaseGranted` during uncommitted in-flight save); `VS06DisasterClient` moved `Localization.OnChanged` below `local isBracing = false` (fixes forward-ref global read) | `DONE` |

---

## 6. Final Studio Asset & Workspace Explorer Tree (AR-9)

### Gameplay Place (`SaveTheShip_Permainan`, `86179772544852`)
- **`ReplicatedStorage/Assets/`** (0 loose items): `Cosmetics/`, `Fishing/` *(Vanta authored: Bobbers, Fish, FishMerchant, PortProps, Rods)*, `MapKit/`, `Monsters/` *(AbyssalBarnacleCrab, AbyssalKrakenFull, AbyssalRogueWave)*, `Props/` *(CaptainsGoldenChest)*, `Ships/` *(SS_Mayday, SharedLifeboat, BridgeShipWheel, EngineTelegraph, PatchPlank, PumpStatusLight)*, `Tools/`, `Weapons/`, `WorldUI/`
- **`ReplicatedStorage/Animations/`** (0 loose items): `Character/` *(Anim_Brace_Hold)*, `Tools/` *(Anim_Bucket_Toss, Anim_Extinguisher_Spray, Anim_Hammer_Swing, Anim_Helm_Steer, Anim_Pistol_Aim, Anim_Pistol_Fire, Anim_Wrench_Crank)*
- **`ReplicatedStorage/VFX/`**: `Emit.luau`, `Combat/KrakenDeckSlam`
- **`Workspace/`** (0 stray parts): `Camera`, `Terrain`, `Gameplay/`, `MaritimeWorld/`, `OceanReference/`

### Lobby Place (`Selamatkan Kapal`, `138030655940625`)
- **`ReplicatedStorage/Assets/`** (0 loose items): `Cosmetics/`, `Fishing/` *(Vanta authored)*
- **`Workspace/`** (0 stray parts): `Camera`, `Terrain`, `LobbyWorld/` *(Baseplate, SpawnLocation)*, `LobbyBerths/`, `LobbyFishingStations/`, `LobbyStands/`
