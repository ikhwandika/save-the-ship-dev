# Save The Ship! — Final Execution Blueprint v2.2 (LOCKED FOR `V2.1`)
**Produk:** `Save The Ship! 🎣 [Fishing & Survival]` — *Co-op Extraction Fishing × Maritime Survival × Multi-Port Push-Your-Luck*  
**Base Codebase:** `main` @ `55ec0fc` (`0 P0 / 0 P1`, `58/58` Luau files audited, Experience Inspector `93/100`)  
**Status:** **V2.4.5 (MP-1..MP-6) COMPLETE & VERIFIED (`0` Console Errors in Lobby `v86` & Gameplay `v395`) — READY FOR `V2.5` BLENDER BATCH (2026-12-25)**  
**Tombstoned / Rejected:** Jalur B (Open World 4 ships), `Nexum-FishingSysemV3` (exploit P0 `FishGiver`, 60–103 MeshPart/ikan, risiko DMCA), Searchlight 60-stud `SpotLight`, tagging `"FishingWater"` pada `OceanTiles` (`CanQuery=false` + `StreamingEnabled`), `Highlight` 260-stud tanpa cap (limit 31 `Highlight`/client), Solo Cruise Hold/Auto-Trim (diganti Drop Anchor + `stormRate = 0.35`), `10:00` hard storm countdown (diganti S1 3-Stage Escalating Storm), `Stern Trawl`, `Bow Cannon`, `Bridge Flare`, `Salvage Crates`, `Destructible Blockades`, `Satchel`/`VantaGuard`/`DemoMap`/`Installer`/`AUTO`/`Admin` publik/`Assets/SaturnRod_Parts`/DataStore `Bag.luau`.

---

## 1. Decision Log (Grill-Me + Ronde 1–3 Final Locks)

