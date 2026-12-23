# SAVE THE SHIP! — Master Game Design Document (GDD v1.0)

**Status:** `DESIGN APPROVED (48/48 GDI LOCKED) — PRE-PRODUCTION`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Concept Source (Archived):** [`INITIAL_GAME_CONCEPT_v0.1.md`](../archive/pre-soft-launch/INITIAL_GAME_CONCEPT_v0.1.md)  
**Decision Authority:** [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md) (`GDI-L1-Q01` .. `GDI-L5-Q08`)  
**Growth & LiveOps Companion:** [`GROWTH_AND_LIVEOPS_STRATEGY.md`](GROWTH_AND_LIVEOPS_STRATEGY.md)

---

## 1. Game Identity & Core Experience (`GDI-L1-Q01` .. `Q12`)

- **Target Audience & Tone (`L1-Q01`):** *Accessible Arcade Co-op dengan Skill Ceiling* — mudah dimasuki pemula & pemain mobile dalam 30 detik, namun memiliki kedalaman koordinasi dan efisiensi untuk kru berpengalaman.
- **Core Player Fantasy (`L1-Q02`):** *Voyage Crew Under Pressure* — keseimbangan antara progres pelayaran menuju tujuan dan manajemen krisis kapal.
- **Unique Selling Point (`L1-Q03`):** *Physical Slapstick & Expressive Crew Chaos* — komedi fisik, reaksi karakter ekspresif, dan kekacauan kru yang menghibur.
- **Crew Size & Solo Support (`L1-Q06`, `L1-Q07`):** **1–6 pemain per kapal**; mode **Solo (1p)** tetap viable melalui *difficulty/pacing scaling* dan bantuan otomasi terbatas.
- **Session Duration & Cadence (`L1-Q08`, `L1-Q09`):** Target **6–8 menit (`4.800 stud`)** untuk mode Normal / Vertical Slice *(penyesuaian yang disetujui Owner dari 10–15 menit agar lebih padat & ramah retensi Roblox; durasi 10–15 menit disimpan untuk mode Long/Hard Expedition pasca-VS)*, menggunakan ritme **Wave / Escalating Peaks & Recovery Windows** (fase tenang → lonjakan krisis → jendela pemulihan → klimaks).
- **Roles & Teamwork (`L1-Q10`):** *Required Matching Tool per Crisis (CR disetujui Owner dari Soft Specialization)* — setiap krisis wajib memakai alat yang sesuai dari rak alat (`Hammer` = bocor, `Wrench` = mesin/listrik, `Extinguisher` = api, `Bucket` = ciduk air; pompa bilge tanpa alat genggam), bebas ditukar tanpa *hard class lock* dan rak alat *auto-respawn* tak terbatas mencegah *soft-lock*.
- **Win & Two-Tier Loss/Evacuation Outcome (`L1-Q04`, `L1-Q05`):**
  - **Win:** Kapal mencapai titik tujuan/pelabuhan aman; kondisi akhir kapal & kru menentukan peringkat kualitas kemenangan.
  - **Evacuation (`Partial Save`):** Jika kapal melewati ambang batas kritis (*Point of No Return*), objektif berubah menjadi evakuasi ke sekoci penyelamat (kru selamat = *Partial Save*, kapal tetap hilang).
- **Replayability & Visual Direction (`L1-Q11`, `L1-Q12`):** *Dynamic Incident Combinations & Unpredictable Stories* dengan gaya visual **Stylized / Vibrant Cartoon-Arcade** (warna cerah, siluet tegas, VFX & animasi ekspresif).

---

## 2. Core Gameplay Architecture (`GDI-L2-Q01` .. `Q13`)

### 2.1 Ship Movement, Control & Layout
- **Movement Model (`L2-Q01`, `L3-Q03`, `L4-Q04`):** Target desain adalah kapal bergerak nyata di perairan (*Hybrid* — siap fallback ke model stabil bila ditemukan kendala fatal saat build), dengan **Full Uncapped Ragdoll / Realistic Sea Physics** untuk komedi slapstick maksimal. *(Risiko teknis kritis tercatat di `RSK-05`.)*
- **Steering & Throttle (`L2-Q02`):** *Guided Course + Manual Hazard Evasion & Speed Control* — kapal bergerak dalam koridor pelayaran menuju tujuan; pemain di kemudi menghindar rintangan (karang/ombak) dan mengatur kecepatan kapal.
- **Spatial Layout (`L2-Q03`):** *Compact Multi-Zone Vessel* (2–3 zona terhubung rapat: Dek Atas/Bridge/Sekoci + Dek Bawah/Mesin/Lambung yang lega untuk 6 pemain & ramah kamera mobile).

### 2.2 Crisis Systems, Flooding & Cascades
- **5 Core Crisis Systems (`L2-Q04`):**
  1. `Hull Damage` (kebocoran lambung)
  2. `Flooding & Bilge Pump` (banjir & pengurasan)
  3. `Engine Failure` (kerusakan mesin / tenaga kapal)
  4. `Electrical Failure` (gangguan listrik kapal)
  5. `Fire` (kebakaran area/stasiun)
