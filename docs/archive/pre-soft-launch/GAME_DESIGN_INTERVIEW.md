# SAVE THE SHIP! — Game Design Interview (Redesigned Baseline)

**Status:** `COMPLETED — 48/48 OWNER APPROVED (2026-12-15)`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Concept Source:** [`INITIAL_GAME_CONCEPT_v0.1.md`](INITIAL_GAME_CONCEPT_v0.1.md)  
**Decision Log:** [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md)  
**Quality Audit:** [`GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md`](GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md)

---

## Interview Operating Rules

1. **Satu pertanyaan per giliran.** Jangan menampilkan banyak pertanyaan sekaligus saat interview berlangsung.
2. **Tampilkan ID & konteks** sebelum meminta keputusan Owner.
3. **Tunggu jawaban Owner.** Diam bukan persetujuan. Rekomendasi Game Director tidak pernah dicatat sebagai keputusan Owner.
4. **Catat keputusan** ke `DESIGN_DECISION_REGISTER.md` (termasuk alasan, konsekuensi gameplay, dampak teknis, risiko, tanggal) sebelum lanjut ke pertanyaan berikutnya.
5. **Deteksi konflik.** Jika jawaban Owner bertentangan dengan keputusan sebelumnya, hentikan alur, jelaskan konfliknya, dan minta klarifikasi.
6. **Berani menantang ide buruk.** Jika opsi atau ide berisiko merusak fun, keterbacaan, atau kelayakan mobile/Roblox, sampaikan secara langsung.
7. **Alternatif Owner selalu terbuka.** Setiap pertanyaan menyediakan Opsi A/B/C + opsi alternatif dari Owner.

---

## Ringkasan Struktur Interview (48 Pertanyaan)

| Level | Fokus | Rentang ID | Jumlah |
|---|---|---|---:|
| **Level 1** | Game Identity & Core Experience | `GDI-L1-Q01` .. `GDI-L1-Q12` | 12 |
| **Level 2** | Core Gameplay Architecture | `GDI-L2-Q01` .. `GDI-L2-Q13` | 13 |
| **Level 3** | System Design & Technical Feasibility | `GDI-L3-Q01` .. `GDI-L3-Q09` | 9 |
| **Level 4** | Vertical Slice Definition | `GDI-L4-Q01` .. `GDI-L4-Q06` | 6 |
| **Level 5** | Growth, Retention & LiveOps Strategy | `GDI-L5-Q01` .. `GDI-L5-Q08` | 8 |

---

# LEVEL 1 — GAME IDENTITY & CORE EXPERIENCE

### `GDI-L1-Q01` — Target Audience & Experience Tone
- **Status:** `NEXT — PENDING OWNER DECISION`
- **Konteks:** Raw Concept v0.1 §2 & §5 menyebut pengalaman harus terasa menegangkan namun tetap menyenangkan, tidak terlalu serius, mudah dipahami tanpa tutorial panjang, dan ramah mobile. Di Roblox, pilihan audiens utama akan menentukan kompleksitas kontrol, bahasa visual, serta tingkat kekacauan yang dapat diterima.
- **Pertanyaan:** Siapa target pemain utama SAVE THE SHIP! dan seperti apa nada pengalaman (tone) yang ingin dikunci?
- **Pilihan:**
  - **A. Broad Casual / Family-Friendly Chaos (Usia 9–16+ & pemain mobile kasual):** Kontrol sangat ringkas, animasi ekspresif, bahaya jelas terbaca, hukuman kegagalan ringan dan lucu.
    - *Pro:* Pasar Roblox terbesar, onboarding paling cepat, cocok dengan visi "kacau yang menghibur".
    - *Kontra:* Kedalaman mekanik tidak bisa terlalu rumit; pemain hardcore mungkin cepat bosan jika variasi kurang.
  - **B. Core Co-op / Friend-Group Strategists (Usia 13–24, pemain PC/Mobile berpengalaman):** Tekanan krisis lebih tajam, butuh koordinasi aktif dan prioritas teknis yang ketat.
    - *Pro:* Ketegangan tinggi dan potensi replayability strategis kuat.
    - *Kontra:* Kurva belajar lebih curam; berisiko membingungkan pemain publik/mobile tanpa voice chat.
  - **C. Accessible Arcade Co-op dengan Skill Ceiling (Broad entry, depth on mastery):** Mudah dimasuki pemula/mobile dalam 30 detik pertama, tetapi memberi ruang efisiensi dan koordinasi tingkat lanjut bagi kru berpengalaman.
    - *Pro:* Menyeimbangkan aksesibilitas Roblox dengan daya tahan jangka panjang.
    - *Kontra:* Membutuhkan desain UI/feedback yang sangat disiplin agar kedalaman tidak terasa rumit di awal.
  - **Alternatif Owner:** Jawaban lain sesuai visi Owner.
- **Dampak:** Menentukan kompleksitas interaksi, gaya visual/UI, toleransi kesalahan, dan desain kesulitan di Level 2.
- **Dependensi:** Tidak ada (pertanyaan fondasi).
- **Rekomendasi Game Director:** **Opsi C** — Paling selaras dengan Raw Concept v0.1 ("Easy to Understand", "Fun Cooperative Chaos", "High Replayability", "Mobile Friendly") tanpa membatasi potensi retensi.

---

### `GDI-L1-Q02` — Core Player Fantasy
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §2 mencantumkan berbagai fantasi kru kapal: mengemudikan kapal, menambal lambung, memompa air, memperbaiki mesin, menolong rekan, dan evakuasi. Agar identitas game tajam, harus ada satu fantasi utama yang menjadi pusat pengalaman.
- **Pertanyaan:** Fantasi inti apa yang paling ingin dirasakan pemain dalam setiap sesi?
- **Pilihan:**
  - **A. "Firefighters on a Sinking Ship" (Fokus Krisis & Penyelamatan Darurat):** Pemain adalah kru penyelamat yang berlomba melawan waktu menutup kebocoran, memadamkan/memperbaiki kerusakan, dan bertahan di tengah kekacauan.
    - *Pro:* Aksi konstan, mudah dipahami siapa saja, penuh momen panik yang lucu.
    - *Kontra:* Peran navigasi/perjalanan bisa terasa sekunder jika tidak diikat ke tujuan.
  - **B. "Voyage Crew Under Pressure" (Keseimbangan Navigasi Perjalanan & Manajemen Krisis):** Pemain merasakan perjalanan menuju tujuan sambil menjaga kapal tetap utuh di tengah cuaca dan bahaya laut.
    - *Pro:* Memberi rasa progres perjalanan yang nyata dan alasan kuat mengapa kapal harus diselamatkan.
    - *Kontra:* Membutuhkan keseimbangan ketat antara tugas mengemudi dan tugas perbaikan agar tidak ada pemain yang pasif.
  - **C. "Last-Stand Evacuation Survival" (Fokus Eskalasi Menuju Penyelamatan Diri):** Kapal hampir pasti memburuk secara dramatis dan klimaksnya adalah bertahan cukup lama hingga evakuasi/penyelamatan tiba.
    - *Pro:* Klimaks emosional sangat kuat.
    - *Kontra:* Kemenangan menyelamatkan kapal bisa terasa mustahil dan mengurangi kepuasan perbaikan.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan bobot sistem navigasi vs perbaikan vs evakuasi pada Level 2.
- **Dependensi:** `GDI-L1-Q01`.
- **Rekomendasi Game Director:** **Opsi B** — Menjaga keutuhan premis Raw Concept v0.1 ("selama perjalanan" + "menyelamatkan kapal" + "sekoci bila terlambat").

---

### `GDI-L1-Q03` — Genre Positioning & Key Differentiator
- **Status:** `PENDING`
- **Konteks:** Di Roblox sudah ada game bertema bencana (*Natural Disaster Survival*), bertahan hidup di laut, maupun co-op perbaikan. SAVE THE SHIP! perlu pembeda yang jelas agar langsung dikenali pemain.
- **Pertanyaan:** Apa pembeda utama (unique selling point) SAVE THE SHIP! dibanding game survival bencana Roblox lainnya?
- **Pilihan:**
  - **A. Interconnected Ship Crisis Cascade:** Masalah saling memicu (mis. kebocoran memperberat banjir, banjir mengganggu listrik/mesin), sehingga kru harus mengambil keputusan prioritas di bawah tekanan.
    - *Pro:* Menciptakan "pengambilan keputusan dalam situasi kacau" sesuai visi Raw Concept §1 & §3.
    - *Kontra:* Keterbacaan sebab-akibat harus sangat jelas agar pemain tidak bingung.
  - **B. Physical Slapstick & Expressive Crew Chaos:** Fokus pada reaksi fisik lucu, alat-alat yang saling mengganggu/membantu, dan momen komedi antar-pemain.
    - *Pro:* Sangat menarik untuk konten video/stream dan audiens kasual.
    - *Kontra:* Berisiko terasa dangkal atau menyebalkan jika fisika mengganggu kontrol mobile.
  - **C. Dynamic Voyage Risk-Reward:** Fokus pada pilihan rute/kecepatan/risiko selama perjalanan demi hadiah atau keselamatan lebih baik.
    - *Pro:* Replayability taktis tinggi.
    - *Kontra:* Kurang menonjolkan kerja sama perbaikan kapal di dek/interior.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan arah desain sistem di Level 2 dan fokus pengujian fun di Level 4.
- **Dependensi:** `GDI-L1-Q01`, `GDI-L1-Q02`.
- **Rekomendasi Game Director:** **Opsi A** — Langsung mewujudkan skenario contoh di Raw Concept v0.1 §3 ("Kru harus memutuskan masalah mana yang harus ditangani terlebih dahulu").

---

### `GDI-L1-Q04` — Primary Session Goal & Win Condition
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §9 menanyakan secara eksplisit: *"Apa tujuan utama setiap sesi?"* dan *"Bagaimana kapal dinyatakan berhasil diselamatkan?"*
- **Pertanyaan:** Kapan sebuah sesi dinyatakan **BERHASIL (Win)**?
- **Pilihan:**
  - **A. Mencapai Titik Tujuan / Pelabuhan Aman (Destination-Based):** Kru berhasil membawa dan menjaga kapal tetap mengapung hingga mencapai tujuan akhir.
    - *Pro:* Tujuan sangat konkret, progres visual/jarak mudah dipahami.
    - *Kontra:* Membutuhkan sistem progres perjalanan dan penanganan kondisi jika mesin mati total.
  - **B. Bertahan Melewati Gelombang Waktu / Badai Tertentu (Survival-Timer-Based):** Kru berhasil menjaga kapal tidak tenggelam hingga durasi badai/perjalanan selesai.
    - *Pro:* Pacing mudah dikontrol; tidak bergantung pada navigasi kompleks.
    - *Kontra:* Pemain bisa merasa hanya "menunggu timer habis" daripada aktif menyelesaikan perjalanan.
  - **C. Menjaga Kapal Tetap Selamat Hingga Mencapai Tujuan + Menyelesaikan Kondisi Keamanan Minimum:** Mencapai tujuan akhir adalah syarat utama, namun status kapal/kru di akhir menentukan kualitas kemenangan.
    - *Pro:* Menggabungkan kejelasan tujuan dengan penghargaan atas kerja sama yang rapi.
    - *Kontra:* Kriteria akhir harus diringkas sederhana di HUD agar tidak membingungkan.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Mengunci logika kondisi akhir server, struktur perjalanan (`GDI-L2-Q01`), dan sistem skor (`GDI-L2-Q12`).