| # | Area | Keputusan Terkunci |
| :---: | :--- | :--- |
| **1** | **Identitas Produk** | Pertahankan nama inti **`Save The Ship!`** + subtitle eksplisit **`Save The Ship! 🎣 [Fishing & Survival]`** + thumbnail dual-hook. 5 titik UX 30-detik pertama (`LobbyStands`, `ObjectivePill` Captain vs Crew, badge permanen **`FISH BAG 0/15 (UNSECURED)` → `BANKED!`**, `CUT_PONR_S` Lifeboat rescue, & `VS07_NewspaperHUD`). |
| **2** | **Fondasi Aset & Mesin Visual** | **`VantaFishing.rbxm` (Vanta Systems)** — legal komersial (`VANTA_LICENSE`). Strip bersih: `SatchelLoader`, `VantaGuard_*`, `DemoMap`/`Installer`/`FishingShowcase/Wind`, `Config.Auto`, `Admin` publik, `Assets/SaturnRod_Parts` (38 MeshPart unused), DataStore/`leaderstats` `Bag.luau`, + bersihkan hard-coupled `require(Bag/Admin)` di `FishingServer` & `BagUI`. |
| **3** | **Minigame Tarik Ikan** | **Mode `"Bar"`** + **PATCH `FishingClient:209-211`** agar `Fight.luau` & `Hooked.luau` tetap aktif di Mode `"Bar"` (dipicu perubahan `bar.fishVel` & `bar.inside`). |
| **4** | **Kontrol & Hotbar** | Matikan `CoreGuiType.Backpack`. Perluas `VS06_ActiveSlot` → `"Tool" \| "Weapon" \| "Rod" \| "Empty"` (`[1]`/`[2]`/`[3]`). Stop animasi `toolnone` saat `"Rod"`. Padatkan `VS05_ToolHUD.ActiveToolBar` (`280px → ~170px`) untuk `667×375`. **Mobile:** tombol dedikasi **`CAST / REEL`** di kanan bawah. |
| **5** | **Port & Multi-Sektor (`1 → 2 → 3`)** | **Individual Cash-Out di Port** (AFK default **`CASH OUT`**) + sisa kru lanjut dengan `AdvanceSector(nextSector)` & `VoyageSessionService.GetActiveCrewCount()` (mengabaikan `CashOutPending` / `IsSessionReleased`). |
| **6** | **Bow Cannon di Helm** | Remote khusus **`VS08_FireBowCannon`** (`±15°` **2D horizontal `shipYaw`**, range `200` stud, CD `3.0s`, unlimited ammo, prioritas: `Blockade > SeaMine > SupplyBarrel`). Input PC: **`[Space]`** + tombol HUD. |
| **7** | **Skala Aset & Urutan** | **10 Rod Unik** (2 Vanta + 8 Blender) & **50 Ikan Unik** (25 Vanta + 25 Blender). Engine & vertical slice selesai dulu (`V2.1–V2.4`) → Pilot 1+1 & batch 33 model Blender (`V2.5`) → Rebuild Map visual & final audit (`V2.6` / pasca-`V2.4`). |
| **D1** | **Solo `1p` Fishing Loop** | **Drop Anchor + `stormRate = 0.35`** di `PacingDirectorService.luau:228-231` saat Solo (`#Players <= 1` & `VS08_AnchorDropped == true` & `not krakenActive`). Kapal berhenti aman di dalam Hotspot tanpa risiko nabrak ranjau. |
| **D2** | **Skala & Berat Asli VantaFishing (Override)** | **25/25 ikan Vanta mempertahankan 100% `Weight` & `Length` asli VantaFishing** (termasuk `Leviathan` **`40,000–90,000 kg`**, `Length = 14` di tangan / `90` stud di laut). `RodCatalog` diskalakan hingga **`100,000 kg`** (`LeviathanBaneRod`), mutasi `Giant 2×–5×` tetap **trophy non-snap**, dan `ComputeValue` tetap memakai kurva ekonomi `BaseValue` V2.1. |
| **D3** | **Flare Spotter (Act 4)** | **Free Bridge Flare** di Helm (`VS08_FireBridgeFlare`, `CD 45s`, kerucut depan `±20°`, `160` stud, `6s`, cap `<= 4` Highlight + sonar). **`FlarePistol` Tier 2** (`550` Coins) tetap unggul: tembak 360° dari dek, `220` stud, `12s`, ungkap Hotspot tersembunyi + `+1.25` dmg/stun Kraken. |
| **D4** | **Lobby (`Selamatkan Kapal`)** | **No-Cast Total** (esensi *Extraction* terjaga). Gunakan **`LobbyFishingClient.client.luau`** ringan (hanya `Sfx`, `Merchant`, `SellToss`, `HeldTag`, `BagUI`). |
| **D5** | **Kapasitas Tas & Deck HOLD (Override)** | **`VoyageCatchBag` di laut:** **UNLIMITED** (hapus batas `15`/`25` & hapus tombol Release; 1 panel terpadu `VOYAGE` urut rarity/value + klik ikan untuk **HOLD** pamer di dek dengan `Massless/CanCollide=false`, auto-simpan saat ganti slot/Helm/krisis). **`FishInventory` permanen:** **`300` (Standard) / `600` (`VIPCaptain`)** dengan **Soft-Overflow** sementara di Port. |
| **D6** | **Durasi Boost DevProduct** | `ShipWide2xBoost` (`29 R$`) & `ShipLuckStorm` (`49 R$`) berlaku **lintas Sektor `1 → 3`** selama kru belum `CASH OUT` / `SHIP_LOST`. |

---

## 2. Kontrak Teknis Wajib (Hasil Audit Ronde 1–3)

### 2.1 Moving-Ship Fishing Frame (`ShipHorizCF` Hybrid)
- **Water Detection (`Shared/Water.luau`):** `Water.seaLevel()` langsung mengembalikan `ShipConfig.OceanY` (`0`). **0 raycast ke laut, 100% kebal `CanQuery = false` & `StreamingEnabled`.**
- **Hybrid Ship Frame (Anti Pitch/Roll & Anti Hull-Clip):**
  - **Anchor logis (Server & Client):** 100% mengikuti `ShipHorizCF = CFrame.new(root.Position.X, ShipConfig.OceanY, root.Position.Z) * CFrame.Angles(0, shipYaw, 0)`.
  - **Visual drag (Client-only pada `Bobber` & `Hooked`):** *Spring lag* kecil maksimal `±4–6` stud saat `|shipYawRate|` tinggi, **di-clamp 2D keluar dari `hullHalfWidth(localZ) + 4`**.
  - **Advect wajib** setiap frame sebesar `deltaShipHorizCF`: `Line.luau`, `RodFlex.luau`, `CatchShow.luau`, dan `Monster.luau`.
