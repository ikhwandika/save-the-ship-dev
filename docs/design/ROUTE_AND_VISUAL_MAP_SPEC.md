# SAVE THE SHIP! — Full Visual World & Route Blueprint (`0 -> 4,800 stud`)

> **Status:** **LOCKED** (6/6 `/grill-me` World-Building Decisions + `building-maps` & `roblox-world-builder` Standards)
> **Total Distance:** `4,800 stud` (`Z = 0` → `Z = -4,800`) · **Target Voyage:** `6–8 min` (Hard Superstorm Limit: `10:00`)
> **Vessel Scale Reference:** `S.S. Mayday` = `~112 stud` long × `~34 stud` beam × `~46 stud` smokestack height (Avatar = `~5.5 stud`). All Macro/Meso/Micro landmarks are scaled against **both** the 112-stud vessel (BowChase / BridgeCockpit view) and the 5.5-stud player!

---

## 1. Art Direction & Spatial Philosophy

1. **Hybrid Stylized Maritime (`roblox-world-builder`):**
   - **Architecture (Harbors, Wharfs, Warehouses, Cranes, Breakwaters, Grand Lighthouse, Welcome Arch, Hillside Village):** **Detailed Stepped Micro-Voxel** (stepped ledges, chunky timber frames, pitched roofs, 3–5 colour tones per material family) — harmonizes seamlessly with `S.S. Mayday` and our Chunky Stud UI.
   - **Organic & Hero Formations (Cliffs, Coastal Islands, Reefs, Split Shipwreck, Sea-Stack Arches/Pillars, Naval Sea Mines):** **Sculpted Stylized Faceted Meshes in Blender** (`< 4,500 tris` each, verified via `ropilot.check_model()` + `ropilot_blender_screenshot()`).
2. **Living Archipelago Corridor (3-Layer Depth — Never Empty Horizon):**
   - **Layer 1 — Playable Channel (`X = -150` to `+150`):** Readable navigable water, sculpted reefs, channel buoys, sail-through set-pieces, Golden Salvage, shootable Sea Mines.
   - **Layer 2 — Flanking Coastal Framing (`X = ±160` to `±340`):** Varied enclosure rhythm across 4 Acts (Open Bay → Narrowing Wreck Strait → Towering 180–260 stud Sea-Stack Gorge → Wide Illuminated Harbor Basin).
   - **Layer 3 — Parallax Horizon Silhouettes (`X = ±450` to `±750`):** Distant stepped volcanic peaks, outer islands, and far-off lighthouses so the horizon is never a flat blue line.
3. **Three Scales Everywhere (Macro → Meso → Micro):**
   - **Macro (`120–260+ stud`):** Grand Destination Lighthouse (`180 stud`), Fork Cliff Island (`220 stud`), Twin Sea-Stack Arches (`160–210 stud`), Split Leviathan Wreck (`140 stud` hull halves), Harbor Breakwaters (`350 stud`), Departure Gantry Cranes (`65 stud`).
   - **Meso (`20–80 stud`):** Harbor warehouses, docked sister cargo ship, tilted beacon tower, sculpted basalt reef clusters, coastal islets, ancient lantern pillars, wooden wharf piers.
   - **Micro (`≤ 15 stud`):** Warm harbor lanterns, bollards, stacked cargo crates/barrels, festive bunting strings, driftwood, white reef foam collars, bobbing bell buoys, sea mines.

---

## 2. World Map Overview (`Z = 0` → `Z = -4,800`)

