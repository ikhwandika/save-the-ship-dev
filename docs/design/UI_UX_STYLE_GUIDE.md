# SAVE THE SHIP! — UI/UX Style Guide (`Maritime Cartoon Hybrid`)

**Status:** `APPROVED BY OWNER (CR-02 — 2026-12-15)`  
**Production Pipeline:** [`PRODUCTION_PIPELINE.md`](../governance/PRODUCTION_PIPELINE.md) (Figma + Roblox UI Kits → FigBloxUI / UILint / RoImport / RbxUIConnect → Luau wiring)  
**Visual Alignment:** Matches *Stylized / Vibrant Cartoon-Arcade* ship & world (`GDI-L1-Q12`) and the *Maritime Front-Page Newspaper* End-Screen (`VS-07`).

---

## 1. Design Principles

1. **Polish-As-You-Go:** Every feature shipped in `VS-05`+ must include final-style UI/UX, 3D tool/prop art, animations, VFX, and SFX immediately upon delivery.
2. **Nautical Readability in < 0.5s:** High-contrast navy/parchment/brass framing ensures instant legibility over bright blue ocean, underwater flooding, and electrical blackouts.
3. **Mobile-First Safe Zones:** All interactive buttons are `>= 48×48 px` (`UIScale` responsive), bottom-right is kept clear for Roblox's mobile Jump button, and Debug/QA controls live inside a collapsible `[DEV]` drawer.

---

## 2. Color Palette

| Token | Hex | RGB | Usage |
|---|---|---|---|
| `NavyDeep` | `#132238` | `19, 34, 56` | Primary HUD panel backgrounds, modal frames |
| `NavySurface` | `#1E3557` | `30, 53, 87` | Inner cards, secondary badges, inactive slots |
| `WarmParchment` | `#FAF1D8` | `250, 241, 216` | Primary body text on navy, newspaper/callout accents |
| `BrassGold` | `#E6B44C` | `230, 180, 76` | Outer borders, compass accents, active highlights |
| `BrassShadow` | `#9E7120` | `158, 113, 32` | 3D button bottom bevels, brass trim depth |
| `OceanCyan` | `#2EC4D6` | `46, 196, 214` | Route progress fill, water/bucket actions |
| `HazardRed` | `#E54848` | `229, 72, 72` | Fire, critical flood (`>= 75%`), PONR alerts |
| `WarningAmber` | `#F5A524` | `245, 165, 36` | Hammer/leak alerts, caution states |
| `RepairGreen` | `#34C759` | `52, 199, 89` | Progress completion, safe status |
| `InkOutline` | `#0D1726` | `13, 23, 38` | `2–3px` outer `UIStroke` on cards, buttons, and text |

---

## 3. Typography & Chunky 3D Button Spec

- **Display & Headers:** `FredokaOne` (or `GothamBlack` fallback) with `2px` `InkOutline` `UIStroke` for punchy cartoon readability.
- **HUD Numbers & Labels:** `GothamBold` for clean tabular alignment (`Dist`, `Water %`, `Salvage`, `Reefs`).
- **Chunky 3D Button Spec:**
  - `UICorner`: `8–12 px` radius.
  - `UIStroke`: `2–3 px` (`InkOutline` or `BrassGold` when selected/highlighted).
  - **Bottom Bevel (`4 px`):** Darker bottom lip (`BrassShadow` / darkened tint) that compresses downward by `2–3 px` on press/activation.
  - **Minimum Tap Target:** `48×48 px` on mobile touchscreens.

---

## 4. Minimalist Nautical HUD Layout Map

| Anchor Zone | Component | Contents |
|---|---|---|
| **Top-Center** | `VoyageCompassBar` | Compact Navy & Brass pill: Zone name + Route `%` + `OceanCyan` progress bar + `Salvage` & `Reefs` counters + compact `Water %` / `Leaks` / `Pump` status strip. |
| **Top-Right** | `DevDrawerToggle` | Small `[DEV]` pill (`NavySurface` + `BrassGold` trim) that expands a collapsible drawer for QA/Debug telemetry (`Dist`, `Spd`, `Roll/Pitch`, `OOB`) and test buttons (`Test Ragdoll`, `Reset Round`, `Spawn Leak`). |
| **Bottom-Left** | *(Reserved Clear)* | Kept clear (`CR-03`: Roblox native chat is used for crew callouts; no Quick-Callout Bar needed). |
| **Bottom-Center** | `ToolSlotAndPicker` | Active Tool brass badge (`Hammer`, `Wrench`, `Extinguisher`, `Bucket`, or `None`) + contextual Action button when aiming/near crisis + 1-Tap `Tool Rack` picker modal when opened. |
| **Bottom-Right** | *(Reserved Clear)* | Kept unobstructed for Roblox mobile Jump button and camera thumb control. |

---

## 5. Hybrid Tactile 3D Tool & VFX/SFX Spec

All 4 tools are **stylized multi-part 3D models** welded to the character's right hand (`RightHand` / `Right Arm`) when equipped, with `Motor6D`/CFrame animation, particle VFX, and SFX:

| Tool | Target Crisis | Tactile Mechanic | 3D Model Visual | Animation + VFX + SFX |
|---|---|---|---|---|
| **Extinguisher** | `Fire` | **Aim & Hold** spray onto fire + 3D world progress ring | Red cylinder, brass valve, black hose & flared nozzle | Hold-aim pose; white/cyan CO₂ foam cone `ParticleEmitter` + hit-smoke puff; pressurized *hiss* loop + *ding* on extinguish |
| **Hammer** | `Hull Damage` (Leaks) | **Rhythmic Tap / Swing** to nail patch planks | Warm wood handle + chunky cartoon steel head & claw | Overhead-to-target hammer swing; wood-chip & water-spray burst on each strike; crisp *thunk-nail* SFX + final seal *clunk* |
| **Wrench** | `Engine Failure` & `Electrical Failure` | **Thematic Panel** (3-Switch Breaker for Electrical; Torque Crank for Engine) while holding Wrench | Oversized cartoon chrome/steel open-end wrench | Wrench-turning / crank pose behind panel; electric blue sparks or steam puff VFX; metallic *ratchet* SFX |
| **Bucket** | `Flooding` (Bail Water) | **Physical Scoop & Toss** water overboard | Wooden/brass-banded nautical bucket with handle | Dip-and-heave arc swing; arc of `OceanCyan` water droplets `ParticleEmitter`; *splash-whoosh* SFX |
| *(Bare Hands)* | `Bilge Pump` | **Valve Crank** (hold/turn pump wheel) | — (no handheld tool required) | Two-hand valve crank motion; water-jet/bubble VFX; mechanical *valve creak + chug* SFX |