- **Dependensi:** `GDI-L1-Q02`.
- **Rekomendasi Game Director:** **Opsi C** — Memberi tujuan jelas ("Berhasil mencapai tujuan") sekaligus memberi nilai lebih pada kualitas kerja sama menjaga kapal dan kru.

---

### `GDI-L1-Q05` — Loss Condition & Ship Sinking Outcome
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §1 & §9 menyebut jika kapal tidak terselamatkan, kru mungkin harus meninggalkan kapal memakai sekoci. Artinya, kapal tenggelam tidak harus selalu berarti "Game Over instan" tanpa fase evakuasi.
- **Pertanyaan:** Apa yang terjadi ketika kondisi kapal melewati batas kritis dan mulai tenggelam?
- **Pilihan:**
  - **A. Hard Loss Instan:** Begitu batas kerusakan/banjir tercapai, ronde langsung berakhir kalah untuk seluruh kru.
    - *Pro:* Paling sederhana secara teknis dan cepat masuk ronde baru.
    - *Kontra:* Menghilangkan fantasi penyelamatan diri dengan sekoci yang disebut di Raw Concept §1 & §2.
  - **B. Two-Tier Outcome (Ship Lost -> Emergency Evacuation):** Ketika kapal tidak lagi bisa diselamatkan, tujuan berubah menjadi menyelamatkan diri ke sekoci; kru yang selamat mendapat hasil "Partial Save / Survived", sedangkan kapal tetap hilang.
    - *Pro:* Menciptakan klimaks dramatis kedua dan memberi peluang penyelamatan heroik saat gagal menjaga kapal.
    - *Kontra:* Menambah kompleksitas fase akhir dan aturan status kru yang gagal evakuasi.
  - **C. Evacuation Sebagai Jalur Menang Alternatif Penuh:** Evakuasi ke sekoci dihitung setara dengan menyelamatkan kapal.
    - *Pro:* Pemain jarang merasa kalah total.
    - *Kontra:* **Risiko desain serius:** Pemain bisa sengaja membiarkan kapal tenggelam agar cepat evakuasi.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan apakah sistem Emergency Evacuation masuk desain inti (`GDI-L2-Q09`, `GDI-L2-Q10`).
- **Dependensi:** `GDI-L1-Q04`.
- **Rekomendasi Game Director:** **Opsi B** — Menjaga nilai utama menyelamatkan kapal sekaligus memberi momen klimaks sekoci yang adil dan anti-eksploitasi. (Opsi C tidak direkomendasikan karena merusak insentif menjaga kapal.)

---

### `GDI-L1-Q06` — Ideal Crew Size & Multiplayer Philosophy
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §9 menanyakan *"Berapa jumlah pemain ideal?"* dan §8 menekankan kerja sama bermakna serta kompleksitas produksi terkendali.
- **Pertanyaan:** Berapa ukuran kru per kapal (per sesi aktif) yang menjadi target desain utama?
- **Pilihan:**
  - **A. Small Tight Crew (1–4 Pemain per Kapal):** Setiap pemain punya tanggung jawab besar; koordinasi antar-ruang kapal terasa intim.
    - *Pro:* Mudah menyeimbangkan beban tugas, ramah untuk grup teman, performa server/klien paling ringan untuk mobile.
    - *Kontra:* Jika 1 orang keluar/AFK di tengah sesi, beban kru tersisa langsung melonjak.
  - **B. Medium Crew (2–6 atau 1–6 Pemain per Kapal):** Lebih banyak ruang untuk pembagian tugas serentak dan kekacauan ramai.
    - *Pro:* Cocok untuk kapal lebih besar dan banyak insiden simultan.
    - *Kontra:* Membutuhkan ruang kapal lebih luas, risiko pemain "menganggur", dan beban sinkronisasi lebih tinggi.
  - **C. Large Public Crew (8–12+ Pemain per Kapal):** Nuansa kapal besar penuh pemain publik.
    - *Pro:* Ramai secara sosial.
    - *Kontra:* Kontribusi individu kabur ("Meaningful Teamwork" sulit tercapai), rawan griefing dan lag mobile.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan ukuran kapal (`GDI-L2-Q03`), jumlah insiden paralel, dan batas performa multiplayer (`GDI-L3-Q04`, `GDI-L3-Q06`).
- **Dependensi:** `GDI-L1-Q01`, `GDI-L1-Q03`.
- **Rekomendasi Game Director:** **Opsi A (1–4 Pemain)** — Titik optimal untuk "Meaningful Teamwork", visibilitas kontribusi individu, dan performa mobile Roblox.

---

### `GDI-L1-Q07` — Solo Gameplay Philosophy
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §9 meminta kejelasan aturan untuk solo gameplay. Banyak pemain Roblox mencoba game sendirian sebelum mengajak teman.
- **Pertanyaan:** Bagaimana pengalaman bermain **Solo (1 pemain)** harus diperlakukan?
- **Pilihan:**
  - **A. Multiplayer-Only (Minimal 2 Pemain):** Sesi tidak bisa dimulai tanpa minimal 2 pemain.
    - *Pro:* Seluruh sistem dirancang murni untuk co-op tanpa kompromi solo.
    - *Kontra:* Menghalangi pemain baru mencoba game saat lobby sepi; menurunkan retensi awal secara drastis.
  - **B. Solo Viable via Difficulty & Pacing Scaling:** Solo bisa bermain penuh dengan ritme insiden lebih ringan dan waktu toleransi lebih panjang, tanpa AI bot atau autopilot penuh.
    - *Pro:* Tetap mempertahankan kontrol tangan pemain dan kesederhanaan teknis.
    - *Kontra:* Tugas simultan tetap menantang jika desain kapal terlalu luas.
  - **C. Solo Viable via Scaling + Bantuan Otomasi Terbatas / AI Helper:** Solo mendapat scaling ritme plus bantuan dasar terbatas (mis. sistem bantu darurat) agar tetap adil.
    - *Pro:* Pengalaman solo jauh lebih nyaman dan tidak membuat frustrasi.
    - *Kontra:* Risiko membuat solo terlalu mudah atau menambah kompleksitas logika bantuan.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Memengaruhi desain interaksi tugas (`GDI-L2-Q06`), scaling kesulitan (`GDI-L2-Q11`), dan QA matrix.
- **Dependensi:** `GDI-L1-Q06`.
- **Rekomendasi Game Director:** **Opsi B** (untuk fondasi paling bersih; dapat ditambah bantuan ringan di Level 2 hanya jika terbukti perlu dari desain kapal).

---

### `GDI-L1-Q08` — Session Structure & Target Duration
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §3 menggambarkan alur: *Masuk Kapal → Memulai Perjalanan → Menghadapi Masalah → Mengatasi Kerusakan → Melanjutkan Perjalanan → Berhasil atau Gagal → Bermain Lagi*. §9 menanyakan durasi ideal permainan.
- **Pertanyaan:** Berapa target durasi ideal satu sesi penuh (dari mulai berlayar hingga selesai) dan bagaimana struktur alurnya?
- **Pilihan:**
  - **A. Short Punchy Rounds (3–5 Menit):** Eskalasi cepat, langsung masuk aksi, cocok untuk sesi mobile cepat dan replay instan.
    - *Pro:* Sangat cocok untuk audiens mobile Roblox; kegagalan tidak terasa menyakitkan.
    - *Kontra:* Ruang untuk ritme tenang → krisis → pemulihan ("dynamic tension") lebih sempit.
  - **B. Medium Dynamic Rounds (6–10 Menit):** Cukup panjang untuk membangun eskalasi bertahap, jeda napas, krisis puncak, dan resolusi bermakna.
    - *Pro:* Mendukung narasi perjalanan dan variasi insiden yang kaya.
    - *Kontra:* Jika pemain kalah di menit ke-8 atau harus keluar lebih awal di mobile, rasa frustrasi lebih tinggi.
  - **C. Endless Escalation (Bertahan Selama Mungkin):** Tidak ada batas akhir; semakin lama semakin berat hingga kapal pasti tenggelam.
    - *Pro:* Nilai replay skor tinggi kuat.
    - *Kontra:* Bertentangan dengan Opsi Win menyelamatkan kapal (`GDI-L1-Q04`).
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan pacing bencana (`GDI-L2-Q07`), ukuran kapal, dan toleransi AFK/disconnect (`GDI-L3-Q04`).
- **Dependensi:** `GDI-L1-Q04`, `GDI-L1-Q05`.
- **Rekomendasi Game Director:** **Opsi A (4–6 menit sebagai kompromi lincah) atau B (6–8 menit)** — Rekomendasi awal adalah **5–7 menit** (cukup untuk kurva tensi naik-turun, tetapi tetap ramah sesi mobile). Owner silakan tetapkan preferensi A atau B.

---

### `GDI-L1-Q09` — Core Gameplay Loop Cadence
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §5 menginginkan *"Fun Cooperative Chaos"* sekaligus *"Easy to Understand"*. Jika bencana datang terus-menerus tanpa jeda, pemain cepat lelah; jika terlalu sepi, game membosankan.
- **Pertanyaan:** Bagaimana ritme inti (cadence) ketegangan di dalam satu sesi perjalanan?
- **Pilihan:**
  - **A. Wave / Escalating Peaks & Recovery Windows (Tensi Bergelombang):** Ada fase tenang singkat / persiapan, disusul lonjakan masalah yang butuh koordinasi, lalu jeda pemulihan sebelum gelombang berikutnya yang lebih berat.
    - *Pro:* Menciptakan ritme dramatis, memberi waktu kru bernapas dan merapikan kapal, terasa adil.
    - *Kontra:* Membutuhkan pacing controller yang cerdas agar jeda tidak terasa kosong.
  - **B. Steady Escalating Pressure (Tekanan Naik Terus-Menerus):** Masalah muncul semakin cepat secara linear dari awal hingga akhir.
    - *Pro:* Sederhana untuk diimplementasikan dan mudah diprediksi.
    - *Kontra:* Bagian awal bisa terasa lambat dan bagian akhir terasa seperti hukuman tak terbendung.
  - **C. Purely Reactive / Event-Driven Chaos (Acak Sepenuhnya):** Insiden muncul acak kapan saja berdasarkan probabilitas.
    - *Pro:* Sangat tidak terduga.
    - *Kontra:* **Risiko tinggi:** Bisa memunculkan kombinasi mustahil yang tidak adil dan membuat pemain menyalahkan RNG.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan arsitektur Disaster/Incident system (`GDI-L2-Q07`).