- **Anti-Exploit Cast & `ReelDone` (Server):**
  - Tolak cast dari Lower Deck (`localPos.Y < ShipConfig.DeckUpperY - 1.5`) atau `LandLocal` di dalam 2D footprint lambung (`|localX| <= hullHalfWidth(localZ) + 4`, `|localZ| <= 76`).
  - Validasi finite-bounds (tangkap `NaN` & `math.huge`).
  - **Dynamic `ReelDone`:** `effectiveFill = Config.Bar.Fill * rod.ReelSpeed / (fish.Speed ^ 0.5)`, `fastestSec = (1 - Bar.Start) / effectiveFill`, server cek `elapsed >= math.max(1.5, fastestSec * 0.85)`.
  - **Input Telemetry (`{ holds, holdSec }`):** Tolak hanya kasus mustahil (`holds < 1`, `holdSec < 0.15`, `holdSec > elapsed + 0.6`, `holds > math.ceil(elapsed * 25) + 5`) + server catch cooldown `>= 1.5s + Bite.WaitMin`.
- **Auto-Cancel Unified (`FishingService.ForceCancel(player)`):** Dipanggil serentak dari `CharacterRemoving`, `Humanoid.Died`, `TriggerRagdoll`, `ManOverboard`, `acquireHelm`, `MiniGameService.OpenForPlayer` (`VS05_RepairLoop`), Hold Brace `[E]`, `floodMoveMode == "SWIM"`, `PONR / Lifeboat / Golden Chest`, dan `VS06_SetSlot ~= "Rod"`.
- **Single FOV & RootJoint Owner:** 1 gate `CameraFOVController` untuk seluruh skrip kamera; gate `RodPose.luau` vs `VS08CharacterPhysicsClient` `Root.Transform` via `VS06_ActiveSlot == "Rod"`.

### 2.2 Ekonomi Konkret (`V2.1`)
- **RoundAwardTracker:** Hapus cap `450` Coins (`~470–530` Sektor 1, `~850` Sektor 2, `~1,350` Sektor 3) + tambah award `VS07`: `IronHelmsman`, `ReefMagnet`, `MasterAngler`.
- **Harga Jual Dasar Ikan (Coins, sebelum mutasi/Sektor):** `Common 20–35`, `Uncommon 45–85`, `Rare 120–200`, `Epic 280–450`, `Legendary 650–1,100`, `Mythic/Apex 1,600–3,200`.
- **Harga Rod Tier 1–10:** `0, 350, 850, 1.6k, 3.2k, 5.8k, 9.5k, 14.5k, 22k, 35k` Coins (selaras dengan `ShopCatalog` lama `6,730` Coins).

### 2.3 Atomic DataStore v2 & LiveOps Future-Proofing (`V2.1`)
- **1 Atomic `UpdateAsync`:** `BankSectorAndAward(player, sectorTxId, ...)` (dedupe via `ProcessedRoundTxIds` + `Fish.Uid`) → 0 risiko throttle 6s DataStore. Kosongkan `VoyageCatchBag` hanya setelah sukses.
- **`ReleaseSession(player): boolean`:** Wajib return status; `MatchSessionService` tunda/tolak `TeleportAsync` bila save gagal.
- **Private Sync:** `FishInventory` & `FishBestiary` lewat private `RemoteEvent:FireClient` (bukan `Player:SetAttribute`).
- **LiveOps-Ready Schema (`STS_PlayerProfile_v1`, ~24 KB < 0.6% limit 4 MB):**
  - `SchemaVersion = 2`
  - `OwnedShips = { SS_Mayday = true }`, `EquippedShip = "SS_Mayday"`, `OwnedShipCosmetics = {}`
  - `ClaimedBestiaryMilestones = {}`
  - `CaughtFishRecord.EventTag: string?` (mutasi musiman / event)
