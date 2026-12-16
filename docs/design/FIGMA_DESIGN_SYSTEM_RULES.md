# SAVE THE SHIP! — Figma-to-Roblox Design System Rules (`Clean Floating-Icon Arcade`)

**Status:** `APPROVED BY OWNER (CR-05 — 2026-12-16)`  
**Visual Style:** **Clean Floating-Icon Arcade** (*Steal an Egg* + Ref 1: bare floating illustrated icons with thick outlined numbers during sailing; Bright Frosted/Ocean Light-Glass modals with glossy 3D beveled buttons and `64×64` drop-in `ICON_SLOT` frames).

---

## 1. Token Definitions

Design tokens are authored in Figma Variables Collection **`STS_Tokens`** and mirrored 1:1 in [`src/ReplicatedStorage/Shared/UITheme.luau`](../../src/ReplicatedStorage/Shared/UITheme.luau). Never hardcode `Color3.fromRGB(...)` or font literals inside HUD scripts.

### 1.1 Color & Surface Tokens
| Category | Token Name | Hex | Usage |
|---|---|---|---|
| **Modal Glass** | `GlassTop` | `#F7FBFF` | Top stop of light-glass modal gradient |
| **Modal Glass** | `GlassBottom` | `#D9EEFF` | Bottom stop of light-glass modal gradient |
| **Modal Glass** | `CardWhite` | `#FFFFFF` | Inner tool/option cards inside modals |
| **Border** | `OceanBorder` | `#3BA4E8` | Outer `3px` stroke on light-glass modals & cards |
| **Border** | `WhiteRim` | `#FFFFFF` | Inner crisp highlight rim on progress bars & badges |
| **Progress** | `SkyFill` | `#28C2FF` | Route progress bar fill & water telemetry |
| **Progress** | `TrackNavy` | `#1A3A5C` | Slim bar track & deep drop shadows |
| **Button 3D** | `GlossGreen` / `GlossGreenDark` | `#3CD148` / `#23992E` | Primary CTA / Equip / Active card highlight + 3D bottom bevel |
| **Button 3D** | `GlossOrange` / `GlossOrangeDark` | `#FF8A2B` / `#C95B0C` | Warning / Leak / Secondary CTA + 3D bottom bevel |
| **Button 3D** | `GlossRed` / `GlossRedDark` | `#F24949` / `#B82222` | Fire alert, critical flood, Close `[X]` + 3D bottom bevel |
| **Text** | `InkNavy` | `#142B47` | Primary dark text inside light-glass modals & cards |
| **Text** | `MutedSlate` | `#587494` | Sub-labels & hints inside light-glass modals |

### 1.2 Typography & Layout Tokens
| Token Name | Value | Usage |
|---|---|---|
| `FontDisplay` | `Enum.Font.GothamBlack` | Modal titles, floating outlined Zone/numbers |
| `FontData` | `Enum.Font.GothamBold` | Tabular HUD numbers (`42%`, `18%`, `2`) |
| `FontBody` | `Enum.Font.GothamMedium` | Hints, descriptions, button sub-labels |
| `RefResolution` | `1920 x 1080` | Base reference resolution for `UIScale` |

```lua
-- Example usage via UITheme.luau
local UITheme = require(ReplicatedStorage.Shared.UITheme)
modal.BackgroundColor3 = UITheme.Colors.CardWhite
stroke.Color = UITheme.Colors.OceanBorder
stroke.Thickness = UITheme.Strokes.Modal
```

---

## 2. Component Library & Naming Contract

Templates are designed in Figma using Auto Layout, synced into `ReplicatedStorage/UI/Templates/` via **FigBloxUI / UILint / RoImport** (or **RbxUIConnect**), and bound by thin Luau controller scripts.

**Strict Naming Contract (`Figma Frame Name == Studio Instance Name`):**

