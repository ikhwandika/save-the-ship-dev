# SAVE THE SHIP! — Official Non-Generic Production Pipeline

**Status:** `APPROVED BY OWNER (CR-03 — 2026-12-15)`  
**Applies To:** `VS-05` (Polish Upgrade) and all subsequent Vertical Slice & Production micro-phases (`Polish-As-You-Go`).

---

## 1. UI/UX Pipeline (Figma → Roblox Studio)

All player-facing UI follows [`UI_UX_STYLE_GUIDE.md`](../design/UI_UX_STYLE_GUIDE.md) (**Maritime Cartoon Hybrid**) and must never be built as plain untextured boxes:

1. **Design & Templates:** Use **Figma + Roblox UI Kits** (Figma Community / `ui-resources.com`) as the layout, component, and visual reference so HUDs and menus are varied, structured, and cohesive.
2. **Sync to Roblox Studio:** Export Figma frames directly as native Roblox UI Instances (`Frame`, `TextLabel`, `UIListLayout`, `UICorner`, `UIStroke`) using a Figma-to-Roblox plugin (**FigBloxUI**, **UILint**, or **RoImport**), or paste (`Ctrl+V`) from Figma into **RbxUI Studio** via `RbxUIConnect` (`rbxui`).
3. **Luau Wiring & QA:** Bind Luau state, remotes, localization, and responsive `UIScale` to the synced UI hierarchy in Roblox Studio, then verify PC & Mobile viewport scaling (`0` console errors, `screen_capture` visual gate).

### Standard `ScreenGui` / Frame Naming Contract (`VS-01`..`VS-05`)
To allow Figma-synced UI frames to wire cleanly into Luau scripts without hardcoded magic paths:

| Container / Frame Name | Anchor | Contents Bound by Luau |
|---|---|---|
| `HUD_VoyageCompass` | Top-Center | `ZoneLabel`, `RoutePercentLabel`, `ProgressFill`, `SalvageLabel`, `ReefsLabel`, `WaterLabel`, `LeaksLabel`, `PumpStatusLabel` |
| `HUD_DevDrawer` | Top-Right | `[DEV]` pill toggle + collapsible QA drawer (`TelemetryLabel`, `TestRagdollBtn`, `ResetRoundBtn`, `SpawnLeakBtn`) |
| `HUD_ToolBar` | Bottom-Center | `ActiveToolSlot` (`ToolIcon`, `ToolNameLabel`), contextual `ActionButton`, and `ToolRackPicker` modal (`Hammer`, `Wrench`, `Extinguisher`, `Bucket`, `CloseButton`) |
| `HUD_MiniGame` | Center / Bottom-Center | Compact thematic repair panels (`ElectricalBreakerPanel` 3-switch breaker, `EngineCrankPanel` torque crank, `PumpValvePanel` valve wheel) |

*(Bottom-Left & Bottom-Right are kept clean — Roblox chat handles crew messaging, and Bottom-Right is reserved for the mobile Jump button.)*

---

## 2. 3D Models, VFX & Animations Pipeline (Blender 5.3)

- **3D Models & Props:** All 3D Tools (`Hammer`, `Wrench`, `Extinguisher`, `Bucket`), ship props, and custom VFX meshes/textures are modeled and textured in **Blender 5.3** (`blender-core`, `blender-export-pipelines`) with chunky cartoon silhouettes, clean bevels, and `RightHand` grip pivots.
- **Animations:** Character tool actions (`Extinguisher` aim+spray, `Hammer` overhead strike, `Wrench` crank/turn, `Bucket` scoop & toss, `Pump` valve crank) follow *Anticipation → Impact/Hold → Recovery* and are authored in Blender (`blender-animation`).
- **Import & Verification:** Preview-rendered in Blender before importing into Roblox Studio via `ropilot_blender_import_model` / `ropilot_blender_import_animation` (or verified FBX/glTF import).

---

## 3. SFX & Audio Pipeline (`/roblox-sfx`)

All sound effects and ambience are sourced and verified using the **`roblox-sfx`** skill workflow — **never** by guessing unverified Asset IDs or leaving silent holes:

1. **`spec.json`:** Define every gameplay sound role (`extinguisher_spray`, `fire_extinguished`, `hammer_hit`, `leak_sealed`, `wrench_ratchet`, `breaker_flip`, `bucket_splash`, `pump_valve`, `ui_click`, `ragdoll_bonk`) with explicit `kind` and `min_len`..`max_len` bounds.
2. **`find_sfx.py` → `emit_probe.py`:** Query Creator Store candidates and generate Studio probe scripts.
3. **2-Call Studio Measurement Gate:** Measure `IsLoaded == true`, `TimeLength > 0`, and `min_len <= TimeLength <= max_len` directly in Roblox Studio.
4. **`pick.py` → `emit_bank.py`:** Emit `SoundBank.luau` + `Sfx.luau` with pitch variation and zero `ContentId failed` errors.

---

## 4. Per-Feature Definition of Done (DoD)

Before any micro-phase PR is presented to the Owner:
1. **Server-Authoritative Logic:** Verified in Play Solo (`0` Luau errors).
2. **UI/UX:** Synced from Figma/RbxUI following `UI_UX_STYLE_GUIDE.md` + `screen_capture` mobile/PC check.
3. **3D Art & Animation:** Blender-authored models & animations attached cleanly in Studio.
4. **VFX & SFX:** Custom Blender/stylized VFX + `/roblox-sfx` verified `SoundBank` active in Play Solo.
5. **Cloud & GitHub:** Saved to `SaveTheShip_Permainan` Cloud and pushed cleanly to the phase branch/PR.
