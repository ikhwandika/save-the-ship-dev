# SAVE THE SHIP! — Vertical Slice Micro-Phase Roadmap

**Status:** `PROPOSED FOR OWNER APPROVAL`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Governance:** Follows the **12-Rule Micro-Scope Protocol** ([`AI_GOVERNANCE.md §4`](../governance/AI_GOVERNANCE.md)) — 1 primary deliverable per phase, explicit in/out scope, observable QA, and **STOP** gate requiring Owner GO before the next phase.  
**Vertical Slice Target (`GDI-L4-Q01`..`Q06`):** 1–6p, 10–15m expedition, 1 ship with **Full Final Art & Custom Animations**, 1 Normal route, **all 5 crisis systems**, Full Ragdoll physics, PONR + Shared Lifeboat, **Developer-Only Internal Playtest** (`L4-Q05`), and **Strict Fun-First Gate** (`L4-Q06`).

---

## Track 1 — Vertical Slice Micro-Phases (`VS-01` .. `VS-10`)

| Phase ID | One Primary Deliverable | Key Dependencies | In Scope (Strict) | Explicit Exclusions | Acceptance Gate |
|---|---|---|---|---|---|
| **`VS-01`** | **Multi-Place Universe Skeleton & Lobby↔Gameplay Teleport** (`ADR-002`) | `ADR-002` approved | Social Dock Lobby shell, Multi-Berth <30s queue, `LobbyPartyService`, `ReserveServer` + `TeleportAsync` retry, Closed Roster + Reconnect Grace, 1-Tap Rematch loop | No ship movement, no crises, no DataStore, no shop | 1–6p party teleports Lobby→Gameplay, rejects unauthorized joiner, reconnects, and 1-Tap Rematch resets cleanly |
| **`VS-02`** | **Compact Multi-Zone Ship Shell & Moving Ship + Full Ragdoll Physics** (`ADR-001`, `L2-Q03`, `L3-Q03`) | `VS-01` | Final-art ship shell (2–3 compact zones), guided world-space movement, **Full Uncapped Ragdoll (1.5–2.5s cap)**, **Thickened Hull Containment Shell + 10 Hz OOB Watchdog**, **`Trove/Maid` round cleanup** | No 5 crises yet, no mini-games, no full ocean VFX | 1–6 clients walk, jump, ragdoll on tilted deck, and recover without falling through hull into void (or trigger fallback decision if fatal); Rematch leaves zero leaked tasks |
| **`VS-03`** | **Ship Helm/Throttle Navigation, Route Split & Floating Salvage** (`L2-Q02`) | `VS-02` | Bridge helm & throttle, **Autopilot Trim (10–15s)**, **Safe vs Risky Route Split**, obstacle/reef collisions, **Floating Salvage crates**, route progress & arrival zone | No crises/flooding, no end-screen awards | Helm steers/throttles within corridor, Autopilot Trim holds course briefly, salvage crates award bonus score |
| **`VS-04`** | **Hull Damage, 2-Stage Progressive Flooding & Bilge Pump/Bucket** (`L2-Q04`, `L2-Q05`) | `VS-02` | `HullFloodingService`, breach points, inflow vs pump/bucket drainage (`0–100%`), visual water level, wet-floor slip trigger | No Engine/Electrical/Fire yet | Breaches raise water level; patching stops inflow; pump/bucket drains water reliably across 1–6p |
| **`VS-05`** | **Engine Failure, Electrical Failure & Fire + Shallow Cascades** (`L2-Q04`, `L3-Q01`) | `VS-03`, `VS-04` | Engine stall, Electrical outage (`BilgePump` OFF + dim lights), Fire station block, 1–2 step readable cascades, `10 Hz` sim tick + snapshot/diff sync | No mini-game UI polish yet (simple server trigger test first) | All 5 crises trigger, cascade accurately (Electrical→Pump, Fire→Station), and clear when resolved |
| **`VS-06`** | **Interactive Mini-Game UI (Saved Progress) + Tool Roles + Quick-Callouts** (`L1-Q10`, `L2-Q06`, `L2-Q08`, `L3-Q05`) | `VS-04`, `VS-05` | Compact mobile-safe mini-game overlays (5 types, **progress preserved on ragdoll**), instant cancel, single active tool racks + auto-respawn anti-grief, co-op speed boost, cooldown-capped slapstick bump/slip, **1-Tap Quick-Callout Wheel** | No Pacing Director waves, no PONR/Lifeboat | All 5 mini-games completable on PC & mobile touch, progress survives ragdoll, callouts ping 3D icons |
| **`VS-07`** | **4-Act Pacing Director, "BRACE!" Rogue Wave, 1–6p/Solo Scaling & Onboarding** (`L1-Q07`–`Q09`, `L2-Q07`, `L2-Q11`, `L5-Q02`) | `VS-06` | **4-Act Expedition Pacing (`0–13m`)**, **"BRACE FOR IMPACT!" 3s Rogue Wave + Brace Handles**, Zero-Text-Wall first light incident + 3D Hazard Icons, Solo scaling + limited auto-assist, disconnect auto-scale | No PONR/Lifeboat, no Shop/Quests | 1p Solo and 6p crews experience balanced 4-act pacing; braced players hold fast while unbraced ragdoll |
| **`VS-08`** | **Clear PONR, Shared Lifeboat & Maritime Newspaper End-Screen** (`L1-Q04`–`Q05`, `L2-Q09`–`Q10`, `L2-Q12`, `L5-Q01`) | `VS-07` | Atomic PONR lock (`100%`), `25s` drowning countdown, Shared Lifeboat auto-launch, idempotent `roundTxId`, **Maritime Front-Page Newspaper End-Screen** (crew pose + Tiered Rating + Fun Slapstick Awards) | No DataStore persistence, no Robux monetization | Ship loss triggers irreversible PONR; Shared Lifeboat launches anti-grief; Win/Partial Save/Lost settle atomically |
| **`VS-09`** | **3-Tier Game Feel Bus, Art/Ocean Polish, Mobile Low-Settings & Accessibility** (`L1-Q12`, `L3-Q06`, `L4-Q03`, `L5-Q08`) | `VS-08` | Unified `feedback(tier, pos)` (camera `trauma^2` shake, squash/stretch), PC-First ocean/weather VFX, custom slapstick animations, Aggressive Mobile Low-Settings tier (3D icons preserved), **Settings (Shake 0–100%, Reduce Flashing, WCAG ≤3 flashes/s)**, `AnalyticsService` events | No DataStore/Shop/Voyage Pass | Mobile Low-Settings runs smoothly without losing hazard visibility; accessibility toggles work; `AnalyticsService` logs funnel & balance events |
| **`VS-10`** | **Developer Internal Playtest, Regression Pass & Strict Fun-First Gate** (`L4-Q05`, `L4-Q06`) | `VS-09` | Full 1p & multi-client internal playtest, mobile check, security/anti-grief check, GO / ITERATE / PIVOT evaluation | No post-VS expansion until `VS-10 GO` | Owner signs off **VS-10 GO** (or orders ITERATE / PIVOT via CR) |

---

## Track 2 — Post-VS Production Roadmap (`LOCKED UNTIL VS-10 GO`)

No task below may start until **`VS-10` passes the Strict Fun-First Gate (`GDI-L4-Q06`)**:
1. **Persistence & Security Foundation:** `DataStoreProfileService` (session-lock, idempotent transactions, `BindToClose` flush).
2. **Retention & Community:** Daily/Weekly Crew Quests, Cosmetic Collection Catalog, Voyage Pass (Season Track), Roblox Group & Code Redeem (`L5-Q04`, `L5-Q07`).
3. **Co-op Balanced P2W + Maximized Monetization Suite:** Gamepasses & DevProducts (`L5-Q05`) + mandatory Receipt QA before setting `MonetizationEnabled = true`.
4. **Content & LiveOps Scale:** Additional routes, ships, Hard/Storm modes, Bi-Weekly Modular Drops & Monthly Events (`L5-Q06`).