```
  Z = -4,800  ╔══════════════════════════════════════════════════════════════╗
              ║  ACT 4: GRAND LIGHTHOUSE HARBOR (79% - 100% | Z=-3800..-4800)║
              ║  [350st Stone Breakwaters] + [180st Grand Rotating Lighthouse]║
              ║  [Hillside Port Village] + [Festive Welcome Arch + Flares!]  ║
  Z = -3,800  ╠══════════════════════════════════════════════════════════════╣
              ║  ACT 3: ABYSSAL SEA-STACK FORK (42% - 79% | Z=-2000..-3800)  ║
              ║   ◀ RISKY (X=-95)            │   SAFE DETOUR (X=+95) ▶       ║
              ║   [Twin Sea-Stack Arch]      │   [High Cliff Channel]        ║
              ║   [3x Golden Salvage]        │   [Green-Lantern Stone Pillars]║
              ║   [Shootable Naval Sea Mines]│   [1x Salvage + Wide Turn]    ║
              ║           [220st Fork Cliff Island + Ruined Beacon]          ║
  Z = -2,000  ╠══════════════════════════════════════════════════════════════╣
              ║  ACT 2: SHIPWRECK STRAIT (17% - 42% | Z=-800..-2000)         ║
              ║  [Split Leviathan Wreck (Sail-Through!)] + [S-Curve Reefs]   ║
              ║  [Tilted Clanging Beacon Tower] + [Floating Debris + Mist]   ║
  Z = -800    ╠══════════════════════════════════════════════════════════════╣
              ║  ACT 1: SUNLIT DEPARTURE PORT (0% - 17% | Z=+140..-800)      ║
              ║  [2-Side Timber Wharfs] + [2x 65st Gantry Cranes]            ║
              ║  [Cargo Warehouses] + [Docked Sister Ship] + [Bay Exit Arch] ║
              ║  [Lush Flanking Islands] + [Early Salvage] + [10% Leak Beat] ║
  Z = +140    ╚══════════════════════════════════════════════════════════════╝
```

---

## 3. Detailed 4-Act Breakdown (Macro / Meso / Micro / Gameplay)

### Act 1 — **Sunlit Departure Port** (`Z = +140` to `-800` | `0% – 17%`)
- **Spatial Rhythm:** Sheltered bustling port basin opening into a bright sunlit bay (`corridor width: 220 → 300 stud`).
- **Macro:** Twin stepped timber wharfs (`X = ±82, Z = +120..-110`), **2× Harbor Gantry Cranes (`65 stud` tall)** looming over the bow, **Bay Exit Channel Gate** (twin stone pierheads with red/green lighthouse beacons at `Z = -180`), and **3 Lush Coastal Cliff Islands** framing `X = -210, +220, -240` + distant parallax hills (`X = ±540`).
- **Meso:** Stepped-roof **Harbor Cargo Warehouses** (red/cream/navy maritime palette), a **Docked Sister Steamship** moored along the Port wharf (`X = -115, Z = +30`), wooden pier fingers, rocky shore shelves.
- **Micro:** Warm bollard lanterns, stacked cargo crates & barrels, hanging dock ropes, red/green bobbing `NauticalBuoy` lane markers, early **Salvage Crate (`Z = -480`)**, circling seagull VFX.
- **Gameplay Beat:** Smooth steering/throttle onboarding + `"RUSTY PIPE BURST!"` (10% onboarding leak).

### Act 2 — **Shipwreck Strait (S-Curve)** (`Z = -800` to `-2,000` | `17% – 42%`)
- **Spatial Rhythm:** Corridor narrows noticeably (`width: 190–210 stud`) with an S-curve channel flanked by jagged cliff walls and half-sunken wreckage.
- **Macro:**
  - **Split Leviathan Wreck (`Z = -1,380`):** A colossal rusted ocean liner snapped cleanly in two — **Bow Half (`X = -78`, tilted `28°`)** and **Stern Half (`X = +82`, tilted `-24°`)** framing a dramatic sail-through chokepoint!
  - **Flanking Dark-Basalt Cliff Walls** (`X = ±220..±280`, height `95–155 stud`) + parallax fog peaks (`X = ±580`).
- **Meso:** **Tilted Clanging Beacon Tower** (`X = +98, Z = -1,050`) with flickering amber strobe & periodic fog-bell SFX; additional **Shipwreck Hulk ribs** on outer bends (`Z = -1,750`); sculpted **Basalt Reef Clusters** (`StylizedReefRock` with white foam collars).
- **Micro:** Floating driftwood planks, broken crates, red/green flashing bell buoys marking the S-curve apex, low-drifting sea mist particles.
- **Gameplay Beat:** Active S-curve helm work + first Chaos Event (*Barnacle Crabs* or *Lightning Squall*).