- **Data-Driven Configs Baru (`V2.1`):**
  - `SectorConfig.luau`: `Sectors[1..N]` (`Id`, `Name`, `ThemeKey`, `BossId`, `CoinMult`, `FishPoolTag`, `DifficultyScale`).
  - `LiveOpsConfig.luau`: `GetActiveModifiers()` → `{ LuckMult, MutationBonus, ActiveEventId }` untuk *Weekend Surge Event*.
- **Pacing & Trawl:** Geser `_act2ChaosDone` `24% → 19%`; Stern Trawl memakai progres maju monotonik (`-_z` tiap `700` stud).

### 2.4 Map Contract v2 (Greybox `V2.2–V2.4` → Visual Rebuild Pasca-`V2.4`)
- **Lebar Koridor Minimum X:** `>= 180` stud (`>= 60` stud air bersih/sisi dari beam kapal `60` stud) di `BAY`/`S-CURVE`/`SAFE`/`ABYSSAL`, dan `>= 150` stud (`>= 45` stud/sisi) di `RISKY` Fork.
- **Dermaga `PORT_PITSTOP` (`Z = -6800`):** Walkable di sisi kapal (`Y ≈ 20.5` stud sejajar Main Deck + auto gangplank), berisi `FishMerchant`, `RodShop`, `RunUpgradeBoard`, `SailDeeperGate` dalam radius `<= 25` stud.
- **Hotspots:** `SAFE` `1–2` (Common–Rare); `RISKY` `4–6` (Rare–Legendary) berjarak `>= 40` stud dari `Reef`/`SeaMine`.
- **3-Layer Zero-Rebuild Biome Swap (`AdvanceSector`):** (1) `LightingPresets/S1..S3_Act1..5` (fallback ke `Act1..5`), (2) `<= 15–20` prop aksen ringan dari `ServerStorage.SectorThemes` (batch 5 model + `task.wait()`), (3) re-enable pool hazards & hotspots dari `Markers`.
- **Standard Markers (`Workspace.MaritimeWorld`):** `Markers/HotspotSpawns` (`Act`, `Lane`, `Tier`), `Markers/BlockadeSpawns` (`SectorMin`, `HP`), `Markers/PortDockAnchor`, `Markers/PortStations` (`MerchantAnchor`, `RodShopAnchor`, `UpgradeBoardAnchor`), `LightingPresets/S1..S3_Act1..5`.

### 2.5 Kontrak Rigging Blender `V2.5` (8 Rod + 25 Ikan)
- **Zero `Attachment` & Zero `Motor6D`:** 100% Skinned `MeshPart` + `Bone` (semua rotasi rest = Identity Roblox `(0,0,0)`).
- **Ikan (`Assets/Fish/<NamaIkan>`):** `PrimaryPart = Body` (`CanCollide/Query/Touch = false`, `Massless = true`), Kepala `-Z`, Ekor `+Z`, Punggung `+Y`, Kanan `+X`, `MODEL_LENGTH = 2.0`, atribut wajib `Body:SetAttribute("Swim", ...)`, `NOSE`/`MOUTH` di `FishCatalog`, multi-mesh rantai `Bone` identik.
- **Rod (`Assets/<NamaRod>`):** `PrimaryPart = Rod` (`~7.3–8.3` stud), Tip `-Z`, Butt `+Z`, Reel/Ring `-Y`, Crank `-X`, `Handle → Grip, Spool, Crank, LineOut, Blank1..BlankN (^Blank(%d+)$) → Guide1..5, TipRing` + metadata `Hold`/`Butt`/`Knob`/`Flex` di `RodCatalog`.

---

## 3. Urutan Fase Eksekusi Final (`V2.1–V2.6`)

