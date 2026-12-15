# SAVE THE SHIP! — Figma-to-Roblox Design System Rules (`Sleek Tactical-Maritime`)

**Status:** `APPROVED BY OWNER (CR-04 — 2026-12-16)`  
**Visual Style:** **Sleek Tactical-Maritime** (90% unobstructed floating HUD, dark semi-transparent chamfered 45° panels, thin crisp `1.5px` Gold `#E6B84C` & Cyan `#38D9F5` strokes, subtle maritime/industrial stamp accents, vibrant CTA only on key actions).

---

## 1. Token Definitions

Design tokens are authored in Figma Variables Collection **`STS_Tokens`** and mirrored 1:1 in [`src/ReplicatedStorage/Shared/UITheme.luau`](../../src/ReplicatedStorage/Shared/UITheme.luau). Never hardcode `Color3.fromRGB(...)` or font literals inside HUD scripts.

### 1.1 Color & Surface Tokens
| Category | Token Name | Hex | Transparency | Usage |
|---|---|---|---|---|
| **Surface** | `SurfaceDeep` | `#0F141E` | `0.14` | Modal & Drawer base (`ToolRackModal`, `HUD_MiniGame`, `DrawerPanel`) |
| **Surface** | `SurfacePanel` | `#161B26` | `0.20` | Floating HUD pills, `HUD_VoyageCompass`, `ActiveToolSlot` |
| **Surface** | `SurfaceCard` | `#1D2432` | `0.12` | Interactive item/tool cards & breaker switches |
| **Accent** | `GoldPrimary` | `#E6B84C` | `0.00` | Active `1.5px` strokes, active tab border, brass/maritime accents |
| **Accent** | `CyanTelemetry` | `#38D9F5` | `0.00` | Route progress fill, water/flood bar, focus & telemetry rings |
| **CTA** | `ActionGreen` | `#4FD135` | `0.00` | High-priority Confirm / Repair / Equip CTA buttons |
| **Status** | `HazardRed` | `#E54848` | `0.00` | Fire, critical flood (`>= 75%`), PONR alert, Close `[X]` |
| **Status** | `WarningAmber` | `#F5A524` | `0.00` | Hull leaks, caution alerts |
| **Text** | `TextPrimary` | `#F4F7FC` | `0.00` | Primary labels, floating HUD counters |
| **Text** | `TextMuted` | `#96A4BC` | `0.00` | Sub-labels, stamps (`DECK-B`, `BRIDGE`), secondary hints |
| **Outline** | `InkStroke` | `#080B10` | `0.00` | Outer text stroke for floating HUD numbers over bright ocean |

### 1.2 Typography & Layout Tokens
| Token Name | Value | Usage |
|---|---|---|
| `FontDisplay` | `Enum.Font.GothamBlack` | Headers, Zone names (`S-CURVE`), stamps (`DECK-B`) |
| `FontData` | `Enum.Font.GothamBold` | Tabular HUD numbers (`42%`, `Water 18%`, `Salvage: 2`) |
| `FontBody` | `Enum.Font.GothamMedium` | Hints, descriptions, button sub-labels |
| `StrokeThin` | `1.5` | Crisp Gold/Cyan border stroke on dark panels |
| `RefResolution` | `1920 x 1080` | Base reference resolution for `UIScale` |

```lua
-- Example usage via UITheme.luau
local UITheme = require(ReplicatedStorage.Shared.UITheme)
panel.BackgroundColor3 = UITheme.Colors.SurfacePanel
panel.BackgroundTransparency = UITheme.Transparency.SurfacePanel
stroke.Color = UITheme.Colors.GoldPrimary
stroke.Thickness = UITheme.Strokes.Thin
```

---

## 2. Component Library & Naming Contract

Templates are designed in Figma using Auto Layout, synced into `ReplicatedStorage/UI/Templates/` via **FigBloxUI / UILint / RoImport** (or **RbxUIConnect**), and bound by thin Luau controller scripts.

**Strict Naming Contract (`Figma Frame Name == Studio Instance Name`):**

| ScreenGui / Root Frame | Anchor | Required Child Instance Names |
|---|---|---|
| `HUD_VoyageCompass` | Top-Center | `ZoneLabel`, `RoutePercentLabel`, `ProgressBar/Fill`, `SalvageCount`, `WaterBar/Fill`, `CrisisStrip` |
| `HUD_DevDrawer` | Top-Right | `DevTogglePill` (`[DEV]`), `DrawerPanel` (`TelemetryLabel`, `BtnTestRagdoll`, `BtnResetRound`, `BtnSpawnLeak`) |
| `HUD_ToolBar` | Bottom-Center | `ActiveToolSlot` (`Icon`, `NameLabel`), `ActionBtn`, `ToolRackModal` (`Btn_Hammer`, `Btn_Wrench`, `Btn_Extinguisher`, `Btn_Bucket`, `Btn_Close`) |
| `HUD_Helm` | Bottom-Center | `ThrottleBar`, `BtnSteerLeft`, `BtnSteerRight`, `BtnAutopilot` *(shown only when `VS02_IsHelmsman == true`)* |
| `HUD_MiniGame` | Bottom-Center | `Header/Title`, `Header/BtnClose`, `ProgressBar/Fill`, `WorkArea` |