### Act 3 — **Abyssal Sea-Stack Fork (Safe vs Risky)** (`Z = -2,000` to `-3,800` | `42% – 79%`)
- **Spatial Rhythm:** Dramatic **220-stud Central Fork Cliff Island** (`X = 0, Z = -2,260..-3,460`) splits the sea into two distinct atmospheric passages, framed by towering `180–260 stud` outer sea-stack walls.
- **Centerpiece Landmark:** Fork Cliff topped with a **Ruined Stone Lighthouse** & giant illuminated nautical sign (`◀ RISKY (+3x GOLD) | SAFE DETOUR ▶`) readable from `600+ stud` away.
- **Left Lane — *RISKY* (`X = -95`):**
  - **Twin Sea-Stack Arch (`Z = -2,620` & `Z = -3,120`):** Monumental sculpted rock arches (`175 stud` tall, `125 stud` clear span, `95 stud` ceiling height — ample clearance for the 46-stud smokestack!) the ship sails *directly underneath*!
  - **3× High-Value Golden Salvage Crates** along the slalom.
  - **Shootable Naval Sea Mines (`NavalSeaMine`, 5–6 mines):** Bobbing spiked iron mines with blinking red warning lights! Steer around them **OR shoot them with the Flintlock Pistol** to detonate safely in a water-geyser blast (hitting one with the hull triggers a dramatic mine blast + 1 Hull Leak + knockback!).
- **Right Lane — *SAFE DETOUR* (`X = +95`):**
  - Wider open gorge (`135 stud` navigable width) lined with **Ancient Green-Lantern Sea-Stack Pillars** guiding the bow safely past 1 modest Salvage crate & fewer reefs.
- **Gameplay Beat:** Peak expedition climax (*Abyssal Kraken Boss*, *Lightning Squall*, *Rogue Wave*).

### Act 4 — **Grand Lighthouse Harbor** (`Z = -3,800` to `-4,800` | `79% – 100%`)
- **Spatial Rhythm:** Gorge opens dramatically into a wide, welcoming harbor basin (`320 stud` wide) framed by protective breakwaters and warm golden light cutting through any storm!
- **Macro:**
  - **Grand Destination Lighthouse (`GrandLighthouse`, `X = +128, Z = -4,760`, `180 stud` tall!):** Multi-tier red-and-white striped stone tower + gallery deck + **rotating volumetric warm golden spotlight beam** visible from `1,800+ stud` away (already gleaming as you exit Act 3!).
  - **Twin Stone Breakwater Jetties (`Z = -4,350` to `-4,700`, `X = ±115`):** Stepped masonry walls funneling the ship cleanly toward the finish line.
  - **Tiered Hillside Port Village (`Z = -4,880` to `-5,120`):** Multi-level stepped coastal houses, harbor master's hall, clocktower silhouette, and cliffs behind the dock — making the arrival cutscene look like a real living port!
  - **Celebratory Harbor Welcome Arch (`Z = -4,740`):** Sculpted timber-and-steel triumphal arch spanning the harbor entrance with glowing `"WELCOME TO SAFE HARBOR"` signboard, festive bunting strings, and **Victory Flare Launchers** that fire golden/cyan fireworks when the ship crosses the finish line!
- **Meso & Micro:** Lighthouse keeper's cottage, glowing warm streetlamps along both breakwaters, moored fishing boats, dockside cargo stacks, welcoming harbor bell SFX.

---

## 4. Unified Atmosphere Controller & Layered Biome Grading (`VS08BiomeAtmosphereClient`)

