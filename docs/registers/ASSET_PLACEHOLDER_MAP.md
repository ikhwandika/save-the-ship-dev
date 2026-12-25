# Non-Map Asset Placeholder Register (Post-R3)

**Scope:** Non-map gameplay, vehicle, prop, character, cosmetic, UI, and audio/animation assets across **Gameplay (`SaveTheShip_Permainan`, `86179772544852`, v372)** and **Lobby (`Selamatkan Kapal`, `138030655940625`, v71)**.  
**Excluded:** Visual map decorations (`Workspace.MaritimeWorld` islands, cliffs, terrain, skybox, ocean tiles).  
**Rule for Manual Swaps:** You may freely replace meshes, colors, materials, or positions in Roblox Studio, **provided you preserve every binding contract** listed below.

---

## 1. Vehicles & Ships

| Asset Name | Place & Exact Studio Path | Current Visual State | Dimensi Saat Ini (`Size` in studs) | Kontrak Binding Wajib (JANGAN DIUBAH saat swap manual) | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **SS_Mayday** | `Gameplay` · `ReplicatedStorage.Assets.Vehicles.SS_Mayday` | `Blender Mesh Ready` (`VisualShell` = 20 MeshParts) + `Primitive Blockout` (`Colliders`/FX = 155 Parts) | `66.0 × 59.5 × 148.8` | `Model` `PrimaryPart = HullRoot`; children `Colliders/{Col_EngineBoiler, Col_BilgePump, Col_ElectricalPanel, Col_HelmConsole, Col_ToolRack}`, `DeckSpawns/CrewSpawn_1..6`, `SafeRecoveryPoint`, `ShipMoverAttachment/{ShipAlignPosition, ShipAlignOrientation}`, `BreachPoints/*` (each with `LeakSign`), `FloodWaterVolumes/WaterStrip_*` (`WaterWeld`, attrs `BaseX`, `BaseZSize`, `BaseZOffset`), `Anchors/{Anchor_Lifeboat, Anchor_GoldenChest, Anchor_BridgeWheel, Anchor_EngineTelegraph}`, `StormLights`, `BraceRailGlows`, `EmergencyLights`, `EscapeChevrons`, `BowSprayPart/BowSpray`, `SternWakePart/SternWake` | `P2 (Polish)` (VisualShell ready; swap only if upgrading ship hull) |
| **SharedLifeboat** | `Gameplay` · `ReplicatedStorage.Assets.VS07.SharedLifeboat` | `Blender Mesh Ready` (7 MeshParts) | `8.1 × 5.0 × 16.2` | `Model` `PrimaryPart = PivotRoot`; `Attachment`s `Seat_1`..`Seat_6` on `PrimaryPart` (editable seat offsets) | `P2 (Polish)` |

---

## 2. Interactive Stations & Ship Props