| Fase | Fokus Utama | Deliverables & Gate Verifikasi |
| :--- | :--- | :--- |
| **V2.1 (DONE)** | **DataStore v2, LiveOps/Sector Configs, Catalogs & 4 Loop Fixes** | `DataStoreProfileService` (`SchemaVersion = 2`, `BankSectorAndAward` atomik, `ReleaseSession(): boolean`, private sync, LiveOps fields), `FishCatalog` (25 Vanta normalized `0.2–1,950 kg`, harga jual, & tier `Secret` Order `7` pada `Leviathan` `4,200 C`), `RodCatalog` (10 tier), `SectorConfig`, `LiveOpsConfig`, `RoundAwardTracker` (hapus cap `450` + 3 award baru), `PacingDirectorService` (`_act2ChaosDone` → `19%` + Solo Anchor `stormRate = 0.35`), `VoyageSessionService` (`GetActiveCrewCount()` + pisahkan `AdvanceSector` dari `StartRound`). **NO `VantaFishing` unpack.** |
| **V2.2 (DONE + V2.2.1–V2.2.4 Polish)** | **Unpack & Moving-Ship `VantaFishing`** | Strip bersih + `ShipHorizCF` Hybrid + `Water` analitik `Y=0` + advect `Line`/`RodFlex`/`CatchShow`/`Monster`, Mode `"Tap"` (`Click Fast!`), Slot `[3]` (`VS06_ActiveSlot = "Rod"`) + `FishBagCard` terpadu di `VS05_ToolHUD` + `VoyageBagModal` & Deck `HOLD` (`CFrame.Angles(0, 90°, 0)` + `FishBody` wiggle), `VS02_HelmHUD` & `TacticalChase` camera (`Y=74, Z=42`) unobstructed bow view, Stern Trawl `SternTrawlRig` + HUD flash feedback, unlimited `VoyageCatchBag` (`300`/`600` permanent `FishInventory`), Glowing Hotspots. |
| **V2.3 (DONE)** | **Bow Cannon, Blockades & Flare Spotter** | `VS08_FireBowCannon` (2D `shipYaw` `±15°`, `200` stud, `[Space]` + HUD, `3.0s` CD, prioritas `Blockade > SeaMine > SupplyBarrel`), greybox Destructible Blockades (`Markers/BlockadeSpawns`, live update `VS08_WorldObstaclesJson`), Free Bridge Flare (`VS08_FireBridgeFlare`, `45s` CD, `[Q]` + HUD, `<= 4` Highlight + sonar) & `FlarePistol` Tier 2 spotter (`<= 6` shared Highlight pool + reveal `STS_ActiveHotspotsJson` + `+1.25` dmg/stun Kraken). |
| **V2.4 (DONE — V2.4A/B/C)** | **Multi-Port `1–3` + Minimal Port/Lobby Loop (Vertical Slice)** | `PORT_PITSTOP` greybox walkable (`Y = 20.5`, auto `PortGangplank`, NPC `FishMerchant` Vanta + `SellToss`), `Individual Cash-Out` (AFK default `CASH OUT`, soft-overflow, `ReleaseSession`), `AdvanceSector` 3-Layer Biome Swap (`S1→S3`), `RunUpgrades` (`HullRepair`, `ReinforcedHull`, `TrawlLuckCharm`), `LobbyFishingClient` + `LobbyFishingService` (No-Cast Total + `HoldFish` showcase), `FishMerchantModal`/`RodShopModal` + 3-tab `VoyageBagModal`, & 5 titik copywriting 30-detik pertama → **Vertical Slice 100% playable end-to-end!** |
| **V2.5** | **Pilot + Batch 33 Aset Blender (`8 Rod + 25 Ikan`)** | Pilot **1 Ikan + 1 Rod** ke Studio (`0` axis flip, `Swim` & `RodFlex` OK) → batch sisa 7 Rod + 24 Ikan (total 10 Rod + 50 Ikan). |
| **V2.6** | **Visual Map Rebuild, Lobby Showcase, Monetisasi v2 & Final Audit** | Visual Rebuild Map Sektor 1–3 sesuai Map Contract v2 (koridor `>= 180`/`150` stud, dermaga interaktif, `Markers`, **termasuk integrasi `VantaSea_Free.rbxm` (Vanta Systems) — disetujui masuk slot V2.6**), Lobby `HeldTag`, Monetisasi v2 (`TwoXLuck`, `VIPCaptain`, `ShipLuckStorm` lintas Sektor `1→3`), QA Mobile `667×375`, & Final Parallel Audit **`0 P0 / 0 P1`**. |
