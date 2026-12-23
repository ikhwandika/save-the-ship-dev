# Save The Ship! — Final Execution Blueprint v1.2 (Locked Consensus)

**Project:** *Save The Ship!* (`ikhwandika/save-the-ship-dev`)  
**Consensus Authors:** Gemini × Antigravity (Game Designer, Project Manager & Game Director — Verified against Live Studio `86179772544852` & `138030655940625` + Git branch `fix/minigame-and-worldmap-visibility` @ `2c36aca`)  
**Division of Production:** Owner handles manual Roblox Studio map rebuilds (`MaritimeWorld` & `Lobby`); **Antigravity** executes Luau/Rojo engineering, live Studio wiring, and **3D Blender asset rebuilds via `blenderskill`**.  
**Status:** **STEPS 0–9.8B CODE COMPLETE & AUDIT-HARDENED (`0 P0 / 0 P1` — `main` @ `f18c8c5` / `ba1400a`)**  
**Post-Audit Hardening & Live Asset State:**
- **Navigation & Physical Pacing (`526e32e`, `f18c8c5`):** 2D OBB world obstacle hitboxes + tightened 3-circle ship capsule (`Bow 14 / Mid 20 / Stern 17`, `reef 0.92×`); invisible Wear-and-Tear & bare Superstorm breach removed (100% physical/systemic damage).
- **Live Kraken & Animations (`ba1400a`):** `AbyssalKrakenFull` imported in Gameplay (`T_Kraken_Skin_Color` `rbxassetid://95780817987259`, 1 `SurfaceAppearance`, `CanCollide=false`, legacy Head/Tentacle removed) + 6 cloud animations published (`80431761871729`, `81000346223808`, `107768566011251`, `90969092265742`, `112760893040167`, `126838509925976`).
- **QA Gates:** `58/58` `.luau` full-codebase audit (`0 P0 / 0 P1`); Gameplay Experience Inspector `CONDITIONAL PASS 93/100`.
- **Remaining Owner-Only Blockers:** Save Gameplay & Lobby (`TextChatService.ChatVersion = TextChatService`), manual rebuild of `MaritimeWorld` & `ShipFacade_Mayday`, Experience Transfer to Roblox Group (+ grant 6 Animation IDs in *Permissions → Assets*), and 5 Creator Hub product IDs (`3` Gamepasses + `2` DevProducts).

## 0. Step 0 — Rojo Hygiene & Studio Cleanup Gate (Mandatory Pre-`VS-10A`)

Execute in this exact **Zero-Data-Loss sequence** before writing any `VS-10A` feature code:

1. **Local `.rbxl` Rollback Backup:** Save local `.rbxl` backups of both live Studio places (`SaveTheShip_Permainan` `86179772544852` and `Selamatkan Kapal` `138030655940625`).
2. **Merge Active Branch:** Merge `fix/minigame-and-worldmap-visibility` (`2c36aca`, 2 files `+59/-7`) into `main` so Git matches `PumpStage.Wheel` in live Studio.
3. **Disconnect Rojo & Clean Studio (Edit Mode):**
   * **Gameplay (`86179772544852`):** Clear 100% Git-owned folders (`ServerScriptService`, `StarterPlayerScripts`, `ReplicatedStorage.Shared`, and all **3** duplicate `ReplicatedStorage.VFX` folders — `VFX/Lightning` has 0 references and is safe to delete). Delete unused **`ReplicatedStorage.Monsters`** (`Kraken_Tentacle`/`Crab_Boarder` legacy primitives) and delete `Backup_LegacyMap`, `Backup_MaritimeWorld_v1`, and `RopilotAnimations` (`2,457` unused instances; all 7 active `ReplicatedStorage.Animations` already verified to use valid cloud `rbxassetid://` IDs) from `ServerStorage`. Set `StarterGui.VS05_ToolHUD.Enabled = true`.
   * **Lobby (`138030655940625`):** Clear `ServerScriptService`, `StarterPlayerScripts`, and `ReplicatedStorage.Shared` (removes dead `LobbyPartyService` and stale shared modules).
   * *(Do **not** touch Studio-owned assets: `StarterGui`, `Workspace`, `ReplicatedStorage.Assets`, `Tools`, `Animations`.)*