| Asset Name | Place & Exact Studio Path | Current Visual State | Dimensi Saat Ini (`Size` in studs) | Kontrak Binding Wajib (JANGAN DIUBAH saat swap manual) | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **PortPitstopDock** | `Gameplay` · `Workspace.Gameplay.PortPitstopDock` | `Primitive Blockout` (dock & stands) + `Vanta Imported` (`FishMerchantStand` + `PortDecor`) | `63.1 × 33.2 × 85.6` | `Model` `PrimaryPart = PortDeck`, tag `STS_PortDock`; `Anchor_DockSpawn` (`Attachment` on `PortDeck`); `PortGangplank` (`BasePart`, toggled `Transparency`/`CanCollide`/`CanQuery`) | `P0 (Core Visual)` |
| **FishMerchantStand (Port)** | `Gameplay` · `Workspace.Gameplay.PortPitstopDock.FishMerchantStand` | `Vanta Imported (Temp/Ready)` (6 MeshParts, 12 Parts) | `6.8 × 5.6 × 3.6` | `PrimaryPart = Root`; tag `VantaSell` on Model & `Root`; `ProximityPrompt` `FishMerchantPrompt` on `Root` (`Merchant.luau` animates `Avatar`, `Bucket`, `Trophy`) | `P2 (Polish)` |
| **RodShopStand (Port)** | `Gameplay` · `Workspace.Gameplay.PortPitstopDock.RodShopStand` | `Primitive Blockout` | `6.0 × 4.0 × 6.0` | Tag `STS_RodShop`; child `ProximityPrompt` `RodShopStandPrompt` + `StationLabel` (`BillboardGui`) | `P0 (Core Visual)` |
| **RunUpgradeBoard** | `Gameplay` · `Workspace.Gameplay.PortPitstopDock.RunUpgradeBoard` | `Primitive Blockout` | `6.0 × 4.5 × 4.0` | Tag `STS_UpgradeBoard`; child `ProximityPrompt` `RunUpgradeBoardPrompt` + `StationLabel` (`BillboardGui`) | `P0 (Core Visual)` |
| **SailDeeperGate** | `Gameplay` · `Workspace.Gameplay.PortPitstopDock.SailDeeperGate` | `Primitive Blockout` | `6.0 × 5.0 × 8.0` | Tag `STS_SailDeeperGate`; child `ProximityPrompt` `SailDeeperGatePrompt` + `StationLabel` (`BillboardGui`) | `P0 (Core Visual)` |
| **LobbyBoardingSign** | `Lobby` · `Workspace.LobbyFishingStations.LobbyBoardingSign` | `Primitive Blockout` | `12.0 × 4.5 × 1.0` | `BasePart` inside `Workspace.LobbyFishingStations`; child `SignGui` (`SurfaceGui`, `Face = Front`) -> `Label` | `P0 (Core Visual)` |
| **LobbyFishMerchantStand** | `Lobby` · `Workspace.LobbyFishingStations.LobbyFishMerchantStand` | `Vanta Imported (Temp/Ready)` (6 MeshParts, 12 Parts) | `6.8 × 5.6 × 3.6` | `PrimaryPart = Root`; tag `VantaSell` on Model & `Root`; `ProximityPrompt` `LobbySellPrompt` on `Root` | `P2 (Polish)` |
| **LobbyRodShopStand** | `Lobby` · `Workspace.LobbyFishingStations.LobbyRodShopStand` | `Primitive Blockout` | `6.0 × 4.0 × 6.0` | Tag `STS_RodShop`; child `ProximityPrompt` `LobbyRodPrompt` | `P0 (Core Visual)` |
| **PatchPlank** | `Gameplay` · `ReplicatedStorage.Assets.ShipProps.PatchPlank` | `Primitive Blockout` | `3.4 × 0.95 × 0.28` | `BasePart` `PatchPlank` (`CanCollide=false`, `CanQuery=false`, `Massless=true`); cloned per breach & toggled `Transparency = 0/1` | `P1 (Content Batch)` |
| **PumpStatusLight** | `Gameplay` · `ReplicatedStorage.Assets.ShipProps.PumpStatusLight` | `Primitive Blockout` | `1.4 × 1.4 × 1.4` | `BasePart` `PumpStatusLight` + child `PointLight` (`Color` mutated by `HullFloodingService`) | `P2 (Polish)` |
| **BridgeShipWheel** | `Gameplay` · `ReplicatedStorage.Assets.VS08.BridgeShipWheel` | `Blender Mesh Ready` (2 MeshParts) | `4.0 × 5.3 × 2.0` | `Model` `PrimaryPart = PivotRoot`; child `Wheel_Rotor` (rotated by `NavigationService` steering) | `P2 (Polish)` |
| **EngineTelegraph** | `Gameplay` · `ReplicatedStorage.Assets.VS08.EngineTelegraph` | `Blender Mesh Ready` (3 MeshParts) | `1.5 × 4.9 × 1.6` | `Model` `PrimaryPart = PivotRoot`; child `Telegraph_Lever` (pivoted by throttle) | `P2 (Polish)` |
| **CaptainsGoldenChest** | `Gameplay` · `ReplicatedStorage.Assets.VS07.CaptainsGoldenChest` | `Blender Mesh Ready` (3 MeshParts) | `3.1 × 2.8 × 2.1` | `Model` `PrimaryPart = PivotRoot`; spawned at `SS_Mayday.Anchors.Anchor_GoldenChest` | `P2 (Polish)` |
| **StormLights / BraceRailGlows / EmergencyLights / EscapeChevrons** | `Gameplay` · `ReplicatedStorage.Assets.Vehicles.SS_Mayday.*` | `Primitive Blockout` (invisible light anchors / Neon bars) | `1.0–1.5` (lights) / `1×1×28` (rails) / `3.6×0.22×1.2` (chevrons) | Welded inside `SS_Mayday`; `StormLights` children hold `SpotLight`/`PointLight`; `EmergencyLights` children hold `PointLight`; `BraceRailGlows` & `EscapeChevrons` `BasePart`s toggle `Transparency` | `P2 (Polish)` |

---

## 3. Fishing Rods, Bobbers & Player Tools / Weapons