- **Dependensi:** `GDI-L1-Q08`.
- **Rekomendasi Game Director:** **Opsi A** — Gelombang tensi dengan jendela pemulihan menghasilkan ketegangan yang terasa adil dan heroik.

---

### `GDI-L1-Q10` — Crew Roles & Teamwork Philosophy
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §5 menekankan *"Meaningful Teamwork"* dan *"Easy to Understand"*. Dalam game kru kapal, ada pilihan antara kelas peran tetap (Engineer, Captain, Medic) atau peran fleksibel.
- **Pertanyaan:** Bagaimana pembagian tugas/peran antar-pemain dalam kru diatur?
- **Pilihan:**
  - **A. Role-Free / Fully Flexible Crew (Semua Bisa Semua):** Tidak ada class lock; siapa pun bisa mengemudi, menambal, memompa, atau memperbaiki mesin sesuai situasi.
    - *Pro:* Anti-frustrasi saat bermain dengan pemain acak publik atau saat ada yang AFK/disconnect; paling mudah dipahami pemula.
    - *Kontra:* Identitas peran individual lebih lemah kecuali pemain sendiri yang membagi tugas.
  - **B. Soft Specialization / Tool-Based Roles:** Semua pemain bisa melakukan tugas dasar, namun memilih alat/peralatan tertentu di awal atau di kapal memberi efisiensi ekstra di area tertentu.
    - *Pro:* Memberi rasa spesialisasi tanpa menyebabkan soft-lock jika spesialis keluar.
    - *Kontra:* Menambah UI pemilihan alat dan risiko pemain berebut alat yang sama.
  - **C. Hard Class Lock (Peran Wajib Terkunci):** Hanya Captain yang bisa menyetir, hanya Engineer yang bisa memperbaiki mesin.
    - *Pro:* Kerja sama terasa sangat terstruktur.
    - *Kontra:* **Sangat berisiko di Roblox publik:** Jika Engineer keluar atau troll, seluruh tim kalah tanpa bisa berbuat apa-apa.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan desain stasiun/alat interaksi (`GDI-L2-Q06`, `GDI-L2-Q08`) dan keamanan co-op.
- **Dependensi:** `GDI-L1-Q01`, `GDI-L1-Q06`.
- **Rekomendasi Game Director:** **Opsi A** untuk fondasi awal (paling aman dan cepat dipahami), dengan opsi membuka **Opsi B** di pasca-Vertical Slice jika diperlukan.

---

### `GDI-L1-Q11` — Replayability Core Pillar
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §7 mencantumkan beberapa kemungkinan replayability: variasi masalah/bencana, tingkat kesulitan, variasi perjalanan/tujuan, pencapaian, serta dinamika kru.
- **Pertanyaan:** Apa **pilar utama** yang membuat pemain ingin langsung menekan "Main Lagi" setelah satu sesi selesai?
- **Pilihan:**
  - **A. Dynamic Incident Combinations & Unpredictable Stories:** Setiap pelayaran menghasilkan kombinasi krisis, cuaca, dan momen panik kru yang unik (seperti cerita seru baru tiap ronde).
    - *Pro:* Replayability organik yang tidak menuntut banyak konten peta di awal.
    - *Kontra:* Membutuhkan sistem insiden yang saling berinteraksi secara kaya.
  - **B. Route / Map / Ship Progression & Unlocks:** Pemain mengulang untuk membuka rute baru, tingkat kesulitan lebih tinggi, atau kapal/kosmetik baru.
    - *Pro:* Tujuan jangka panjang (meta-progression) yang jelas dan kuat untuk retensi Roblox.
    - *Kontra:* Risiko grinding dan beban produksi konten peta/kapal yang besar.
  - **C. Mastery & High-Score / Rating Chase:** Mengulang untuk mencapai performa sempurna, rekor waktu, atau penyelamatan penuh tanpa kerusakan.
    - *Pro:* Ringan secara produksi konten.
    - *Kontra:* Daya tarik terbatas bagi pemain kasual setelah beberapa kali menang.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan fokus variasi sistem (`GDI-L2-Q07`) dan sistem reward/progression (`GDI-L2-Q12`, `GDI-L2-Q13`).
- **Dependensi:** `GDI-L1-Q03`, `GDI-L1-Q08`.
- **Rekomendasi Game Director:** **Opsi A** sebagai motor fun sesi-ke-sesi, didukung oleh elemen ringan **Opsi B/C** setelah core loop terbukti menyenangkan.

---

### `GDI-L1-Q12` — Visual Direction & Gameplay Readability Priority
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §6 menyatakan gaya visual final belum diputuskan, namun menekankan *"lingkungan yang mudah dibaca"*, *"animasi karakter yang ekspresif"*, dan *"suasana kacau yang menghibur tanpa mengorbankan keterbacaan gameplay"*.
- **Pertanyaan:** Arah visual dan prioritas keterbacaan apa yang dipilih untuk SAVE THE SHIP!?
- **Pilihan:**
  - **A. Stylized / Vibrant Cartoon-Arcade (Warna cerah, siluet tegas, VFX ekspresif):** Kontras tinggi antara kapal, air banjir, api/asap, dan titik interaksi; ramah mobile.
    - *Pro:* Keterbacaan bahaya sangat tinggi di layar HP kecil, performa ringan, cocok untuk tone seru-panik.
    - *Kontra:* Nuansa horor/realisme maritim berkurang.
  - **B. Semi-Realistic / Atmospheric Maritime (Material lebih detail, pencahayaan dramatis, badai realistis):** Atmosfer laut terasa lebih serius dan imersif.
    - *Pro:* Kesan visual awal memukau di PC.
    - *Kontra:* Risiko berat di mobile low-end dan bahaya sulit terbaca saat gelap/badai.
  - **C. Chunky Toy-Like / Low-Poly Diorama:** Bentuk sederhana, sangat ringan, fokus penuh pada kejelasan ruang dan karakter.
    - *Pro:* Performa mobile terbaik dan produksi aset tercepat.
    - *Kontra:* Bisa terlihat terlalu generik jika tidak punya karakter visual yang kuat.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan anggaran grafis/VFX (`GDI-L3-Q06`) dan standar keterbacaan bahaya (`GDI-L3-Q05`).
- **Dependensi:** `GDI-L1-Q01`.
- **Rekomendasi Game Director:** **Opsi A** — Memberikan keseimbangan terbaik antara daya tarik visual Roblox, ekspresi kekacauan, dan keterbacaan di layar mobile.

---

# LEVEL 2 — CORE GAMEPLAY ARCHITECTURE

### `GDI-L2-Q01` — Ship Journey & World Movement Model
- **Status:** `PENDING` · **Tag:** `[TRIGGERS ADR-001 REVALIDATION]`
- **Konteks:** Raw Concept v0.1 §9 menanyakan: *"Bagaimana perjalanan kapal berlangsung?"* Di Roblox, cara kapal bergerak (atau ilusi pergerakannya) adalah keputusan arsitektur paling kritis karena memengaruhi fisika karakter yang berjalan di atas dek. Catatan historis `ADR-001` berstatus `REQUIRES REVALIDATION` dan tidak mengikat.
- **Pertanyaan:** Dari sudut pandang pengalaman pemain, bagaimana perjalanan kapal harus terjadi secara fisik/visual?
- **Pilihan:**
  - **A. Kapal Benar-Benar Bergerak di Dunia (True Moving Ship):** Kapal berpindah posisi dan berbelok di perairan terbuka; pemain melihat lingkungan/karang/pelabuhan mendekat secara nyata.
    - *Pro:* Imersi pelayaran dan navigasi tertinggi; manuver terasa nyata.
    - *Kontra:* **Risiko teknis tertinggi di Roblox:** karakter berjalan di dek bergerak rawan slip/desync/clipping di multiplayer & mobile; wajib technical spike sebelum produksi.
  - **B. Kapal Statis di Dunia + Lingkungan/Laut Bergerak (Anchored Ship / Moving World Illusion):** Kapal tetap stabil secara fisika agar kru berjalan mulus tanpa jitter, sementara air, awan, dan rintangan/pelabuhan bergerak melewati kapal.
    - *Pro:* Kestabilan berjalan/repair 100% aman di semua perangkat dan latensi; pengembangan jauh lebih cepat dan minim bug fisika.
    - *Kontra:* Kebebasan navigasi penuh/belok bebas terbatas atau terasa seperti jalur terarah.
  - **C. Hybrid Terbatas (Keputusan Ditunda ke Technical Spike):** Secara desain menginginkan kapal bergerak nyata, namun jika spike Roblox menunjukkan instabilitas multiplayer/mobile, siap beralih ke model stabil tanpa mengorbankan core repair gameplay.
    - *Pro:* Menguji kenyataan teknis lebih awal sebelum mengunci komitmen penuh.
    - *Kontra:* Membutuhkan definisi ambang lulus/gagal spike yang ketat di Level 3/4.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan apakah `ADR-001` direvalidasi, diganti, atau dibatalkan; berdampak langsung pada `GDI-L3-Q03`.
- **Dependensi:** `GDI-L1-Q02`, `GDI-L1-Q04`.
- **Rekomendasi Game Director:** **Opsi C** (atau **B** jika prioritas utama adalah kecepatan rilis & stabilitas mobile; jika memilih **A**, wajib lulus spike ketat sebelum sistem lain dibangun).

---

### `GDI-L2-Q02` — Ship Control & Steering Model
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §9 menanyakan: *"Apakah pemain mengendalikan kapal secara langsung?"*
- **Pertanyaan:** Seberapa besar kendali langsung pemain terhadap kemudi dan kecepatan kapal?
- **Pilihan:**
  - **A. Active Direct Helm & Throttle (Kemudi & Kecepatan Dikendalikan Pemain):** Ada stasiun kemudi/tuas kecepatan; pemain harus mengarahkan kapal menghindari bahaya dan mengatur kecepatan.
    - *Pro:* Menambah satu peran krusial yang seru ("Mengendalikan kapal ketika cuaca memburuk" — Raw Concept §2).
    - *Kontra:* Bisa terasa membosankan bagi pengemudi jika perjalanan lurus, atau membuat kapal tersesat/troll jika pengemudi tidak kompeten.
  - **B. Guided Course + Manual Hazard Evasion / Speed Control:** Kapal mengikuti jalur pelayaran umum, tetapi pemain dapat membelokkan sementara untuk menghindari karang/ombak serta mengatur kecepatan (mis. melambat saat mesin panas).
    - *Pro:* Mengurangi risiko tersesat/griefing sambil tetap memberi aksi kemudi yang bermakna.
    - *Kontra:* Kebebasan eksplorasi laut bebas berkurang.
  - **C. Automated Ship Course (Kru Fokus 100% Pada Sistem Kapal):** Kapal berlayar otomatis; pemain hanya mengoperasikan mesin, pompa, dan perbaikan.
    - *Pro:* Semua pemain selalu berada dalam aksi krisis; zero risiko tersesat.
    - *Kontra:* Menghilangkan fantasi mengemudikan kapal saat cuaca buruk.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan desain stasiun Bridge/Helm, risiko griefing kemudi, dan desain rintangan laut.
