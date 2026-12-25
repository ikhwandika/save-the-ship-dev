# Save The Ship! — Master Product & LiveOps Roadmap (v2.0 → Post-Launch)
**Produk:** `Save The Ship! 🎣 [Fishing & Survival]`  
**Baseline Codebase:** `main @ 55ec0fc` (`0 P0 / 0 P1`, `58/58` Luau audited, Experience Inspector `93/100`)  
**Blueprint Referensi:** `STS_V2_EXTRACTION_FISHING_BLUEPRINT.md` (**v2.2 FINAL LOCKED**)  
**Strategi Rilis:** Soft Launch v1.0 ditahan; rilis publik langsung di **v2.0 (Extraction Fishing × Maritime Survival)** agar *core loop* kru langsung seru sejak hari pertama.

---

## 1. Fase Produksi v2.0 (`V2.1 → V2.6`)

Urutan produksi dikunci **Engine & Vertical Slice dulu (`V2.1–V2.4`)**, baru produksi aset masif Blender (`V2.5`) dan Visual Map Rebuild (`V2.6`), sehingga *feel* gameplay terbukti solid sebelum masuk tahap seni massal.

| Fase | Target Utama | Deliverables Kunci | Gate / Syarat Lanjut |
| :--- | :--- | :--- | :--- |
| **V2.1 (DONE)** | **Fondasi Data, Ekonomi & LiveOps** | `DataStoreProfileService` v2 (`SchemaVersion = 2`, atomic `BankSectorAndAward`, `ReleaseSession(): boolean`, private sync, LiveOps fields), `FishCatalog` (25 Vanta normalized `0.2–1,950 kg`, harga jual, & tier `Secret` Order `7` pada `Leviathan`), `RodCatalog` (10 tier), `SectorConfig`, `LiveOpsConfig`, `RoundAwardTracker` (hapus cap `450` + 3 award `VS07`), `PacingDirectorService` (`_act2ChaosDone` → `19%`, Solo Anchor `stormRate = 0.35`), `VoyageSessionService` (`GetActiveCrewCount`, pisah `AdvanceSector`). | `0` error/warning console Studio; smoke test DataStore & Catalog lolos; **belum** unpack `VantaFishing.rbxm`. |
| **V2.2 (DONE + V2.2.1–V2.2.3)** | **Mesin Mancing di Kapal Bergerak** | Unpack & strip bersih `VantaFishing.rbxm`, `Water.seaLevel()` analitik `Y = 0`, Hybrid `ShipHorizCF` + advect `Line`/`RodFlex`/`CatchShow`/`Monster`, Mode `"Tap"` asli Vanta, Slot `[3]`, single `CameraFOVController`, Mobile `CAST/TAP!` aman `667×375`, `ForceCancel` + rate-limit `25/s` + cleanup `PlayerRemoving`, `DriftwoodRod` starter, **Unlimited `VoyageCatchBag`** + `FishInventory` **`300`/`600`**, Unified Inventory Drawer (`VOYAGE` sorted + Deck **HOLD** Flex & tombol `SIMPAN`), 1-Fish Lifeboat Rescue, Captain's Stern Trawl Net (`TRAWL NET` bar, `+50%` Luck, rarity cap non-Secret, diegetic buoy/ropes/wake/burst, Co-op `+15` Coins), Solo Anchor (`stormRate = 0.35`), & stabilized `TacticalChase`/`BowCam`. | Tes mancing mulus saat kapal `Cruise`/`Overdrive`/belok tajam/ombak 25°; `>15` ikan masuk bag mulus, HOLD ikan di dek `Massless/CanCollide=false`, kamera Helm & `0 P0 / 0 P1` lolos Play Solo. |
| **V2.3 (DONE + V2.3.1–V2.3.2)** | **Aksi Nahkoda & Visibilitas Act 4** | `VS08_FireBowCannon` (2D `shipYaw` `±15°`, `200` stud, `[Space]` + HUD, `3.0s` CD, prioritas `Blockade > SeaMine > SupplyBarrel`), Destructible Blockades (`Markers/BlockadeSpawns` + `VS08_WorldObstaclesJson`), Free Bridge Flare (`VS08_FireBridgeFlare`, `45s` CD, `[Q]` + HUD, `±20°`, `160` stud, `6s`, `<= 4` Highlight + sonar), `FlarePistol` Tier 2 spotter (`<= 6` shared Highlight pool + deduplikasi marker + skip `VS08_Detonated` + reveal `STS_ActiveHotspotsJson`), `V2.3.1` hardening, plus **`V2.3.2` Visual/VFX & Mobile HUD Polish** (`TrawlToast` vs `SIMPAN` terpisah, hotbar 4-kartu responsif `667×375`, `SecretCatchBanner` responsif, Hotspot bubbles + `PointLight`, siluet tiang & splinter Blockade, muzzle/splash/ember VFX Bow Cannon & Flare, dan blip Blockade kuning-oranye di minimap). | Total `Highlight` aktif di badai + Kraken + Flare tidak pernah melebihi limit `31` engine Roblox; Solo & Co-op lancar tembus Act 4. |
| **V2.4A (DONE)** | **Server Economy, 3-Tab Bag & Merchant/RodShop UI** | `DataStoreProfileService` (`SellFish`, `SellAllFish`, `BuyRod`, `EquipRod` anti-dupe & atomik + `StorageCap`/`Coins` di `STS_ProfileFishingSync`), `STS_PortEconomyAction` rate-limited, `VoyageBagModal` 3-tab (`VOYAGE`/`STORAGE`/`RODS`), & `V24PortShopClient` (`FishMerchantModal` + `RodShopModal` responsif `667×375`). | Ready untuk `V2.4B` (`PORT_PITSTOP` 3D & `ProximityPrompt` binding). |
| **V2.4B (DONE)** | **Walkable `PORT_PITSTOP`, Vanta `FishMerchant`, Cash-Out & `AdvanceSector`** | `PortPitstopService` (`PortPitstopDock` `Y = 20.5` + auto `PortGangplank`, NPC `FishMerchant` Vanta + `Bucket` + `Merchant.luau` & `SellToss.luau`, `RodShopStand`, `RunUpgradeBoard`, `SailDeeperGate`), `RunUpgrades` (`HullRepair`, `ReinforcedHull`, `TrawlLuckCharm`), Individual Cash-Out (`45s`→`3s`, AFK = `CASH_OUT`, `ReleaseSession`), & `AdvanceSector` 3-Layer Biome Swap (`S1→S3`). | Ready untuk `V2.4C` (`LobbyFishingClient` + 5 titik copywriting). |
| **V2.4 (DONE — V2.4A/B/C)** | **Vertical Slice Playable End-to-End** | `PORT_PITSTOP` greybox walkable (`Z = -6800`, `Y = 20.5`, Safe Harbor), `Individual Cash-Out` (AFK default `CASH OUT`, soft-overflow, `ReleaseSession`), `AdvanceSector` 3-Layer Biome Swap, `RunUpgrades`, `LobbyFishingClient` + `LobbyFishingService` (No-Cast Total, `HoldFish` showcase, `SellToss`), 3-tab `VoyageBagModal`, `FishMerchantModal`/`RodShopModal`, & 5 titik UX 30-detik pertama. | **Playtest Penuh Lolos:** Pemain bisa berlayar → mancing → sandar → jual → beli Rod → lanjut Sektor 2–3 → Cash Out ke Lobby tanpa bug/dupe. |
| **R1–R3B (DONE)** | **Studio-First Asset & UI Migration** | **R1 (`19c4dc6`):** `FishingEconomyService` dedup, zero `_G`, single `VoyagePhase` owner.<br>**R2 (`dafbb7f`):** 100% migrasi UI prosedural ke template `StarterGui` (`STS_LobbyFishingHUD`, `STS_PortHUD`, `STS_WorldTemplates`, `VS05_ToolHUD`, `VS02_*`, `VS08_*`, `VS09_*`) + pembersihan `UITheme`.<br>**R3A (`5379587`):** `PortPitstopDock`, `LobbyFishingStations`, `DestructibleBlockade`, `ShipProps`, `Cosmetics` ke Studio.<br>**R3B (`a0c43e3` + `1527caa`):** `SS_Mayday`, `MapKit`, `WorldUI`, `Anchors`, Ship FX, `Seat_1..6`, dan isolasi `Workspace.Gameplay` (`Gameplay v372` / `Lobby v71`). | `0` procedural UI/3D di script target; Rojo build & Play Solo Gameplay/Lobby lolos (`0` error); peta swap aset tercatat di [`docs/registers/ASSET_PLACEHOLDER_MAP.md`](../registers/ASSET_PLACEHOLDER_MAP.md). |
| **V2.4.5 (DONE — MP-1..MP-6)** | **Core Loop, Lobby Tutorial & UX Overhaul** | **MP-1 (`1ea21ea`/`bd5ca36`):** Cut bloat (`Stern Trawl`, `Bow Cannon`, `Bridge Flare`, `Salvage Crates`, `Destructible Blockades`; sisakan `SeaMines` + `SupplyBarrels`).<br>**MP-2 (`2d52434`/`4bbe36f`):** Hapus timer kalah otomatis `10:00` -> **3-Stage Escalating Storm** (`CALM SEAS` -> `SQUALL +25% LUCK` -> `ABYSSAL STORM 2x MYTHIC/SECRET`).<br>**MP-3 (`6a0bf00`/`666439a`):** Anti-pileup (`MaxConcurrentSolo = 1`, `BreathingCooldown = 18s`) + 1-line explicit `ObjectivePill` signposting.<br>**MP-4 (`430e948`/`fd11f3a`):** 4 Studio-First Fishing Zones (`Workspace.Gameplay.Markers.FishingZones`, `Radius = 55`) + Solo Auto-Anchor + Radar/Map pins.<br>**MP-5 (`b792c48`/`cc7c4ec`):** Lobby 10-second Tutorial Pond (`Workspace.LobbyFishingStations.LobbyFishingPond`, `1:10` Uncommon+ odds, Leviathan `Hooked` guard) + `QUICK CREW`/`SAIL SOLO` matchmaking hygiene.<br>**MP-6 (QA):** Full Play Solo Lobby (`v86`) & Gameplay (`v395`) + `screen_capture` terverifikasi `0` error. | `V2.4.5` lulus Play Solo end-to-end (Lobby & Gameplay `0` error/warning); siap lanjut produksi batch Blender **`V2.5`**. |
| **V2.5** | **Pilot + Batch 33 Aset Blender** | Pilot **1 Ikan + 1 Rod** ke Studio (`6e106ea`/`2f520d8`: `DriftwoodRod` 31/31 bones + `Lantern Snapper` 7/7 bones **DONE**) → produksi batch sisa **7 Rod + 24 Ikan** (total **10 Rod Unik + 50 Ikan Unik**). | Seluruh 50 ikan & 10 rod terpasang di `FishCatalog`/`RodCatalog`, lolos cek berat/skala `MODEL_LENGTH = 2.0`, FPS HP stabil. |
| **V2.6** | **Visual Map Rebuild, Monetisasi & Polish** | **Rebuild Map Visual Sektor 1–3** sesuai Map Contract v2 (koridor `>= 180`/`150` stud, dermaga interaktif, `Markers` standar, 3-Layer Biome, **termasuk `VantaSea_Free.rbxm` (Vanta Systems) yang disetujui masuk slot V2.6**), Lobby `HeldTag` Showcase, Monetisasi v2 (`TwoXLuck` `199 R$`, `VIPCaptain` `110` slot, `ShipLuckStorm` `49 R$`, `ShipWide2xBoost` `29 R$` lintas Sektor `1→3`), QA Mobile `667×375`, & **Final Parallel Code Audit**. | **`0 P0 / 0 P1`** di seluruh codebase; Experience Inspector `>= 93/100`; siap migrasi ke Production. |

