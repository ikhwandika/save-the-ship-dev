# SAVE THE SHIP! — End-to-End Voyage Flow & Signposting Spec (LOCKED)

> **Status:** **LOCKED** (Tahap 1 Audit Approved + 5/5 `/grill-me` Decisions Locked — Ready for Tahap 2 Implementation)
> **Design Pillars:** `/roblox-game-design` (Kinesthetic FTUE, Kishōtenketsu 4-Act Arc, Invisible Hand, Anti-Grind) · `/game-loop` (Zero Dead Time, Shareable Climax) · `/game-feel` (Tiered Juice, Non-Fatiguing Alarms)

---

## 1. End-to-End Player Journey (`0:00 Spawn` → `Destination Harbor Docking`)

```
[0. DOCKED (Act 1 Port)]
  • Ship moored at Act 1 Wharf (mooring lines + gangplank down, Throttle = 0% STOP).
  • Storm Timer (10:00) & Pacing Director PAUSED.
  • Golden Smart Beam + Objective Pill: "BOARD THE BRIDGE [E] & PUSH THROTTLE TO CAST OFF!"
  • Trigger: Helmsman pushes Throttle > 10% (OR 25s gentle co-op fallback).
  • CAST OFF JUICE: Mooring lines snap, gangplank retracts, Ship Horn blasts + smokestack steam puff,
    Voyage Forecast banner rolls in (SQUALL WATCH / CRAB MIGRATION / ABYSSAL HUNT), Storm Timer starts!
         │
         ▼
[1. ACT 1 — SUNLIT PORT BAY (0%–17% | Kishōtenketsu: Ki — Safe Intro)]
  • Invisible Hand Salvage (+75) at Z=-320, X=+28 teaches steering & pickup juice right past Bay Exit Gate.
  • 10% Onboarding Leak ("RUSTY PIPE BURST!"): Smart Redirect Beam guides:
    (a) If at Helm (Solo) → highlight AUTO [F] (25s);
    (b) If missing Hammer → Beam points to nearest Col_ToolRack first;
    (c) Once Hammer equipped → Beam + AlwaysOnTop Billboard point down stairs to Breach!
  • Completing first patch awards "+50 QUICK CREW!" micro-reward & points to Bilge Pump if water >= 10%.
         │
         ▼
[2. ACT 2 — SHIPWRECK STRAIT (17%–42% | Kishōtenketsu: Shō — Development)]
  • Active S-Curve steering through Split Leviathan Wreck + Tilted Clanging Beacon.
  • First Chaos Event (Crabs / Lightning Squall, weighted by Forecast).
  • Between-Crisis Core Loop:
    - Boiler Vent Valve [E] near Engine Boiler dumps -35% Boiler Heat (steam blast + SFX) to synergize OVERDRIVE!
    - Shootable Floating Supply Barrels (Flintlock [2] or ship graze) -> +40 Gold & -10% Water/Heat burst!
         │
         ▼
[3. ACT 3 — ABYSSAL SEA-STACK FORK (42%–79% | Kishōtenketsu: Ten — Twist)]
  • Fork choice: ◀ RISKY (Twin Sea-Stack Arch + 3x Golden Salvage + 5 Shootable Sea Mines) vs SAFE DETOUR ▶.
  • Peak Climax: Abyssal Kraken Boss (Abyssal Eclipse lighting + Floodlights, no sudden night jump!) + Rogue Wave.
  • If Water >= 100% or Superstorm Timer hits 0:00 -> PONR Evacuation (Red Beam to Stern Lifeboat & Golden Chest).
         │
         ▼
[4. ACT 4 — GRAND LIGHTHOUSE HARBOR (79%–100% | Kishōtenketsu: Ketsu — Conclusion)]
  • At 80%: Lighthouse horn & rotating golden beam guide bow into the 350-stud Breakwater.
  • At 92%: Glowing Green BERTH ZONE activates in front of the Welcome Arch!
  • Crossing Finish Line (Z = -4,800):
    - Controlled Speed <= 9 st/s  -> "+200 SMOOTH BERTH!" + Victory Flares + Harbor Horn!
    - Full Speed > 9 st/s         -> Slapstick "+50 CRASH DOCKED!" (wood crunch + funny crew jolt + STILL WIN!) + Victory Flares!
  • Rolls into 2-Shot Harbor Win Cutscene → THE HARBOR CHRONICLE Newspaper → Co-op "SAIL AGAIN!" → Resets cleanly to DOCKED!
```