- **Dependensi:** `GDI-L2-Q01`.
- **Rekomendasi Game Director:** **Opsi B** — Memberi rasa mengendalikan kapal dan menghindar bahaya tanpa membuka celah pemain menyetir keluar peta atau berputar-putar tanpa henti.

---

### `GDI-L2-Q03` — Ship Spatial Layout & Operational Zones
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §6 menyebut *"Kapal dengan area operasional yang dapat dijelajahi"*. Ukuran dan tata letak kapal sangat menentukan apakah game terasa padat seru atau melelahkan karena terlalu jauh berlari.
- **Pertanyaan:** Bagaimana struktur ruang kapal dirancang untuk mendukung ukuran kru yang dipilih?
- **Pilihan:**
  - **A. Compact Multi-Zone Vessel (2–3 Area Terhubung Rapat: Deck/Bridge + Lower Engine/Hull):** Cukup ringkas untuk dijelajahi dalam beberapa detik, namun cukup terpisah agar kru harus berpindah dan berkomunikasi.
    - *Pro:* Keterbacaan tinggi, ramah solo maupun 4 pemain, minim waktu lari kosong.
    - *Kontra:* Kapal terasa berukuran sedang/kecil, bukan kapal pesiar/kargo raksasa.
  - **B. Single-Level Open Deck + Recessed Hold (Hampir Tanpa Sekat Tertutup):** Hampir semua masalah terlihat dari satu pandangan kamera/dek.
    - *Pro:* Onboarding instan ("Easy to Understand") dan navigasi kamera paling ramah mobile.
    - *Kontra:* Ketegangan "memeriksa kebocoran di bawah dek" berkurang.
  - **C. Large Multi-Deck Ship (Banyak Kompartemen & Koridor):** Banyak ruangan terpisah dan lorong bertingkat.
    - *Pro:* Terasa seperti kapal besar sesungguhnya.
    - *Kontra:* Terlalu luas untuk kru kecil/solo; rawan kamera tersangkut di mobile dan pemain tersesat.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan jumlah kompartemen banjir, penempatan stasiun, dan navigasi kamera mobile.
- **Dependensi:** `GDI-L1-Q06`, `GDI-L1-Q07`, `GDI-L1-Q12`.
- **Rekomendasi Game Director:** **Opsi A** — Tetap memberi fantasi dek atas vs ruang mesin/lambung bawah tanpa membuat kru kecil kelelahan berlari.

---

### `GDI-L2-Q04` — Core Crisis System Selection (Narrowing Raw Concept Candidates)
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §4 mencantumkan 11 kandidat sistem (*Ship Operation, Hull Damage, Flooding, Repair, Bilge Pump, Engine Failure, Electrical Failure, Fire, Dynamic Disasters, Emergency Evacuation, Multiplayer Cooperation*). Master Directive melarang memaksakan semua kandidat masuk sekaligus.
- **Pertanyaan:** Paket sistem krisis inti mana yang dipilih sebagai **fondasi gameplay utama** (sebelum fitur tambahan pasca-VS)?
- **Pilihan:**
  - **A. The Core Maritime Triad (Hull Damage + Flooding/Bilge Pump + Engine Failure):** Fokus tajam pada kebocoran air, pemompaan, dan tenaga mesin penggerak kapal.
    - *Pro:* Paling fokus, langsung menggambarkan skenario contoh Raw Concept §3, cepat dipoles agar super menyenangkan.
    - *Kontra:* Tanpa api atau listrik, variasi jenis perbaikan lebih sedikit pada awalnya.
  - **B. Core Triad + Fire OR Electrical (4 Sistem Krisis):** Menambah satu elemen kontras (mis. Kebakaran atau Kegagalan Listrik) agar prioritas kru lebih bervariasi.
    - *Pro:* Pilihan prioritas lebih kaya (mis. listrik mati membuat pompa tidak jalan).
    - *Kontra:* Menambah kompleksitas UI, alat, dan beban produksi awal.
  - **C. All-In Multi-Disaster Bundle (Hull + Flood + Pump + Engine + Electrical + Fire):** Semua jenis kerusakan aktif sejak awal.
    - *Pro:* Variasi maksimal.
    - *Kontra:* **Risiko scope creep & overload pemain baru:** Terlalu banyak sistem sebelum inti permainan terbukti seru.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Mengunci daftar sistem inti yang boleh masuk ke desain detail Level 3 dan Vertical Slice Level 4.
- **Dependensi:** `GDI-L1-Q03`, `GDI-L1-Q08`.
- **Rekomendasi Game Director:** **Opsi A** untuk inti wajib Vertical Slice (dengan **Opsi B — Electrical Failure** sebagai kandidat ekspansi terdekat karena menciptakan rantai sebab-akibat yang kuat dengan pompa).

---

### `GDI-L2-Q05` — Flooding & Hull Damage Philosophy
- **Status:** `PENDING`
- **Konteks:** Jika kebocoran dan banjir masuk sebagai inti, cara air mengancam kapal harus jelas secara visual dan strategis tanpa membebani performa mobile.
- **Pertanyaan:** Bagaimana mekanik kebocoran lambung dan naiknya air (flooding) bekerja secara gameplay?
- **Pilihan:**
  - **A. Progressive Water Level (Air Naik Bertahap Memengaruhi Kapal & Pergerakan):** Kebocoran menambah level air; menambal menghentikan air baru masuk, sedangkan pompa/ember menguras air yang sudah terlanjur masuk.
    - *Pro:* Menciptakan dua tahap aksi yang seru (tutup bocor + kuras air) dan ketegangan visual yang sangat jelas.
    - *Kontra:* Butuh keseimbangan laju air masuk vs kapasitas pompa agar tidak terlalu lambat atau instan.
  - **B. Single Ship Integrity Bar (HP Kapal Abstrak):** Kebocoran hanya mengurangi HP kapal; menambal langsung menghentikan pengurangan HP.
    - *Pro:* Sangat sederhana secara teknis.
    - *Kontra:* Menghilangkan fantasi memompa air dan rasa kapal benar-benar tergenang.
  - **C. Compartment-Based Independent Flooding:** Setiap ruangan punya level air terpisah yang harus dipompa masing-masing.
    - *Pro:* Sangat taktis untuk kru berpengalaman.
    - *Kontra:* Terlalu rumit di layar kecil jika ruangan terlalu banyak.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan logika Bilge Pump, dampak banjir ke kecepatan gerak/listrik, dan visual air di mobile.
- **Dependensi:** `GDI-L2-Q03`, `GDI-L2-Q04`.
- **Rekomendasi Game Director:** **Opsi A** (dengan 1–2 zona air terukur agar tetap sederhana namun terasa nyata).

---

### `GDI-L2-Q06` — Repair Gameplay & Interaction Feel
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §9 menanyakan: *"Apa aktivitas repair yang paling menyenangkan?"* dan §5 menekankan ramah mobile serta mudah dipahami.
- **Pertanyaan:** Bagaimana interaksi utama pemain saat melakukan perbaikan (menambal bocor, memperbaiki mesin, mengoperasikan pompa)?
- **Pilihan:**
  - **A. Contextual Hold / Proximity Action + Timing Bonus (Tap/Hold Sederhana dengan Opsional Skill Boost):** Cukup mendekat dan tekan/tahan tombol untuk memperbaiki secara pasti; menekan tepat waktu memberi percepatan.
    - *Pro:* 100% ramah mobile, bebas frustrasi saat panik, tetap memberi kepuasan bagi pemain cekatan.
    - *Kontra:* Jika durasi hold terlalu lama tanpa variasi, bisa terasa monoton.
  - **B. Physical Tool-Carry + Direct Use (Ambil Alat -> Bawa ke Lokasi -> Gunakan):** Pemain harus mengambil papan kayu/kunci inggris/ember dari rak lalu menggunakannya di titik rusak.
    - *Pro:* Menciptakan gerakan fisik lucu di atas kapal dan kerja sama estafet alat antar-pemain.
    - *Kontra:* Bisa terasa merepotkan jika rak alat terlalu jauh atau ada pemain yang menimbun alat.
  - **C. Interactive Mini-Game Wajib di Setiap Kerusakan:** Setiap perbaikan membuka UI mini-game (sambung kabel, ketuk berurutan).
    - *Pro:* Tugas terasa berbeda satu sama lain.
    - *Kontra:* **Berisiko di game aksi mobile:** Menutup pandangan pemain dari bahaya sekitar dan sangat rentan salah pencet saat kapal bergoyang/panik.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan kontrol mobile, sistem inventori/alat, dan durasi penyelesaian krisis.
- **Dependensi:** `GDI-L1-Q01`, `GDI-L1-Q10`, `GDI-L1-Q12`.
- **Rekomendasi Game Director:** **Kombinasi ringan A + B** (alat sederhana atau stasiun langsung dengan hold/tap cepat tanpa UI mini-game yang menutupi layar).

---

### `GDI-L2-Q07` — Disaster & Incident Trigger Philosophy
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §9 menanyakan *"Bagaimana sistem bencana bekerja?"* dan §7 menginginkan situasi darurat yang tidak selalu sama di setiap sesi.
- **Pertanyaan:** Bagaimana insiden dan bencana dipicu selama pelayaran?
- **Pilihan:**
  - **A. Pacing Director (Adaptif terhadap Status Kapal & Jumlah Kru):** Sistem mengatur jenis, jarak waktu, dan tingkat keparahan insiden berdasarkan kondisi kapal dan jumlah pemain agar tetap tegang namun adil.
    - *Pro:* Mencegah kekalahan mustahil (RNG buruk) sekaligus mencegah momen kosong terlalu lama; mendukung solo & multiplayer.
    - *Kontra:* Membutuhkan aturan balancing yang teruji.
  - **B. Scripted / Semi-Random Timeline Events:** Urutan gelombang bencana sudah ditentukan per rute/level dengan sedikit variasi lokasi.
    - *Pro:* Sangat mudah diuji dan diseimbangkan.
    - *Kontra:* Replayability menurun cepat setelah pemain hafal urutannya.
  - **C. Pure Environmental / Physics Triggers:** Kerusakan hanya terjadi jika kapal menabrak sesuatu atau terkena ombak acak.
    - *Pro:* Terasa sangat alami.
    - *Kontra:* Jika pengemudi sangat mahir, sisa kru bisa menganggur sepanjang sesi.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan desain sistem Disaster Director, peringatan (telegraph), dan fairness solo vs 4p.
