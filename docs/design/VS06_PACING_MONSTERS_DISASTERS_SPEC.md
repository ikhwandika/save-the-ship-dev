# SAVE THE SHIP! — `VS-06` Blueprint Specification
**4-Act Pacing Director, Permanent Harpoon Slot `[2]`, 2 Sea Monsters, Lightning Squall + Rogue Wave `"BRACE!"`, & Difficulty Architecture**

- **Status:** `LOCKED — READY FOR VS-06 GO`
- **Target Branch:** `feat/vs-06-pacing-monsters-disasters` (PR #13)
- **Rules Enforced:**
  - All UI authored physically in `StarterGui` using **Chunky Stud Style** (`/roblox-ui-genre-studs`, `FredokaOne`, `#121212` borders, 3D lips, stud tiles).
  - All 3D models & R15 animations authored in **Blender** (`PRODUCTION_PIPELINE.md`).
  - All SFX verified `IsLoaded = true` in Roblox Studio (`/roblox-sfx`).
  - **Feel Nahkoda** (spinning 3D wheel, Captain Bridge Cam, telegraph SFX) intentionally deferred to a dedicated mini-pass after `VS-06`.

---

## 1. Data-Driven Difficulty & 1–6p Auto-Scaling (`DifficultyConfig.luau`)
Built data-driven from day one so future **Normal / Hard / Storm** modes require zero refactor:

| Parameter | `Normal` (Default) | `Hard` | `Storm` |
|---|---|---|---|
| `MaxConcurrentThreats` (Solo / 2–3p / 4–6p) | `2 / 3 / 4` | `3 / 4 / 5` | `3 / 5 / 6` |
| `MaxKrakenTentacles` (Solo / Co-op) | `1 / 2` | `2 / 2` | `2 / 2` |
| `KrakenWeakpointHP` (per player scale) | `3 + 1*(n-1)` | `4 + 1*(n-1)` | `5 + 1*(n-1)` |
| `CrabCountPerWave` (Solo / 2–3p / 4–6p) | `1 / 2 / 3` | `2 / 3 / 4` | `2 / 4 / 5` |
| `CrisisIntervalMult` (Solo / Co-op) | `1.35x / 1.0x` | `1.0x / 0.8x` | `0.85x / 0.65x` |
| `FloodInflowMult` (Solo / Co-op) | `0.70x / 1.0x` | `0.90x / 1.15x` | `1.0x / 1.30x` |
| `RogueWaveTelegraphSec` | `3.2s` | `2.8s` | `2.4s` |

- **Disconnect Auto-Scale:** Recalculates active crew count `n` on `PlayerRemoving` / `PlayerAdded` automatically.

---

## 2. Permanent 2-Slot Custom Equipment & Tiered Weapon Architecture (`WeaponRegistry.luau`)
Built data-driven from day one so future Shop/Economy/Gamepass weapon tiers plug in cleanly with zero code rewrite:

| Tier | Weapon ID | Status | Damage | Mag | Reload | Fire Rate | Special / Role |
|---|---|---|---|---|---|---|---|
| **Tier 1 (Starter)** | **`FlintlockPistol`** | **Built in `VS-06`** | `1` | `6` | `1.5s` | `0.48s` | Classic Pirate Flintlock (wood & brass, iron shot + white black-powder smoke puff) |
| **Tier 2 (Shop)** | `FlarePistol` | Post-VS Economy | `1.5` | `6` | `1.3s` | `0.42s` | Bright glowing flare trail + bonus burn on Kraken |
| **Tier 3 (Shop)** | `HarpoonLauncher` | Post-VS Economy | `3` | `5` | `1.2s` | `0.65s` | Heavy high-knockback harpoon + weakpoint bonus |
| **Tier 4 (Premium)** | `TeslaHarpoon` | Post-VS Gamepass | `3.5` | `10` | `1.0s` | `0.50s` | Chain-zap nearby Giant Crabs |

- **Ammo & Reload Loop:** **Magazine + Fast Auto-Reload + Unlimited Reserve** (`6/6` on `FlintlockPistol`, `1.5s` reload, manual reload `[R]` or automatic at `0`, live ammo counter + reload bar in Slot `[2]` Chunky Stud dock). Never softlocks Solo players while keeping reload tension & clear upgrade value for higher tiers.
- **UI (`StarterGui.VS05_ToolHUD` upgrade):** Chunky Stud 2-slot bottom-center dock (`[1]` Tool from Rack | `[2]` Equipped Weapon + `6/6` ammo badge) + key `1` / `2` on PC and 1-tap slot swap on Mobile + contextual `FIRE` & `RELOAD` Chunky Stud buttons when Slot `[2]` is active.
- **3D Model & Animation (Blender):** **Classic Pirate Flintlock Pistol** (`ReplicatedStorage.Tools.FlintlockPistol` — carved wooden grip, brass trim, steel barrel) + R15 Blender `Anim_Pistol_Aim` & `Anim_Pistol_Fire` (arms forward, crisp flintlock recoil kick).
- **Aim & Combat Feel:** **Raycast Aim + Soft Aim-Assist Otomatis** (fires toward cursor/camera center with gentle magnetic lock onto Kraken Weakpoints & Giant Crabs inside a forgiving cone).
- **VFX & SFX:** Yellow flintlock spark + white black-powder smoke puff at muzzle, fast iron shot trail, weakpoint hit burst + hit-marker pop (`HIT!`), verified Creator Store SFX (`pistol_fire`, `pistol_reload`, `pistol_hit`).

---

## 3. Two Sea Monsters (High-Stakes + Slapstick)

### A. Kraken Tentacle Grapple (`Kraken_Tentacle`)
- **3D Model (Blender):** Stylized curved maritime Kraken tentacle with suction cups + bright neon pulsing **Weakpoint Orb**.
- **Behavior & High-Stakes Impact:**
  - Emerges from ocean and wraps port/starboard hull (`1` tentacle in Normal Solo, up to `2` in Co-op / Hard / Storm).
  - Slows ship to `35%` speed and adds heavy hull list bias.
  - Every `12s` performs a **1.5s Telegraphed Deck Slam** (raises high + glowing red impact ring on deck): hits unbraced players with ragdoll AND can trigger **1 Hull Breach or Engine Fault** if left uncontested!
  - Shooting the glowing Weakpoint with Harpoon (`HP` scaled to crew) severs/repels the tentacle into a massive ocean splash + bonus Salvage score (`+75`).

### B. Giant Crab Boarders (`Crab_Boarder`)
- **3D Model (Blender):** Stylized red-orange maritime Giant Crab with oversized claws & sideways scuttle animation.
- **Behavior & High-Stakes Impact:**
  - Climbs onto the upper/lower deck in waves (`1–3` crabs in Normal).
  - Targets either repairing players (light claw bump/interrupt) OR active **Electrical / Pump** stations (sabotages/triggers fault if ignored for `16s`) OR steals `1` Salvage.
  - Takes `2–3` Harpoon hits (with slapstick knockback per shot) → launched ragdoll overboard into a splash + `+40` bonus score!

---

## 4. Natural Disasters — Lightning Squall & Rogue Wave `"BRACE!"`
- **Weather Transition:** Dynamic storm sky (`Atmosphere` darkening + rain particle curtain around ship + thunder rumble SFX).
- **Lightning Squall:** Spawns glowing electric-blue **2.0s Telegraph Ring** on the upper deck → 3D Lightning `Beam` strike + thunder crack + ragdoll knockback inside ring + chance to ignite **Fire** or trip **Electrical**!
- **Rogue Wave `"BRACE FOR IMPACT!"`:**
  - `3s` countdown alert in physical **`StarterGui.VS06_DisasterHUD`** (Chunky Stud flashing amber/red banner `BRACE FOR IMPACT! 3..2..1` + emergency horn/siren SFX) while a giant stylized 3D wave wall approaches the ship's beam.
  - **Hybrid Rail-Magnet Brace:** All deck railings, interior posts, and helm glow bright gold during the warning. Being near any rail/post pops a big Chunky Stud **`HOLD BRACE! [E]`** button (right-thumb zone + `E` key).
  - **Outcome:** Braced players hold fast (`0` ragdoll, dramatic camera rumble); unbraced players get swept across the deck in full ragdoll (`1.5–2.5s`) as the ship rolls dramatically!

---

## 5. 4-Act Expedition Pacing Director (`0–4,800 stud` / ±6–8 min)
- **Act 1 — `BAY` (`0–17%`, ~1m):** Calm departure + **1 early Salvage crate at `Z = -480`** + *Zero-Text-Wall Onboarding* (1 gentle Hull Breach with pulsing 3D icon so crew learns Tool Rack → Patch loop immediately).
- **Act 2 — `S-CURVE` (`17–42%`, ~1m40s):** Technical crises begin (Leak / Engine / Electrical) + **First Chaos Event** (*Giant Crab Boarders* or *Lightning Squall*).
- **Act 3 — `RISKY / SAFE FORK` (`42–79%`, ~2m30s):** Peak Storm — **Kraken Tentacle Grapple** + **Rogue Wave `"BRACE!"`** + technical crises respecting `DifficultyConfig.MaxConcurrentThreats`.
- **Act 4 — `SPRINT` (`79–100%`, ~1m20s):** Final high-energy push to Harbor (1 climactic threat wave, then clean arrival into `HARBOR REACHED!`).
