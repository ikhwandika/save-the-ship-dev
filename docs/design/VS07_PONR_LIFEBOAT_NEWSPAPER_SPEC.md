# VS-07 Blueprint (DEEP-LOCKED): Clear PONR, Titanic Chaos Lifeboat & Spinning Maritime Newspaper

> **Branch:** `feat/vs-07-ponr-lifeboat-newspaper`
> **Status:** Deep-Locked via 2-Stage `/grill-me` (8/8 decisions) — Awaiting Owner `GO`
> **Skills Applied:** `/game-feel`, `/game-loop`, `/game-visuals`, `/game-design-theory`, `/game-changing-features`, `/camera-systems`, `/roblox-camera`, `/roblox-ui-genre-studs`
> **Scope:** Fokus penuh `VS-07` (*Feel Nahkoda* masuk `VS-08`; tanpa DataStore/Monetisasi).

---

## 1. Blender 3D Assets (`ReplicatedStorage.Assets.VS07`)

1. **`SharedLifeboat`** (sculpted di Blender, verifikasi `check_model` + preview screenshot):
   - Lambung sekoci oranye penyelamat (`#F06418`) + lis putih + 6 bangku kayu + 2 dayung + 2 ban pelampung di sisi + lentera suar di haluan + rangka davit baja.
   - Dipasang di deck buritan terbuka (`localPos = (18, +13.5, +44)` — tepat di atas lantai deck atas `DeckUpperY = 13.5`).
2. **`CaptainsGoldenChest`** (sculpted di Blender):
   - Peti harta kapten berbingkai emas-kuningan berkilau (`#F5B82E`) + gembok besar + cahaya suar emas di dekat Bridge (`localPos = (0, +13.5, -18)`) yang hanya aktif saat fase PONR.

---

## 2. PONR Escape Loop (`25s` Titanic Chaos + Edge-Case Safety + Chest Relay)

- **Atomic Trigger:** `WaterLevel >= 100%` (atau DEV `Force PONR`) mengunci ronde ke `PONR_EVAC` dengan `roundTxId` idempoten (semua monster/bencana aktif dihentikan).
- **Smart Emergency Escape Assist (Lower Deck & Overboard Edge Cases):**
  - **Lower Deck Buoyancy + Neon Floor Chevrons:** Saat PONR mulai, pemain di Lower Deck mendapat dorongan apung lembut ke atas tangga + **jalur panah neon kuning-oranye di lantai & tangga** yang memandu langsung ke Shared Lifeboat tanpa nyangkut langit-langit.
  - **Swim-to-Lifeboat Rescue Window (`4.0s`):** Jika pemain terpental jatuh ke laut sebelum/saat sekoci turun ke air, pemain tidak langsung mati — ia punya jendela 4 detik saat sekoci meluncur untuk berenang mendekati sekoci (atau menekan prompt `CLIMB ABOARD [E]` di air) dan ikut selamat!
- **Risk-Reward *Golden Captain's Chest* (`+150 Salvage` — Physical Carry + Drop-on-Ragdoll + Relay):**
  - Peti benar-benar dipegang dua tangan karakter (`-20%` walkspeed, slot alat/senjata nonaktif sementara, aura emas menyala).
  - **Slapstick Drop & Co-op Relay:** Jika pembawa peti terkena **ragdoll** (ledakan boiler atau tergelincir di deck miring `28°`), peti **terlepas dan meluncur bebas mengikuti kemiringan deck**! Kru lain (atau pembawa setelah bangun) bisa menangkap & mengestafetkannya sebelum jatuh ke laut!
  - Jika pembawa peti berhasil duduk di sekoci → peti otomatis diletakkan di tengah sekoci (terlihat jelas di kamera sinematik!) → **`+150 Salvage` + Award `GREEDY PIRATE`**.
- **Anti-Grief Shared Lifeboat Boarding, Seated Agency & Synchronized Davit Drop:**
  - `BOARD LIFEBOAT [E]` mendudukkan pemain ke salah satu dari 6 bangku sekoci (kebal dorong/ragdoll).
  - **Seated Agency (`[Q]` / Tombol `SHOUT "HURRY!"`):** Kru yang sudah duduk bisa meniup peluit darurat + menembakkan **suar oranye kecil** ke langit + speech bubble `"HURRY UP!"` untuk memandu teman yang masih di kapal!
  - **Diegetic Counter:** Billboard di atas sekoci menampilkan `X / N CREW ABOARD`.
  - **Anti-Grief Auto-Launch:** Tidak ada tombol launch manual; sekoci meluncur otomatis saat **100% kru aktif sudah duduk** (jeda dramatis `1.0s`) ATAU **timer 25 detik habis**.
  - **Davit Drop Impact:** Suara rantai putus (*CLANG!*) → sekoci jatuh menghantam permukaan laut (`Y = 0.5`) dengan **hit-stop `0.08s` + splash air raksasa + `trauma^2` shake**, lalu kru mendayung menjauh 68 stud dari kapal!