4. **Lock `$ignoreUnknownInstances` in `default.project.json` & `lobby.project.json`:** Keep `true` on parent containers (`DataModel`, `ReplicatedStorage`, `StarterPlayer`), but set **`false`** on the 4 Git-owned leaf folders (`ReplicatedStorage.Shared`, `ReplicatedStorage.VFX`, `ServerScriptService`, `StarterPlayerScripts`) so duplicate/orphan scripts can never recur.
5. **Reconnect Rojo & Verify:** Sync both places (`34872` Gameplay, `34873` Lobby), run a duplicate-check pass (`0 dupes`), and Publish to DEV Staging (`10788134121`).

## 1. Product Direction, Multi-Place Architecture & Publish Topology

### 1.1 DEV vs. PROD Publish Topology (Dual Universe)

| Environment | Universe / Owner | Places & Rojo Ports | Purpose |
| :--- | :--- | :--- | :--- |
| **DEV / Staging** | Personal Universe `10788134121` (`GroupId = 0`) | Lobby `138030655940625` (`lobby.project.json`, port `34873`) / Gameplay `86179772544852` (`default.project.json`, port `34872`) | Active dev, multi-place Teleport QA, DataStore & `ProcessReceipt` dry runs |
| **PROD (Soft Launch)** | New Universe under Owner's existing Roblox Group | New Start Place (Lobby) + Sub-Place (Mode Normal), followed by Hard/Nightmare Sub-Places | Public Soft Launch v1.0 & LiveOps |

* **Auto-Detection:** `PlaceConfig.luau` auto-detects `game.GameId` to resolve active Place IDs and `GroupId` cleanly across DEV and PROD.
* **Dev Authorization:** `FeatureFlags.IsDevAuthorized(player)` guards `VS01_DebugHUD` and all 6 server test remotes via `IsStudio()`, `CreatorType.User`, and `CreatorType.Group` (`rank >= 254`).

### 1.2 Progressive Mode Unlock, Solo Positioning & Multi-Place Scaling

* **Progressive Unlock:** `Normal` (Open) → `Hard` (Clear Normal 1x) → `Nightmare` (Clear Hard 1x). **Party Carry** is allowed in Locked Parties if the Captain unlocked the mode; **Solo** and **Public Random** require personal unlock.
* **Mode Reward Multipliers:** `Normal 1.0x (+250 First Clear)`, `Hard 1.6x (+500 FC + Badge/Hat)`, `Nightmare 2.5x (+1,000 FC + Mythic Title/Hat)`.
* **Co-op First + Solo Challenge:** Core loop is Co-op (2–6p) via physical dock berths; Solo is accessed via a **`SOLO CHALLENGE`** UI confirmation modal (**no AI bots**, **no full auto-helm**).
* **1 Mode = 1 Map + 1 Ship = 1 Sub-Place:** Share ~80% core scripts via Rojo `servePlaceIds`. Soft Launch v1.0 ships **Mode Normal (`S.S. MAYDAY`) only**; Hard and Nightmare appear as *Under Construction* docks. Defer `ModePlaceIds`, `ShipCatalog`, `RouteProfiles`, and `{shipName}` refactors until Update 1.2 (Mode Hard).

## 2. `VS-10` Execution (`VS-10A` + `VS-10B`), Map Rebuild Contract v2 & Unified Lobby

### 2.1 `VS-10A` — Map-Independent Gameplay Fixes & Surfacing