- **2-Stage Flooding (`L2-Q05`):** *Progressive Water Level* — menambal kebocoran menghentikan air baru masuk, sedangkan pompa/ember menguras air yang sudah menggenang.
- **Inter-System Cascades (`L3-Q01`):** *Shallow 1–2 Step Readable Cascades* (dampak langsung yang jelas seperti listrik mati mematikan pompa, tanpa *death-spiral* beruntun otomatis).
- **Incident Pacing (`L2-Q07`):** *Pacing Director Adaptif + Telegraph Visual Lingkungan* menyesuaikan ritme insiden dengan status kapal, fase gelombang, dan jumlah kru aktif (`L2-Q11`: Dynamic Crew Scaling + Pre-Round Difficulty Tier; VS hanya mode Normal).

### 2.3 Repair, Cooperation & Evacuation
- **Repair Interaction (`L2-Q06`):** *Interactive Mini-Game UI Wajib* — tiap tipe kerusakan membuka panel mini-game khusus yang ringkas (non-full-screen), ramah sentuhan mobile, cepat diselesaikan, dan dipermudah oleh alat terkait (`L1-Q10`).
- **Cooperation & Slapstick Friction (`L2-Q08`):** Semua tugas tetap solo-able, kerja sama mempercepat/mempermudah penyelesaian (*Cooperative Boost*), ditambah friksi slapstick ringan tak mematikan (terpeleset/senggol lucu ber-cooldown anti-grief).
- **PONR & Shared Lifeboat (`L2-Q09`, `L2-Q10`):** Saat batas mutlak tercapai, PONR terkunci permanen (perbaikan dikunci) dan countdown tenggelam dimulai; kru berlari ke **Shared Lifeboat** yang meluncur otomatis saat semua kru hidup naik atau countdown habis.
- **Outcome & Awards (`L2-Q12`):** *Tiered Performance Rating + Fun Slapstick Awards + Currency* di layar akhir.

### 2.4 4-Act Expedition Pacing (`[ASSUMPTION]` Starting Numbers — Anti Mid-Game Fatigue)
Untuk menjaga kurva *Flow* selama ekspedisi **6–8 menit (`4.800 stud`)** (`L1-Q08` disesuaikan untuk Normal/VS, `L1-Q09`):
- **Act 1 — Departure Bay & First Leak (`0:00–1:30`, `0 .. -800` `[ASSUMPTION]`):** Cuaca cerah/berombak ringan; 1 insiden pemanasan (*Zero-Text-Wall Onboarding* `L5-Q02`) agar pemain baru langsung mencoba kemudi, mini-game & alat.
- **Act 2 — S-Curve Reef Channel (`1:30–4:00`, `-800 .. -2.000` `[ASSUMPTION]`):** Kemudi aktif menghindari karang di tikungan S, *Floating Salvage*, serta kombinasi 2–3 krisis.
- **Act 3 — Island Fork & Maelstrom Climax (`4:00–6:30`, `-2.000 .. -3.800` `[ASSUMPTION]`):** *Safe vs Risky Route Split* mengitari pulau tengah + badai puncak & **Rogue Wave ("BRACE FOR IMPACT!")**, potensi seluruh 5 krisis aktif bersamaan dengan *1–2 step cascades*.
- **Act 4 — Final Harbor Sprint / PONR Evacuation (`6:30–8:00`, `-3.800 .. -4.800` `[ASSUMPTION]`):** Garis akhir pelabuhan terlihat; kru berpacu mempertahankan kapal sampai dermaga atau berlari ke **Shared Lifeboat** jika PONR terpicu.

### 2.5 Core Fun, Risk-Reward & Slapstick Mechanics Upgrades
- **Checkpoint / Saved Mini-Game Progress:** Jika pemain terpental ragdoll saat memperbaiki, progres stasiun **tidak reset ke 0%** (tersimpan / turun sangat lambat), mencegah frustrasi di mobile (`L2-Q06` × `L3-Q03`).
- **"BRACE FOR IMPACT!" Synchronized Rogue Wave:** Klakson peringatan + dinding ombak terlihat `3s` `[ASSUMPTION]` sebelum hantaman. Pemain yang memegang *Brace Handle* tetap stabil (*skill ceiling*); yang telat terpental ragdoll melintasi dek secara komedi.
- **Active Helm + Autopilot Trim + Route Split:** Kapten bisa mengaktifkan **Autopilot Trim singkat (`10–15s` `[ASSUMPTION]`)** untuk turun membantu krisis darurat, serta memilih rute *Aman Lambat* vs *Cepat Berisiko* (`L2-Q02`).
- **Floating Salvage / Bonus Cargo (Greed vs Safety):** Peti hadiah ekstra muncul di jendela pemulihan; kru memutuskan apakah layak berbelok mengambilnya demi koin bonus.
- **1-Tap Quick-Callout Emote Wheel:** Tombol cepat (*"BOCOR!"*, *"API!"*, *"BANTU!"*, *"BRACE!"*) memunculkan ikon komik + *chirp* SFX + ping 3D untuk koordinasi tanpa *voice chat*.
- **Maritime Front-Page Newspaper End-Screen:** Layar akhir bergaya halaman depan koran laut lengkap dengan foto pose 1–6 kru dan *Fun Slapstick Awards* (*"Raja Terpeleset"*, *"Tukang Tambal MVP"*).