| Asset Name | Place & Exact Studio Path | Current Visual State | Dimensi Saat Ini (`Size` in studs) | Kontrak Binding Wajib (JANGAN DIUBAH saat swap manual) | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **VantaRod** (shared by Tier 1–5) | `Both` · `ReplicatedStorage.Assets.Fishing.Rods.VantaRod` | `Vanta Imported (Temp/Ready)` | `0.6 × 0.9 × 7.3` | `Model`/`Tool` with `Handle`, `Blank1`..`Blank20`, `TipRing`, `Guide1`..`Guide5`, `Spool`, `Crank`, `LineOut`, `Grip` (`RodFlex.luau` & `Line.luau`) | `P1 (Content Batch)` |
| **SaturnRod** (shared by Tier 6–10) | `Both` · `ReplicatedStorage.Assets.Fishing.Rods.SaturnRod` | `Vanta Imported (Temp/Ready)` | `2.8 × 3.5 × 8.3` | `Model`/`Tool` with `Handle`, `Blank1`..`Blank11`, `TipRing`, `Guide1`..`Guide2`, `Spool`, `LineOut`, `Grip` | `P1 (Content Batch)` |
| **8 Unique Rod Tiers (V2.5 Batch):** `DriftwoodRod`, `BambooSkiffRod`, `MarinerBrassRod`, `HarpoonCasterRod`, `StormcallerRod`, `CoralReefSovereign`, `AbyssalLanternRod`, `LeviathanBaneRod` | `Both` · `ReplicatedStorage.Assets.Fishing.Rods.<TargetModel>` *(currently mapped to `VantaRod`/`SaturnRod` in `RodCatalog`)* | `Missing` (alias fallback to Vanta/Saturn) | Target `~0.6–2.8 × 0.9–3.5 × 7.3–8.5` | Exact bone/attachment rig (`Handle`, `Blank1..N`, `TipRing`, `LineOut`, `Grip`, `Spool`) + `RodCatalog.luau` `VisualModel` update | `P1 (Content Batch)` |
| **Bobbers:** `VantaFloat`, `StarFloat` | `Gameplay` · `ReplicatedStorage.Assets.Fishing.Bobbers.*` | `Vanta Imported (Temp/Ready)` | `0.5×1.1×0.5` (`VantaFloat`), `0.8×0.6×0.9` (`StarFloat`) | `Model` with `PrimaryPart` + line attachment for `Line.luau` / `Bobber.luau` | `P2 (Polish)` |
| **Repair Tools:** `Hammer`, `Wrench`, `Extinguisher`, `Bucket` | `Gameplay` · `ReplicatedStorage.Assets.Tools.*` | `Blender Mesh Ready` (4–6 MeshParts each) | `~1.0–2.5` hand-held | Model with `PrimaryPart` + VFX attachments (`NozzleAttachment`/`FoamEmitter`, `SplashAttachment`/`SplashEmitter`, `ImpactEmitter`); bound by `VS05ToolActionClient` via `VS05_ActiveTool` | `P2 (Polish)` |
| **Weapons:** `FlintlockPistol`, `FlarePistol`, `HarpoonLauncher`, `TeslaHarpoon` | `Gameplay` · `ReplicatedStorage.Assets.Weapons.*` | `Primitive Blockout` (6 Parts each, color/barrel-scaled variants) | `~1.2–3.0` hand-held | Model with `PrimaryPart`; bound by `VS06WeaponClient` via `VS06_WeaponId` + `WeaponRegistry` (`-90° X` barrel orientation) | `P1 (Content Batch)` |

---

## 4. Fish, Creatures & NPCs