---

## 3. Frameworks & Libraries

- **Runtime UI Engine:** Native Roblox `ScreenGui` + typed Luau (`--!strict`) + `Trove` (`src/ReplicatedStorage/Shared/Trove.luau`) for leak-free event/tween cleanup.
- **Design-to-Studio Bridge:** Figma MCP (`figma_figma`) for authoring/reading Figma frames + **FigBloxUI / UILint / RoImport** (or **RbxUIConnect**) for native Roblox Instance export (`Frame`, `ImageLabel`, `TextLabel`, `UIListLayout`, `UICorner`, `UIStroke`).
- **No JS/CSS bundlers:** All styling resolves directly to native Roblox UI instances and `TweenService` transitions.

---

## 4. Asset Management

- **Chamfered 45° Frames & Steel/Stamp Textures:** Exported from Figma as crisp PNGs and uploaded via `Roblox_Studio:upload_image` using **9-Slice (`ScaleType = Enum.ScaleType.Slice`, `SliceCenter`)** so 45° chamfered corners never distort across desktop, ultrawide, or mobile aspect ratios.
- **Preloading:** `UIBootstrap.client.luau` calls `ContentProvider:PreloadAsync()` on all `IconRegistry` and 9-slice asset IDs at player join.

---

## 5. Icon System

- **Registry:** `src/ReplicatedStorage/Shared/IconRegistry.luau` maps semantic keys to verified `rbxassetid://` strings.
- **Naming Convention:** `ico_<domain>_<name>`:
  - Tools: `ico_tool_hammer`, `ico_tool_wrench`, `ico_tool_extinguisher`, `ico_tool_bucket`
  - HUD/Status: `ico_hud_compass`, `ico_hud_water`, `ico_hud_salvage`, `ico_hud_fire`, `ico_hud_dev`
- **Visual Standard:** Sharp vector/illustrated silhouettes with clean contrast against `SurfacePanel` (`#161B26`).

---

## 6. Styling Approach, Safe Areas & Event-Driven HUD

- **Single Scaling Policy:** Reference resolution **`1920×1080`**. Every `ScreenGui` sets `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` and attaches a shared `UIScale` managed by `UIManager.luau`:
  ```lua
  local scale = math.clamp(math.min(viewport.X / 1920, viewport.Y / 1080), 0.55, 1.15)
  ```
- **Safe Zones:**
  - **Bottom-Left:** Reserved clean (Roblox native chat; Quick-Callout Bar removed per `CR-03`).
  - **Bottom-Right:** Reserved unobstructed for Roblox mobile Jump button & camera thumb control.
- **Exclusive Modal Stack:** `UIManager.luau` manages bottom-center overlays (`ToolRackModal`, `HUD_MiniGame`, `HUD_Helm`) as an exclusive stack; opening one yields/closes the active modal and binds `Esc` / `Btn_Close`.
- **Event-Driven Updates (Zero Per-Frame Polling):** Scripts subscribe to `VS01_ShipStateChanged`, `VS05_MiniGameState`, `VS05_ToolRackState`, and `LocalPlayer:GetAttributeChangedSignal("VS05_ActiveTool")` / `"VS02_IsHelmsman"`, initializing once on connect.

---

## 7. Project Structure

```text
docs/
  design/
    UI_UX_STYLE_GUIDE.md          # Sleek Tactical-Maritime Art Direction (CR-04)
    FIGMA_DESIGN_SYSTEM_RULES.md  # This document (Figma MCP Integration Rules)
  governance/
    PRODUCTION_PIPELINE.md        # 3-Pillar Pipeline (Figma UI, Blender 3D/VFX/Anim, /roblox-sfx)
src/
  ReplicatedStorage/
    Shared/
      UITheme.luau                # Design tokens & styling helpers
      IconRegistry.luau           # Semantic rbxassetid:// icon map
      UIManager.luau              # Responsive UIScale + exclusive modal stack
  StarterPlayer/
    StarterPlayerScripts/
      VS01ClientController.client.luau
      VS02RouteHUD.client.luau
      VS02HelmClient.client.luau
      VS05ToolClient.client.luau
      VS05MiniGameClient.client.luau
```
