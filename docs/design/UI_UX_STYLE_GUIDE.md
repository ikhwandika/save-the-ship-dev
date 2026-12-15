# SAVE THE SHIP! — UI/UX Style Guide (`Clean Floating-Icon Arcade`)

**Status:** `APPROVED BY OWNER (CR-05 — 2026-12-16)` *(replaces Sleek Tactical-Maritime)*  
**Design System & Figma Rules:** [`FIGMA_DESIGN_SYSTEM_RULES.md`](FIGMA_DESIGN_SYSTEM_RULES.md)  
**Production Pipeline:** [`PRODUCTION_PIPELINE.md`](../governance/PRODUCTION_PIPELINE.md) (Figma + Roblox UI Kits → FigBloxUI / UILint / RoImport / RbxUIConnect → Luau wiring)

---

## 1. Design Principles (`Clean Floating-Icon Arcade`)

Inspired by *Steal an Egg* + Ref 1:

1. **Zero-Box Floating Gameplay HUD:** During active sailing, status indicators (`Water %`, `Salvage`, `Fire`, `Leak`) float directly on screen as **crisp illustrated icons + bold outlined numbers** — no dark boxes or heavy panels cluttering the ship.
2. **Floating Minimalist Route Strip:** Top-Center holds a slim glossy sky-blue progress bar with a moving Ship `ICON_SLOT` badge and bold outlined zone/percentage text.
3. **Bright Frosted / Ocean Light-Glass Modals:** Pop-up modals (`ToolRackModal`, `HUD_MiniGame`, `HUD_Helm`, future Shop) use a bright white-to-ice-blue gradient (`#F7FBFF` → `#D9EEFF`), crisp white/ocean-blue `3px` rim, soft drop shadow, and **glossy 3D beveled buttons** (`Green`, `Orange`, `Red`).
4. **Drop-In Icon Slots (`64×64`–`72×72`):** Every HUD badge and modal card provides a named `ICON_SLOT` ready for the Owner's curated Roblox/itch.io icon pack (never plain text-only tiles).
5. **Mobile-First Safe Zones:** All interactive buttons `>= 48×48 px` (`1920×1080` reference `UIScale` + `DeviceSafeInsets`), Bottom-Left kept clear for chat, Bottom-Right kept clear for mobile Jump, and QA/Debug tools tucked into a compact `[DEV]` pill.

---

## 2. Color Palette & Typography

Full token table and Luau mirror (`UITheme.luau`) are defined in [`FIGMA_DESIGN_SYSTEM_RULES.md §1`](FIGMA_DESIGN_SYSTEM_RULES.md#1-token-definitions).
- **Light-Glass Modals:** `GlassTop #F7FBFF` → `GlassBottom #D9EEFF`, `OceanBorder #3BA4E8`, `WhiteRim #FFFFFF`
- **Floating Route & Bars:** `SkyFill #28C2FF`, `TrackNavy #1A3A5C`
- **3D Glossy Buttons:** `GlossGreen #3CD148` / `#23992E`, `GlossOrange #FF8A2B` / `#C95B0C`, `GlossRed #F24949` / `#B82222`
- **Typography:** `InkNavy #142B47` (inside light-glass modals), `White #FFFFFF` with thick `InkNavy` outline (floating HUD numbers)

---

## 3. Clean Floating-Icon HUD Layout Map

| Anchor Zone | Component | Contents |
|---|---|---|
| **Top-Center** | `HUD_VoyageCompass` | Bare outlined `S-CURVE  42%` + slim glossy `SkyFill` progress bar with moving Ship `ICON_SLOT`. |
| **Left-Side** | `HUD_LeftStatusIcons` | Bare floating vertical stack (no box): `ICON_SLOT_Water` (`18%`), `ICON_SLOT_Salvage` (`2`), and conditional `ICON_SLOT_Fire` / `ICON_SLOT_Leak` (visible ONLY when active). |
| **Top-Right** | `HUD_DevDrawer` | Compact frosted `[DEV]` pill expanding a collapsible QA drawer (`Telemetry`, `Test Ragdoll`, `Reset Round`, `Spawn Leak`). |
| **Bottom-Left** | *(Reserved Clear)* | Kept clear (`CR-03`: Roblox native chat handles crew communication). |
| **Bottom-Center** | `HUD_ToolBar` / `HUD_MiniGame` / `HUD_Helm` | Compact frosted Active Tool bar + Bright Frosted/Ocean Light-Glass modal stack (`ToolRackModal`, `HUD_MiniGame`, `HUD_Helm` one at a time). |
| **Bottom-Right** | *(Reserved Clear)* | Kept unobstructed for Roblox mobile Jump button and camera thumb control. |

---

## 4. Hybrid Tactile 3D Tool & VFX/SFX Spec

All 4 tools are **Blender-authored multi-part 3D models** attached to `RightHand` with `Motor6D` animations, custom VFX, and `/roblox-sfx` verified audio:

| Tool | Target Crisis | Tactile Mechanic | Animation + VFX + SFX |
|---|---|---|---|
| **Extinguisher** | `Fire` | **Aim & Hold** spray onto fire + 3D world progress ring | Hold-aim pose; CO₂ foam cone particles + smoke puff; pressurized *hiss* + *ding* |
| **Hammer** | `Hull Damage` | **Rhythmic Tap / Swing** to nail patch planks | Overhead strike; wood-chip & splash burst; *thunk-nail* + seal *clunk* |
| **Wrench** | `Engine` & `Electrical` | **Thematic Panel** (3-Switch Breaker / Torque Crank) | Wrench-turning pose; blue electric sparks or steam puff; metallic *ratchet* |
| **Bucket** | `Flooding` | **Physical Scoop & Toss** water overboard | Dip-and-heave arc; `SkyFill` water droplet arc; *splash-whoosh* |
| *(Bare Hands)* | `Bilge Pump` | **Valve Crank** (hold/turn pump wheel) | Two-hand valve crank; water-jet/bubble VFX; *valve creak + chug* |