---

## 3. 3-Stage Blockbuster Sinking (`/game-feel` + `/game-visuals`)

| Stage | Waktu | Audio, Visual & Fisika Kapal |
|---|---|---|
| **Stage 1 — Red Alert** | `25s -> 16s` | Klakson & sirine darurat (`brace_siren`), 4 lampu merah darurat berkedip bergantian di deck, kepulan asap hitam tebal dari cerobong (*smokestack*), kapal mulai miring `0° -> 14°`. |
| **Stage 2 — Structural Groan & Boiler Blasts** | `16s -> 7s` | 3 ledakan boiler/uap beruntun (`engine_explode` SFX + `trauma^2` shake + percikan bara api + radial knockback kecil), kapal miring ekstrem hingga `28°` & haluan menukik `-14°`, lambung turun `-10` stud. |
| **Stage 3 — Final Plunge & Davit Release** | `7s -> 0s` | Suar oranye menyala terang di sekoci + pusaran buih putih raksasa mengelilingi lambung yang karam (`Y` turun `-22` stud) → Davit Drop Splash! |

---

## 4. 3 Dedicated Cinematic Cameras & Harbor Win Fanfare (`/camera-systems` + `/roblox-camera`)

Semua kamera menggunakan frame-rate-independent exponential smoothing (`1 - exp(-rate * dt)`) + additive `trauma^2` shake + raycast wall-safety:
1. **Selama PONR (di kapal):** Kontrol pemain tetap penuh + **Dutch-Angle Tilt lembut (`±4°`)** mengikuti kemiringan kapal + shake ledakan boiler.
2. **`PARTIAL_SAVE` (Lifeboat Escape — `4.2s`):** **Hero Over-Shoulder Lifeboat Cam** di depan sekoci → **kru + Golden Chest di foreground**, **S.S. MAYDAY yang miring terbakar & tenggelam di background**!
3. **`HARBOR_ARRIVAL` (Win — `3.2s`):** Kapal melambat mulus menembus gapura *HARBOR ARRIVAL* + klakson panjang (`ship_horn`) + **2 tembakan suar konfeti emas/biru dari haluan** + **Triumphant Harbor Flyby Cam**!
4. **`SHIP_LOST` (0 Selamat — `3.5s`):** **Slow Crane Pull-Up Cam** naik perlahan menjauh di atas pusaran buih & asap hitam kapal yang karam.

---

## 5. Spinning Maritime Newspaper (`StarterGui.VS07_NewspaperHUD`) & Co-op Ready-Vote

Dibangun **100% fisik di `StarterGui`** (Parchment `#F4EAD2` + Deep Ink `#18161A` + garis & tombol 3D **Chunky Stud**):
- **Spinning Slam Entrance:** Koran berputar masuk (`Rotation: -360° -> -1.8°`, `Scale: 0.15 -> 1.0`) + SFX hantaman kertas.
- **Masthead, Dynamic Headline & Contextual Sub-Headline:**
  - `THE HARBOR CHRONICLE` · `EDITION #<Round>` · `5¢`
  - **Sub-Headline Dinamis** membaca kejadian asli ronde (mis. *"Crew slays Abyssal Kraken and limps into harbor with 78% flooded hull!"* / *"Greedy crewman drops Captain's Chest on tilted deck before diving into lifeboat!"*).
- **Live Crew Photo Box:** Avatar headshot kru (`Players:GetUserThumbnailAsync`) + caption lucu.
- **Animated Ink Grade Stamp (`S` / `A` / `B` / `C` / `F`):** Menghantam sudut kanan atas koran `0.5s` kemudian (`Scale 2.4 -> 1.0`, miring `-12°`, `ui_perfect` SFX + micro-shake). Formula rating transparan (Outcome + Salvage/Bounty/Chest + Crew Survival %).
- **Slapstick Awards Grid (`RoundAwardTracker.luau`):** *KRAKEN SLAYER*, *MASTER PLUMBER*, *HUMAN RAGDOLL*, dan *GREEDY PIRATE* (muncul jika Captain's Chest berhasil diselamatkan!).
- **Anti-Rush Replay (`SAIL AGAIN!`):**
  - **Solo (1p):** Langsung reset & berlayar lagi.
  - **Co-op (2–6p):** Ready-Vote (`READY X / N`) + **auto-start countdown 12 detik** agar semua kru sempat membaca koran & tertawa melihat award mereka!
- **DEV QA (`StarterGui.VS01_DebugHUD`):** Tambah tombol `Force PONR` & `Force Win` untuk tes instan ketiga ending di Play Solo.