| Asset Name | Place & Exact Studio Path | Current Visual State | Dimensi Saat Ini (`Size` in studs) | Kontrak Binding Wajib (JANGAN DIUBAH saat swap manual) | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **25 Starter Fish (`FishCatalog`):** `Anglerfish`, `Perch`, `Stingray`, `Bass`, `Flounder`, `Salmon`, `Eel`, `Manta Ray`, `Trout`, `Minnow`, `Tuna`, `Great White`, `Catfish`, `Swordfish`, `Goldfish`, `Carp`, `Angelfish`, `Hammerhead`, `Bluegill`, `Pufferfish`, `Koi`, `Clownfish`, `Void Carp`, `Mackerel`, `Leviathan` | `Both` · `ReplicatedStorage.Assets.Fishing.Fish.<ModelName>` | `Vanta Imported (Temp/Ready)` (25/25 active) | `MODEL_LENGTH = 2.0` base (scaled dynamically by `FishLook.length`) | `Model`/`MeshPart` rig compatible with `FishBody.luau` (`Swim` styles: `fish`, `stiff`, `shark`, `flat`, `ray`, `eel`, `serpent`, `puff`) + `NOSE`/`MOUTH` for `Leviathan` | `P2 (Polish)` |
| **25 Expansion Fish (V2.5 Batch)** | `Both` · `ReplicatedStorage.Assets.Fishing.Fish.<NewSpecies>` | `Missing` (scheduled V2.5) | `MODEL_LENGTH = 2.0` normalized | Same `FishBody.luau` bone rig + register in `FishCatalog.luau` | `P1 (Content Batch)` |
| **AbyssalKrakenFull** | `Gameplay` · `ReplicatedStorage.Assets.VS06.AbyssalKrakenFull` | `Blender Mesh Ready` (3 MeshParts) | `95.3 × 88.9 × 129.3` | `Model` `PrimaryPart = RootPart`; bone proxies & animations (`Kraken_Coil_Idle`, `Slam_Telegraph`, `Slam_Impact`, `Hit_Flinch`, `Death_Sink`); tagged `VS06_MonsterId` at runtime | `P2 (Polish)` |
| **AbyssalBarnacleCrab** | `Gameplay` · `ReplicatedStorage.Assets.VS06.AbyssalBarnacleCrab` | `Blender Mesh Ready` (6 MeshParts) | `6.0 × 2.9 × 4.6` | `Model` `PrimaryPart = PivotRoot`; clones `Assets.WorldUI.MonsterTag` (`MonsterHP` -> `Label`); tagged `VS06_MonsterId` at runtime | `P2 (Polish)` |
| **AbyssalRogueWave** | `Gameplay` · `ReplicatedStorage.Assets.VS06.AbyssalRogueWave` | `Blender Mesh Ready` (2 MeshParts) | `92.6 × 35.1 × 40.9` | `Model` `PrimaryPart = PivotRoot` | `P2 (Polish)` |
| **FishMerchant (Template)** | `Both` · `ReplicatedStorage.Assets.Fishing.FishMerchant` | `Vanta Imported (Temp/Ready)` (6 MeshParts, 12 Parts) | `6.8 × 5.6 × 3.6` | `PrimaryPart = Root`; children `Avatar`, `Bucket`, `Trophy` (animated by `Merchant.luau`) | `P2 (Polish)` |

---

## 5. Cosmetics

| Asset Name | Place & Exact Studio Path | Current Visual State | Dimensi Saat Ini (`Size` in studs) | Kontrak Binding Wajib (JANGAN DIUBAH saat swap manual) | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **SailorCap** | `Both` · `ReplicatedStorage.Assets.Cosmetics.Hats.SailorCap` | `Primitive Blockout` (2 Parts) | `1.6 × 0.6 × 1.6` | `Model` `PrimaryPart = HatBase`; `CanCollide/CanQuery/CanTouch=false`, `Massless=true`; `Attribute "HeadOffset"` (`CFrame` or `Vector3`) | `P1 (Content Batch)` |
| **PirateBandana** | `Both` · `ReplicatedStorage.Assets.Cosmetics.Hats.PirateBandana` | `Primitive Blockout` (1 Part) | `1.5 × 0.4 × 1.5` | `Model` `PrimaryPart = HatBase`; `CanCollide/CanQuery/CanTouch=false`, `Massless=true`; `Attribute "HeadOffset"` | `P1 (Content Batch)` |
| **GrandAdmiralHat** | `Both` · `ReplicatedStorage.Assets.Cosmetics.Hats.GrandAdmiralHat` | `Primitive Blockout` (2 Parts) | `2.3 × 0.8 × 1.3` | `Model` `PrimaryPart = HatBase`; `CanCollide/CanQuery/CanTouch=false`, `Massless=true`; `Attribute "HeadOffset"` | `P1 (Content Batch)` |
| **VIPCaptainTag** | `Both` · `ReplicatedStorage.Assets.Cosmetics.VIPCaptainTag` | `Vanta Imported / Authored UI` (`BillboardGui`) | `140×28 px` | `BillboardGui` cloned onto `Head` as `STS_VIPCaptainTag` when `GP_VIPCaptain == true` | `P2 (Polish)` |

---

## 6. Gameplay Obstacles & Interactive Pickups (Non-Map)

