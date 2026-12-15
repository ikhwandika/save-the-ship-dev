# SAVE THE SHIP! — Master Game Design Document (GDD v1.0)

**Status:** `DESIGN APPROVED (48/48 GDI LOCKED) — PRE-PRODUCTION`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Concept Source:** [`INITIAL_GAME_CONCEPT_v0.1.md`](INITIAL_GAME_CONCEPT_v0.1.md)  
**Decision Authority:** [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md) (`GDI-L1-Q01` .. `GDI-L5-Q08`)  
**Growth & LiveOps Companion:** [`GROWTH_AND_LIVEOPS_STRATEGY.md`](GROWTH_AND_LIVEOPS_STRATEGY.md)

---

## 1. Game Identity & Core Experience (`GDI-L1-Q01` .. `Q12`)

- **Target Audience & Tone (`L1-Q01`):** *Accessible Arcade Co-op dengan Skill Ceiling* — mudah dimasuki pemula & pemain mobile dalam 30 detik, namun memiliki kedalaman koordinasi dan efisiensi untuk kru berpengalaman.
- **Core Player Fantasy (`L1-Q02`):** *Voyage Crew Under Pressure* — keseimbangan antara progres pelayaran menuju tujuan dan manajemen krisis kapal.
- **Unique Selling Point (`L1-Q03`):** *Physical Slapstick & Expressive Crew Chaos* — komedi fisik, reaksi karakter ekspresif, dan kekacauan kru yang menghibur.
- **Crew Size & Solo Support (`L1-Q06`, `L1-Q07`):** **1–6 pemain per kapal**; mode **Solo (1p)** tetap viable melalui *difficulty/pacing scaling* dan bantuan otomasi terbatas.
- **Session Duration & Cadence (`L1-Q08`, `L1-Q09`):** Target **10–15 menit** per ekspedisi, menggunakan ritme **Wave / Escalating Peaks & Recovery Windows** (fase tenang → lonjakan krisis → jendela pemulihan → klimaks).
- **Roles & Teamwork (`L1-Q10`):** *Soft Specialization / Tool-Based Roles* — semua pemain bisa melakukan tugas dasar, membawa alat relevan memberi efisiensi & variasi aksi slapstick, bebas ditukar tanpa *hard class lock*.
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