- **Dependensi:** `GDI-L1-Q09`, `GDI-L1-Q11`.
- **Rekomendasi Game Director:** **Opsi A** (dengan beberapa pemicu lingkungan yang terlihat jelas oleh kru agar insiden terasa beralasan, bukan sekadar muncul entah dari mana).

---

### `GDI-L2-Q08` — Crew Cooperation & Positive Friction
- **Status:** `PENDING`
- **Konteks:** Jika semua tugas bisa diselesaikan dengan cara masing-masing pemain bekerja sendiri-sendiri di pojoknya, kerja sama tidak terasa bermakna.
- **Pertanyaan:** Mekanik apa yang secara alami mendorong kru bekerja sama tanpa membuat pemain saling membenci?
- **Pilihan:**
  - **A. Cooperative Speed Boost + Shared Dependency (Membantu Mempercepat, Tugas Saling Terkait):** Setiap tugas bisa dikerjakan 1 orang, tetapi 2 orang bekerja bersama jauh lebih cepat; dan satu sistem memengaruhi sistem lain (mis. pompa butuh tenaga/listrik).
    - *Pro:* Tidak pernah soft-lock jika solo atau ada yang AFK, tetapi kerja sama langsung terasa menguntungkan.
    - *Kontra:* Pemain pasif tetap bisa mengandalkan rekan tanpa kontribusi jika tidak ada insentif tambahan.
  - **B. Mandatory Two-Player Actions (Tugas Wajib 2 Orang Bersamaan):** Beberapa perbaikan hanya bisa dilakukan jika dua pemain menekan/memegang bersamaan.
    - *Pro:* Memaksa komunikasi langsung.
    - *Kontra:* **Berbahaya:** Merusak mode solo dan membuat kru frustrasi di server publik tanpa voice chat.
  - **C. Shared Resource Pool / Limited Tools:** Alat atau bahan perbaikan terbatas sehingga pemain harus saling mengoper atau bergantian.
    - *Pro:* Menciptakan interaksi tukar-menukar yang seru.
    - *Kontra:* Sangat rentan sabotase/griefing (pemain mengambil semua alat lalu diam/lompat ke laut).
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan aturan anti-griefing, desain solo viability, dan UX komunikasi non-verbal.
- **Dependensi:** `GDI-L1-Q07`, `GDI-L1-Q10`.
- **Rekomendasi Game Director:** **Opsi A** — Memaksimalkan manfaat kerja sama tanpa menciptakan celah soft-lock atau griefing.

---

### `GDI-L2-Q09` — Emergency Handling & Point of No Return (PONR)
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §1 & §2 menyebut: *"Jika kondisi kapal sudah tidak dapat diselamatkan, kru mungkin harus meninggalkan kapal menggunakan sekoci penyelamat."*
- **Pertanyaan:** Jika evakuasi sekoci disertakan (`GDI-L1-Q05` Opsi B), bagaimana transisi dari "usaha menyelamatkan kapal" ke "fase evakuasi darurat" bekerja?
- **Pilihan:**
  - **A. Clear Point of No Return (PONR) + Countdown Tenggelam:** Ketika air/kerusakan melewati ambang batas mutlak, alarm darurat berbunyi, perbaikan kapal dikunci (tidak bisa diselamatkan lagi), dan kru punya waktu terbatas (mis. 20–30 detik) untuk mencapai sekoci sebelum kapal karam.
    - *Pro:* Tujuan berubah jelas 100%, klimaks adrenalin tinggi, tidak ada kebingungan apakah kapal masih bisa diperbaiki.
    - *Kontra:* Harus ada peringatan jelas sebelum PONR agar pemain tidak merasa kalah mendadak.
  - **B. Optional Early Abandon Ship (Sekoci Selalu Bisa Dipakai Kapan Saja):** Pemain boleh lari ke sekoci kapan pun merasa takut.
    - *Pro:* Kebebasan penuh.
    - *Kontra:* **Risiko anti-teamwork:** Satu pemain penakut bisa kabur duluan meninggalkan rekan yang masih berjuang menyelamatkan kapal.
  - **C. Instant Cutscene Evacuation (Tanpa Gameplay Lari ke Sekoci):** Begitu kapal tenggelam, langsung tampil cutscene kru di sekoci.
    - *Pro:* Nol risiko teknis evakuasi.
    - *Kontra:* Mengurangi ketegangan interaktif "berusaha menyelamatkan diri" di Raw Concept §2.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan logika PONR server, desain sekoci, dan transisi UI darurat.
- **Dependensi:** `GDI-L1-Q05`.
- **Rekomendasi Game Director:** **Opsi A** (dengan catatan hanya relevan jika Owner memilih evakuasi interaktif pada `GDI-L1-Q05`).

---

### `GDI-L2-Q10` — Evacuation Mechanics (If Applicable)
- **Status:** `PENDING`
- **Konteks:** Jika fase evakuasi interaktif aktif, cara kru mencapai dan meluncurkan sekoci menentukan keadilan hasil antar-pemain.
- **Pertanyaan:** Bagaimana aturan peluncuran sekoci penyelamat saat fase evakuasi aktif?
- **Pilihan:**
  - **A. Shared Lifeboat Launch (Sekoci Bersama dengan Timer/Ready):** Sekoci menunggu hingga semua kru yang masih hidup naik atau hingga timer tenggelam habis, lalu meluncur otomatis.
    - *Pro:* Mencegah rekan tim yang egois meluncurkan sekoci dan meninggalkan temannya.
    - *Kontra:* Pemain yang sudah di sekoci harus menunggu sebentar.
  - **B. Individual Escape Pods / Rafts:** Setiap pemain menyelamatkan diri masing-masing ke rakit/sekoci terdekat.
    - *Pro:* Tidak perlu menunggu pemain lain yang tersesat.
    - *Kontra:* Menghilangkan momen kerja sama terakhir di sekoci bersama.
  - **C. Manual Launch Button (Siapa Cepat Dia Luncurkan):** Pemain pertama di sekoci bisa langsung menekan tombol luncur.
    - *Pro:* Drama pengkhianatan/komedi tinggi.
    - *Kontra:* **Risiko griefing berat** di server publik Roblox.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan jumlah dan posisi sekoci di kapal serta aturan skor penyelamatan.
- **Dependensi:** `GDI-L2-Q09`.
- **Rekomendasi Game Director:** **Opsi A** — Melindungi keadilan tim di publik tanpa memicu griefing.

---

### `GDI-L2-Q11` — Difficulty Scaling & Crew Adaptation
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §7 & §9 menanyakan bagaimana tingkat kesulitan bekerja, termasuk menghadapi perbedaan jumlah kru (1 hingga N pemain) dan pemain yang keluar di tengah sesi.
- **Pertanyaan:** Bagaimana tingkat kesulitan disesuaikan terhadap jumlah pemain dan pilihan mode?
- **Pilihan:**
  - **A. Dynamic Crew Scaling + Pre-Round Difficulty Tier:** Setiap ronde memiliki pilihan tingkat kesulitan (mis. Normal / Hard / Storm), dan di dalam ronde, frekuensi insiden serta laju kebocoran otomatis menyesuaikan jumlah kru aktif saat itu.
    - *Pro:* Adil untuk solo maupun kru penuh, sekaligus memberi tangga tantangan untuk replayability.
    - *Kontra:* Membutuhkan tabel balancing yang diuji di berbagai ukuran kru.
  - **B. Fixed Difficulty Per Mode (Tanpa Scaling Jumlah Kru):** Mode dibuat untuk 4 pemain; bermain 1–2 orang otomatis jauh lebih sulit.
    - *Pro:* Paling mudah diseimbangkan untuk satu ukuran tim.
    - *Kontra:* Hukuman berat bagi pemain solo atau tim yang kehilangan 1 anggota karena disconnect.
  - **C. Purely Adaptive AI (Kesulitan Naik-Turun Otomatis Mengikuti Performa):** Game melambat jika kru hampir kalah dan mengeras jika kru terlalu santai.
    - *Pro:* Semua pemain selalu merasa tegang.
    - *Kontra:* Pemain mahir merasa usahanya tidak dihargai karena game terus menahan atau menggempur secara artifisial.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan rumus Disaster Director (`GDI-L2-Q07`) dan aturan disconnect (`GDI-L3-Q04`).
- **Dependensi:** `GDI-L1-Q06`, `GDI-L1-Q07`.
- **Rekomendasi Game Director:** **Opsi A** (dengan 1 mode Normal saja di Vertical Slice, dan mode tambahan dibuka setelah fun terbukti).

---

### `GDI-L2-Q12` — Session Outcome, Scoring & Reward Structure
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §7 menyebut *"Pencapaian dan perkembangan pemain"*, tetapi bentuk reward dan penilaian akhir sesi belum ditentukan.
- **Pertanyaan:** Bagaimana hasil akhir sesi dinilai dan ditampilkan kepada pemain?
- **Pilihan:**
  - **A. Tiered Outcome + Simple Performance Rating (mis. S/A/B/C atau Bintang) + Currency:** Menilai apakah kapal selamat, berapa kru selamat, dan efisiensi perbaikan/kecepatan untuk memberi peringkat & hadiah akhir ronde.
    - *Pro:* Memberi umpan balik jelas mengapa hasil bagus/buruk dan memicu keinginan mengulang untuk skor lebih tinggi.
    - *Kontra:* Rumus rating harus transparan agar tidak terasa tidak adil.
  - **B. Binary Win/Lose + Flat Reward:** Hanya ada Menang (hadiah penuh) atau Kalah (hadiah partisipasi kecil).
    - *Pro:* Paling sederhana dipahami.
    - *Kontra:* Tidak membedakan penyelamatan nyaris tenggelam vs pelayaran rapi, serta tidak menangkap nuansa evakuasi berhasil.
  - **C. Purely Narrative / Fun Stats Summary (Tanpa Skor):** Hanya menampilkan statistik lucu (siapa paling banyak menambal, berapa liter air dipompa).
    - *Pro:* Menguatkan nuansa santai & sosial.
    - *Kontra:* Kurang memberi target pencapaian terukur untuk jangka panjang.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan data yang harus dilacak server selama ronde dan UI layar hasil.
- **Dependensi:** `GDI-L1-Q04`, `GDI-L1-Q05`, `GDI-L1-Q11`.
- **Rekomendasi Game Director:** **Opsi A + elemen statistik lucu dari C** — Peringkat sederhana untuk progres + 1–2 sorotan kontribusi kru yang menyenangkan.