---

## 2. Tahap Pra-Rilis & Soft Launch v2.0

Setelah `V2.6` lulus audit, eksekusi checklist rilis ini sebelum membuka trafik iklan/organik:

1. **Group Transfer & Kepemilikan Aset:**
   - Publikasikan kedua place (`Selamatkan Kapal` Lobby & `SaveTheShip_Permainan` Gameplay) di bawah **Roblox Group** resmi.
   - Re-upload / verifikasi kepemilikan **6 animasi Kraken & Helm** (`Kraken_Coil_Idle`, `Slam_Telegraph`, `Slam_Impact`, `Hit_Flinch`, `Death_Sink`, `Anim_Helm_Steer`) di bawah Group agar tidak gagal muat di server publik.
2. **Storefront & Discovery Packaging:**
   - **Judul:** `Save The Ship! 🎣 [Fishing & Survival]`
   - **Thumbnail & Icon:** 1 *key art* dual-hook (kapal miring diterjang badai + Kraken di belakang, kru di haluan menarik ikan raksasa menyala) — siapkan 2–3 varian untuk A/B test CTR di Roblox Ads.
   - **Compliance Check:** Verifikasi `PolicyService` & `MonetizationService` (`0` *paid random items*, seluruh GamePass/DevProduct transparan).
3. **KPI Gate Soft Launch (Minggu 1–2):**
   - **Stabilitas:** Error rate `< 1%`, `0` laporan data loss/dupe ikan, FPS mobile `667×375` stabil `45–60 FPS`.
   - **Retensi & Sesi:** Target **D1 Retention `>= 15–20%`**, **Average Session Length `>= 12–15 menit`** (minimal 1–2 voyage lengkap).
   - **Keseimbangan Ekonomi:** Pemain baru bisa membeli **Rod Tier 2 (`350` Coins)** setelah run ke-1 dan **FlarePistol (`550`) / Rod Tier 3 (`850`)** di run ke-2–3. Jika terlalu cepat/lambat, tuning cukup lewat `FishCatalog` & `RodCatalog` tanpa ubah engine.