| ScreenGui / Root Frame | Anchor | Required Child Instance Names |
|---|---|---|
| `HUD_VoyageCompass` | Top-Center | `ZonePercentLabel`, `ProgressBar/Fill`, `ProgressBar/ICON_SLOT_Ship` |
| `HUD_LeftStatusIcons` | Left-Center | `WaterBadge` (`ICON_SLOT_Water`, `ValueLabel`), `SalvageBadge` (`ICON_SLOT_Salvage`, `ValueLabel`), `FireAlertBadge` (`ICON_SLOT_Fire`, `CountLabel`), `LeakAlertBadge` (`ICON_SLOT_Leak`, `CountLabel`) |
| `HUD_DevDrawer` | Top-Right | `DevTogglePill` (`[DEV]`), `DrawerPanel` (`TelemetryLabel`, `BtnTestRagdoll`, `BtnResetRound`, `BtnSpawnLeak`) |
| `HUD_ToolBar` | Bottom-Center | `ActiveToolBar` (`ICON_SLOT_Active`, `NameLabel`, `ActionBtn`), `ToolRackModal` (`Btn_Hammer`, `Btn_Wrench`, `Btn_Extinguisher`, `Btn_Bucket` each with `ICON_SLOT`, `Btn_Close`) |
| `HUD_Helm` | Bottom-Center | `ThrottleBar`, `BtnSteerLeft`, `BtnSteerRight`, `BtnAutopilot` *(shown only when `VS02_IsHelmsman == true`)* |
| `HUD_MiniGame` | Bottom-Center | `Header/Title`, `Header/BtnClose`, `ProgressBar/Fill`, `WorkArea` |

---

## 3. Frameworks & Libraries

- **Runtime UI Engine:** Native Roblox `ScreenGui` + typed Luau (`--!strict`) + `Trove` (`src/ReplicatedStorage/Shared/Trove.luau`) for leak-free event/tween cleanup.
- **Design-to-Studio Bridge:** Figma MCP (`figma_figma`) for authoring/reading Figma frames + **FigBloxUI / UILint / RoImport** (or **RbxUIConnect**) for native Roblox Instance export.
- **No JS/CSS bundlers:** All styling resolves directly to native Roblox UI instances and `TweenService` transitions.

---

## 4. Asset Management & Drop-In Icon Pack Workflow

- **Icon Drop-In Slots:** Every `ICON_SLOT*` frame in Figma is a clean `64×64` (or `48×48` for HUD badges) placeholder. Owner can paste/replace with curated Roblox/itch.io icon PNGs directly in Figma or assign `Image` IDs in `IconRegistry.luau`.
- **Preloading:** `UIBootstrap.client.luau` calls `ContentProvider:PreloadAsync()` on all `IconRegistry` asset IDs at player join.

---

## 5. Icon System

- **Registry:** `src/ReplicatedStorage/Shared/IconRegistry.luau` maps semantic keys to verified `rbxassetid://` strings.
- **Naming Convention:** `ico_<domain>_<name>` (`ico_tool_hammer`, `ico_tool_wrench`, `ico_tool_extinguisher`, `ico_tool_bucket`, `ico_hud_ship`, `ico_hud_water`, `ico_hud_salvage`, `ico_hud_fire`, `ico_hud_leak`).

---

## 6. Styling Approach, Safe Areas & Event-Driven HUD

- **Single Scaling Policy:** Reference resolution **`1920×1080`**. Every `ScreenGui` sets `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` and attaches a shared `UIScale` managed by `UIManager.luau`:
  ```lua
  local scale = math.clamp(math.min(viewport.X / 1920, viewport.Y / 1080), 0.55, 1.15)
  ```
- **Safe Zones:** Bottom-Left (chat) and Bottom-Right (mobile Jump + camera thumb) remain unobstructed.
- **Exclusive Modal Stack:** `UIManager.luau` manages bottom-center overlays (`ToolRackModal`, `HUD_MiniGame`, `HUD_Helm`) as an exclusive stack with `Esc` / `Btn_Close`.
- **Event-Driven Updates (Zero Per-Frame Polling):** Scripts subscribe to `VS01_ShipStateChanged`, `VS05_MiniGameState`, `VS05_ToolRackState`, and `LocalPlayer:GetAttributeChangedSignal("VS05_ActiveTool")` / `"VS02_IsHelmsman"`.

---

## 7. Project Structure

```text
docs/
  design/
    UI_UX_STYLE_GUIDE.md          # Clean Floating-Icon Arcade Art Direction (CR-05)
    FIGMA_DESIGN_SYSTEM_RULES.md  # This document (Figma MCP Integration Rules)
  governance/
    PRODUCTION_PIPELINE.md        # 3-Pillar Pipeline (Figma UI, Blender 3D/VFX/Anim, /roblox-sfx)
src/
  ReplicatedStorage/
    Shared/
      UITheme.luau                # Design tokens & 3D glossy button / light-glass helpers
      IconRegistry.luau           # Semantic rbxassetid:// icon map (Owner icon pack)
      UIManager.luau              # Responsive UIScale + exclusive modal stack
  StarterPlayer/
    StarterPlayerScripts/
      VS01ClientController.client.luau
      VS02RouteHUD.client.luau
      VS02HelmClient.client.luau
      VS05ToolClient.client.luau
      VS05MiniGameClient.client.luau
```