---

### `GDI-L2-Q13` — Progression, Economy & Monetization Guardrails
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §7 & §9 menanyakan: *"Apakah diperlukan progression dan economy?"* serta *"Bagaimana monetisasi sebaiknya diterapkan?"*
- **Pertanyaan:** Apa arah progression dan batasan monetisasi yang ingin ditetapkan sejak awal?
- **Pilihan:**
  - **A. Cosmetic & Social Progression Only (No Pay-to-Win):** Progres membuka kosmetik karakter/alat/judul/dekorasi kapal; seluruh mekanik penyelamatan dan peluang menang setara bagi pemain gratis maupun berbayar.
    - *Pro:* Menjaga integritas co-op, dipercaya komunitas Roblox modern, bebas dari kerumitan balancing item berbayar.
    - *Kontra:* Potensi monetisasi awal lebih mengandalkan daya tarik kosmetik.
  - **B. Light Utility Progression + Cosmetics (Upgrade/Perk Ringan yang Bisa Dibeli dengan Mata Uang Game):** Pemain bisa membuka peningkatan kecil (mis. jalan sedikit lebih cepat, tas alat lebih besar) lewat bermain.
    - *Pro:* Memberi insentif bermain jangka panjang yang kuat.
    - *Kontra:* Risiko kesenjangan kekuatan antar-pemain baru vs veteran, serta risiko drift ke Pay-to-Win jika dijual dengan Robux.
  - **C. Pure Session-Based (Tanpa Progression/Economy di Awal):** Fokus 100% pada keseruan ronde tanpa sistem mata uang atau toko di fase awal.
    - *Pro:* Produksi tercepat; nol risiko exploit DataStore/ekonomi di tahap awal.
    - *Kontra:* Retensi jangka panjang (kembali hari ke-2/ke-7) lebih lemah setelah peluncuran penuh.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan apakah DataStore persistence dan sistem ekonomi masuk fase awal atau ditunda pasca-Vertical Slice.
- **Dependensi:** `GDI-L1-Q11`, `GDI-L2-Q12`.
- **Rekomendasi Game Director:** **Opsi A** sebagai prinsip jangka panjang, dengan **implementasi ekonomi/toko ditunda hingga setelah Vertical Slice Fun Gate lulus** (sesuai prinsip *controlled production complexity*).

---

# LEVEL 3 — SYSTEM DESIGN & TECHNICAL FEASIBILITY

### `GDI-L3-Q01` — Inter-System Cascade Rules
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §3 mencontohkan masalah yang memburuk jika terlambat ditangani. Sistem yang saling memengaruhi membuat game seru, tetapi terlalu banyak rantai ketergantungan membuat game sulit di-debug dan sulit dipahami pemula.
- **Pertanyaan:** Seberapa dalam rantai sebab-akibat (cascade) antar-sistem yang diizinkan?
- **Pilihan:**
  - **A. Shallow 1-Step Cascades (Mudah Dibaca):** Contoh: Kebocoran → air naik → memperlambat gerak/mengancam kapal; Mesin rusak → kapal melambat/berhenti. Maksimal 1–2 hubungan langsung yang terlihat jelas.
    - *Pro:* Langsung dipahami pemain baru dalam 1 ronde, mudah diuji dan diseimbangkan.
    - *Kontra:* Kedalaman sistem lebih ringan.
  - **B. Deep Multi-Step Chains:** Contoh: Kebocoran → air naik → korsleting listrik → pompa mati → mesin overheat → kebakaran.
    - *Pro:* Drama dan kedalaman strategi luar biasa.
    - *Kontra:* **Risiko death-spiral:** Satu kesalahan kecil memicu runtuhnya semua sistem sekaligus hingga pemain merasa tidak berdaya.
  - **C. Independent Parallel Systems:** Setiap masalah berdiri sendiri tanpa memengaruhi sistem lain.
    - *Pro:* Paling mudah diprogram.
    - *Kontra:* Mengurangi kedalaman pengambilan keputusan prioritas.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan arsitektur komunikasi antar-modul di server dan UI indikator penyebab masalah.
- **Dependensi:** `GDI-L1-Q03`, `GDI-L2-Q04`.
- **Rekomendasi Game Director:** **Opsi A** (dengan maksimal satu rantai 2-langkah yang jelas jika Electrical Failure dipilih).

---

### `GDI-L3-Q02` — Server-Authoritative Boundaries
- **Status:** `PENDING`
- **Konteks:** Di Roblox, klien tidak boleh dipercaya untuk menentukan status kapal, kerusakan, posisi menang, atau skor karena rentan exploit.
- **Pertanyaan:** Batas otoritas server vs klien apa yang wajib dikunci?
- **Pilihan:**
  - **A. Strict Server Authority (Server Owns All Gameplay State):** Server memegang penuh state kapal, level air, progres perjalanan, validasi jarak/durasi perbaikan, pemicu bencana, dan hasil akhir; klien hanya mengirim *input intent* dan merender visual/audio.
    - *Pro:* Anti-exploit maksimal dan mencegah hasil ganda/konflik antar-klien.
    - *Kontra:* Interaksi tombol harus dirancang responsif dengan prediksi visual ringan agar tidak terasa lag di ping tinggi.
  - **B. Hybrid Client-Predicted Physics / Server-Checked Outcomes:** Klien memegang simulasi gerakan tertentu sementara server memvalidasi batas wajar.
    - *Pro:* Terasa lebih responsif secara lokal.
    - *Kontra:* Rentan desync antar-pemain di atas kapal yang sama dan celah manipulasi posisi.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan kontrak RemoteEvent/RemoteFunction, validasi jarak, dan idempotensi hasil ronde.
- **Dependensi:** `GDI-L2-Q01`, `GDI-L2-Q12`.
- **Rekomendasi Game Director:** **Opsi A** — Standar wajib untuk game multiplayer Roblox yang aman dan konsisten.

---

### `GDI-L3-Q03` — Character Movement & Physics Feasibility
- **Status:** `PENDING` · **Tag:** `[RESEARCH / TECHNICAL SPIKE REQUIRED]`
- **Konteks:** Jika `GDI-L2-Q01` memilih kapal bergerak nyata (atau bergoyang di ombak), fisika karakter Roblox di atas platform bergerak memiliki risiko slip, jatuh menembus lantai, atau jitter jaringan. Ini adalah **risiko teknis**, bukan sekadar preferensi desain.
- **Pertanyaan:** Pendekatan kelayakan fisika karakter mana yang harus divalidasi jika kapal memiliki gerak/goyangan?
- **Pilihan:**
  - **A. Capped / Controlled Motion + Server-Client Stability Spike First:** Membatasi kemiringan (pitch/roll) agar karakter tidak pernah tergelincir keluar kapal secara tak adil, dan wajib membuktikan stabilitas berjalan/melompat/repair pada 1–4 klien sebelum membangun fitur lain.
    - *Pro:* Menjaga keseruan visual tanpa merusak kontrol pemain di mobile.
    - *Kontra:* Membutuhkan spike khusus sebelum sistem gameplay dibangun.
  - **B. Full Uncapped Ragdoll / Realistic Sea Physics:** Pemain bisa terlempar atau tergelincir bebas mengikuti kemiringan ekstrem kapal.
    - *Pro:* Komedi fisika maksimal.
    - *Kontra:* Sangat sering menyebabkan frustrasi, glitch menembus lambung kapal, dan hampir tidak mungkin dikendalikan dengan nyaman di layar sentuh mobile.
  - **C. Zero Deck Physics Motion (Dek Selalu Rata Secara Fisika):** Gerak/goyangan hanya efek kamera/visual eksternal atau tidak ada sama sekali.
    - *Pro:* Nol risiko bug karakter jatuh/clipping.
    - *Kontra:* Mengurangi sensasi fisik berada di laut bergelombang.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan apakah `ADR-001` dapat direvalidasi dan mendefinisikan syarat lulus spike teknis di Level 4.
- **Dependensi:** `GDI-L2-Q01`, `GDI-L2-Q03`.
- **Rekomendasi Game Director:** **Opsi A** (jika `GDI-L2-Q01` memilih kapal bergerak) atau **Opsi C** (jika `GDI-L2-Q01` memilih model statis stabil).

---

### `GDI-L3-Q04` — Multiplayer Synchronization, Late Join, AFK & Disconnect Rules
- **Status:** `PENDING`
- **Konteks:** Dalam sesi co-op publik Roblox, pemain sering AFK, keluar di tengah jalan, atau mengalami putus koneksi. Tanpa aturan jelas, sesi bisa macet atau reward menjadi tidak adil.
- **Pertanyaan:** Bagaimana aturan sinkronisasi kru saat ada pemain yang terlambat masuk, AFK, atau keluar/disconnect di tengah sesi?
- **Pilihan:**
  - **A. Closed Round Roster + Reconnect Grace + Auto-Scale:** Pemain baru menunggu di lobby/spectate hingga ronde berikutnya; pemain asli yang disconnect boleh masuk kembali dalam batas waktu tertentu; jika benar-benar keluar, beban bencana otomatis menyesuaikan jumlah kru tersisa.
    - *Pro:* Adil terhadap progres ronde, mencegah masuk di detik terakhir demi hadiah gratis, tetap menyelamatkan kru yang ditinggal teman.
    - *Kontra:* Pemain yang baru masuk server harus menunggu ronde berjalan selesai (bisa diatasi dengan lobby interaktif/spectate).
  - **B. Open Drop-In / Drop-Out Mid-Round:** Pemain baru bisa langsung masuk ke kapal yang sedang krisis kapan saja.
    - *Pro:* Nol waktu tunggu di lobby.
    - *Kontra:* Memudahkan eksploitasi "join saat hampir menang", merusak balancing insiden mendadak, dan membingungkan pemain baru yang muncul di tengah kapal hampir tenggelam.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan state mesin lobby/sesi, aturan AFK, dan keadilan skor akhir.
- **Dependensi:** `GDI-L1-Q06`, `GDI-L1-Q08`, `GDI-L2-Q11`.
- **Rekomendasi Game Director:** **Opsi A** — Paling adil dan paling aman secara teknis untuk tahap awal.

---

