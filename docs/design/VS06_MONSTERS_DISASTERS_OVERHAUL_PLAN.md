# VS-06 Overhaul Plan: Dark Abyssal Boss Monster & Dynamic Storm Disasters

> **Status:** Planned & Locked via `/grill-me` (Awaiting Owner `GO` approval)
> **Branch / PR:** `feat/vs-06-pacing-monsters-disasters` (PR #13)
> **Art Direction:** **Dark Abyssal / Horror Laut Dalam** (palet gelap & suram, kabut tebal laut dalam, monster sculpted realistis menyeramkan) — menciptakan kontras dramatis terhadap pelayaran siang cerah di Act 1 (*Bay*).

---

## 1. Visual & Atmosfer (Blender 3D + Dynamic Abyssal Weather)

Semua model monster dan ombak dibuat di **Blender** (`ropilot_blender_run_python` -> `ropilot_blender_import_model` ke `ReplicatedStorage.Assets.VS06`) dan diverifikasi visualnya sebelum dipasang ke server.

| Asset 3D (Blender) | Gaya Dark Abyssal | Staging / Anchor di Kapal (0 Clipping!) |
|---|---|---|
| `AbyssalKrakenHead` | Kepala gurita laut dalam raksasa bertanduk/berkerut, kulit obsidian-abu basah gelap, celah insang gelap, mata cekung merah-amber pucat menyala menembus kabut. | Di laut terbuka samping kapal: `localPos = (±40, -1.5, 0)` (di luar lebar kapal `HalfX = 30`, **0 clipping kabin**). |
| `AbyssalKrakenTentacle` (x2) | Tentakel organik tebal meruncing & melengkung tajam, permukaan berotot gelap dengan deretan suction-cup pucat bergerigi, pangkal dikelilingi cincin busa/ombak laut. | Mencengkeram **railing deck terbuka** di haluan & buritan: `localPos = (±29.5, +6.5, -34)` & `(±29.5, +6.5, +34)` (jauh di luar kabin tengah `Z = -18..+18`). |
| `AbyssalBarnacleCrab` | Kepiting laut dalam lapis baja kitin hitam-karat gelap dengan duri tajam, kerak teritip (barnacle) pucat, 2 capit bergerigi asimetris, mata pucat menyala (~3.8 stud lebar). | Spawn di **lantai deck kayu terbuka** (`localY = +6.5 + halfHeight`, tepat di atas `DeckUpperY = 13.5` saat `hullRoot.Y = 7` — **tidak lagi tembus bawah deck!**). |
| `AbyssalRogueWave` | Mesh dinding ombak barrel melengkung raksasa (`90x38x28 stud`) berwarna biru-hitam laut dalam dengan crest buih putih tebal + partikel spray air. | Melaju tegak lurus menghantam lambung kapal dari jarak `170 stud` -> `0 stud` dalam 4.5 detik. |

### Dynamic Dark Abyssal Storm Weather (`VS06DisasterClient`)
Saat bencana atau Boss Kraken aktif, `Lighting` & `Atmosphere` bertransisi halus (`TweenService` 2.5 detik):
- **Kabut Tebal & Langit Gelap:** `Atmosphere.Density` naik ke `0.58`, `Haze` ke `4.5`, warna kabut slate-hitam laut dalam (`RGB 18, 26, 34`), `Brightness` turun ke `0.8`, `ColorCorrectionEffect` desaturasi dingin.
- **Hujan 3D & Angin:** Partikel hujan miring 3D mengikuti kamera/kapal + SFX angin & ombak menderu + amplifikasi goyangan kapal (`Roll/Pitch`).
- **Pemulihan Halus:** Setelah bencana/boss berakhir, kabut surut dan langit kembali cerah.

---

## 2. Gameplay Monster & Boss Fight (Arcade Cepat + Multi-Fase)

### A. Act 2 (`S-CURVE`) — **Barnacle Crab Raiders**
- **Peran Taktis:** 2–3 kepiting memanjat naik dari railing luar menuju **Engine Boiler** atau **Electrical Panel** untuk menyabotase kapal.
- **Animasi & Telegraph:** Gerak menyamping cepat di atas deck, capit menjepit dengan suara berderik, mata menyala di dalam kabut tipis.
- **Counterplay:** Pemain menembak kepiting dengan **Flintlock Pistol** (2–3 tembakan) sebelum sampai di mesin; jika dibiarkan menempel, kepiting memicu kerusakan Mesin/Listrik.

### B. Act 3–4 (`RISKY` / `CLIMAX`) — **The Abyssal Kraken (Boss Multi-Fase)**
- **Shared Boss HP Bar (Arcade Cepat):** Kepala dan kedua tentakel berbagi **1 Boss HP Bar** (skala Solo & 2–6p otomatis via `DifficultyConfig`). Menembak bagian mana saja (kepala atau tentakel) langsung mengurangi HP Boss — cepat, jelas, dan tetap seru sambil mengurus kapal.
- **Fase 1 (100% -> 50% HP — *Tentacle Siege*):**
  1. Kabut gelap laut dalam turun drastis + `kraken_roar` SFX + cipratan laut besar.
  2. Kepala Kraken muncul di samping lambung (`X = ±40`), 2 tentakel mencengkeram railing terbuka (`Z = ±34`) sehingga kecepatan kapal turun `-35%`.
  3. **Tentacle Slam (Ber-Telegraph):** Setiap 5–6 detik, satu tentakel terangkat tinggi selama **2.2 detik** sambil memunculkan **zona merah gelap berdenyut di deck terbuka**. Jika menghantam: gelombang kejut (knockback + camera shake + peluang bocor/leak). Pemain menghindar sambil terus menembak.
- **Fase 2 (50% -> 0% HP — *Abyssal Enrage*):**
  1. Kraken mengaum keras, mata menyala merah tua, kabut makin pekat, interval Slam lebih cepat.
  2. **Abyssal Ink Cloud:** Semburan awan tinta hitam bergulung menutupi sebagian deck selama 6 detik (jarak pandang pendek & gerak sedikit lambat di dalam tinta).
  3. **Minion Fling:** Kraken melempar **1–2 Barnacle Crab Raiders** ke atas deck terbuka!
- **Kekalahan & Hadiah:** Saat HP = 0, Kraken kejang lalu tenggelam perlahan ke dasar laut dengan ledakan buih -> **Boss Bounty `+250 Salvage`**, kabut terangkat, kapal kembali melaju penuh.

---

## 3. Gameplay Bencana Multi-Beat (Disasters)

### A. **Lightning Squall (Badai Petir Laut Dalam)**
1. **Atmosfer:** Langit gelap + hujan deras + kilatan petir di awan jauh.
2. **Telegraph (2.0 detik):** Lingkaran listrik cyan pucat berdenyut di titik deck terbuka + suara listrik mendesis meninggi.
3. **Strike:** **Petir 3D bercabang (forked jagged lightning)** menyambar dari langit ke deck + kilat layar + `thunder_crack` SFX + **bekas hangus (*scorch mark*) & percikan listrik** di papan kayu.
4. **Counterplay:** Keluar dari lingkaran sebelum 2.0 detik (terkena = stun singkat + knockback). Sambaran dekat peralatan kapal bisa memicu *Fire* atau *Electrical*.

### B. **Rogue Wave (Ombak Raksasa Laut Dalam)**
1. **Atmosfer & Sirine:** Kabut gelap + `brace_siren` SFX + **Mesh Ombak 3D Melengkung raksasa** mendekat dari sisi lambung selama **4.5 detik**.
2. **Diegetic Cue:** Railing kapal menyala keemasan + tombol `HOLD BRACE [E]` muncul di sisi kanan bawah (animasi `Anim_Brace_Hold`).
3. **Impact:** Ombak menghantam lambung (`wave_crash` SFX + semburan air melintasi deck + camera shake keras). Pemain yang menahan Brace bertahan aman; yang gagal terhempas ragdoll + kapal miring tajam + air masuk lambung.

---

## 4. UI Overhaul (`StarterGui.VS06_DisasterHUD` — Physical Chunky Stud)

Menghapus banner raksasa tengah layar yang menutupi gameplay, diganti 3 komponen fisik Chunky Stud yang rapi dan tidak menghalangi pandangan:
1. **Top Alert Pill** (tepat di bawah `VS02_RouteHUD`, kompak): Menampilkan ikon bencana/peringatan + teks singkat + bar durasi.
2. **Abyssal Boss HP Bar** (muncul di atas tengah hanya saat Kraken aktif): Bar merah-gelap bergaya Chunky Stud dengan label `THE ABYSSAL KRAKEN`, penanda batas Fase 2 (50%), dan angka HP.
3. **Compact `HOLD BRACE [E]` Button** (kanan bawah di atas `RELOAD`, hanya muncul saat Rogue Wave).

---

## 5. Urutan Eksekusi & Gate Verifikasi (PR #13)

1. **Blender Asset Pass:** Sculpt & export 4 model Dark Abyssal (`AbyssalKrakenHead`, `AbyssalKrakenTentacle`, `AbyssalBarnacleCrab`, `AbyssalRogueWave`) ke `ReplicatedStorage.Assets.VS06` + preview render check.
2. **UI Pass:** Rebuild `StarterGui.VS06_DisasterHUD` secara fisik di Studio (Chunky Stud, Top Alert Pill + Boss HP Bar, 0 `Instance.new("ScreenGui")`).
3. **Server & Client Systems Pass:** Upgrade `MonsterEventService.luau`, `DisasterEventService.luau`, dan `VS06DisasterClient.client.luau` (weather, hujan 3D, petir bercabang, scorch mark, ombak melengkung, Boss 2 fase, Ink Cloud, fixed deck/railing anchors).
4. **Play Solo Live QA:** Tes keempat tombol DEV (`Kraken`, `Crabs`, `Lightning`, `Rogue Wave`) dengan screenshot bukti di Studio + 0 error -> Save to Cloud -> Push ke PR #13.