---

## 3. LiveOps Roadmap Pasca-Launch (Mingguan, Bulanan & Kuartalan)

Karena arsitektur `V2.1` sudah dirancang *data-driven* (`SectorConfig`, `LiveOpsConfig`, `FishCatalog`, `RodCatalog`, `OwnedShips`), tim bisa menjalankan ritme update yang cepat dan konsisten:

### A. Ritme Mingguan — *Content Drop & Weekend CCU Spike*
- **Weekly Fish & Rod Drop:** Tambah **5–8 spesies ikan baru** + **1 Rod baru** atau **1 Mutasi Musiman** (`CaughtFishRecord.EventTag`: mis. *Bioluminescent*, *Ghostly*, *Stormforged*) lewat pipeline Blender standar.
- **Weekend Surge Event (Terjadwal via `LiveOpsConfig`):** Event otomatis 1–2 jam tiap akhir pekan (mis. *"Leviathan Tide"* atau *"Blood Moon Surge"* — `2×` peluang Rare/Mythic/Secret, zero paid RNG) untuk mendongkrak *concurrent players* dan *return rate*.

### B. Ritme Bulanan — *Bioma Baru & Progresi Jangka Panjang*
- **Bulan 1 (v2.1 — *Frozen Sea Update*):**
  - Tambah **Sektor 4: *Frozen Sea*** lewat entri baru di `SectorConfig` + `LightingPresets/S4_Act1..5` (bongkahan es hanyut + 10 ikan Arktik + 2 Rod baru).
  - Aktifkan **Bestiary Milestones** (`ClaimedBestiaryMilestones`): hadiah Coins, Gelar (*Title*), dan aura Rod saat melengkapi 25% / 50% / 100% Bestiary per Sektor.