> **CRITICAL ARCHITECTURE RULE (Zero Lighting Conflict):**
> Only **ONE** client-side controller (`UnifiedAtmosphereController`, integrated with `VS06DisasterClient`) is allowed to mutate `Lighting`, `Atmosphere`, and `ColorCorrection`.
> - Remove direct server-side `Lighting.Brightness` / `Lighting.Ambient` mutations from `CrisisSystemsService.luau` (server only replicates state attributes like `VS04_PowerOutage`, `VS06_WeatherMode`, and vessel `Z` progress).
> - **No Sudden `ClockTime` Jumps!** `ClockTime` ONLY flows smoothly forward with voyage distance (`Act 1 → Act 4`).
> - When **Kraken / Storm / Rogue Wave** triggers, the sky does **NOT** jump to night — instead, an **"Abyssal Eclipse / Storm Squall"** overlay blends smoothly (`3.5s` tween) via thickened storm clouds (`Atmosphere.Density`, `Haze`, `Color/Decay`), Abyssal `ColorCorrection` tint, reduced `Brightness`/`OutdoorAmbient`, and **Ship Emergency Floodlights** switching ON. When the event ends, the storm parts smoothly back to the **current active Act's biome profile** (never snapping back to Act 1 morning!).
> - **Mobile Visibility Floor (Kraken Readability):** Even under Act 3 Dusk + Kraken Abyssal Eclipse + Power Outage simultaneously, `Ambient` is clamped above a safe floor (`>= RGB(38, 48, 66)`) while Deck Emergency Floodlights illuminate the bow/flanks and Kraken bioluminescent eyes/weakpoints stay brightly readable.

### Priority Blending Stack (`Base → Weather Overlay → Local Crisis`)
1. **Layer 1 — Base Biome (Vessel `Z` Progress):** Sets `ClockTime`, base `Atmosphere`, `ColorCorrection`, `Ocean WaterColor`, and local ambient audio/VFX.
2. **Layer 2 — Weather / Boss Overlay (`Clear` / `Storm` / `Wave` / `Kraken`):** Multiplies `Brightness`, deepens `Atmosphere.Density/Haze` & storm `Color/Decay`, tints `ColorCorrection`, activates 3D Rain + Ship Floodlights — **leaves `ClockTime` untouched**.
3. **Layer 3 — Local Crisis (`PowerOutage`):** Slightly dims interior/ambient fill (`-0.25 Brightness`) while keeping navigation silhouettes & emergency lanterns readable.

| Act | Distance (`Z`) | `ClockTime` | Sky / Atmosphere Tint | Ocean `WaterColor` | Local Ambient VFX & Audio |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Act 1: Sunlit Port** | `0 → -800` | `10.5` | Crisp tropical blue (`Density 0.24`, warm glare) | Bright Turquoise `(22, 132, 178)` | Seagull ambiance, gentle waves, harbor horn on depart |
| **Act 2: Shipwreck Strait** | `-800 → -2,000` | `15.8` | Cool overcast slate (`Density 0.36`, misty haze) | Deep Slate Teal `(16, 86, 114)` | Low drifting fog wisps, clanging bell buoy SFX |
| **Act 3: Abyssal Fork** | `-2,000 → -3,800` | `17.6` | Dramatic storm-dusk amber/violet (`Density 0.42`) | Dark Abyssal Blue `(11, 52, 86)` | Cliff spray mist, deep howling strait wind SFX |
| **Act 4: Lighthouse Harbor** | `-3,800 → -4,800` | `18.2` | Warm golden-hour beacon glow (`Density 0.30`) | Rich Harbor Navy `(18, 78, 122)` | Warm golden lantern bloom, distant harbor bells, victory flares |

---

## 5. Technical Architecture & 10-Asset Blender Hero MapKit