### 2.6 Game Feel (3-Tier Juice) & Accessibility
- **Camera-Offset-Only Shake:** Menggunakan `trauma^2` + *summed sines* + *real-time decay* pada offset kamera saja (tidak pernah mengguncang collider kapal/karakter).
- **3-Tier Feedback Bundle (`feedback(tier, pos)`):**
  - **Small (`0.10–0.20` trauma, tanpa hit-stop):** Ambil alat (*squash & stretch* `1.3x/0.7x` → `EaseOut Back`), tap mini-game, cipratan ember.
  - **Medium (`0.30–0.50` trauma, `0.04–0.06s` pop):** Lambung jebol, mini-game selesai, terpeleset/ragdoll (*bonk/boing* SFX + bintang kartun).
  - **Large (`0.70–1.00` trauma, `0.10–0.15s` impact):** Tabrak karang, hantaman Rogue Wave, listrik padam, **PONR Klaxon**, sekoci meluncur.
- **Accessibility (WCAG 2.3.1):** Maksimal **≤3 kilatan terang/detik** (lampu PONR/listrik memakai *pulsing tint*, bukan strobe) + toggle **Camera Shake (0–100%)** dan **Reduce Flashing** di Settings.

### 2.7 Starting Tuning Baseline (`[ASSUMPTION]`) & Post-VS Sinks
- **Starting Numbers (`[ASSUMPTION]`):** Water Level `0–100%` (PONR di `100%`), Evacuation countdown `25s`, Mini-Game duration `2–4s` (alat cocok) / `5–7s` (tanpa alat), Ragdoll cap `1.5–2.5s`, Server OOB Watchdog `10 Hz`.
- **Post-VS Progression Sinks (`L5-Q04`, `L5-Q05`):** Ship Variants (*Tugboat, Ferry, Cargo, Yacht* dengan layout unik, bukan sekadar stat OP), Tool Skins, Emotes, Ship Horns, & Crew Titles.

---

## 3. Technical & Multi-Place Architecture (`GDI-L3-Q01` .. `Q09`, `L5-Q03`)

- **Multi-Place Separation (`L5-Q03`):**
  - **Lobby Place (Social Dock):** Ruang berkumpul sosial, party, toko kosmetik/pasca-VS, redeem code, dan *matchmaking* keberangkatan cepat (< 30 detik).
  - **Gameplay Place (`ReserveServer`):** Menjalankan 1 kapal (1–6 pemain) secara terisolasi untuk performa dan fisika ragdoll yang bersih, dilengkapi **Persistent Party** dan **1-Tap Rematch**.
- **Server Authority & Security (`L3-Q02`, `L3-Q04`, `L3-Q07`):** *Strict Server Authority* untuk seluruh state, kerusakan, mini-game, PONR, dan skor; *Closed Round Roster + Reconnect Grace + Auto-Scale*; *Structural Anti-Grief* (alat respawn otomatis ke rak, kemudi aman koridor, tanpa vote-kick).
- **Mobile UI & Visual Budget (`L3-Q05`, `L3-Q06`):** *Minimal Contextual HUD + Single Active Tool + Compact Mini-Game Overlay + 3D Hazard Icons*; strategi grafis **PC-First Visuals + Aggressive Low-Settings Downgrade** (dengan kewajiban menjaga sinyal bahaya tetap terlihat di HP).
- **Persistence & Modularity (`L3-Q08`, `L3-Q09`):** *Modular Service-Based Architecture*; sesi Vertical Slice berjalan *ephemeral* (DataStore & toko aktif pasca-VS Fun Gate).

---

## 4. Vertical Slice Scope & Gates (`GDI-L4-Q01` .. `Q06`)

- **Core Hypothesis (`L4-Q01`):** *The Panic-to-Recovery Slapstick Voyage Loop* (1–6p menjalani 1 pelayaran utuh hingga menang atau evakuasi sekoci).
- **VS Scope (`L4-Q02`, `L4-Q03`):**
  - *In Scope:* 1 kapal dengan **Full Final Art & Custom Animations**, 1 rute Normal, seluruh **5 sistem krisis**, mini-game perbaikan, ragdoll physics, PONR + Shared Lifeboat, HUD mobile, Layar Hasil + Slapstick Awards.
  - *Deferred Post-VS:* Toko/ekonomi/monetisasi (`MonetizationEnabled = false`), DataStore permanen, multi-rute/multi-kapal, mode Hard/Storm, Voyage Pass & Quests.
- **Build & QA Gate (`L4-Q04`, `L4-Q05`, `L4-Q06`):**
  - *Direct Build:* Owner meng-override gerbang spike terpisah (`L4-Q04`) dan menerima risiko rework tinggi (`RSK-05`).
  - *QA Gate:* **Developer-Only Internal Playtest** (`L4-Q05`) — dievaluasi dengan **Strict Fun-First Gate** (`L4-Q06`: GO / ITERATE / PIVOT via Change Request).