---

## 2. Locked Signposting Architecture (Tahap 2 Implementation Plan)

### A. Adaptive Smart Signposting (`SignpostingClient.client.luau`)
- **Always Active (All Acts):**
  - Upgrade all crisis `BillboardGui`s (`! LEAK`, `! ENGINE`, `! POWER`, `! FIRE`) to **`AlwaysOnTop = true`** with live distance readout (`"! LEAK • 24m"`).
  - `Highlight` (`DepthMode.AlwaysOnTop`) on active crisis stations & `Col_BilgePump` (when `Water >= 20%`, pump OFF, power ON).
  - Physical **`StarterGui.VS02_RouteHUD.ObjectivePill`** (Chunky Stud style, top-center below compass, never overlaps `TopAlertPill`) showing the single highest-priority next action.
  - **Dynamic Local `ProximityPrompt` Hints:** Automatically adjusts `ActionText` on the client when the player lacks the required tool (e.g., `"Need Hammer — Grab at Tool Rack"` vs `"[E] Patch Breach"`).
- **Adaptive Smart Redirect `Beam` (Shown ONLY when needed so screen stays clean):**
  - Active during: **`DOCKED`**, **Act 1 Onboarding**, **Missing Required Tool** (points to nearest `Col_ToolRack` first, then flips to crisis!), and **Critical Emergencies** (`Water >= 60%`, `Electrified Water`, `PONR Lifeboat`).
  - Automatically hides once the player has the right tool during normal mid-voyage crises.

### B. Diegetic & Environmental Cues (Non-Fatiguing Tiered Audio)
- **Diegetic Cockpit Status Panel (`SurfaceGui` mounted on Bridge Console):** 4 crisp status lamps (`HULL`, `ENG`, `PWR`, `FIRE`) — steady green when OK, pulsing red/amber when active — readable directly while steering!
- **Electrified Bilge Water (`VS05_ElectrifiedWater = true`):** Blue electric spark `ParticleEmitter` across `FloodWaterVolumes` + warning cue `"FIX BREAKER FIRST — WATER ELECTRIFIED!"`.
- **Boiler Overheat (`>= 75%`):** Smokestack exhaust shifts orange-red + soft steam-valve warning hiss above `85%`.
- **Tiered Spatial Alarms:** Short crisp alert chime/klaxon *once* when a new crisis triggers (never an annoying continuous loop); gentle warning pulse only during `PONR` and `Boiler Heat >= 85%`.

### C. Between-Crisis Mechanics (Server-Authoritative)
- **Boiler Vent Valve (`Col_EngineBoiler` secondary prompt `Vent Steam [E]`):** Available when `VS08_BoilerHeat >= 25%` and Engine is online; vents `-35%` Boiler Heat immediately with pressurized steam burst VFX & SFX (6s cooldown).
- **Shootable Supply Barrels (`RouteCourse.SupplyBarrels`):** 6 floating barrels along Acts 1–3; shooting with Flintlock `[2]` (or grazing with the hull) bursts them into planks + water spray for **`+40 Gold`**, **`-10% Water`**, and **`-20% Boiler Heat`**!

### D. Client vs Server Separation
- **Server (`VoyageSessionService`, `NavigationService`, `ShipBuilderService`, `CrisisSystemsService`, `HullFloodingService`):**
  - Owns `DOCKED` → `VOYAGE` → `ARRIVED` state machine, mooring lines/gangplank visual toggle, 25s fallback cast-off, `Smooth Berth` vs `Crash Docked` bonus, `Boiler Vent Valve`, `SupplyBarrels` hit/pickup validation, and replicates lightweight state attributes (`VS08_VoyagePhase`, `VS08_DockingGrade`, `VS08_ActiveCrises`).
- **Client (`SignpostingClient.client.luau` + `VS02HelmClient` + `VS02RouteHUD`):**
  - Owns all `Beam`, `Highlight`, `AlwaysOnTop` distance labels, `SurfaceGui` cockpit panel updates, dynamic local `ProximityPrompt` tool hints, electrified water sparks, Victory Flares, and `ObjectivePill` UI. Auto-cleans all cues when crises resolve or round resets.