### `GDI-L3-Q05` — Mobile Controls & Screen Readability Constraints
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §5 & §8 menempatkan **"Mobile Friendly"** sebagai prioritas utama. Layar HP memiliki ruang sempit dan kontrol jempol terbatas.
- **Pertanyaan:** Prinsip kontrol dan antarmuka mobile apa yang wajib menjadi standar sejak awal?
- **Pilihan:**
  - **A. Minimal Contextual HUD + Proximity Action Button:** Hanya tombol gerak, lompat, dan satu tombol aksi kontekstual besar saat dekat stasiun/kerusakan, plus indikator bahaya di tepi layar/3D world marker.
    - *Pro:* Layar bersih, mudah dimainkan dua jempol, langsung dipahami tanpa baca teks panjang.
    - *Kontra:* Jumlah jenis aksi simultan per pemain dibatasi (tidak cocok untuk kontrol banyak tombol).
  - **B. Multi-Button Hotbar + Dedicated Tool Slots:** Ada slot inventori alat di bawah layar plus tombol aksi terpisah.
    - *Pro:* Mendukung banyak alat dan aksi sekaligus.
    - *Kontra:* Memakan ruang layar mobile dan rawan salah tekan saat panik.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan desain interaksi `GDI-L2-Q06` dan tata letak UI.
- **Dependensi:** `GDI-L1-Q12`, `GDI-L2-Q06`.
- **Rekomendasi Game Director:** **Opsi A** — Kunci keberhasilan aksesibilitas mobile di Roblox.

---

### `GDI-L3-Q06` — Performance & Visual Budget (Mobile First)
- **Status:** `PENDING` · **Tag:** `[RESEARCH / PROFILING REQUIRED]`
- **Konteks:** Raw Concept v0.1 §8 menekankan performa baik pada perangkat mobile. Efek laut, air banjir, partikel api/asap, dan jumlah bagian kapal mudah menjatuhkan FPS di HP kelas bawah.
- **Pertanyaan:** Strategi anggaran performa dan grafis apa yang diterapkan untuk menjaga kelancaran mobile?
- **Pilihan:**
  - **A. Mobile-Baseline First + Tiered Client Cosmetics:** Merancang kapal, air, dan VFX agar ringan secara default untuk target HP kelas menengah-bawah, dengan opsi efek visual tambahan di perangkat bertenaga lebih tinggi tanpa mengubah mekanik server.
    - *Pro:* Menjamin game dapat dimainkan mayoritas pemain Roblox secara adil.
    - *Kontra:* Membatasi penggunaan partikel berat, simulasi air kompleks, atau mesh berpoligon tinggi.
  - **B. PC-First Visuals + Aggressive Low-Settings Downgrade:** Bangun visual penuh untuk PC lalu matikan banyak efek di mobile.
    - *Pro:* Tampilan sangat memukau di PC/stream.
    - *Kontra:* **Risiko kritis:** Mematikan efek di mobile sering membuat bahaya (seperti asap/kebocoran) tidak terlihat oleh pemain HP, serta rentan crash memori di perangkat low-end.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan batas partikel, desain air/laut, dan kewajiban uji perangkat nyata (bukan hanya emulator Studio).
- **Dependensi:** `GDI-L1-Q12`, `GDI-L2-Q01`.
- **Rekomendasi Game Director:** **Opsi A** — Menjaga keadilan visibilitas bahaya sekaligus stabilitas FPS di perangkat mobile nyata.

---

### `GDI-L3-Q07` — Exploit Prevention & Anti-Griefing
- **Status:** `PENDING`
- **Konteks:** Game co-op publik di Roblox sering rusak oleh *griefer* (pemain yang sengaja menabrakkan kapal, membuang alat, atau memicu bahaya) serta *exploiter* (speed hack, remote spam).
- **Pertanyaan:** Lapisan perlindungan anti-griefing & anti-exploit apa yang wajib ada?
- **Pilihan:**
  - **A. Structural Anti-Grief Design + Server Validation (Tanpa Sistem Kick yang Mudah Disalahgunakan):** Desain mekanik mencegah sabotase permanen (mis. alat tidak bisa dibuang ke laut secara permanen, helm punya batas/cooldown, server memvalidasi jarak & rate-limit semua interaksi).
    - *Pro:* Mencegah troll dari akarnya tanpa menciptakan senjata baru berupa "vote-kick abuse" terhadap pemula.
    - *Kontra:* Pemain pasif/AFK tetap mengganggu jika tidak ada deteksi AFK.
  - **B. Vote-Kick Crew System + Server Validation:** Kru bisa melakukan voting untuk mengeluarkan pemain pengganggu.
    - *Pro:* Memberi kontrol langsung kepada pemain.
    - *Kontra:* Sering disalahgunakan oleh grup teman untuk menendang pemain acak menjelang akhir ronde agar menang sendiri.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan aturan desain alat, kemudi, deteksi AFK, dan validasi remote server.
- **Dependensi:** `GDI-L2-Q02`, `GDI-L2-Q08`, `GDI-L3-Q02`.
- **Rekomendasi Game Director:** **Opsi A** — Mencegah griefing lewat desain sistem dan validasi server jauh lebih sehat daripada vote-kick di Roblox.

---

### `GDI-L3-Q08` — Data Persistence & Failure Recovery
- **Status:** `PENDING`
- **Konteks:** Jika game memiliki progression/mata uang/statistik (`GDI-L2-Q13`), kegagalan DataStore atau crash server bisa menyebabkan kehilangan data atau duplikasi hadiah.
- **Pertanyaan:** Kapan dan bagaimana sistem penyimpanan data (DataStore) diaktifkan dalam siklus pengembangan?
- **Pilihan:**
  - **A. Deferred Post-Vertical-Slice + Idempotent Server Settlement:** Selama Vertical Slice, sesi berjalan *ephemeral* (tanpa DataStore live) untuk membuktikan fun terlebih dahulu; DataStore dengan transaksi idempoten dan lock recovery baru diaktifkan pada fase produksi setelah VS lulus.
    - *Pro:* Nol risiko bug DataStore menghambat validasi gameplay inti; aman dari korupsi data produksi.
    - *Kontra:* Pemain test awal belum menyimpan progres permanen antar-server.
  - **B. Full DataStore Integration Sejak Awal Prototipe:** Langsung membangun penyimpanan profil penuh sejak awal.
    - *Pro:* Semua fitur terasa lengkap sejak hari pertama.
    - *Kontra:* **Pemborosan fokus:** Jika desain progression berubah setelah playtest VS, skema DataStore harus dirombak ulang.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan scope teknis Vertical Slice dan kebutuhan QA persistensi.
- **Dependensi:** `GDI-L2-Q13`.
- **Rekomendasi Game Director:** **Opsi A** — Buktikan gameplay menyenangkan terlebih dahulu sebelum mengunci skema DataStore.

---

### `GDI-L3-Q09` — Modular Architecture & Technical Spike Gates
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §8 menekankan *"Sistem dapat dikembangkan secara bertahap"* dan *"Kompleksitas produksi tetap terkendali"*.
- **Pertanyaan:** Prinsip arsitektur kode dan gerbang validasi teknis apa yang wajib diterapkan sebelum pengembangan penuh?
- **Pilihan:**
  - **A. Modular Service-Based Architecture + Spike-First Gate:** Setiap sistem (Perjalanan/Kapal, Kerusakan/Banjir, Perbaikan, Bencana, Sesi/Kru) dipisah menjadi modul berkontrak jelas; risiko teknis tertinggi (seperti gerak kapal/dek & performa mobile) wajib lolos spike terukur sebelum modul lain dibangun di atasnya.
    - *Pro:* Mencegah kode monolitik yang rapuh dan mencegah pengerjaan ulang besar-besaran jika satu mekanik gagal uji teknis.
    - *Kontra:* Membutuhkan disiplin perancangan kontrak antarmuka sejak awal.
  - **B. Rapid Monolithic Prototype (Bangun Cepat Satu Skrip Besar Dulu):** Semua logika digabung cepat untuk uji coba lalu dirapikan belakangan.
    - *Pro:* Awal terasa sangat cepat.
    - *Kontra:* Sangat sulit di-debug di multiplayer dan hampir selalu berujung rewrite total.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan standar micro-phase, struktur kode di masa depan, dan gerbang spike di Level 4.
- **Dependensi:** `GDI-L3-Q02`, `GDI-L3-Q03`.
- **Rekomendasi Game Director:** **Opsi A** — Selaras dengan standar governance DWTB (`docs/52` & `docs/37`) yang diadaptasi untuk SAVE THE SHIP!.

---

# LEVEL 4 — VERTICAL SLICE DEFINITION

### `GDI-L4-Q01` — The One Core Fun Hypothesis to Prove
- **Status:** `PENDING`
- **Konteks:** Tujuan Vertical Slice bukan membuat game penuh, melainkan membuktikan **satu pengalaman gameplay inti benar-benar menyenangkan** sebelum berinvestasi di konten tambahan.
- **Pertanyaan:** Pengalaman tunggal apa yang **wajib terbukti menyenangkan** dalam Vertical Slice SAVE THE SHIP!?
- **Pilihan:**
  - **A. "The Panic-to-Recovery Co-op Loop":** 1–4 pemain menjalani satu pelayaran utuh dari awal hingga akhir (menang atau evakuasi/tenggelam) sambil menghadapi krisis yang memaksa pembagian prioritas dan menghasilkan rasa lega/bangga saat berhasil pulih.
    - *Pro:* Langsung menguji jantung permainan dan semua janji utama Raw Concept v0.1.
    - *Kontra:* Memerlukan loop awal-tengah-akhir yang benar-benar terhubung.
  - **B. "Pure Repair Sandbox":** Pemain hanya berdiam di kapal dan menahan serangan bencana selama beberapa menit tanpa tujuan perjalanan atau akhir yang jelas.
    - *Pro:* Lebih cepat dibuat.
    - *Kontra:* Tidak menguji apakah tujuan perjalanan, pacing, dan resolusi sesi benar-benar memuaskan.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menjadi tolok ukur utama keberhasilan playtest Vertical Slice (`GDI-L4-Q05`).
- **Dependensi:** Seluruh keputusan Level 1 & Level 2.
- **Rekomendasi Game Director:** **Opsi A** — Hanya loop lengkap yang bisa membuktikan apakah SAVE THE SHIP! layak dilanjutkan ke produksi penuh.

---

### `GDI-L4-Q02` — Must-Have vs Deferred Features for Vertical Slice
- **Status:** `PENDING`
- **Konteks:** Raw Concept v0.1 §4 berisi 11 sistem kandidat, dan §7–8 menuntut kompleksitas produksi terkendali.
- **Pertanyaan:** Bagaimana batas fitur **Wajib Masuk Vertical Slice** vs **Ditunda ke Pasca-VS** ditetapkan?
- **Pilihan:**
  - **A. Lean Core Loop Only:**
    - *Wajib VS:* 1 kapal greybox fungsional, 1 rute/mode dasar, sistem perjalanan/kontrol terpilih, sistem kerusakan/banjir/pompa/mesin terpilih, perbaikan dasar, Pacing Director dasar, HUD keterbacaan minimal, kondisi Menang & Kalah/Evakuasi (jika dipilih).
    - *Ditunda Pasca-VS:* Toko/ekonomi, kosmetik, banyak peta/rute, banyak jenis kapal, tingkat kesulitan ganda, sistem achievement kompleks, leaderboard.
    - *Pro:* Cepat sampai ke pengujian fun oleh manusia nyata; risiko scope creep terkendali.
    - *Kontra:* Tampilan awal masih fungsional (greybox/minimal art), bukan produk final siap rilis.
  - **B. Content-Rich Mini-Launch Slice:** Memasukkan 2–3 rute, toko kosmetik, sistem progression, dan semua jenis bencana ke dalam VS.
    - *Pro:* Terlihat seperti game penuh lebih awal.
    - *Kontra:* **Berisiko gagal fokus:** Jika core loop ternyata kurang seru, biaya perombakannya sangat mahal.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Mengunci daftar ruang lingkup Vertical Slice dan roadmap micro-phase di masa depan.
