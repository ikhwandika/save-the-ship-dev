# SAVE THE SHIP! — UI/UX Style Guide (`Sleek Tactical-Maritime`)

**Status:** `APPROVED BY OWNER (CR-04 — 2026-12-16)` *(replaces earlier Maritime Cartoon Hybrid direction)*  
**Design System & Figma Rules:** [`FIGMA_DESIGN_SYSTEM_RULES.md`](FIGMA_DESIGN_SYSTEM_RULES.md)  
**Production Pipeline:** [`PRODUCTION_PIPELINE.md`](../governance/PRODUCTION_PIPELINE.md) (Figma + Roblox UI Kits → FigBloxUI / UILint / RoImport / RbxUIConnect → Luau wiring)

---

## 1. Design Principles (`Sleek Tactical-Maritime`)

1. **90% Unobstructed Gameplay Viewport:** Minimalist floating HUD with crisp silhouettes and outlined tabular numbers so the ship and hazards always stay center-stage.
2. **Sharp Chamfered Geometry:** Dark semi-transparent panels (`#0F141E` / `#161B26`) with **45° chamfered corners** and **thin `1.5px` Gold (`#E6B84C`) / Cyan (`#38D9F5`) strokes** — no bloated rounded-balloon boxes.
3. **Selective High-Contrast CTAs:** Subtle industrial/maritime stamp accents (`DECK-B`, `BRIDGE`) paired with vibrant colors (`ActionGreen #4FD135`, `HazardRed #E54848`) reserved strictly for critical CTAs and danger states.
4. **Mobile-First Safe Zones:** All buttons `>= 48×48 px` (`1920×1080` reference `UIScale` + `DeviceSafeInsets`), Bottom-Left kept clear for chat, Bottom-Right kept clear for mobile Jump, and QA/Debug tools tucked into a collapsible `[DEV]` pill.

---

## 2. Color Palette & Typography

Full token table and Luau mirror (`UITheme.luau`) are defined in [`FIGMA_DESIGN_SYSTEM_RULES.md §1`](FIGMA_DESIGN_SYSTEM_RULES.md#1-token-definitions).
- **Core Surfaces:** `SurfaceDeep #0F141E` (`0.14`), `SurfacePanel #161B26` (`0.20`), `SurfaceCard #1D2432` (`0.12`)
- **Borders & Accents:** `GoldPrimary #E6B84C` (`1.5px`), `CyanTelemetry #38D9F5`
- **CTAs & Alerts:** `ActionGreen #4FD135`, `HazardRed #E54848`, `WarningAmber #F5A524`
- **Text:** `TextPrimary #F4F7FC`, `TextMuted #96A4BC`, `InkStroke #080B10`

---

## 3. Minimalist Tactical HUD Layout Map

| Anchor Zone | Component | Contents |
|---|---|---|
| **Top-Center** | `HUD_VoyageCompass` | Thin chamfered bar: Zone + Route `%` + `CyanTelemetry` progress fill + `Salvage` & `Water %` / `Leaks` / `Pump` telemetry strip. |
| **Top-Right** | `HUD_DevDrawer` | Small `[DEV]` pill (`SurfacePanel` + `1.5px GoldPrimary` border) expanding a collapsible QA drawer (`Telemetry`, `Test Ragdoll`, `Reset Round`, `Spawn Leak`). |
| **Bottom-Left** | *(Reserved Clear)* | Kept clear (`CR-03`: Roblox native chat handles crew communication). |
| **Bottom-Center** | `HUD_ToolBar` / `HUD_MiniGame` / `HUD_Helm` | Exclusive modal stack: compact Active Tool slot + contextual Action CTA; expands `ToolRackModal` (`Hammer`, `Wrench`, `Extinguisher`, `Bucket`), `HUD_MiniGame`, or `HUD_Helm` one at a time. |
| **Bottom-Right** | *(Reserved Clear)* | Kept unobstructed for Roblox mobile Jump button and camera thumb control. |

---

## 4. Hybrid Tactile 3D Tool & VFX/SFX Spec

All 4 tools are **Blender-authored multi-part 3D models** attached to `RightHand` with `Motor6D` animations, custom VFX, and `/roblox-sfx` verified audio:

| Tool | Target Crisis | Tactile Mechanic | Animation + VFX + SFX |
|---|---|---|---|
| **Extinguisher** | `Fire` | **Aim & Hold** spray onto fire + 3D world progress ring | Hold-aim pose; CO₂ foam cone particles + smoke puff; pressurized *hiss* + *ding* |
| **Hammer** | `Hull Damage` | **Rhythmic Tap / Swing** to nail patch planks | Overhead strike; wood-chip & splash burst; *thunk-nail* + seal *clunk* |
| **Wrench** | `Engine` & `Electrical` | **Thematic Panel** (3-Switch Breaker / Torque Crank) | Wrench-turning pose; blue electric sparks or steam puff; metallic *ratchet* |
| **Bucket** | `Flooding` | **Physical Scoop & Toss** water overboard | Dip-and-heave arc; `CyanTelemetry` water droplet arc; *splash-whoosh* |
| *(Bare Hands)* | `Bilge Pump` | **Valve Crank** (hold/turn pump wheel) | Two-hand valve crank; water-jet/bubble VFX; *valve creak + chug* |
