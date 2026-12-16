# Pacing Director, Cause-and-Effect & Difficulty Upscaling Spec (LOCKED)

> **Status:** Locked via `/grill-me lengkap` (5/5 branches) — Awaiting Owner `GO`
> **Single Source of Truth:** `src/ReplicatedStorage/Shared/DifficultyConfig.luau` (ZERO hardcoded solo/difficulty multipliers in services!)

---

## 1. Cause-and-Effect Crisis Philosophy (Hybrid)

- **Primary Rule:** Every ship crisis stems from a visible, readable physical cause:
  - **Reef Hit** -> `Hull Breach` + jolt ragdoll
  - **OVERDRIVE Boiler Heat = 100%** -> `Engine Fault` (+50% `Fire`)
  - **Lightning Squall** -> `Fire` or `Electrical`
  - **Rogue Wave** -> unbraced ragdoll + 35% `Hull Breach`
  - **Barnacle Crabs** -> `Electrical` sabotage if ignored
  - **Abyssal Kraken Slam** -> `Hull Breach` or `Engine Fault`
  - **High Flooding (`>= 65%`)** -> electrical panel short-circuit risk
- **Act 1 Onboarding (`10%`):** 1 gentle breach with clear story banner `"RUSTY PIPE BURST BELOW DECK! PRESS [F] AUTO & PATCH!"`.
- **Light Wear-and-Tear Failsafe:** Only fires if no technical crisis happened for `WearAndTearSec` (`60s` Normal / `42s` Hard / `28s` Storm), `activeThreats < maxThreats`, AND `WaterLevel < MercyWaterThreshold`, with a readable banner (`"OLD ENGINE STRAINED!"` / `"LOOSE WIRING SPARKED!"`).

---

## 2. Random Chaos Pacing, Breathing Room & Mutual Exclusion

- **Lane Independence:** Safe vs Risky fork controls reef density & salvage reward; ocean chaos events stay unpredictably randomized across Acts 2–4.
- **Breathing Cooldown (`BreathingCooldownSec`):** After any major event (Kraken, Rogue Wave, Lightning Squall, Crab Wave) ends, Pacing Director enforces a calm recovery window (`20s` Normal / `12s` Hard / `6s` Storm).
- **Mercy Brake (`MercyWaterThreshold`):** If `WaterLevel >= MercyWaterThreshold` (`68%` Normal / `82%` Hard / `100%` Storm = OFF), Pacing Director pauses new chaos/wear spawns so Solo players can pump & patch instead of hitting an unfair death spiral.
- **Limited Boss Overlap:**
  - While **Abyssal Kraken** is active: **1 Lightning Squall is allowed** for dramatic storm tension, while **Rogue Wave is held back** when `AllowWaveDuringKraken == false` (`Normal` & `Hard`) and **unleashed** when `true` (`Storm`).

---

## 3. Single-Source Difficulty Scaling Table (`DifficultyConfig.luau`)

| Parameter | **Normal** | **Hard** | **Storm** |
|---|---|---|---|
| `AutopilotSoloSec` / `CoopSec` | **`25s`** / `13s` | `18s` / `13s` | `12s` / `10s` |
| `FloodInflowSoloMult` / `CoopMult` | **`0.50x`** / `1.00x` | `0.75x` / `1.15x` | `0.95x` / `1.30x` |
| `MaxConcurrentSolo` / `Mid` / `Full` | **`2`** / `3` / `4` | `3` / `4` / `5` | `3` / `5` / `6` |
| `BreathingCooldownSec` | **`20s`** | `12s` | `6s` |
| `MercyWaterThreshold` | **`68%`** | `82%` | `100%` *(OFF)* |
| `WearAndTearSec` | **`60s`** | `42s` | `28s` |
| `KrakenTotalHPSolo` (`+PerExtraPlayer`) | **`12 HP`** (`+4`) | `16 HP` (`+5`) | `20 HP` (`+6`) |
| `KrakenPhase2CrabsSolo` / `Coop` | **`1`** / `2` | `2` / `2` | `2` / `3` |
| `KrakenSlamIntervalSec` | **`12.0s`** | `9.5s` | `8.0s` |
| `RogueWaveTelegraphSec` | **`4.5s`** | `3.8s` | `3.2s` |
| `AllowWaveDuringKraken` | **`false`** | `false` | **`true`** |

---

## 4. Implementation Scope (All Services Read From `DifficultyConfig`)

1. **`DifficultyConfig.luau`:** Upgrade preset schema with all parameters & helper getters (`GetAutopilotDuration`, `GetFloodInflowMult`, `GetKrakenTotalHP`, `GetPhase2CrabCount`).
2. **`PacingDirectorService.luau`:** Implement `BreathingCooldown`, `MercyBrake`, `Limited Boss Overlap` (`AllowWaveDuringKraken`), `Hybrid Wear-and-Tear` (`60s` Normal with clear cause banner), and `SetDifficulty` / workspace attribute `VS06_Difficulty`.
3. **`HullFloodingService.luau`:** Read `DifficultyConfig.GetFloodInflowMult(preset, pCount)` directly (remove hardcoded `0.55`).
4. **`NavigationService.luau`:** Read `DifficultyConfig.GetAutopilotDuration(preset, pCount)` directly (`25s` Solo Normal!).
5. **`MonsterEventService.luau`:** Read `DifficultyConfig.GetKrakenTotalHP` (`12 HP` Solo Normal) & `GetPhase2CrabCount` (`1` Solo / `2` Co-op) directly (remove hardcoded `* 2` and `2`).

---

## 5. Deep Systemic Rules (Locked via Questions 6–10)

- **Shallow 1-Step Cascade (8s Warning):** Max 1-hop domino (`Water >= 65%` -> 8s warning -> `Electrical` short-circuit; `Electrical` off -> `Bilge Pump` disabled; `Fire` -> blocks its station). Zero runaway 3-step chain reactions in Normal.
- **10-Minute Hard Voyage Timer (*Superstorm Closing In!*):**
  - Clear countdown in HUD (`STORM FRONT: 10:00`).
  - Staged audiovisual warnings at **`3:00`**, **`1:00`**, and **`0:30`** (*"⚠ SUPERSTORM CLOSING IN — 1:00 LEFT TO REACH HARBOR!"*).
  - Prevents infinite `STOP` parking and creates a natural tactical incentive to use **`OVERDRIVE`**. If timer reaches `0:00`, the superstorm triggers PONR!
- **3-Second "Man Overboard!" Rescue Pull + Drop Tool:**
  - Falling overboard before PONR pulls the player back on deck after 3.0s (`"MAN OVERBOARD! PULLED ABOARD!"`) with wet splash vignette & returns held tool to the rack — meaningful punishment for failing Brace without Solo insta-death.
- **3 Voyage Forecasts (Rolled per Round & Announced at Start):**
  1. `SQUALL WATCH`: Higher Lightning Squall & Rogue Wave frequency.
  2. `CRAB MIGRATION`: More frequent Barnacle Crab Raider waves.
  3. `ABYSSAL HUNT`: Abyssal Kraken rises earlier & feels more aggressive.
- **4-Act Progressive Maritime Biomes:** Synchronized with [`ROUTE_AND_VISUAL_MAP_SPEC.md`](./ROUTE_AND_VISUAL_MAP_SPEC.md).