### Hierarchy (`building-maps` + `roblox-world-builder` Standard)
Existing `Workspace.OceanAndRoute` (if any) will be backed up to `ServerStorage.Backup_LegacyMap` before building:
```
Workspace/
  MaritimeWorld/                   ← MapRoot (Folder, static persistent world)
    Origin                         ← Invisible 1x1 anchor at (0, 0, 0)
    ParallaxHorizon/               ← Layer 3 distant islands & peaks (CanCollide=false)
    Act1_DeparturePort/
      Macro/ | Meso/ | Micro/ | Lighting/ | Gameplay/
    Act2_ShipwreckStrait/
      Macro/ | Meso/ | Micro/ | Lighting/ | Gameplay/
    Act3_SeaStackFork/
      Macro/ | Meso/ | Micro/ | Lighting/ | Gameplay/
    Act4_LighthouseHarbor/
      Macro/ | Meso/ | Micro/ | Lighting/ | Gameplay/
  DynamicRouteProps/               ← Reset per round by ShipBuilderService (Reefs, SeaMines, Salvage)
```

### 10 Blender Hero Meshes (`ReplicatedStorage.Assets.MapKit`)
All built cleanly in Blender (`ropilot.check_model()` + `ropilot_blender_screenshot()` verified, `< 4,500 tris` each, simple `CollisionFidelity = Box/Hull`):
1. `StylizedReefRock` (sculpted basalt reef cluster + foam collar; 3 scale/yaw variants)
2. `NauticalBuoy` (red & green channel buoys with glowing top lantern)
3. `ShipwreckBow` (dramatic snapped front hull + bowsprit for Split Leviathan Wreck)
4. `ShipwreckStern` (tilted rear hull + broken ribs/mast for Split Leviathan & Act 2 bends)
5. `SeaStackArch` (monumental natural rock arch spanning `125+ stud` clear channel)
6. `SeaStackPillar` (towering faceted sea-stack spire `140–240 stud` tall)
7. `NavalSeaMine` (spiked iron sphere mine + red blinking beacon — shootable with Flintlock!)
8. `GrandLighthouse` (`180 stud` striped lighthouse tower + rotating volumetric light cone)
9. `HarborCrane` (`65 stud` maritime gantry crane for Act 1 & Act 4 wharfs)
10. `CoastalCliffIsland` (sculpted terraced island cliff base — varied rotation/scale/sunk height for Act 1–4 islands & parallax horizon)

### Performance & Collision Discipline (60 FPS Mobile Target)
- Every decorative Meso/Micro part: `Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`, `CastShadow = false` (only Macro silhouettes & playable collision reefs cast shadows/collide).
- Post-build verification script (`building-maps` standard): checks `0` unanchored parts, `0` default plastic grey parts, `0` corridor obstructions along the `112-stud` ship's clearance envelope (`X = ±65` clear on straightaways, `125 stud` clear under Twin Arch).

---

## 6. Execution Plan (2 Clean Phases)

- **Phase A (Pacing & Difficulty Tuning):** Implement [PACING_AND_DIFFICULTY_TUNING_SPEC.md](./PACING_AND_DIFFICULTY_TUNING_SPEC.md) (`DifficultyConfig`, `PacingDirectorService` with 3 Forecasts, Breathing Cooldown, Mercy Brake, Limited Boss Overlap, Hybrid Wear-and-Tear, 10-Min Hard Superstorm Timer, 3s Man Overboard + Drop Tool, Shallow 1-Step Cascade) → verify in Play Solo!
- **Phase B (Full Visual World Build):**
  1. Build & verify the **10 Blender Hero MapKit Meshes** (`ReplicatedStorage.Assets.MapKit`).
  2. Build `Workspace.MaritimeWorld` across all **6 `building-maps` phases** (Act 1 Port → Act 2 Shipwreck Strait → Act 3 Sea-Stack Fork + Shootable Sea Mines → Act 4 Grand Lighthouse Harbor + Hillside Village + Parallax Horizon).
  3. Wire `ShipBuilderService.luau` (preserve static `MaritimeWorld`, respawn only dynamic Reefs/SeaMines/Salvage per round + Flintlock Sea Mine detonation!) + `VS08BiomeAtmosphereClient.client.luau` (4-Act client-side lighting/ocean/ambience tweening + Victory Flares!).
  4. Run Post-Build Validation Script + 3-Distance Screenshot QA (Far / Play / Close) + Full Play Solo Run → Save to Cloud & Push to PR #15!