| Area | Action Required |
| :--- | :--- |
| **MemoryStore Cleanup** | Call `MatchSessionService.ClearAllSessions()` reliably on round end / server shutdown (eliminates 20-min ghost reconnects). |
| **Live Server Bootstrap** | Decouple `MatchSessionService.WaitForExpectedCrew(15)` and `VoyageSessionService.StartRound()` from `FeatureFlags.StudioDevStartEnabled` in `ServerBootstrap.server.luau:14-17`. |
| **Helm Anti-Troll** | Add 18s Helm AFK auto-eject + `Vote Mutiny` (`>50%` crew, 20s cooldown) in `NavigationService.luau`. |
| **Keybind `[F]` Collision Fix** | Move `BoilerVentPrompt` in `CrisisSystemsService.luau:358` from `[F]` to **`[E]`** (free whenever Engine is not broken) or `[G]`, and surface warning cue at `BoilerHeat >= 60%`. |
| **Mobile Sprint & Wet-Slip Cue** | Keep bottom-right clear (already holds 6 controls + `JumpButton`). Place a compact Sprint toggle on the **left near the thumbstick**, turning yellow with **`"SLIPPERY!"`** warning on Lower Deck when `Water >= 25%` (`HullFloodingService.luau:467`). |
| **World Hazards & HUD Surfacing** | Surface `SeaMines`/`SupplyBarrels` earlier (Zone 1–2), add visible `[M] MAP` badge on `WorldMapOpenBtn` over `NauticalRadar`, and telegraph existing systemic cascades (`CrisisSystemsService.luau:730-780`). |
| **Run Variance** | Randomize Kraken trigger window (`35%–68%` progress) and surface existing 3 Voyage Forecasts (`SQUALL WATCH`, `CRAB MIGRATION`, `ABYSSAL HUNT`) clearly on Departure Board/HUD. *(4 Wildcard Twists deferred to Update 1.1.)* |

### 2.2 Studio Map Rebuild Contract v2 (`Standard 6,800 studs`)

**A. Gameplay Place (`Workspace.MaritimeWorld` & `Workspace.Gameplay`)**

* **Route Length (`8,800 → 6,800` studs):**
  * Set `RouteCourse.luau:37` `ActivePreset = "Standard"` (`RouteLength = 6800`, `ACT4_SHIFT_Z = -2000`, `AbyssalEndZ = -5800`).
  * Compact out-of-bounds `Ab` entries into `-3800..-5800` (or move to `MaritimeWorld.Markers`): `Reef_Ab6..Ab8`, `Salvage_Ab4..Ab5`, `SeaMine_Ab4..Ab5`, `Barrel_Ab4..Ab5`.
  * Update client references: `VS08WorldMapClient.client.luau:148` (`ZONE_ABYSSAL` dynamic midpoint `(ForkEndZ + AbyssalEndZ) * 0.5` = `-4800`) and `VS06DisasterClient.client.luau:1473` (`z < RouteCourse.Zones.AbyssalEndZ + 1200`).
* **Protected `Workspace.Gameplay` Objects (shift `+2,000` in Z on rebuild):** Keep outside `MaritimeWorld`: `DockParts`, `HarborBerthZone` (`Z = -6815`), `HarborRadarPivot`, `DepartureBoardGantry`, `LighthouseBeamPivot` (`Z = -6735`), `VictoryFlare_Port/Stbd` (`Z = -6740`). Shift `Act4_LighthouseHarbor` to `-7177..-5993` and trim excess `OceanTiles`.
* **Anti-AABB Collision Proxy Rule:** Update `RouteCourse.GetWorldObstacles()` filter (`lines 371-372`) to `(d.Transparency < 0.85 or d:GetAttribute("CollisionProxy") == true)`. Place diagonal/arch visual meshes inside `.Micro` (ignored by scanner), and place axis-aligned magenta proxy boxes (`Transparency = 0.5`, Attribute `CollisionProxy = true`) inside `.Macro`; `ShipBuilderService` auto-hides proxies (`Transparency = 1, CanCollide = false, CanQuery = false`) on server start.
* **Dynamic Spawn Markers:** Use `Workspace.MaritimeWorld.Markers` for `SeaMines`, `SupplyBarrels`, and salvage points.
* **Hybrid Studio-Editable Lighting:** Remove forced Lighting overwrite in `ShipBuilderService.ApplyMaritimeLighting()`. Live Studio `Lighting` acts as default `Act1`; `Workspace.MaritimeWorld.LightingPresets` (or `ReplicatedStorage.BiomeLightingPresets`) holds `Act1..Act5` nodes with Attributes (`ClockTime`, `Brightness`, `Ambient`, `OutdoorAmbient`, `Density`, `Haze`, `AtmosColor`, `AtmosDecay`, `OceanColor`, `Floodlights`) read by `VS06DisasterClient` (fallback to `RouteCourse.BiomeProfiles[1..5]`).