| Asset Name | Place & Exact Studio Path | Current Visual State | Dimensi Saat Ini (`Size` in studs) | Kontrak Binding Wajib (JANGAN DIUBAH saat swap manual) | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **DestructibleBlockade** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.DestructibleBlockade` | `Primitive Blockout` (4 Parts) | `26.0 × 12.5 × 5.8` | `Model` `PrimaryPart = Base`; child `SplinterEmitter` (`ParticleEmitter`) & `BlockadeTag` (`BillboardGui`) -> `HPLabel` (`TextLabel`); `VS08_BlockadeId` set at runtime | `P0 (Core Visual)` |
| **SeaMine / NavalSeaMine** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.SeaMine` | `Blender Mesh Ready` (15 MeshParts) | `9.6 × 9.9 × 9.6` | `Model` `PrimaryPart = PivotRoot`; child `MineTag` (`BillboardGui`) -> `Label`; `VS08_SeaMineId` & `VS08_Detonated` set at runtime | `P2 (Polish)` |
| **SupplyBarrel** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.SupplyBarrel` | `Primitive Blockout` (2 Parts) | `7.5 × 6.6 × 6.6` | `Model` `PrimaryPart = BarrelBody`; child `BarrelTag` (`BillboardGui`) -> `Label`; `VS08_SupplyBarrelId` set at runtime | `P0 (Core Visual)` |
| **SalvageCrate** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.SalvageCrate` | `Primitive Blockout` (2 Parts) | `9.0 × 7.0 × 9.0` | `BasePart` (`SalvageCrate`) with child `Ring` (`BasePart`) & `CrateTag` (`BillboardGui`) -> `Label` | `P0 (Core Visual)` |
| **NauticalBuoy** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.NauticalBuoy` | `Blender Mesh Ready` (10 MeshParts) | `6.8 × 14.0 × 6.8` | `Model` `PrimaryPart = PivotRoot`; `Buoy_FloatBase`, `Buoy_Strut*`, `Buoy_Beacon` tinted red/gold by lane side | `P2 (Polish)` |
| **StylizedReefRock** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.StylizedReefRock` | `Blender Mesh Ready` (5 MeshParts) | `30.4 × 15.4 × 30.4` | `Model` `PrimaryPart = PivotRoot`; scaled dynamically by `reef.Radius / 13.5` | `P2 (Polish)` |
| **ForkSign / ArrivalGate** | `Gameplay` · `ReplicatedStorage.Assets.MapKit.{ForkSign, ArrivalGate}` | `Primitive Blockout` (fallback only when `MaritimeWorld` deleted) | `44×10×2` (`ForkSign`), `206×57×16` (`ArrivalGate`) | `Model` with `PrimaryPart = SignBoard` / `GateArch`; only spawned if `Workspace.MaritimeWorld` does not exist | `P2 (Polish)` |

---

## 7. Audio, Animations & UI Icons

| Asset Name | Place & Source Path | Current Visual State | Dimensi / Slot Info | Kontrak Binding Wajib | Priority Swap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Core SFX (`SoundBank.luau`)** | `Both` · `src/ReplicatedStorage/Shared/SoundBank.luau` | `Verified Creator Store IDs` (34/34 populated) | 34 roles (`breaker_flip` .. `wave_crash`) | Keep exact key names; `meme_foghorn` currently shares `ship_horn` (`1846987124`) | `P2 (Polish)` |
| **Fishing SFX (`FishingConfig.luau`)** | `Both` · `src/ReplicatedStorage/Shared/Fishing/FishingConfig.luau` | `Vanta Imported` (`19/20` populated, `Lost` empty `{}`) | 20 slots (`Cast`, `Bite`, `Reel`, `Catch*`, `Plop`, `Splash`, `Breach`, `Roar`, etc.) | `Lost` slot intentionally has `Takes = {}`; populate if a fail-catch sound is desired | `P2 (Polish)` |
| **UI Icons (`IconRegistry.luau`)** | `Both` · `src/ReplicatedStorage/Shared/IconRegistry.luau` | `Verified Roblox Asset IDs` (14/14 populated) | `ico_tool_*`, `ico_hud_*`, `ico_ui_close` | Keep exact key names; `Rod` & `FishBag` cards use Studio-authored `StarterGui.VS05_ToolHUD` | `P2 (Polish)` |
| **Kraken & Helm Animations** | `Gameplay` · `MonsterEventService` / `VS02HelmClient` (Studio `Animations`) | `Personal Account Ownership (Temp)` | 6 clips (`Kraken_Coil_Idle`, `Slam_Telegraph`, `Slam_Impact`, `Hit_Flinch`, `Death_Sink`, `Anim_Helm_Steer`) | Must be re-uploaded under the **Roblox Group** before public launch (noted in Roadmap §2.1) | `P0 (Core Visual)` (pre-launch gate) |