- **Dependensi:** `GDI-L2-Q04`, `GDI-L2-Q13`, `GDI-L4-Q01`.
- **Rekomendasi Game Director:** **Opsi A** — Disiplin tertinggi untuk menghindari pemborosan sebelum bukti fun didapat.

---

### `GDI-L4-Q03` — Vertical Slice Content & Presentation Floor
- **Status:** `PENDING`
- **Konteks:** Terlalu polos (kotak putih tanpa suara/efek) membuat pemain tidak merasakan kepanikan; terlalu mewah membuang waktu sebelum gameplay terbukti.
- **Pertanyaan:** Seberapa jauh kualitas visual & audio minimum yang dibutuhkan agar playtest Vertical Slice valid menilai keseruan?
- **Pilihan:**
  - **A. Readable Functional Greybox + Minimum Clarity Signals:** Geometri kapal bersih dan mudah dibaca, placeholder visual jelas untuk air/kebocoran/mesin rusak, serta SFX alarm/feedback aksi dasar yang cukup agar pemain paham situasi tanpa penjelasan verbal.
    - *Pro:* Memisahkan pengujian fun gameplay dari produksi aset akhir sambil tetap menjaga keterbacaan.
    - *Kontra:* Tidak cocok untuk materi promosi publik sebelum fase art pass.
  - **B. Full Art & Custom Animations in VS:** Semua aset kapal, karakter, dan VFX dibuat final sejak VS.
    - *Pro:* Visual langsung memukau.
    - *Kontra:* Memperlambat validasi gameplay inti berminggu-minggu.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan kebutuhan aset dan UI minimum sebelum human playtest.
- **Dependensi:** `GDI-L1-Q12`, `GDI-L4-Q02`.
- **Rekomendasi Game Director:** **Opsi A** — Standar terbukti untuk validasi gameplay cepat dan jujur.

---

### `GDI-L4-Q04` — Technical Spike Prerequisites Before Gameplay Build
- **Status:** `PENDING` · **Tag:** `[SPIKE GATE]`
- **Konteks:** Sebelum membangun sistem perbaikan, bencana, dan UI secara menyeluruh, risiko teknis paling mematikan harus dibuktikan lebih dulu di ruang uji terpisah.
- **Pertanyaan:** Spike teknis apa yang wajib diselesaikan dan lulus **sebelum** pembangunan Vertical Slice penuh dimulai?
- **Pilihan:**
  - **A. Architecture-Dependent Feasibility Spike (Terutama jika Kapal Bergerak Dipilih) + Mobile Perf Baseline:** Menguji mekanik gerak kapal/dek + karakter berjalan/berinteraksi pada 1–4 klien + uji FPS/memori dasar di perangkat mobile nyata sebelum menulis sistem gameplay lain.
    - *Pro:* Menghindari jebakan membangun seluruh game di atas fondasi fisika/performa yang ternyata rusak.
    - *Kontra:* Menambah 1 fase persiapan teknis sebelum gameplay loop penuh terlihat.
  - **B. Langsung Bangun Gameplay Tanpa Spike Terpisah:** Menguji kelayakan teknis sambil membangun fitur-fitur game.
    - *Pro:* Terasa lebih cepat di minggu pertama.
    - *Kontra:* Jika fondasi gerak atau performa mobile gagal di tengah jalan, seluruh modul di atasnya harus dibongkar.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menentukan urutan roadmap awal setelah interview selesai.
- **Dependensi:** `GDI-L2-Q01`, `GDI-L3-Q03`, `GDI-L3-Q06`, `GDI-L3-Q09`.
- **Rekomendasi Game Director:** **Opsi A** — Syarat mutlak untuk menjaga biaya dan stabilitas produksi.

---

### `GDI-L4-Q05` — Vertical Slice Acceptance Criteria & QA Evidence Matrix
- **Status:** `PENDING`
- **Konteks:** Berdasarkan standar governance (`AI_GOVERNANCE.md`), lulus uji di Studio Play Solo tidak membuktikan game siap atau menyenangkan untuk multiplayer dan mobile.
- **Pertanyaan:** Bukti pengujian apa yang wajib ada untuk menyatakan Vertical Slice **LULUS (PASS)**?
- **Pilihan:**
  - **A. Multi-Layer Evidence Gate:**
    1. *Technical & Security:* Tidak ada error kritis, server-authoritative outcome konsisten, reset ronde bersih.
    2. *Multi-Client Test:* Uji 1 pemain (solo) dan kru penuh (multi-klien) berjalan stabil tanpa soft-lock.
    3. *Real Mobile Test:* Uji FPS & kontrol sentuh pada perangkat mobile nyata (bukan hanya emulator).
    4. *Blind Human Fun Test:* Sesi uji oleh pemain non-developer tanpa panduan verbal untuk membuktikan game mudah dipahami, seru, dan memicu keinginan bermain lagi.
    - *Pro:* Menjamin kualitas nyata dari sisi teknis, perangkat, maupun keseruan manusia.
    - *Kontra:* Membutuhkan waktu koordinasi playtest eksternal.
  - **B. Developer-Only Internal Playtest:** Cukup diuji oleh Owner dan tim pengembang sendiri.
    - *Pro:* Sangat cepat.
    - *Kontra:* **Bias tinggi:** Pembuat game sudah hafal cara main, sehingga masalah onboarding ("Easy to Understand") tidak akan terdeteksi.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Mengunci Definition of Done untuk Vertical Slice sebelum masuk fase produksi konten/art/ekonomi.
- **Dependensi:** `GDI-L1-Q01`, `GDI-L3-Q06`, `GDI-L4-Q01`.
- **Rekomendasi Game Director:** **Opsi A** — Mengadopsi prinsip pembuktian jujur dari benchmark DWTB yang disesuaikan dengan skala SAVE THE SHIP!.

---

### `GDI-L4-Q06` — Vertical Slice GO / NO-GO & Pivot Rules
- **Status:** `PENDING`
- **Konteks:** Jika hasil uji Vertical Slice menunjukkan game kurang seru, terlalu membingungkan, atau berat di mobile, harus ada aturan jelas agar tim tidak memaksakan fitur baru di atas masalah inti.
- **Pertanyaan:** Apa aturan keputusan setelah Vertical Slice selesai diuji?
- **Pilihan:**
  - **A. Strict Fun-First Gate (Fix/Pivot Core Before Expanding):**
    - *GO:* Lanjut ke rencana produksi konten, art, audio, dan progression.
    - *ITERATE:* Perbaiki pacing/kontrol/kejelasan jika inti menjanjikan tetapi ada friksi jelas; dilarang menambah sistem baru sebagai "penambal".
    - *PIVOT / NO-GO:* Ubah keputusan desain inti melalui Owner Change Request jika fondasi terbukti tidak seru atau tidak layak secara teknis.
    - *Pro:* Melindungi proyek dari *sunk-cost fallacy* dan feature bloat.
    - *Kontra:* Menuntut kedisiplinan menahan ide fitur baru saat hasil playtest belum memuaskan.
  - **B. Continue Regardless (Tambah Fitur & Kosmetik untuk Menutupi Kekurangan):** Tetap lanjut ke produksi penuh sambil berharap art/toko akan membuat game terasa seru.
    - *Pro:* Jadwal tidak tertunda oleh iterasi desain.
    - *Kontra:* **Berisiko fatal:** Memoles gameplay yang belum seru hanya memperbesar kerugian waktu.
  - **Alternatif Owner:** Jawaban lain.
- **Dampak:** Menjadi gerbang final sebelum transisi dari Pre-Production/VS menuju Full Production.
- **Dependensi:** `GDI-L4-Q05`.
- **Rekomendasi Game Director:** **Opsi A** — Prinsip wajib manajemen proyek game profesional.


---

# LEVEL 5 — GROWTH, RETENTION & LIVEOPS STRATEGY

### `GDI-L5-Q01` — Discovery & Organic Viral Loop
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **A — Friend-Driven Co-op + Clip-Worthy Slapstick Loop** (bonus main bareng teman, invite mudah di lobby, end-screen foto/awards viral di TikTok/Shorts).

### `GDI-L5-Q02` — First-5-Minute Onboarding & D1 Retention Hook
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **A — Zero-Text-Wall Action Onboarding** (naik kapal <30 dtk, insiden pertama ringan dengan ikon 3D jelas agar langsung paham sambil bermain).

### `GDI-L5-Q03` — Lobby, Party & Rematch Architecture
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **B (Owner Specification) — Multi-Place Architecture** (Social Dock Lobby Place terpisah dari Gameplay Place via `TeleportService`/`ReserveServer` + Persistent Party + 1-Tap Rematch).

### `GDI-L5-Q04` — D7 / D30 Retention Engine (Post-VS)
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **A — Daily/Weekly Crew Quests + Cosmetic Collection Catalog + Voyage Pass (Season Track)**.

### `GDI-L5-Q05` — Monetization Architecture (Post-VS)
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15; OVERRIDES L2-Q13)`
- **Pilihan Terpilih:** **C (Owner Directive) — Co-op Balanced P2W + Maximized Monetization Suite** (`MonetizationEnabled = false` selama VS sampai DataStore & Receipt QA lulus; pemain gratis tetap 100% bisa menang).

### `GDI-L5-Q06` — LiveOps Update Cadence & Content Scalability
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **A — Bi-Weekly Modular Drops + Monthly Limited-Time Events + Seasonal Major Updates (2–3 bulan)**.

### `GDI-L5-Q07` — Community & Creator Strategy
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **B — Roblox Group & Code Redeem saja** (hadiah gabung Roblox Group + sistem redeem code).

### `GDI-L5-Q08` — Analytics & LiveOps Telemetry
- **Status:** `LOCKED — OWNER APPROVED (2026-12-15)`
- **Pilihan Terpilih:** **A — Full Roblox `AnalyticsService` Instrumentation** (Onboarding Funnel, Balance/Quit Telemetry, Device Perf PC vs Mobile, Economy Tracking).