**B. Lobby Place (`Workspace.LobbyBerths` & `Workspace.LobbyStands`)**

* Keep existing folder name **`Workspace.LobbyBerths`** and keep **`StreamingEnabled = false`**.
* **`ShipFacade_Mayday` Mobile Budget (`21,976` tris, `11–12` MeshParts):** Strip 6 interior/prop nodes (`LowerDeck`, `MainStaircase`, `EngineBoiler`, `BilgePump`, `HelmConsole`, `DeckAndElectricalProps`, saving `14,580` tris / `-40%`). Set all MeshParts to `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `RenderFidelity = Performance` (use 1–2 simple invisible blocker parts). Never display >1 full ship facade simultaneously; `Dock_Hard` & `Dock_Nightmare` use lightweight *Under Construction* props.
* **`Workspace.LobbyStands`:** `Stand_Shop`, `Stand_CodeRedeem`, `Stand_HowToPlay` (wire `ProximityPrompt`s cleanly).

### 2.3 `VS-10B` — Lobby UI Migration, Unified Lobby & Cloud QA Gate

1. **Lobby UI Migration (First Step of `VS-10B`):** Overhaul `StarterGui.VS09_LobbyHUD` in Studio Edit using `UIManager.RegisterScreenGui()` (`DeviceSafeInsets` + `UIScale`), disable `IgnoreGuiInset = true`, remove duplicate `UIStroke`s, separate Y positions of `StatusToast` vs `RejoinBanner`, and add a **Dismiss** button to `RejoinBanner`.
2. **Unified Lobby Matchmaking (4 Identical Berths per Dock, Max 6p):**
   * **Default Walk-In = `PUBLIC (RANDOM)`:** Green board, 18s countdown at `>= 2` players (accelerates to 3s at `6/6` or Host `DEPART NOW`).
   * **Host Toggle = `LOCK PARTY`:** Gold board + 🔒, **allowed ONLY at `1/6` (or when all members are friends/invited — zero kick button in `PUBLIC` berths)**. Pauses countdown, blocks public walk-ins, enables `MaxPlayers (2–6)` & Invites, with 2-min idle auto-unlock if still `1/6`.
   * **HUD Shortcuts:** `SMART QUICK PLAY` (teleports to fullest active `PUBLIC` berth) + `SOLO CHALLENGE` modal.
   * **Leave Fix:** `Btn_Leave` steps character outside `ZoneBox` with brief re-entry grace cooldown.
3. **`VS-10B` Exit Gate:** Live multi-place Cloud QA in DEV Staging (`10788134121`), mobile touch/HUD test, and full documentation sync (`README_START_HERE.md`, `AGENTS.md`, `OPEN_DECISIONS_REGISTER.md`, `VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md`) → **`VS-10 GO`**.

## 3. Soft Launch v1.0 Scope (Track 2 — Wave 1)

### 3.1 Persistence (`DataStoreProfileService`)
* Store `STS_PlayerProfile_v1` via `UpdateAsync` with session lock released **before** `TeleportAsync`, `game:BindToClose` flush, and bounded ring buffers (`ProcessedReceipts` = 100, `ProcessedRoundTxIds` = 30).

### 3.2 6-Item Mini Coin Shop (`6,730 Coins` Total Sink) & Economy Payouts

* **Explicit Round Payouts (`RoundAwardTracker.luau`):** **`300–450 Coins`** per Normal Win; **`100–150 Coins`** per Sink.
* **Loop Hook:** Newspaper end-of-round **Near-Miss Shop Progress Bar** (thin footer added to `VS07_NewspaperHUD`).

| Item | Category | Price (Coins) | Balance / Notes |
| :--- | :--- | :---: | :--- |
| Sailor Cap | Cosmetic Hat | 180 | Fast Round-1 unlock |
| Meme / Foghorn Pack | Audio (`Btn_Horn` SoundId) | 250 | Social co-op fun |
| Pirate Bandana | Cosmetic Hat | 450 | Early milestone |
| Flare Gun (Tier 2) | Weapon (`WeaponRegistry`) | 550 | Rebalanced `1.25 dmg` + night illumination |
| Harpoon Launcher (Tier 3) | Weapon (`WeaponRegistry`) | 1,800 | Rebalanced **`1.75–2.0 dmg`**, `MagSize = 3`, slower reload, high knockback |
| Grand Admiral Hat | Cosmetic Hat | 3,500 | Soft Launch endgame chase |

*(Tool Skins and `Tesla Cannon T4` deferred to Update 1.1.)*

### 3.3 Lobby Polish, 5-Step Cross-Place Funnel & Calibrated KPI Gate
* Full EN/ID localization in `src/lobby/`, real PROD `GroupId`, persistent Code Redeem (strip hardcoded promo strings from UI).
* **`AnalyticsService:LogOnboardingFunnelStepEvent`:** Step 1 Lobby Loaded → Step 2 Berth/Match Initiated → Step 3 Gameplay Loaded & Started → Step 4 First Crisis/Helm Interaction → Step 5 Round 1 Completed.
* **Soft Launch KPI Gate (300–500 Unique Players / 7 Days):**

| Metric | Gate Type | Target |
| :--- | :--- | :--- |
| Lobby → Gameplay Conversion | **Primary Gate** | `>= 70%` |
| Gameplay → Round 1 Completion | **Primary Gate** | `>= 55%` |
| Average Session Length | **Primary Gate** | `>= 12–15 min` |
| Day-1 (D1) Retention | **Primary Gate** | `>= 12–15%` |
| Normal Win Rate (Co-op 2–6p) | **Balance Gate** | `50% – 65%` |
| Normal Win Rate (Solo Challenge) | **Balance Gate** | `20% – 35%` |
| `ProcessReceipt` / DataStore Errors | **Hard Gate** | `0` unhandled errors |
| Payer Conversion | **Observational Only** | Track baseline (sample too small for kill gate) |

## 4. Monetization Suite v1.0 (5 Core Products) & `ProcessReceipt` QA

### 4.1 Gamepasses (3 Permanent Passes)

| Gamepass | Price | Effect & Implementation Notes |
| :--- | :---: | :--- |
| **2x Coins & XP** | `129 R$` | `+1.0x` additive Coin & XP bonus |
| **Master Toolbelt** | `149 R$` | **`+15%`** repair & bilge speed + **2× Tool Rack reach & instant open (`0s`)** + faster brace recovery + **3D Master Utility Belt** waist cosmetic *(optional: auto-highlight needed tool in `ToolRackModal`)*. **Impl:** Client (`VS05ToolClient`) overrides local `OpenToolRackPrompt` to `MaxActivationDistance = 30`, `HoldDuration = 0` when `GP_MasterToolbelt == true`; Server (`ToolRoleService.luau:42`) expands `isNearAnyToolRack()` check from `20 → 35` studs. |
| **VIP Captain** | `249 R$` | Gold `[CAPTAIN]` tag, `+0.25x` additive Coins, Lobby aura |

* **Additive Boost Stacking:** `1.0 (Base) + 1.0 (2x Pass) + 0.25 (VIP) + 0.10 (Group) = 2.35x max`.

### 4.2 Developer Products (2 Core Consumables at v1.0)

| DevProduct | Price | Trigger / Context |
| :--- | :---: | :--- |
| **Starter Coin Pack (500 Coins)** | `35 R$` | Lobby / Shop UI |
| **Ship-Wide 2x Coin Boost** | `29 R$` | Purchasable during `DOCKED` phase (benefits entire crew) |

* **Guardrails:** Single `ProcessReceipt` handler in `MonetizationService.luau`, live `PromptGamePassPurchaseFinished` activation, zero paid RNG, full DEV Staging QA before flipping `MonetizationEnabled = true` in PROD.

## 5. Asset Quality Polish Plan (SFX, VFX, Blender Kraken, Animations & UI)

### 5.1 SFX Overhaul (`Sfx.luau` & `SoundBank.luau`)
* **Tier 1 (Soft Launch v1.0):**
  * Upgrade `Sfx.luau` with 3 `SoundGroup`s (`SFX`, `Ambience`, `UI`), automatic 3D spatial rolloff (`Min = 12, Max = 110` when parented to `BasePart`), and default `pitchVary = 0.08` (replace 2D-flat calls on world actions).
  * Replace the 10 most generic/mismatched sounds: `breaker_flip` (currently an electric shaver) → heavy mechanical toggle; `leak_sealed` → wood slam + water stop; `fire_extinguished` → short steam hiss (`< 1s`); split `ui_perfect` into `repair_done`, `coin_pickup`, `newspaper_stamp`; split `seamine_explode`, `kraken_slam`, `reef_crunch` from `wave_crash`; add `boiler_steam_vent` and `hull_wood_creak` ambience.
* **Tier 2 (Update 1.1):** Adaptive Kraken boss music / storm wind layers, wet vs dry footsteps, tier-specific weapon SFX, Horn Pack Shop variants, quick-callout barks.

### 5.2 VFX Polish & Mobile Particle Budget (`Benchmark = KrakenDeckSlam`)
* **Golden Standard:** Match `ReplicatedStorage.VFX.KrakenDeckSlam` (3-layer controlled burst, custom foam texture, `Drag = 1–2`, `LightEmission = 0.11–0.18`).
* **Soft Launch v1.0 Replacements:** Replace untextured/`sparkles_main.dds` placeholders for `LeakJet` (merge duplicate `LeakJet` + `LeakSpray` into 1 water-jet + foam burst at `35/s`), `Sparks`, `EngineSmoke`, `BoilerSteam`, `Tools` (`Extinguisher` down from `90/s → 35–45/s`), `SeaMine`/`SupplyBarrel`/`WaveSpray`, and environment emitters (`SeaMist`, `SisterFunnelSmoke`, `VictoryFlares` during map rebuild).
* **Strict Mobile Particle Budget:** Global peak **`<= 400 particles/sec`** on standard devices and **`<= 180/sec`** under `VS08_LowSettings` (trim `Rain` `220–320 → 90–120/s`, `Fire` `112 → 65/s`). *(Sinking/Flare polish deferred to Update 1.1.)*

### 5.3 Full-Body Kraken Rebuild (Antigravity `blenderskill`) & Animation Polish
* **Pipeline:** Built and rigged by **Antigravity via `blenderskill`** in parallel with Owner's Studio map rebuild (existing Kraken rig remains swappable for early QA because `VS06_MonsterId` & `BossState` contracts stay identical).
* **Ship-Locked Skinned Rig Contract:**
  * Import `assets/blender/export/SS_Mayday_Modular.glb` as a **non-exported silhouette reference** (`Beam = 60`, `MainDeck Y = +13.5`, `BridgeDeck Y = +25.5`, `Z = -74..+74`) and author poses (`Wrap/Coil`, `Rise`, `Idle Sway`, `Tentacle Slam Telegraph 2.2s`, `Slam Impact`, `Hit Flinch`, `Death Sink`) relative to `HullRoot` origin.
  * Lock Kraken `PivotRoot` 1:1 to `HullRoot.CFrame` at runtime (`WeldConstraint` or `PivotTo`) so coiling tentacles roll with the ship and never clip or float.
  * **Bone-Tracked Hitbox Proxies:** Attach **4–6 invisible proxy parts** (`Transparency = 1, CanCollide = false, CanQuery = true`, attribute `VS06_MonsterId`) synced to `Bone.TransformedWorldCFrame` on head and main tentacles (skinned mesh geometry does not update raycast bounds). Retain `"Eye"` `BasePart` + `PointLight` for Phase 2 Enrage.
  * **Mobile Budget:** Max **`15,000–18,000` triangles**, max **`2–4` `SurfaceAppearance` (1K atlas)**, `CanCollide = false`, `CollisionFidelity = Box`.
* **Animation Priorities:**
  * **Priority 1 (Soft Launch v1.0):** New **`Anim_Helm_Steer`** (replacing `Anim_Brace_Hold` at the wheel) + polish `Anim_Hammer_Swing`, `Anim_Wrench_Crank`, `Anim_Extinguisher_Spray`, `Anim_Bucket_Toss`, `Anim_Pistol_Aim`, `Anim_Pistol_Fire` *(preserve `-84°` `RightHand` angle in `VS06WeaponClient.client.luau:164`)*.
  * **Priority 2 (Update 1.1):** `Anim_Pump_Wheel`, `Anim_Electrical_Wire`, `Anim_Chest_Carry`, `Anim_Lifeboat_Row`, `Anim_Tool_Idle`, `Anim_Victory_Cheer`.

### 5.4 UI Visual Direction (`AnojKit` Decision & 3-Tier `StarterGui` Lock)
* **Architecture Rule:** **Do NOT install `AnojKit` runtime/framework** (conflicts with PR #22 Studio-Edit compliance, `UIManager.luau` `1920×1080` scale, and creates a dual architecture). Instead, adopt its **Nautical Chunky Stud visual language & micro-motion** (stagger pop-in, hover scale, press squash, icon tilt, header shine, cash counter pop) directly on top of `StarterGui` Studio Edit + `UITheme.luau` (`Navy #171928`, `Brass Gold #F0AA14`, `Ocean Blue #147DF0`, `Timber #A8703E`) + `UIManager.luau`.
* **3-Tier `StarterGui` Classification:**
  * **(A) KEEP (Do Not Touch Structure):** `VS07_NewspaperHUD` *(thin Near-Miss footer only in Track 2)*, `VS08_WorldMapHUD`, `VS05_MiniGameHUD`, `VS02_HelmHUD`, `VS08_CustomPromptTemplate`, `VS01_DebugHUD`.
  * **(B) Light Polish Only:** `VS02_RouteHUD` (`[M] MAP` badge on `NauticalRadar`), `VS05_ToolHUD` (`Enabled = true` + left Sprint toggle + `SLIPPERY!`), `VS06_DisasterHUD`, `VS05_NeedToolToastHUD`, `VS08_SettingsHUD` (micro-motion parity).
  * **(C) Full Overhaul / New Build (Studio Edit Nautical Stud):** `VS09_LobbyHUD` (Unified Lobby) + new `Mini Coin Shop Modal`.

## 6. Post-Launch Roadmap (Update 1.1 – 1.3+)

| Release | Theme | Core Deliverables |
| :--- | :--- | :--- |
| **Update 1.1** | Retention, Polish & LiveOps | Daily/Weekly Crew Quests; Seasonal Voyage Pass (`149 R$`) + Tier Skip (`15 R$`) featuring `Tesla Cannon T4`; `Private Chaos Modifiers` (`149 R$`); Tool Skins (`Hazard/Neon 650`, `Golden 2,500`); 4 Wildcard Twists; contextual DevProducts (`Supply Drop 15 R$`, `+15s PONR 19 R$`); SFX Tier 2, Sinking/Flare VFX, Animations Priority 2 |
| **Update 1.2** | Mode Hard (Chapter 2) | 4 data-driven refactors (`ModePlaceIds`, `ShipCatalog`, `RouteProfiles`, `{shipName}`); new Sub-Place for Mode Hard (Map 2 + Ship 2 + new monster & mechanics: limited `Planks` pool / `Manual Searchlight Spotter` / `Overboard Revive`) |
| **Update 1.3+** | Sailor's Nightmare (Chapter 3) | Sub-Place Nightmare (Map 3 + Ship 3 + new Boss) + optional Ship Hull Skins |