- **Bulan 2 (v2.2 — *Captain's Pride Update*):**
  - Tambah **Sektor 5: *Volcanic Caldera*** (hujan abu, rintangan lava rock, 10 ikan Magma).
  - Rilis **Ship Cosmetics (`OwnedShipCosmetics`)**: *Hull Skins*, bendera kru, dan **Rak Piala Ikan Raksasa** di dek kapal & dermaga Lobby untuk pamer *trophy* Mythic/Secret.

### C. Ritme Kuartalan — *Ekspansi Meta & Sosial*
- **Kuartal 2 (v2.3 — *New Apex Bosses*):** Tambah bos laut baru selain Kraken lewat `SectorConfig.BossId` — mis. ***Megalodon*** (kombinasi pancingan raksasa + Bow Cannon) dan ***Ghost Galleon*** (perang meriam & boarding).
- **Kuartal 3 (v2.4 — *Ship Classes*):** Aktifkan `OwnedShips` & `EquippedShip` dengan *trade-off* taktis nyata:
  - *S.S. Mayday* (Balanced — default),
  - *Swift Schooner* (lebih cepat & lincah belok, tapi `VoyageCatchBag` lebih kecil),
  - *Deep Trawler* (lebih lambat, tapi kapasitas `VoyageCatchBag` lebih besar & *Stern Trawl* lebih cepat).
- **Kuartal 4 (v2.5 — *Harbor Social & Trading*):** Sistem **Trading / Gifting Ikan** di Lobby (dengan gerbang `PolicyService` ketat) + **Crew Weekly Leaderboards** (ikan terberat, sektor terdalam, kru tersukses).

---

## 4. Disiplin Eksekusi (Non-Negotiables)
1. **Satu Fase = Satu Gate:** Jangan pernah masuk fase berikutnya sebelum console bersih dan smoke test Studio lolos.
2. **Data-Driven First:** Setiap konten baru (ikan, rod, sektor, event) wajib masuk ke modul *Catalog/Config*, bukan *hardcode* di service inti.
3. **Sync Dokumentasi Wajib:** Setiap milestone selesai, update status di repo & blueprint agar konteks antara Game Director dan Antigravity selalu 100% sinkron.
