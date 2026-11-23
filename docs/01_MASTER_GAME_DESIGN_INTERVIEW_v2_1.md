# SAVE THE SHIP! / DISASTER CREW — MASTER GAME DESIGN INTERVIEW

**Versi:** 2.1 · **Tanggal:** 23 November 2026 · **Status:** WORKING INTERVIEW SOURCE OF TRUTH (bukan implementasi)

**Tujuan:** menyimpan keputusan yang benar-benar telah disetujui, memandu seluruh wawancara dari awal hingga audit, mencegah hilangnya konteks, dan mencegah scope creep. Dokumen ini dapat ditempel atau diunggah ke percakapan baru untuk melanjutkan interview tanpa mengulangi keputusan.

> **ATURAN UTAMA:** Hanya bagian berlabel **APPROVED/LOCKED** yang menjadi keputusan. Pertanyaan, opsi, asumsi, parameter usulan, dan struktur sistem berlabel **PROPOSED/OPEN** **BUKAN** persetujuan Owner dan **BUKAN** izin implementasi.

## 0. Executive Resume Card (baca sebelum menjawab apa pun)

| Field | Nilai |
|---|---|
| Proyek | SAVE THE SHIP! / Disaster Crew; Roblox co-op ship crisis survival |
| Fase pekerjaan sekarang | **GAME DESIGN INTERVIEW / PRE-PRODUCTION**; tidak ada otorisasi implementasi dari dokumen ini |
| SYS-01 L1 | **Q01–Q22 APPROVED; OWNER SIGN-OFF; BASELINE LOCKED** |
| SYS-01 L2 | **Q01–Q22 APPROVED**; Q10 memerlukan technical feasibility spike |
| NEXT EXACT QUESTION | **SYS-01-L2-Q23 — Early Exit and AFK** |
| Q23 status | **NOT ASKED / INTERVIEW PAUSED**; jangan tandai APPROVED |
| SYS-01 L3 | Belum dimulai; bank pertanyaan PROPOSED |
| SYS-02–SYS-18 | Belum disetujui sebagai hasil interview; katalog selain penanda historis tertentu berstatus **PROPOSED** |
| Vertical Slice (VS) | Harbor Delivery, Normal only, 1–4 pemain, target 6–8 menit; scope implementasi rinci masih memerlukan persetujuan |
| Prinsip navigasi | Kapal **benar-benar bergerak** menurut steering/throttle; **Hybrid Physical Sailing** + Dynamic Visual Ocean (ADR-001 OWNER APPROVED); stabilitas crew wajib diuji dan controller belum divalidasi |
| Aturan giliran | **HANYA 1 pertanyaan desain dan 1 keputusan per giliran;** jelaskan 2–3 opsi + trade-off + rekomendasi Director; tunggu Owner |
| Bukti perubahan repo | Dokumen disimpan di branch dokumentasi melalui **Draft PR #1**; bukan bukti implementasi atau QA Roblox Studio |

**Saat resume (hanya setelah Owner mengizinkan):** baca seluruh keputusan dan bagian Cross-System Ownership. Mulai tepat dari **SYS-01-L2-Q23 — Early Exit and AFK**. Jangan mengulang Q01–Q22, jangan membahas SYS-02 terlebih dahulu, dan jangan mengusulkan implementasi sebelum interview serta audit readiness selesai.

## 1. Provenance, konflik, dan batas kepastian

**Sumber A — sejarah percakapan interview yang tersedia pada konteks asisten saat revisi.** Menyediakan nama dan isi 22 keputusan SYS-01 Level 1; rincian Q01–Q14 Level 2; keputusan Q15–Q22 dari percakapan lanjutan 23 November 2026, termasuk NEXT Q23 = Early Exit and AFK. Untuk pilihan Q01–Q09, rekonstruksi mempertahankan inti keputusan, bukan kutipan verbatim setiap giliran; tidak mengarang angka yang belum disahkan.

**Sumber B — file unggahan `Master Interview - Disaster Crew.md` (versi rekonstruksi sementara, 22 Nov 2026).** File ini hanya memiliki placeholder untuk L1 Q01–Q22 dan L2 Q01–Q11, namun mendukung pilihan eksplisit L2 Q12, Q13, Q14. Bank SYS-02–SYS-18 pada file ini dinyatakan provisional. File itu keliru memasangkan Q15 dengan topik keberhasilan kedatangan dan SYS-02 dengan siklus ronde; keduanya **dikoreksi** berdasarkan konteks interview. Dokumen v2.1 ini mencatat Q15–Q22 yang sudah disetujui, tanpa menyatakan perubahan GitHub/Studio.

**Sumber C — `SAVE_THE_SHIP_Master_Development_v1_1.md` (20 Nov 2026, pre-production), tersedia di paket proyek.** Dokumen lama menempatkan *main physical deck anchored*, ilusi berlayar, dan *full physical moving ship* sebagai out of scope. Ini **bertentangan** dengan hasil interview terbaru Q10 tentang kapal benar-benar bergerak. Karena keputusan interview lebih baru dan disetujui Owner, dokumen ini **mencatat kebutuhan revisi/Change Request terhadap dokumen development lama**, tetapi tidak menyatakan file lama atau kode telah diubah. Beberapa detail lama (mis. antarmuka, aset, hazard) dapat menjadi referensi awal saja, bukan otomatis APPROVED ulang.

**Kepastian:** Label **APPROVED** = keputusan yang didukung riwayat interview; **BASELINE LOCKED** = sign-off L1; **OPEN** = belum diputuskan; **PROPOSED** = daftar calon pertanyaan/struktur; **TECH VALIDATION PENDING** = pilihan desain disetujui tetapi belum terbukti aman/layak di Roblox Studio. Nama dan pembagian SYS-03–SYS-10, SYS-12–SYS-13, SYS-15–SYS-18 di bawah adalah **katalog kerja**, bukan katalog historis yang telah diotorisasi.

**Owner architecture decision (2026-11-23):** Owner secara eksplisit menyatakan "Setuju opsi c" atas [ADR-001 — Hybrid Physical Sailing + Dynamic Ocean](https://github.com/ikhwandika/save-the-ship-dev/pull/2). **Option C OWNER APPROVED** pada level desain: gerak kapal world-space + Dynamic Visual Ocean berbasis client + gelombang/buoyancy terkontrol; supersession terbatas untuk asumsi kapal/dek statis dan navigasi 3-lane pada development v1.1. **Belum izin mengimplementasikan controller, belum uji fisika/network/mobile, belum merge PR #2.**

**Prioritas saat ada konflik:** (1) persetujuan eksplisit Owner terbaru; (2) keputusan interview yang tercatat dan ber-ID; (3) dokumen development lama; (4) usulan PM/Director. Untuk perubahan baseline terkunci, wajib Change Request Owner. Selalu minta klarifikasi bila dua persetujuan historis saling bertentangan; jangan menyelesaikannya diam-diam.

## 2. DECISION REGISTER — SYS-01 LEVEL 1 (ALL LOCKED)

**Sign-off:** 22/22 **APPROVED / OWNER SIGNED OFF / BASELINE LOCKED**. Deskripsi merupakan ringkasan yang direkonstruksi dari riwayat keputusan, bukan transkrip kata demi kata.

| ID | Keputusan | Batas/aturan hasil approval | Status |
|---|---|---|---|
| SYS-01-L1-Q01 | **Mission-Based Voyage** | Setiap ronde adalah misi pelayaran menuju tujuan; tujuan jelas dan dapat diselesaikan, bukan sekadar survive timer. | **LOCKED** |
| SYS-01-L1-Q02 | **Cooperative Crisis Management** | Kru berkoordinasi menangani krisis kapal saat voyage; tugas-tugas bermakna dan saling memengaruhi. | **LOCKED** |
| SYS-01-L1-Q03 | **Hybrid Mission Objectives** | Ada tujuan inti tiba di tujuan dan sub-objektif operasional/kondisi kapal; rincian variasi menunggu sistem misi. | **LOCKED** |
| SYS-01-L1-Q04 | **Dynamic Voyage with Pacing Control** | Target durasi ronde normal 6–8 menit; progres perjalanan dan tekanan situasi, bukan timer tunggal, mengendalikan ritme. | **LOCKED** |
| SYS-01-L1-Q05 | **Hybrid Phase-Based Voyage** | Urutan Preparation → Departure → Voyage → Final Approach → Resolution; Evacuation adalah cabang darurat; boarding adalah tahap pra-preparation. | **LOCKED** |
| SYS-01-L1-Q06 | **Critical State + Point of No Return** | Tingkat kerusakan dapat masuk Critical dan melewati Point of No Return (PONR); setelah tidak terselamatkan, fokus pindah ke evakuasi. | **LOCKED** |
| SYS-01-L1-Q07 | **Unified 5-Star Rating** | ★ kapal hilang/semua gagal; ★★ penyelamatan parsial; ★★★ semua kru diselamatkan tetapi kapal hilang; ★★★★ kapal selamat; ★★★★★ perfect voyage. Semantik detail tetap di-audit; ABORTED administratif N/A diputuskan di L2-Q08. | **LOCKED** |
| SYS-01-L1-Q08 | **Shared Core + Mission Variants** | Core loop dipakai lintas variasi misi; vertical slice dibatasi **Harbor Delivery** saja. | **LOCKED** |
| SYS-01-L1-Q09 | **Selected Difficulty + Crew Scaling** | Pilih difficulty sebelum misi; mekanik skala berdasarkan 1–4 pemain; VS hanya **Normal**. | **LOCKED** |
| SYS-01-L1-Q10 | **Boarding Countdown + Crew Readiness** | Masuk/boarding dan kesiapan kru menentukan awal sesi; countdown membantu memberi waktu crew terbentuk. | **LOCKED** |
| SYS-01-L1-Q11 | **Controlled Late Join** | Pemain yang masuk terlambat ditangani dengan aturan; VS boleh menonaktifkan late join untuk mengurangi risiko awal. | **LOCKED** |
| SYS-01-L1-Q12 | **Independent Voyages + Persistent Career** | Status kerusakan dan kapal reset antar-ronde; perkembangan karier pemain dapat persisten, tanpa advantage pay-to-win. | **LOCKED** |
| SYS-01-L1-Q13 | **Persistent Crew + Optional Rematch** | Kru dapat tetap bersama antarmisi; rematch bersifat pilihan, bukan kewajiban. | **LOCKED** |
| SYS-01-L1-Q14 | **Optional Spectate + Early Exit** | Pemain boleh menonton atau keluar lebih awal; tidak boleh merusak konsistensi hasil kru. | **LOCKED** |
| SYS-01-L1-Q15 | **Solo-Friendly Automation + Crew Scaling** | Solo dapat dimainkan dengan bantuan otomasi terbatas (contoh pompa); otomasi bukan pengganti semua tugas pemain. | **LOCKED** |
| SYS-01-L1-Q16 | **Dynamic Tension & Recovery** | Tekanan naik turun; ada kesempatan pulih, bukan rentetan bencana tak terbendung. | **LOCKED** |
| SYS-01-L1-Q17 | **Flexible Roles + Optional Crew Assignments** | Tidak ada class lock; pembagian tugas/role adalah alat koordinasi opsional. | **LOCKED** |
| SYS-01-L1-Q18 | **Layered Ship Awareness** | Informasi berjenjang: alert global → area terdampak → inspeksi detail; tidak mengharuskan semua pemain membaca panel rumit. | **LOCKED** |
| SYS-01-L1-Q19 | **Progressive Consequences + Recovery** | Kerusakan memiliki dampak bertahap dan teramati, dengan peluang tindakan korektif sebelum PONR. | **LOCKED** |
| SYS-01-L1-Q20 | **Contextual Guidance + Player Autonomy** | Petunjuk kontekstual membantu tanpa mengambil alih keputusan pemain secara berlebihan. | **LOCKED** |
| SYS-01-L1-Q21 | **Arcade Accessibility + Systemic Depth** | Mudah dipelajari dan dapat diakses pemula/mobile, tetapi memiliki interaksi antarsistem yang mendalam. | **LOCKED** |
| SYS-01-L1-Q22 | **Controlled Chaos + Heroic Recovery** | Pilar pengalaman: “Easy to Learn. Chaotic to Survive. Satisfying to Master.” Chaos terkontrol dan pemulihan heroik. | **LOCKED** |

## 3. DECISION REGISTER — SYS-01 LEVEL 2 (Q01–Q22 APPROVED)

Catatan khusus Q10: pilihan awal mengenai perjalanan simulasi telah diklarifikasi oleh Owner. **Interpretasi final yang disetujui adalah kapal benar-benar bergerak (Hybrid Physical Sailing)**; interpretasi kapal statis/ilusi perjalanan **superseded**.

| ID | Pilihan / keputusan | Aturan disetujui | Batasan / pending | Status |
|---|---|---|---|---|
| SYS-01-L2-Q01 | **State-Driven Transitions + Safety Guards** (C) | Phase berubah atas keadaan terverifikasi server, bukan timer otomatis; PONR membuka cabang Evacuation; guard melarang transisi tidak sah. | Server-authoritative; sinkronisasi event simultan belum diaudit. | **APPROVED** |
| SYS-01-L2-Q02 | **Quick Operational Preparation** (C) | Preparation singkat dan interaktif setelah boarding; inspeksi/tugas persiapan opsional, bukan checklist wajib. | Jangan menyamakan Boarding Countdown dengan Preparation. | **APPROVED** |
| SYS-01-L2-Q03 | **Crew-Initiated Departure + Safety Countdown** (C) | Siapa pun crew boleh meminta berangkat; bukan keberangkatan instan dan tidak membutuhkan voting kedua; server mengesahkan readiness. | Kewenangan kemudi dan afk crew ditangani pada sistem lain. | **APPROVED** |
| SYS-01-L2-Q04 | **Short Preparation + Early Departure** (C) | Durasi awal Preparation kira-kira 15–20 dtk; batas sekitar 25 dtk lalu countdown 5 dtk otomatis; kru dapat memicu countdown 5 dtk lebih awal; timer sesudah loading ready; gagal teknis tidak memaksa keberangkatan. | **Angka adalah baseline playtest awal**, belum tuning final. | **APPROVED** |
| SYS-01-L2-Q05 | **Assisted Active Departure + Short Cinematic Intro** (C + MODIFICATION) | Cinematic intro kapal mulai berlayar secara singkat, tersinkron untuk kru, lalu kendali steering aktif bagi pemain. | Usulan 3–5 dtk **BELUM disetujui sebagai angka final**; detail ke SYS-14. | **APPROVED** |
| SYS-01-L2-Q06 | **Exit Zone + Progress Validation + Anti-Stall** (C) | Departure→Voyage memerlukan keluar dari zona pelabuhan + validasi progres/arah rute, server-side; bukan sekadar countdown. | Validasi world-space dikaji lagi pada prototipe kapal bergerak (Q10). | **APPROVED** |
| SYS-01-L2-Q07 | **Progressive Anti-Stall + Controlled Recovery** (C) | Tahap peringatan→bantuan pemulihan→perlindungan terhadap stall; bedakan kesalahan navigasi, kerusakan, AFK, dan masalah teknis. | Jangan menghukum kerusakan nyata sebagai inactivity. | **APPROVED** |
| SYS-01-L2-Q08 | **Context-Aware Stall Resolution** (C) | ABORTED merupakan hasil administratif tanpa rating (N/A) bagi keadaan benar-benar inaktif/teknis; tidak boleh menghapus kekalahan valid atau jadi celah menghindari loss. | Definisi penyebab dan proteksi abuse perlu audit L3. | **APPROVED** |
| SYS-01-L2-Q09 | **Dual-Signal Detection + Context Validation** (C) | Deteksi stall memakai kombinasi progres voyage + aktivitas kru bermakna, dengan pemeriksaan kondisi kapal/teknis. | 30 dtk warning, 60 assistance, 90 evaluasi abort hanya **usulan angka playtest**, bukan final. | **APPROVED** |
| SYS-01-L2-Q10 | **Hybrid Physical Sailing** (DESIGN APPROVED (modifikasi dari pembahasan C)) | Kapal **benar-benar berpindah di world** mengikuti steering/throttle; Mesh Ocean tanpa wajib Terrain Water; simulated buoyancy/waves; stabilitas kru lebih penting daripada full realism. | **TECH VALIDATION PENDING**. JANGAN kembali ke kapal diam/virtual route tanpa CR; prototipe 1–4p wajib. | **APPROVED — TECH VALIDATION PENDING** |
| SYS-01-L2-Q11 | **Balanced Route + Dynamic Pacing** (C) | Target 6–8 menit lewat desain jarak, kecepatan normal, dan tekanan gameplay; kesalahan/kerusakan memengaruhi durasi; Disaster Director dilarang mempercepat kapal diam-diam. | 6–8 menit sasaran balancing, bukan hard timer. | **APPROVED** |
| SYS-01-L2-Q12 | **Guided Open-Water Corridor** (C) | Kapal bebas bermanuver di wilayah navigasi yang terarah; rute rekomendasi bukan rail; rute aman vs cepat; penyimpangan kecil toleran, besar diberi peringatan/safeguard. | Geometri koridor/waypoint ke SYS-02 dan SYS-11. | **APPROVED** |
| SYS-01-L2-Q13 | **Destination Approach Zone + Route Validation** (C) | Final Approach aktif hanya bila kapal memasuki Approach Zone dari rute/arah/progres yang sah; server validasi; kerusakan tetap berlaku; tidak otomatis memicu bencana besar. | Toleransi zona dan arah dibahas di SYS-02. | **APPROVED** |
| SYS-01-L2-Q14 | **Assisted Arrival + Simplified Docking** (C) | Crew arahkan kapal masuk Arrival Zone dan menurunkan kecepatan; server memvalidasi; sistem membantu manuver docking akhir → Resolution. Docking bukan minigame presisi hukuman. | Docking tidak dapat membatalkan PONR atau menukar kondisi kalah dengan menang. | **APPROVED** |
| SYS-01-L2-Q15 | **Crisis-Aware Arrival Validation** (C) | Final Approach tetap berjalan saat krisis; kedatangan boleh menang dengan kerusakan yang masih dalam ambang keselamatan; kru boleh pulihkan sistem; PONR mencegah docking win. | Ambang keselamatan dibahas SYS-03/SYS-06; alternatif engine-fail ke SYS-02. | **APPROVED** |
| SYS-01-L2-Q16 | **Atomic Outcome Resolution + PONR Tie Priority** (C) | Hasil final disahkan server tepat sekali; docking yang sudah final tetap menang; bila PONR lebih dahulu, masuk Evacuation; bila validasi simultan, PONR menang. | Prioritas event atomik dan idempotensi diuji Level 3/SYS-15. | **APPROVED** |
| SYS-01-L2-Q17 | **Validated Automatic Handoff + Safety Cancellation** (C) | Assisted Docking aktif otomatis hanya setelah validasi rute, posisi, speed, safety; beri pemberitahuan; pemain tetap kendalikan final approach; PONR batalkan. | Handoff jaringan/helm dan pengembalian kendali diuji pada Q18/SYS-02. | **APPROVED** |
| SYS-01-L2-Q18 | **Adaptive Docking Recovery** (C) | Gangguan ringan pause dan resume sesudah validasi; gangguan serius/posisi tak sah cancel lalu kontrol balik dengan aman; PONR Evacuation; tidak ada free-win/teleport; cegah toggle loop. | Toleransi zone/cooldown ditentukan Level 3/SYS-02. | **APPROVED** |
| SYS-01-L2-Q19 | **Server-Authoritative Finalization + Resolution Freeze** (C) | Hasil ditetapkan dan dikunci sekali di server; sesudah final state, perbaikan/hazard/navigasi tidak dapat mengubah hasil; presentation dan post-round UI masih dapat berjalan; PONR tidak langsung final karena evakuasi belum selesai; ABORTED N/A. | Snapshot, concurrent messages, data settle QA belum dilakukan. | **APPROVED** |
| SYS-01-L2-Q20 | **Automatic Emergency Transition + Active Crew Escape** (C) | PONR langsung memindahkan phase ke Evacuation, objective kapal→kru; player bebas bergerak ke lifeboat tanpa teleport otomatis; damage kapal tetap berlanjut; repair tidak dapat membatalkan PONR. | Detail lifeboat, evakuasi timing, stabilitas interior ke SYS-08/SYS-11. | **APPROVED** |
| SYS-01-L2-Q21 | **Protected Crew Eligibility + Validated Rescue** (C) | Eligible Crew roster bukan daftar koneksi live; rescue server-validated; yang sudah rescued tetap rescued saat disconnect; exit/disconnect tidak otomatis menghapus pemain; late join/spectator tidak otomatis eligible. | Eligibility cutoff, reconnect window, AFK/quit fairness ke Q23, SYS-08/09/10. | **APPROVED** |
| SYS-01-L2-Q22 | **No Mid-Round Join for Vertical Slice** (A) | Hanya Boarding terbuka menerima crew baru; saat Preparation mulai, roster tertutup. Departure/Voyage/Final Approach/Evacuation tidak menerima pendatang baru; late arrival menunggu ronde berikutnya. Reconnect peserta yang sudah eligible diperlakukan terpisah. | Controlled Late Join Level 1 tetap kemungkinan pasca-VS; detail reconnect ke SYS-10/Q23. | **APPROVED — VS SCOPE** |

### 3.1 Invariants yang harus tetap benar

1. Seluruh outcome, fase, progres rute, rating, dan PONR diputuskan server; event ganda tidak boleh membuat dua hasil.
2. `Boarding → Preparation → Departure → Voyage → Final Approach → Resolution`, dengan `Evacuation` sebagai jalur darurat; `ABORTED` hanya administratif dengan rating N/A.
3. Satu misi VS Harbor Delivery, difficulty Normal, 1–4 player; 6–8 menit hanya sasaran rata-rata.
4. Pemain harus punya kemampuan nyata memengaruhi arah dan kecepatan kapal. Pelindung anti-stall tidak boleh memalsukan progres atau memberikan win pada kapal yang tidak lagi dapat diselamatkan.
5. Setelah PONR, kemenangan docking tidak boleh terjadi. Penentuan apakah/dalam kondisi apa evakuasi menangkap penyelamatan crew adalah topik detail berikutnya.
6. Solo tetap mungkin; tidak boleh ada tugas mandatory yang memerlukan dua pemain sekaligus tanpa alternatif yang disetujui.
7. Tidak ada sistem yang diam-diam mengubah design baseline locked; perubahan hanya melalui Owner-approved Change Request.

### 3.2 Batas keputusan yang BELUM ada

Belum ada persetujuan atas angka kemiringan kapal, panjang rute stud, speed cap, radius zona, tepatnya 3–5 detik cinematic, cooldown bencana, ambang final anti-stall, formulasi rating yang rinci, algoritme teknis arbitrasi peristiwa simultan, implementasi gerak kapal, atau daftar fitur VS lengkap. **Prioritas desain pada PONR vs docking simultan sudah APPROVED di L2-Q16**; yang belum selesai hanya detail implementasi dan pengujiannya. Jangan menganggapnya sudah final hanya karena muncul sebagai contoh.

## 4. CROSS-SYSTEM OWNERSHIP — cegah pertanyaan melebar

| System ID | Area kerja | Kepastian nama/penempatan | Yang DIMILIKI | Batas (jangan dibahas mendalam di sistem lain) |
|---|---|---|---|---|
| SYS-01 | Core Gameplay & Voyage | **CONFIRMED dari interview** | pengalaman inti, fase, transisi, outcome & integrasi | tidak mengunci teknis kemudi, physics, aset, UI |
| SYS-02 | **Ship Navigation** | **CONFIRMED pernah dirujuk** | steering, throttle, rute, checkpoint, koridor, arrival zones, navigasi | tidak memutus ekonomi/score |
| SYS-03 | Ship Damage & Flooding | **PROPOSED katalog kerja** | hull, breaches, air, ruang, damage thresholds | tidak memutus bencana spawn |
| SYS-04 | Disaster Director & Hazards | **PROPOSED** | hazard, spawn pacing, telegraph, fairness | tidak memutus detail repair |
| SYS-05 | Repairs, Tools & Interactions | **PROPOSED** | proses perbaikan, tools, mini-game, contention | tidak memutus struktur kapal |
| SYS-06 | Engine, Power & Pump Systems | **PROPOSED** | mesin, listrik, pompa, failure & recovery | tidak memutus rute |
| SYS-07 | Crew Cooperation & Roles | **PROPOSED** | pembagian kerja, solo scaling, coordination | tidak memutus matchmaking |
| SYS-08 | Evacuation & Rescue | **PROPOSED** | lifeboat, rescue, PONR branch | tidak memutus score detail |
| SYS-09 | Mission, Difficulty & Rating | **PROPOSED** | tujuan misi, difficulty, rating/star, ABORTED semantics | tidak memutus ekonomi rewards |
| SYS-10 | Lobby, Boarding & Sessions | **PROPOSED** | onboarding ke sesi, late join, spectate, rematch | tidak memutus phase contract SYS-01 |
| SYS-11 | **Ship & Environment Design** | **CONFIRMED pernah dirujuk** | layout kapal, pelabuhan, lingkungan, mesh ocean art, traversal | tidak memutus motion controller |
| SYS-12 | UI/UX, Guidance & Accessibility | **PROPOSED** | HUD, alert, tutorial, input affordances | tidak mengubah underlying gameplay |
| SYS-13 | Economy, Career & Persistence | **PROPOSED** | rewards, progression, save, monetization ethics | tidak memutus rating gameplay |
| SYS-14 | Cinematics & Presentation | **FOLLOW-UP CINEMATIC dirujuk; nama cakupan PROPOSED** | intro departure, arrival shots, game feel | tidak mengubah phase state |
| SYS-15 | Multiplayer Networking & Security | **PROPOSED** | authority, replication, latency, exploits | tidak mengubah rules gameplay |
| SYS-16 | Technical Architecture & Performance | **PROPOSED** | Roblox physics spike, deployment architecture, profiler, recovery | implementasi oleh Antigravity, bukan interview AI |
| SYS-17 | Audio, VFX & Art Direction | **PROPOSED** | alarm, VFX, readability, performance tiers | tidak menentukan severity hazard |
| SYS-18 | QA, Playtest, Roadmap & Release | **PROPOSED** | test gates, micro-phases, telemetry, launch readiness | tidak mengizinkan feature creep |

> **Penting:** selain penanda historis yang disebut CONFIRMED, seluruh judul dan nomor SYS merupakan **draft katalog**. Sebelum interview SYS-02–SYS-18, lakukan satu kali *catalog reconciliation* terhadap katalog Owner bila ada. Mengganti label katalog tidak boleh mengubah keputusan SYS-01.

## 5. ROADMAP INTERVIEW (bukan roadmap coding)

1. **SYS-01 L1: DONE / LOCKED** — jangan ulangi.
2. **SYS-01 L2: PAUSED — Q23 NEXT**; selesaikan daftar Level 2 sesuai dependensi yang diputuskan. Setiap opsi harus punya implikasi untuk 1p, 4p, damage, latency, recoverability.
3. **SYS-01 L2 Audit Gate:** cek seluruh fase, win/evac/aborted mutual exclusive, no-trap, PONR priority, anti-stall, playtime target.
4. **SYS-01 L3:** state contract + technical parameters + acceptance; angka teknis tetap hipotesis sampai diuji.
5. **SYS-01 design signoff:** Owner mengesahkan Level 2/3 setelah audit; barulah lintas sistem.
6. **SYS-02–18:** interview bertahap Level 1 → Level 2 → Level 3 → audit, satu keputusan per giliran. Perubahan pada SYS-01 locked harus lewat CR.
7. **Pre-production feasibility gate:** prototype physical sailing lebih awal karena arsitektur lain bergantung padanya. Prototipe **tidak** menyatakan seluruh game siap produksi.
8. **Vertical Slice scope & roadmap gate:** *micro-phase* 1 deliverable sempit, unit/in-Studio multiplayer evidence, rollback, owner signoff, no unauthorized build.

**Stop rule:** Jika pertanyaan masuk wilayah sistem lain, jangan kehilangan ide: buat catatan `[DEFERRED → SYS-XX]` lalu kembali ke pertanyaan saat ini. Jika keputusan baru bertentangan dengan locked baseline, jadikan `[CR REQUIRED]` bukan langsung mengganti isi.

## 6. BANK PERTANYAAN — SYS-01 LEVEL 2 (Q15–Q22 RESOLVED; Q23 NEXT)

**Q15–Q22 sudah diajukan dan disetujui (lihat Decision Register §3). Q23 adalah NEXT setelah repo bootstrap/governance gate. Q24 dst masih PROPOSED QUESTION BANK, bukan keputusan.**

| ID | Pertanyaan (satu keputusan) | Tujuan dan dependensi | Status |
|---|---|---|---|
| **SYS-01-L2-Q15** · Final Approach Crisis Handling | Ketika kebocoran, kerusakan mesin, atau kondisi Critical terjadi di dekat pelabuhan, apakah kedatangan ditunda, tetap dimungkinkan, atau dievaluasi berdasarkan status kapal? | Mencegah free win / unfair loss ketika dekat tujuan. **Ref:** SYS-01 Q06/Q14; SYS-03/SYS-06/SYS-08 | **APPROVED — see §3** |
| **SYS-01-L2-Q16** · Arrival–Emergency Conflict Priority | Jika validasi kedatangan dan trigger PONR terjadi hampir bersamaan, status mana menang? | Mutual exclusivity outcome. **Ref:** SYS-01 Q01/Q06/Q14 | **APPROVED — see §3** |
| **SYS-01-L2-Q17** · Docking Control Handoff | Kondisi minimum apa yang mengalihkan helm dari player ke Assisted Docking, dan kapan dapat dibatalkan? | Menjaga kontrol terasa adil. **Ref:** SYS-02; SYS-14 | **APPROVED — see §3** |
| **SYS-01-L2-Q18** · Docking Recovery | Apa perilaku ketika kapal terdorong keluar Arrival Zone, kehilangan mesin, atau interaksi docking tersendat? | No soft-lock. **Ref:** SYS-02; SYS-06 | **APPROVED — see §3** |
| **SYS-01-L2-Q19** · Resolution Lock | Kapan phase Resolution terkunci dan semua aksi gameplay dihentikan? | Mencegah repair/hazard mengubah hasil setelah selesai. **Ref:** SYS-15 | **APPROVED — see §3** |
| **SYS-01-L2-Q20** · Evacuation Branch Timing | Bagaimana transisi ke evakuasi ditampilkan dan tindakan apa yang masih dapat dilakukan kru? | Jangan memberi harapan palsu setelah PONR. **Ref:** SYS-08 | **APPROVED — see §3** |
| **SYS-01-L2-Q21** · Star Rating vs Rescue Edge Cases | Bagaimana hasil diselesaikan saat hanya sebagian kru evakuasi, ada disconnect, late join, spectate, atau reset karakter? | Fairness star logic. **Ref:** SYS-08; SYS-09 | **APPROVED — see §3** |
| **SYS-01-L2-Q22** · Late Join Timing in VS | Kapan late join diperbolehkan/ditolak dalam setiap phase dan bagaimana UI menjelaskannya? | Jangan ubah crew count secara tak adil. **Ref:** SYS-10 | **APPROVED — see §3** |
| **SYS-01-L2-Q23** · Early Exit and AFK | Bagaimana karakter keluar, AFK, atau crash dihitung untuk anti-stall, rating, dan crew recovery? | Anti-exploit dan keadilan. **Ref:** SYS-07; SYS-10 | **NEXT — PAUSED / NOT ASKED** |
| **SYS-01-L2-Q24** · Boarding to Preparation Guard | Apa syarat transisi boarding→preparation jika semua belum loaded atau sebagian keluar saat countdown? | Hindari campur boarding dengan preparation. **Ref:** SYS-10 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q25** · Departure Authority Edge Cases | Bagaimana permintaan depart serentak, pencetus keluar, dan request saat gagal teknis diperlakukan? | Single server action. **Ref:** SYS-10; SYS-15 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q26** · Voyage Objective Completion | Apa keadaan minimum yang membuat objective inti dianggap selesai selain keberhasilan navigasi fisik? | Outcome clarity. **Ref:** SYS-09 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q27** · Phase Regression and Recovery | Apakah state dapat kembali ke fase sebelumnya saat kapal mundur atau keluar zona, atau tetap maju? | No oscillation. **Ref:** SYS-02; SYS-15 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q28** · Anti-Stall and Damage Priority | Kapan stall timer ditahan bila mesin rusak, pompa perlu diperbaiki, atau kru berusaha pulih? | Jangan hukum aktivitas sah. **Ref:** SYS-06; SYS-07 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q29** · Crew Activity Definition | Apa yang termasuk meaningful activity agar tidak mudah dieksploitasi dengan spam? | Fair dual-signal stall check. **Ref:** SYS-15 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q30** · Assist Limits | Apa bentuk bantuan anti-stall yang sah tanpa mengubah keputusan steering atau menghapus kerusakan? | Tidak melakukan hidden rubber-banding. **Ref:** SYS-02; SYS-06 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q31** · Difficulty & Crew Count Transition | Jika 4 kru menjadi 1 di tengah ronde, bagaimana tekanan krisis diubah tanpa memanipulasi loss? | Solo viability. **Ref:** SYS-07; SYS-09 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q32** · Director State Limits | Kapan Disaster Director wajib menahan event baru, khususnya Final Approach/PONR/recovery? | Controlled chaos. **Ref:** SYS-04 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q33** · Crew Recovery & Rematch | Bagaimana crew diarahkan ke hasil dan rematch tanpa memisahkan party saat salah satu keluar? | Retention without coercion. **Ref:** SYS-10 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q34** · Narrative Clarity | Apa satu informasi tujuan/fase/ancaman yang harus selalu terlihat saat kondisi paling ramai? | Pahami situasi tanpa voice. **Ref:** SYS-12 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q35** · Vertical Slice Phase Coverage | Phase mana wajib dapat dimainkan dan diuji dalam VS, serta outcome mana wajib terbukti? | Narrow but complete loop. **Ref:** SYS-18 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q36** · Server Failure Outcome | Jika server crash, disconnect masal, atau data gagal, bagaimana sesi berhenti tanpa rating yang salah? | Administrative abort vs actual loss. **Ref:** SYS-15; SYS-18 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q37** · MVP Postponements | Fitur apa yang boleh ditunda tanpa mematahkan baseline promise dan co-op loop? | Anti scope creep. **Ref:** SYS-18 | PROPOSED — NOT ASKED |
| **SYS-01-L2-Q38** · L2 Sign-off Readiness | Apakah setiap fase punya entry/exit, exception, recovery, dan owner yang jelas untuk memasuki Level 3? | Audit gate. **Ref:** SYS-01 L2 Audit | PROPOSED — NOT ASKED |

## 7. BANK PERTANYAAN — SYS-01 LEVEL 3 (PROPOSED)

**Bukan keputusan.** Ini pertanyaan kontrak teknis dan acceptance, bukan instruksi bagi asisten untuk menulis kode. Angka tuning tetap provisional sampai playtest.

- [ ] **SYS-01-L3-Q01 — Canonical Phase State Machine:** Apa daftar state enum resmi, dan event mana diizinkan untuk tiap transisi?
- [ ] **SYS-01-L3-Q02 — Atomic End-State Arbitration:** Bagaimana hasil win/loss/evac/aborted diselesaikan sekali saat event bersamaan?
- [ ] **SYS-01-L3-Q03 — Single Source of Truth:** State apa disimpan server, dan state apa hanya visual client?
- [ ] **SYS-01-L3-Q04 — Boarding Ready Semantics:** Bagaimana loaded, ready, leave, reconnect, dan countdown diwakili dalam server state?
- [ ] **SYS-01-L3-Q05 — Preparation Timing Contract:** Bagaimana cap 25 detik dan early departure 5 detik diimplementasikan tanpa race?
- [ ] **SYS-01-L3-Q06 — Departure Cinematic Sequencing:** Bagaimana kontrol sementara dikunci selama intro tanpa membuat pemain terjebak?
- [ ] **SYS-01-L3-Q07 — Port Exit Predicate:** Bagaimana mendefinisikan keluar pelabuhan dengan transform world-space dan progress yang valid?
- [ ] **SYS-01-L3-Q08 — Progress Data Model:** Bagaimana merepresentasikan jarak, checkpoint valid, arah, penyimpangan, dan timestamp?
- [ ] **SYS-01-L3-Q09 — Dual-Signal Stall Detector:** Apa rumus progress+meaningful activity dan jeda sampling yang tidak salah mengklasifikasikan damage?
- [ ] **SYS-01-L3-Q10 — Abort Reason Codes:** Bagaimana klasifikasi administrative abort vs valid defeat dan event audit evidence?
- [ ] **SYS-01-L3-Q11 — Point-of-No-Return Contract:** State dan event apa menetapkan PONR secara irreversibel?
- [ ] **SYS-01-L3-Q12 — Evacuation Snapshot:** State apa dibekukan saat evakuasi dimulai dan apa yang tetap live?
- [ ] **SYS-01-L3-Q13 — Approach Zone Geometry:** Bentuk dan toleransi volume, arah, serta route validation seperti apa di server?
- [ ] **SYS-01-L3-Q14 — Assisted Docking Authority:** Siapa menggerakkan kapal saat docking, apa batas kecepatan, dan bagaimana rollback?
- [ ] **SYS-01-L3-Q15 — Docking Interruption:** Bagaimana menangani engine loss/ship critical/out of zone pada setiap docking substate?
- [ ] **SYS-01-L3-Q16 — Round Snapshot on Late Join:** Apa state minimum yang direplikasi ke joiner/spectator/returner?
- [ ] **SYS-01-L3-Q17 — Player Roster for Rating:** Bagaimana menghitung crew eligible, disconnect, spectator, dan late join dalam settlement?
- [ ] **SYS-01-L3-Q18 — Rating Calculation Proof:** Apa tabel input→star outcome termasuk ABORTED N/A dan collision outcomes?
- [ ] **SYS-01-L3-Q19 — Director Event Guard:** Bagaimana fungsi menolak hazard ketika phase/stress memerlukan recovery?
- [ ] **SYS-01-L3-Q20 — Solo Assist Contract:** Apa komponen yang boleh auto dan apa yang selalu perlu pemain?
- [ ] **SYS-01-L3-Q21 — Phase UI Event Contract:** Event apa memberi HUD perubahan fase dan invalidation?
- [ ] **SYS-01-L3-Q22 — No-Soft-Lock Watchdogs:** Bagaimana deteksi ketidakmungkinan progres yang bukan kehilangan karena skill?
- [ ] **SYS-01-L3-Q23 — Playtest Tuning Data:** Apa telemetry untuk durasi actual, stall cause, route variance, failures?
- [ ] **SYS-01-L3-Q24 — Deterministic QA Fixtures:** Bagaimana QA mereplikasi edge cases phase, server shutdown, 1p/4p dan latency?

### SYS-01 AUDIT / OWNER SIGN-OFF CHECKLIST

- [ ] L1 22 keputusan tetap konsisten; tidak ada implicit CR.
- [ ] Boarding, Preparation, Departure, Voyage, Final Approach, Evacuation, Resolution memiliki entry/exit/guard.
- [ ] PONR tidak bisa dipulihkan secara tidak sah oleh docking/assistance; Emergency dan Arrival simultan punya prioritas deterministik.
- [ ] Mutually exclusive outcome: ship saved, ship lost with rescue, ship lost without rescue, aborted N/A. Rating lima bintang memiliki test case.
- [ ] Kemenangan tidak disebabkan timer/kedekatan saja; hanya validasi server.
- [ ] Anti-stall tidak salah menghukum kerusakan/AFK/masalah teknis; tidak ada infinite-stall yang mudah dieksploitasi.
- [ ] Durasi 6–8 menit adalah target balancing; mode Normal 1, 2, 4 pemain dan solo viable diukur.
- [ ] Crew join/leave/reconnect/spectate/late join tidak menimbulkan outcome ganda.
- [ ] Navigasi kapal fisik benar-benar feasible pada perangkat target; evidence spike ada sebelum implementasi massal.
- [ ] Satu round Harbor Delivery bisa mencapai hasil menang atau kalah/evac secara jujur; kasus fatal tanpa recovery jelas.
- [ ] Boundary SYS-02–18 jelas; pertanyaan lintas sistem diparkir, tidak diputuskan tanpa interview.
- [ ] Owner memberikan *explicit sign-off*, bukan asumsi AI.

## 8. BANK PERTANYAAN — SYS-02 SAMPAI SYS-18

**Seluruh pertanyaan di bawah BELUM DIJAWAB dan BUKAN spesifikasi yang disetujui.** Katalog PROPOSED dibuat untuk cakupan lengkap, namun pertanyaan tumpang-tindih akan ditandai “covered by SYS-01” ketika relevan. **Jangan otomatis menjalankan semuanya;** tandai `CORE`, `CONDITIONAL`, atau `DEFER` pada saat interview.

Format ID: `SYS-XX-L1-Qnn`, `SYS-XX-L2-Qnn`, `SYS-XX-L3-Qnn`, `SYS-XX-AUD-Qnn`. Satu butir = satu keputusan; jika kalimat mengandung dua keputusan, pecah sebelum pertanyaan ditanyakan.

### SYS-02 — Ship Navigation · CONFIRMED area

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-02-L1-Q01` Apa peran skill mengemudi dibanding tugas repair selama voyage?
- [ ] `SYS-02-L1-Q02` Seberapa arcade atau realistis respons steering/throttle dalam batas Hybrid Physical Sailing?
- [ ] `SYS-02-L1-Q03` Bagaimana pemain mendapat orientasi tujuan dan risiko navigasi?
- [ ] `SYS-02-L1-Q04` Apa batas kebebasan manuver yang tetap menjaga koridor VS?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-02-L2-Q01` Bagaimana steering/throttle memengaruhi world movement kapal (bukan sekadar HUD progress)?
- [ ] `SYS-02-L2-Q02` Siapa boleh memegang helm dan bagaimana kontrol berpindah jika pemain pergi?
- [ ] `SYS-02-L2-Q03` Bagaimana pemain membedakan jalur aman dan cepat tanpa GPS terlalu dominan?
- [ ] `SYS-02-L2-Q04` Apa yang terjadi jika kapal keluar dari koridor atau berputar arah?
- [ ] `SYS-02-L2-Q05` Bagaimana rintangan/karang diperingatkan sebelum benturan?
- [ ] `SYS-02-L2-Q06` Apa yang berlaku bila kapal kehabisan tenaga/mesin mati tepat di obstacle?
- [ ] `SYS-02-L2-Q07` Bagaimana Exit Zone, Approach Zone, Arrival Zone, dan docking saling terkait?
- [ ] `SYS-02-L2-Q08` Apakah bagian navigasi solo mendapat autopilot terbatas dan kapan diambil alih?
- [ ] `SYS-02-L2-Q09` Apakah tabrakan pelabuhan memengaruhi kelulusan docking atau hanya visual?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-02-L3-Q01` Model motion kinematic/constraint apa layak setelah spike, dan siapa pemilik transform kapal?
- [ ] `SYS-02-L3-Q02` Bagaimana pengaruh latensi terhadap helm dan koreksi posisi server?
- [ ] `SYS-02-L3-Q03` Bagaimana collision & hit confirmation mencegah kerusakan duplikat?
- [ ] `SYS-02-L3-Q04` Bagaimana heading, speed, throttle, progress, checkpoint dan route validity disimpan?
- [ ] `SYS-02-L3-Q05` Bagaimana world-space route dikonversi ke path di mesh ocean?
- [ ] `SYS-02-L3-Q06` Bagaimana helm dibatasi agar tidak menyebabkan clipping/crash pada crew?
- [ ] `SYS-02-L3-Q07` Bagaimana kamera/animasi tetap stabil saat kapal turn, roll, pitch?
- [ ] `SYS-02-L3-Q08` Bagaimana safe bounds dan recovery diterapkan tanpa teleport yang mengejutkan?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-02-AUD-Q01` Apakah steering menghasilkan perpindahan world-position dan heading yang benar?
- [ ] `SYS-02-AUD-Q02` Apakah 1 dan 4 pemain dapat berjalan serta berinteraksi ketika berbelok?
- [ ] `SYS-02-AUD-Q03` Apakah route deviation tidak mengunci mission secara permanen?
- [ ] `SYS-02-AUD-Q04` Apakah steering/reconnect/lag dapat dieksploitasi untuk teleport kapal?

### SYS-03 — Ship Damage & Flooding · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-03-L1-Q01` Apa kondisi kerusakan yang paling penting dirasakan pemain?
- [ ] `SYS-03-L1-Q02` Bagaimana kapal kehilangan kondisi secara bertahap bukan langsung meledak?
- [ ] `SYS-03-L1-Q03` Berapa banyak kompartemen inti yang diperlukan untuk VS tanpa feature creep?
- [ ] `SYS-03-L1-Q04` Bagaimana kondisi hull dan flooding berhubungan dengan PONR?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-03-L2-Q01` Apa penyebab breach dan bagaimana kru menemukan lokasi bocor?
- [ ] `SYS-03-L2-Q02` Apakah air naik per ruang atau memakai satu meter kapal?
- [ ] `SYS-03-L2-Q03` Bagaimana air memengaruhi akses dan kecepatan berjalan?
- [ ] `SYS-03-L2-Q04` Apakah repair menghentikan inflow tetapi tidak otomatis menghilangkan air?
- [ ] `SYS-03-L2-Q05` Bagaimana damage bertingkat dan repair memengaruhi risiko tenggelam?
- [ ] `SYS-03-L2-Q06` Apakah pemain dapat memperbaiki kapal dari kondisi critical tetapi belum PONR?
- [ ] `SYS-03-L2-Q07` Bagaimana kerusakan terakumulasi setelah tabrakan berulang?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-03-L3-Q01` Apa model server numerik volume air per compartment?
- [ ] `SYS-03-L3-Q02` Bagaimana massa/berat banjir berinteraksi dengan controlled ship roll?
- [ ] `SYS-03-L3-Q03` Apa threshold critical/PONR dan hysteresisnya?
- [ ] `SYS-03-L3-Q04` Bagaimana collision/repair/pump events dijadikan satu atomic state?
- [ ] `SYS-03-L3-Q05` Bagaimana room detection dan replicated flooding visual disinkronkan?
- [ ] `SYS-03-L3-Q06` Bagaimana server tick menghindari beban tak proporsional?
- [ ] `SYS-03-L3-Q07` Bagaimana deterministiknya repeated-hit dan reset ronde?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-03-AUD-Q01` Bisakah pemain membaca tingkat bahaya tanpa HUD berlebihan?
- [ ] `SYS-03-AUD-Q02` Apakah repair menghasilkan konsekuensi jelas namun tidak instan menghapus banjir?
- [ ] `SYS-03-AUD-Q03` Apakah reset ronde membersihkan semua state flood?
- [ ] `SYS-03-AUD-Q04` Apakah PONR stabil tanpa oscillation?

### SYS-04 — Disaster Director & Hazards · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-04-L1-Q01` Apa jenis ancaman inti yang membuat krisis co-op menyenangkan?
- [ ] `SYS-04-L1-Q02` Bagaimana bencana menciptakan keputusan bukan hukuman acak?
- [ ] `SYS-04-L1-Q03` Apa pengalaman minimum Disaster Director pada VS?
- [ ] `SYS-04-L1-Q04` Apa batas intensitas agar recovery tetap mungkin?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-04-L2-Q01` Peristiwa apa boleh muncul pada Preparation/Departure/Voyage/Final Approach?
- [ ] `SYS-04-L2-Q02` Bagaimana peringatan muncul sebelum hazard menimbulkan damage?
- [ ] `SYS-04-L2-Q03` Berapa banyak hazard boleh aktif dalam waktu bersamaan?
- [ ] `SYS-04-L2-Q04` Kapan Director harus menahan hazard ketika kapal sudah kritis?
- [ ] `SYS-04-L2-Q05` Bagaimana frekuensi hazard diturunkan untuk solo?
- [ ] `SYS-04-L2-Q06` Apakah cuaca/gelombang memengaruhi navigasi dan repair secara berbeda?
- [ ] `SYS-04-L2-Q07` Apa risiko high-severity hazard tepat menjelang Arrival Zone?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-04-L3-Q01` Apa input Director (crew, ship stress, phase, time, success/fail history)?
- [ ] `SYS-04-L3-Q02` Bagaimana seed dan cooldown hazard disimpan per round?
- [ ] `SYS-04-L3-Q03` Bagaimana anti-spawn near player dan no-impossible-combo direpresentasikan?
- [ ] `SYS-04-L3-Q04` Bagaimana server mengonfirmasi hazard dan kerusakan?
- [ ] `SYS-04-L3-Q05` Bagaimana simulasi bencana dibatasi saat frame rate drop?
- [ ] `SYS-04-L3-Q06` Bagaimana telemetry menilai fairness vs chaos?
- [ ] `SYS-04-L3-Q07` Bagaimana fallback bila hazard aset/audio gagal?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-04-AUD-Q01` Apakah Director menahan bencana ketika recovery window diperlukan?
- [ ] `SYS-04-AUD-Q02` Apakah solo/4p punya kesulitan proporsional?
- [ ] `SYS-04-AUD-Q03` Adakah skenario kemenangan tanpa hazard mustahil?
- [ ] `SYS-04-AUD-Q04` Apakah hazard dilacak tanpa memicu kerusakan ganda?

### SYS-05 — Repairs, Tools & Interactions · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-05-L1-Q01` Apa tiga aktivitas tangan utama yang memberi rasa menjadi crew?
- [ ] `SYS-05-L1-Q02` Apakah repair sebaiknya skill-based ringan atau hold-to-fix untuk aksesibilitas?
- [ ] `SYS-05-L1-Q03` Apa trade-off alat, lokasi, dan kecepatan repair?
- [ ] `SYS-05-L1-Q04` Apa arti kontribusi crew tanpa class lock?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-05-L2-Q01` Bagaimana pemain mendapatkan, membawa, menggunakan, dan mengembalikan tool?
- [ ] `SYS-05-L2-Q02` Apakah tool dapat habis atau digunakan berulang?
- [ ] `SYS-05-L2-Q03` Apa yang terjadi bila dua pemain mencoba repair objek sama?
- [ ] `SYS-05-L2-Q04` Apa feedback saat repair gagal karena power, jarak atau bahan?
- [ ] `SYS-05-L2-Q05` Apakah repair berlanjut setelah pemain meninggalkan area?
- [ ] `SYS-05-L2-Q06` Apa alternatif solo untuk tugas yang seolah membutuhkan dua orang?
- [ ] `SYS-05-L2-Q07` Bagaimana spam interaksi dan griefing dibatasi?
- [ ] `SYS-05-L2-Q08` Apa hubungan repair breach, engine, power dan pump tanpa overload tugas?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-05-L3-Q01` Apa kontrak server remote intent dan validasi distance/state?
- [ ] `SYS-05-L3-Q02` Bagaimana progress repair disimpan server saat leave/death?
- [ ] `SYS-05-L3-Q03` Bagaimana tool ownership dan contention diputuskan?
- [ ] `SYS-05-L3-Q04` Apa timeout/debounce dan anti-duplikasi inventory?
- [ ] `SYS-05-L3-Q05` Bagaimana hold/progress/mobile input disinkronkan dengan latensi?
- [ ] `SYS-05-L3-Q06` Bagaimana task completion diukur untuk kontribusi dan anti-stall?
- [ ] `SYS-05-L3-Q07` Bagaimana objek reset setelah Resolution?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-05-AUD-Q01` Apakah pemain pemula paham tiga aksi utama dalam satu ronde?
- [ ] `SYS-05-AUD-Q02` Bisakah 1p menangani tugas tanpa soft lock?
- [ ] `SYS-05-AUD-Q03` Adakah tool duplication atau grief exploit?
- [ ] `SYS-05-AUD-Q04` Apakah task gagal memberi alasan yang jelas?

### SYS-06 — Engine, Power & Pump Systems · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-06-L1-Q01` Apa hubungan risiko kecepatan dengan panas/kerusakan mesin?
- [ ] `SYS-06-L1-Q02` Mengapa power dan pompa memberikan keputusan menarik bukan busywork?
- [ ] `SYS-06-L1-Q03` Komponen mana wajib di VS dan mana ditunda?
- [ ] `SYS-06-L1-Q04` Bagaimana sistem mendukung solo tanpa autopilot total?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-06-L2-Q01` Apa efek throttle terhadap engine stress dan speed?
- [ ] `SYS-06-L2-Q02` Bagaimana mesin overheat, breakdown, cool down, dan recovery?
- [ ] `SYS-06-L2-Q03` Apa pengaruh power outage pada pompa, lampu dan helm?
- [ ] `SYS-06-L2-Q04` Bagaimana cara menyalakan ulang pompa saat daya kembali?
- [ ] `SYS-06-L2-Q05` Bisakah pompa otomatis bekerja saat kru melakukan tugas lain?
- [ ] `SYS-06-L2-Q06` Bagaimana mesin mati di Final Approach/Departure ditangani?
- [ ] `SYS-06-L2-Q07` Apakah damage mesin dapat membuat kapal tidak dapat diselamatkan?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-06-L3-Q01` Apa representasi engine heat, fuel bila ada, electricity dan pump throughput?
- [ ] `SYS-06-L3-Q02` Bagaimana ketergantungan engine→power→pump diselesaikan tanpa circular deadlock?
- [ ] `SYS-06-L3-Q03` Apa formula inflow/outflow dan update step yang stabil?
- [ ] `SYS-06-L3-Q04` Bagaimana perubahan throttle disahkan server?
- [ ] `SYS-06-L3-Q05` Apa state backup/recovery saat pemain leave saat mengoperasikan engine?
- [ ] `SYS-06-L3-Q06` Apa event antarsistem yang mengubah kecepatan navigasi?
- [ ] `SYS-06-L3-Q07` Bagaimana angka tuning diuji untuk Normal solo dan 4p?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-06-AUD-Q01` Bisakah satu crew menjaga kapal cukup lama untuk memperbaiki engine?
- [ ] `SYS-06-AUD-Q02` Apakah perubahan throttle punya konsekuensi nyata?
- [ ] `SYS-06-AUD-Q03` Apakah pump memerlukan kondisi power yang terbaca jelas?
- [ ] `SYS-06-AUD-Q04` Apakah kegagalan power tidak membuat UI informasi inti hilang?

### SYS-07 — Crew Cooperation & Roles · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-07-L1-Q01` Bagaimana game membuat cooperation tanpa wajib voice?
- [ ] `SYS-07-L1-Q02` Apakah role assignment opsional cukup untuk memberi arah?
- [ ] `SYS-07-L1-Q03` Apa pengalaman solo yang masih fun dan tidak otomatis sepenuhnya?
- [ ] `SYS-07-L1-Q04` Bagaimana kontribusi tiap crew terlihat tanpa kompetisi toksik?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-07-L2-Q01` Bagaimana pemain memberi task ping/assignment?
- [ ] `SYS-07-L2-Q02` Dapatkah seluruh pemain mengoperasikan semua station?
- [ ] `SYS-07-L2-Q03` Siapa mengambil kemudi jika navigator keluar?
- [ ] `SYS-07-L2-Q04` Bagaimana penanganan crew AFK/teleport/leave?
- [ ] `SYS-07-L2-Q05` Bagaimana difficulty menyesuaikan 1→4→1 pemain dalam ronde?
- [ ] `SYS-07-L2-Q06` Apa anti-grief untuk helm, tool, critical switch, dan lifeboat?
- [ ] `SYS-07-L2-Q07` Apa informasi yang dibagikan otomatis tanpa komunikasi suara?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-07-L3-Q01` Bagaimana role/assignment state disimpan per round?
- [ ] `SYS-07-L3-Q02` Bagaimana ownership task transfer saat disconnect?
- [ ] `SYS-07-L3-Q03` Bagaimana scaling difficulty dihitung per active crew bukan sekadar join count?
- [ ] `SYS-07-L3-Q04` Bagaimana meaningful activity ditentukan tanpa reward spam?
- [ ] `SYS-07-L3-Q05` Bagaimana ping/claim task direplikasi efisien?
- [ ] `SYS-07-L3-Q06` Bagaimana team permissions divalidasi server?
- [ ] `SYS-07-L3-Q07` Bagaimana playtest kerja sama non-voice diukur?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-07-AUD-Q01` Bisakah crew 1,2,4 menyelesaikan core voyage secara wajar?
- [ ] `SYS-07-AUD-Q02` Adakah player yang tidak bisa berkontribusi karena role lock?
- [ ] `SYS-07-AUD-Q03` Apakah lone navigator dapat meminta bantuan tanpa voice?
- [ ] `SYS-07-AUD-Q04` Apakah seseorang bisa merusak progress rekan dengan sengaja?

### SYS-08 — Evacuation & Rescue · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-08-L1-Q01` Apa pengalaman dramatis yang diinginkan ketika kapal tidak terselamatkan?
- [ ] `SYS-08-L1-Q02` Apa pilihan pemain saat PONR: selamatkan kru vs tetap mencoba repair?
- [ ] `SYS-08-L1-Q03` Bagaimana kehilangan kapal tetap terasa berarti meski crew selamat?
- [ ] `SYS-08-L1-Q04` Bagaimana solo evacuation harus layak?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-08-L2-Q01` Apa pemicu alarm evakuasi dan kapan lifeboat tersedia?
- [ ] `SYS-08-L2-Q02` Bagaimana pemain menemukan akses lifeboat dari bagian kapal mana pun?
- [ ] `SYS-08-L2-Q03` Apakah pemain harus berinteraksi untuk naik atau otomatis?
- [ ] `SYS-08-L2-Q04` Kapan lifeboat berangkat dan siapa mengendalikan?
- [ ] `SYS-08-L2-Q05` Bagaimana karakter mati, tertinggal, disconnected, atau spectate dihitung?
- [ ] `SYS-08-L2-Q06` Apa yang terjadi jika kapal tenggelam sebelum semua kru tiba?
- [ ] `SYS-08-L2-Q07` Apa bedanya partial rescue dan all crew rescued secara gameplay?
- [ ] `SYS-08-L2-Q08` Bagaimana proses evakuasi tidak dapat dimanipulasi untuk bintang lebih tinggi?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-08-L3-Q01` Apa state machine PONR→Evacuating→Rescue Settlement?
- [ ] `SYS-08-L3-Q02` Bagaimana eligible crew roster dibekukan/ditentukan?
- [ ] `SYS-08-L3-Q03` Bagaimana satu pemain di lifeboat terdaftar tepat sekali?
- [ ] `SYS-08-L3-Q04` Bagaimana akses dan collision lifeboat bekerja di kapal bergerak?
- [ ] `SYS-08-L3-Q05` Apa server validation lokasi dan waktu interaksi?
- [ ] `SYS-08-L3-Q06` Bagaimana outcome tie dengan docking diselesaikan?
- [ ] `SYS-08-L3-Q07` Bagaimana anti-softlock ketika lifeboat tidak dapat dipanggil?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-08-AUD-Q01` Apakah evakuasi memberi peluang kedua yang jelas tanpa menggantikan kemenangan?
- [ ] `SYS-08-AUD-Q02` Apakah semua crew yang seharusnya eligible dihitung adil?
- [ ] `SYS-08-AUD-Q03` Bisakah karakter stuck melewati timer karena collision?
- [ ] `SYS-08-AUD-Q04` Apakah PONR mencegah docking-win?

### SYS-09 — Mission, Difficulty & Rating · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-09-L1-Q01` Apa tujuan primer Harbor Delivery selain tiba dalam keadaan selamat?
- [ ] `SYS-09-L1-Q02` Apa fungsi sub-objektif tanpa mengaburkan tujuan inti?
- [ ] `SYS-09-L1-Q03` Bagaimana skala difficulty memengaruhi fairness bukan random punishment?
- [ ] `SYS-09-L1-Q04` Apa yang menjadi pembeda rating empat vs lima bintang?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-09-L2-Q01` Apa syarat objective yang wajib vs bonus?
- [ ] `SYS-09-L2-Q02` Apakah misi gagal jika pengiriman terlambat tapi kapal tiba?
- [ ] `SYS-09-L2-Q03` Apa definisi perfect voyage dan kapal saved dengan damage?
- [ ] `SYS-09-L2-Q04` Bagaimana rating ditentukan bila sebagian crew gagal evakuasi?
- [ ] `SYS-09-L2-Q05` Bagaimana peserta late join, spectator dan quitter memengaruhi rating?
- [ ] `SYS-09-L2-Q06` Apakah ABORTED benar-benar N/A tanpa reward exploitable?
- [ ] `SYS-09-L2-Q07` Kapan pilihan difficulty berlaku dan apakah bisa diganti mid-run?
- [ ] `SYS-09-L2-Q08` Apa rewards yang tidak memberi pay-to-win advantage?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-09-L3-Q01` Apa tabel outcome priority dan score formula ber-ID?
- [ ] `SYS-09-L3-Q02` Apa input metadata status kapal saat Resolution?
- [ ] `SYS-09-L3-Q03` Bagaimana player roster eligible dicatat?
- [ ] `SYS-09-L3-Q04` Bagaimana result snapshot dikirim dan dibuat idempotent?
- [ ] `SYS-09-L3-Q05` Apa parameter Normal untuk 1–4 crew?
- [ ] `SYS-09-L3-Q06` Bagaimana data outcome digunakan untuk tuning (bukan memanipulasi speed)?
- [ ] `SYS-09-L3-Q07` Bagaimana QA memastikan rating star sesuai semua contoh?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-09-AUD-Q01` Adakah 5-star yang tidak dapat diperoleh karena RNG?
- [ ] `SYS-09-AUD-Q02` Apakah partial rescue selalu lebih baik daripada total failure?
- [ ] `SYS-09-AUD-Q03` Apakah total run tidak diganti menjadi aborted untuk menghindari loss?
- [ ] `SYS-09-AUD-Q04` Apakah solo punya peluang meraih semua rating yang relevan?

### SYS-10 — Lobby, Boarding & Sessions · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-10-L1-Q01` Bagaimana pemain membentuk crew 1–4 dengan ringan?
- [ ] `SYS-10-L1-Q02` Apa tujuan boarding countdown dan preparation dipisahkan?
- [ ] `SYS-10-L1-Q03` Apakah pengalaman masuk pertama terasa jelas tanpa menunggu lama?
- [ ] `SYS-10-L1-Q04` Apa prinsip late join, spectate, early exit dan rematch?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-10-L2-Q01` Bagaimana pemain memilih misi/difficulty dan menjadi ready?
- [ ] `SYS-10-L2-Q02` Kapan boarding countdown mulai, berhenti, dan diulang?
- [ ] `SYS-10-L2-Q03` Bagaimana server menghindari phase preparation sebelum asset loaded?
- [ ] `SYS-10-L2-Q04` Bagaimana joiner/quit saat countdown diperlakukan?
- [ ] `SYS-10-L2-Q05` Kapan late join dibatasi pada VS?
- [ ] `SYS-10-L2-Q06` Apa yang terjadi pada crew kosong atau semuanya keluar?
- [ ] `SYS-10-L2-Q07` Bagaimana spectator masuk dan kembali bermain?
- [ ] `SYS-10-L2-Q08` Bagaimana rematch dilakukan tanpa memaksa seluruh anggota crew?
- [ ] `SYS-10-L2-Q09` Apa aturan party jika sebagian anggota memilih kembali ke lobby?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-10-L3-Q01` Apa model session/party/round roster dan owner?
- [ ] `SYS-10-L3-Q02` Bagaimana client load readiness dikirim server dengan timeout aman?
- [ ] `SYS-10-L3-Q03` Bagaimana satu start round mencegah double triggering?
- [ ] `SYS-10-L3-Q04` Bagaimana soft disconnection dan reconnect state ditentukan?
- [ ] `SYS-10-L3-Q05` Bagaimana boarding dan preparation state direplikasi ke joiner?
- [ ] `SYS-10-L3-Q06` Bagaimana total server occupancy dipisah dari active crew count?
- [ ] `SYS-10-L3-Q07` Bagaimana safe teleport/spawn di kapal bergerak dilakukan?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-10-AUD-Q01` Apakah bisa memulai solo tanpa menunggu kru?
- [ ] `SYS-10-AUD-Q02` Apakah Q04 countdown tidak bertabrakan dengan boarding timer?
- [ ] `SYS-10-AUD-Q03` Apakah rematch tidak memaksa player yang sudah keluar?
- [ ] `SYS-10-AUD-Q04` Apakah late join tidak menimbulkan spawn di laut/di ruang banjir tanpa konteks?

### SYS-11 — Ship & Environment Design · CONFIRMED area

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-11-L1-Q01` Bagaimana siluet dan layout kapal mendukung navigasi tugas dalam 6–8 menit?
- [ ] `SYS-11-L1-Q02` Ruang mana perlu ada agar damage, engine, pump dan lifeboat terbaca?
- [ ] `SYS-11-L1-Q03` Bagaimana koridor laut Harbor Delivery terlihat luas namun terkontrol?
- [ ] `SYS-11-L1-Q04` Apa visual identity agar map memorable tanpa kompleksitas berlebihan?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-11-L2-Q01` Apa hubungan jarak antar helm, engine, pump dan breach zones?
- [ ] `SYS-11-L2-Q02` Apakah akses ruang kritis punya lebih dari satu jalur?
- [ ] `SYS-11-L2-Q03` Bagaimana rail/deck/stairs aman saat kapal pitch/roll?
- [ ] `SYS-11-L2-Q04` Bagaimana desain port A dan port B mengomunikasikan phase?
- [ ] `SYS-11-L2-Q05` Bagaimana hazard/karang memberi warning melalui bentuk lingkungan?
- [ ] `SYS-11-L2-Q06` Bagaimana batas koridor menyatu alami tanpa invisible wall mengejutkan?
- [ ] `SYS-11-L2-Q07` Apa strategi Mesh Ocean agar permukaan terlihat benar ketika kapal bergerak?
- [ ] `SYS-11-L2-Q08` Bagaimana lokasi lifeboat mudah ditemukan dari semua kompartemen?
- [ ] `SYS-11-L2-Q09` Bagaimana detail level diubah pada perangkat rendah?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-11-L3-Q01` Apa skala greybox kapal dan benchmark traversal tiap ruang?
- [ ] `SYS-11-L3-Q02` Bagaimana attachment interior ke moving-ship assembly diprototipekan?
- [ ] `SYS-11-L3-Q03` Bagaimana collision groups, seated interactions, deck contact diatur?
- [ ] `SYS-11-L3-Q04` Bagaimana invisible zone geometri tersimpan/terlihat editor?
- [ ] `SYS-11-L3-Q05` Bagaimana ocean tiling, wave illusion dan horizon ditangani?
- [ ] `SYS-11-L3-Q06` Bagaimana streaming/LOD menjaga pelabuhan visible di 1–4 players?
- [ ] `SYS-11-L3-Q07` Bagaimana test pathfinding/traversal/interaction di atas kapal bergerak dibuat?
- [ ] `SYS-11-L3-Q08` Bagaimana QA mengecek asset/material tidak memberi collision tak sengaja?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-11-AUD-Q01` Bisakah pemula menemukan area kritis tanpa panduan berlebihan?
- [ ] `SYS-11-AUD-Q02` Bisakah crew berjalan/jump/repair ketika kapal berbelok?
- [ ] `SYS-11-AUD-Q03` Adakah jalur dead-end saat flooding/critical?
- [ ] `SYS-11-AUD-Q04` Apakah environment tetap terbaca pada mobile?

### SYS-12 — UI/UX, Guidance & Accessibility · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-12-L1-Q01` Apa tiga informasi utama yang pemain butuhkan setiap saat?
- [ ] `SYS-12-L1-Q02` Bagaimana layered awareness tetap ringkas di mobile?
- [ ] `SYS-12-L1-Q03` Apa standar aksesibilitas yang wajib tersedia sejak VS?
- [ ] `SYS-12-L1-Q04` Bagaimana game memberi arah tanpa memaksa tutorial panjang?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-12-L2-Q01` Bagaimana HUD menunjukkan route, ship crisis, dan task priority?
- [ ] `SYS-12-L2-Q02` Bagaimana alert area dibanding alert global dibedakan?
- [ ] `SYS-12-L2-Q03` Bagaimana navigasi helm dan station repair tampil pada mobile/PC/gamepad?
- [ ] `SYS-12-L2-Q04` Bagaimana contextual tutorial pertama muncul dan menghilang?
- [ ] `SYS-12-L2-Q05` Bagaimana semua phase/pending departure terlihat jelas?
- [ ] `SYS-12-L2-Q06` Bagaimana status evacuation/result tidak menipu pemain?
- [ ] `SYS-12-L2-Q07` Bagaimana pemain mengurangi camera shake / motion sensitivity?
- [ ] `SYS-12-L2-Q08` Bagaimana UI menampilkan late join, spectator, rematch, abort?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-12-L3-Q01` Apa UI event contract dan snapshot server saat join?
- [ ] `SYS-12-L3-Q02` Bagaimana safe zone mobile, text scaling dan localization diatur?
- [ ] `SYS-12-L3-Q03` Bagaimana interaksi prompt yang berdekatan diprioritaskan?
- [ ] `SYS-12-L3-Q04` Bagaimana warning critical memiliki text/icon bukan warna saja?
- [ ] `SYS-12-L3-Q05` Bagaimana latency/missing state tidak menampilkan info palsu?
- [ ] `SYS-12-L3-Q06` Bagaimana telemetry task discovery dan tutorial completion diukur?
- [ ] `SYS-12-L3-Q07` Bagaimana UI perf budget dan event cleanup dicek?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-12-AUD-Q01` Bisakah novice tahu tujuan dalam ≤60 detik (target uji dari dokumen lama)?
- [ ] `SYS-12-AUD-Q02` Apakah semua warning penting terbaca tanpa suara/warna?
- [ ] `SYS-12-AUD-Q03` Bisakah semua core actions dipakai via touch?
- [ ] `SYS-12-AUD-Q04` Apakah HUD bertahan saat 2–3 event bersamaan?

### SYS-13 — Economy, Career & Persistence · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-13-L1-Q01` Apa arti progression karier crew tanpa stat gameplay pay-to-win?
- [ ] `SYS-13-L1-Q02` Reward apa membuat pemain mau mengulang tanpa grind berlebihan?
- [ ] `SYS-13-L1-Q03` Kapan progression perlu diaktifkan setelah fun gate?
- [ ] `SYS-13-L1-Q04` Apa monetization stance dan larangan power purchase?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-13-L2-Q01` Apakah reward diberikan untuk ship saved vs rescued vs fail?
- [ ] `SYS-13-L2-Q02` Bagaimana kontribusi crew dipertimbangkan tanpa mendorong farming?
- [ ] `SYS-13-L2-Q03` Apakah cosmetics/perk bersifat visual atau gameplay-affecting?
- [ ] `SYS-13-L2-Q04` Apa yang tetap disimpan antar-ronde dan apa yang reset?
- [ ] `SYS-13-L2-Q05` Bagaimana crew role XP atau reputation diukur?
- [ ] `SYS-13-L2-Q06` Bagaimana daily quest/liveops ditunda sampai core fun lolos?
- [ ] `SYS-13-L2-Q07` Bagaimana pemain diberi tahu ketika save gagal?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-13-L3-Q01` Apa data schema profile, save cadence dan migrasi versi?
- [ ] `SYS-13-L3-Q02` Bagaimana idempotent payout mencegah reward ganda?
- [ ] `SYS-13-L3-Q03` Bagaimana DataStore failure ditangani tanpa menghilangkan hasil valid?
- [ ] `SYS-13-L3-Q04` Apa anti-exploit untuk abandonment/ABORTED farming?
- [ ] `SYS-13-L3-Q05` Bagaimana safe rollback ekonomi di update produksi?
- [ ] `SYS-13-L3-Q06` Bagaimana batas budget DataStore diuji?
- [ ] `SYS-13-L3-Q07` Bagaimana telemetry progression tidak mengumpulkan data sensitif berlebihan?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-13-AUD-Q01` Apakah pay-to-win benar-benar tidak ada?
- [ ] `SYS-13-AUD-Q02` Apakah reward sesuai tingkat keberhasilan/rescue?
- [ ] `SYS-13-AUD-Q03` Apakah reconnect atau duplicate result mengubah saldo berkali-kali?
- [ ] `SYS-13-AUD-Q04` Apakah kegagalan save tidak merusak gameplay ronde?

### SYS-14 — Cinematics & Presentation · CINEMATIC FOLLOW-UP CONFIRMED; catalog name PROPOSED

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-14-L1-Q01` Apa tujuan sinematik pendek saat departure dan arrival?
- [ ] `SYS-14-L1-Q02` Bagaimana rasa “berlayar nyata” dibangun tanpa full physical realism?
- [ ] `SYS-14-L1-Q03` Apakah kamera harus prioritaskan orientasi pemain dibanding tontonan?
- [ ] `SYS-14-L1-Q04` Bagaimana presentasi mendukung sesi singkat 6–8 menit?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-14-L2-Q01` Berapa lama cinematic departure sebelum helm aktif (angka belum final)?
- [ ] `SYS-14-L2-Q02` Apakah cinematic wajib atau bisa dilewati oleh crew berpengalaman?
- [ ] `SYS-14-L2-Q03` Bagaimana seluruh crew melihat transisi sinkron saat sebagian loading terlambat?
- [ ] `SYS-14-L2-Q04` Bagaimana kamera menampilkan Arrival + Assisted Docking?
- [ ] `SYS-14-L2-Q05` Bagaimana shaking, roll dan sound dikendalikan saat badai?
- [ ] `SYS-14-L2-Q06` Apakah kamera interior berbeda dari dek saat rough seas?
- [ ] `SYS-14-L2-Q07` Bagaimana transisi ke evacuation memberi urgency tetapi tidak menghalangi kontrol?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-14-L3-Q01` Apa event timing lock/control handoff per phase?
- [ ] `SYS-14-L3-Q02` Bagaimana camera rig mengikuti kapal yang berpindah dan miring?
- [ ] `SYS-14-L3-Q03` Bagaimana sinkronisasi cinematic untuk crew 1–4?
- [ ] `SYS-14-L3-Q04` Bagaimana fallback bila camera script error/disconnect?
- [ ] `SYS-14-L3-Q05` Bagaimana option reduce motion/camera shake berpengaruh?
- [ ] `SYS-14-L3-Q06` Bagaimana VFX wave/foam tidak mengubah server physics?
- [ ] `SYS-14-L3-Q07` Bagaimana animation/transitions cleanup setelah Resolution?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-14-AUD-Q01` Apakah player segera sadar helm sudah bisa dikendalikan?
- [ ] `SYS-14-AUD-Q02` Apakah cinematic tidak mengganggu urgency bencana?
- [ ] `SYS-14-AUD-Q03` Apakah 4 pemain melihat transisi konsisten?
- [ ] `SYS-14-AUD-Q04` Apakah motion-sensitive users memiliki opsi nyaman?

### SYS-15 — Multiplayer Networking & Security · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-15-L1-Q01` Data gameplay apa harus dimiliki server untuk fairness?
- [ ] `SYS-15-L1-Q02` Batas toleransi latency seperti apa agar co-op tetap fun?
- [ ] `SYS-15-L1-Q03` Apa model penanganan leave/reconnect sepanjang voyage?
- [ ] `SYS-15-L1-Q04` Bagaimana antigrief dan remote abuse diprioritaskan untuk VS?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-15-L2-Q01` Siapa authority transform kapal dan interaksi helm?
- [ ] `SYS-15-L2-Q02` Bagaimana crew di atas moving deck tetap sinkron lintas client?
- [ ] `SYS-15-L2-Q03` Bagaimana late join menerima snapshot lengkap tanpa posisi salah?
- [ ] `SYS-15-L2-Q04` Bagaimana dua pemain mengajukan repair/tool/helm bersamaan?
- [ ] `SYS-15-L2-Q05` Bagaimana event damage/arrival/PONR simultan diurutkan?
- [ ] `SYS-15-L2-Q06` Bagaimana lag sesaat tidak menyebabkan double outcome?
- [ ] `SYS-15-L2-Q07` Apa reaksi pada network ownership exploit atau remote spam?
- [ ] `SYS-15-L2-Q08` Bagaimana server failure dikategorikan sebagai ABORTED?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-15-L3-Q01` Apa desain authoritative state & client interpolation/prediction?
- [ ] `SYS-15-L3-Q02` Bagaimana physics/network ownership dipilih dan diukur?
- [ ] `SYS-15-L3-Q03` Apa validasi server posisi/kecepatan/perintah steering?
- [ ] `SYS-15-L3-Q04` Bagaimana rate limit, debounce dan remote schema diterapkan?
- [ ] `SYS-15-L3-Q05` Apa snapshot sequence/revision untuk state replication?
- [ ] `SYS-15-L3-Q06` Bagaimana recovery setelah packet loss diterapkan?
- [ ] `SYS-15-L3-Q07` Bagaimana observability error/warnings disiapkan?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-15-AUD-Q01` Apakah exploit client tidak bisa teleport kapal atau grant stars?
- [ ] `SYS-15-AUD-Q02` Apakah deck/interior/interactions stabil pada 1–4 pemain dengan lag?
- [ ] `SYS-15-AUD-Q03` Apakah game memberi satu hasil saat dua final state bersamaan?
- [ ] `SYS-15-AUD-Q04` Apakah leave/rejoin tidak merusak crew roster?

### SYS-16 — Technical Architecture & Performance · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-16-L1-Q01` Apa target perangkat minimum dan frame rate realistis bagi VS?
- [ ] `SYS-16-L1-Q02` Bagaimana prioritas correctness versus visual physics diputuskan?
- [ ] `SYS-16-L1-Q03` Apa riset teknis paling berisiko yang wajib dibuktikan lebih awal?
- [ ] `SYS-16-L1-Q04` Bagaimana lingkungan Antigravity + Roblox Studio MCP menjaga perubahan aman?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-16-L2-Q01` Apakah proof-of-concept motion memakai kinematic, constraints, atau alternatif stabil?
- [ ] `SYS-16-L2-Q02` Apa fallback yang memerlukan CR jika moving ship gagal stabil?
- [ ] `SYS-16-L2-Q03` Bagaimana kompleksitas mesh ocean dan wave visuals dibatasi?
- [ ] `SYS-16-L2-Q04` Bagaimana karakter berjalan/jump/sit/repair pada kapal berputar?
- [ ] `SYS-16-L2-Q05` Kapan prototype harus mendukung 4 pemain sebelum feature systems lain?
- [ ] `SYS-16-L2-Q06` Bagaimana mobile perf menurunkan fidelity tanpa menghilangkan navigasi?
- [ ] `SYS-16-L2-Q07` Bagaimana crash test/rollback prototipe diproses?
- [ ] `SYS-16-L2-Q08` Bagaimana fitur dipecah jadi micro-phase satu deliverable?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-16-L3-Q01` Apa acceptance motion spike (walking, jumping, station use, turn, lag, 1p/4p)?
- [ ] `SYS-16-L3-Q02` Apa teknik measurement FPS, physics step, network, memory?
- [ ] `SYS-16-L3-Q03` Bagaimana ownership physics, anchored vs assemblies dan ship-relative transforms divalidasi?
- [ ] `SYS-16-L3-Q04` Bagaimana ukuran/massa ship assembly memengaruhi performance?
- [ ] `SYS-16-L3-Q05` Bagaimana streaming enabled memengaruhi region pelabuhan dan sea?
- [ ] `SYS-16-L3-Q06` Bagaimana server/client cleanup dan respawn tested?
- [ ] `SYS-16-L3-Q07` Apa format evidence Git+Studio MCP, rollback tag dan sign-off?
- [ ] `SYS-16-L3-Q08` Bagaimana failure mode diinvestigasi tanpa menulis ulang seluruh game?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-16-AUD-Q01` Apakah spike membuktikan physical sailing layak sebelum investasi besar?
- [ ] `SYS-16-AUD-Q02` Apakah interaksi bergerak dan 4-player collision pass?
- [ ] `SYS-16-AUD-Q03` Apakah mobile target realistis berdasar profiler, bukan asumsi?
- [ ] `SYS-16-AUD-Q04` Apakah setiap micro-phase bisa di-rollback?

### SYS-17 — Audio, VFX & Art Direction · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-17-L1-Q01` Apa identitas audio visual kapal dan laut yang mudah dibedakan?
- [ ] `SYS-17-L1-Q02` Apa hierarchy alarm dan VFX agar krisis tidak membingungkan?
- [ ] `SYS-17-L1-Q03` Apa kebutuhan estetika mobile-friendly tanpa performa tinggi?
- [ ] `SYS-17-L1-Q04` Apa standar aksesibilitas suara/visual?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-17-L2-Q01` Bagaimana gelombang memberi rasa berat kapal tanpa mengacaukan navigasi?
- [ ] `SYS-17-L2-Q02` Bagaimana efek tabrakan, breach, water, fire, engine jelas beda?
- [ ] `SYS-17-L2-Q03` Bagaimana alarm critical dibedakan dari warning biasa?
- [ ] `SYS-17-L2-Q04` Bagaimana game tetap informatif tanpa audio?
- [ ] `SYS-17-L2-Q05` Bagaimana VFX level dapat diturunkan saat low-end device?
- [ ] `SYS-17-L2-Q06` Bagaimana warna/font/icon membantu area awareness?
- [ ] `SYS-17-L2-Q07` Bagaimana transisi harbor→ocean→destination terasa tanpa asset bloat?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-17-L3-Q01` Apa daftar asset tiers P0/P1/P2 dengan pembatasan particle?
- [ ] `SYS-17-L3-Q02` Bagaimana 3D sounds diberi attenuation sesuai ruang kapal?
- [ ] `SYS-17-L3-Q03` Bagaimana sound priority/mixing dan alarm ducking dikelola?
- [ ] `SYS-17-L3-Q04` Bagaimana LOD wave/debris/foam mengukur GPU cost?
- [ ] `SYS-17-L3-Q05` Bagaimana procedural ocean visuals tetap non-physics?
- [ ] `SYS-17-L3-Q06` Bagaimana reduce flashes/camera shake diterapkan?
- [ ] `SYS-17-L3-Q07` Bagaimana QA mengecek licensed assets dan Roblox content compliance?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-17-AUD-Q01` Apakah player tahu jenis krisis dari sound/icon tanpa melihat panel?
- [ ] `SYS-17-AUD-Q02` Apakah volume alarm tidak mengaburkan instruksi?
- [ ] `SYS-17-AUD-Q03` Apakah low settings tetap menunjukkan ancaman penting?
- [ ] `SYS-17-AUD-Q04` Apakah art assets tidak menyebabkan collision berbeda?

### SYS-18 — QA, Playtest, Roadmap & Release · PROPOSED catalog

**Level 1 — pengalaman/konsep (PROPOSED)**

- [ ] `SYS-18-L1-Q01` Apa definisi vertical slice yang minimal tapi menunjukkan core fun?
- [ ] `SYS-18-L1-Q02` Apa bukti minimum untuk menyatakan game fun dan layak lanjut?
- [ ] `SYS-18-L1-Q03` Bagaimana Owner menjaga scope dan sign-off setiap micro-phase?
- [ ] `SYS-18-L1-Q04` Kapan fitur retention/monetization boleh ditambahkan?

**Level 2 — aturan gameplay (PROPOSED)**

- [ ] `SYS-18-L2-Q01` Apa acceptance VS pada 1/2/4 pemain Normal Harbor Delivery?
- [ ] `SYS-18-L2-Q02` Apa ukuran sukses first-session (orientation, first repair, arrival/evac)?
- [ ] `SYS-18-L2-Q03` Kapan skor fairness bencana dianggap cukup?
- [ ] `SYS-18-L2-Q04` Apa rencana blind playtest dengan pemain non-developer?
- [ ] `SYS-18-L2-Q05` Apa ambang severe bugs yang menahan fase?
- [ ] `SYS-18-L2-Q06` Bagaimana setiap decision ID diturunkan ke requirement/test ID?
- [ ] `SYS-18-L2-Q07` Bagaimana roadmap memisahkan feasibility, greybox, fun gate, polish, publish?
- [ ] `SYS-18-L2-Q08` Bagaimana hasil negative playtest memicu revisi, bukan menambah fitur?

**Level 3 — kontrak teknis & acceptance (PROPOSED)**

- [ ] `SYS-18-L3-Q01` Apa format gate per micro-phase: input, scope, evidence, test, rollback, owner signoff?
- [ ] `SYS-18-L3-Q02` Bagaimana playtest build, Roblox place version dan commit diarsipkan?
- [ ] `SYS-18-L3-Q03` Apa scenario automation untuk state concurrency dan ABORTED?
- [ ] `SYS-18-L3-Q04` Bagaimana perf/device/network test matrix dibuat?
- [ ] `SYS-18-L3-Q05` Bagaimana analitik session duration, quits, wins, rescues, stalls dilacak?
- [ ] `SYS-18-L3-Q06` Bagaimana publish and content compliance checklist diperiksa sebelum launch?
- [ ] `SYS-18-L3-Q07` Bagaimana bug triage dan change request dikelola?
- [ ] `SYS-18-L3-Q08` Bagaimana audit register menghindari decision drift antar agen?

**Audit & sign-off checks (PROPOSED)**

- [ ] `SYS-18-AUD-Q01` Apakah VS punya satu complete core loop yang benar-benar playable?
- [ ] `SYS-18-AUD-Q02` Apakah no-code/doc-only status disalahartikan sebagai implementasi?
- [ ] `SYS-18-AUD-Q03` Apakah feature requests baru ditahan sampai fun gate?
- [ ] `SYS-18-AUD-Q04` Apakah Owner menandatangani setiap phase tanpa asumsi?

## 9. Critical Feasibility Spike — Hybrid Physical Sailing (REQUIRED BEFORE FULL BUILD)

**Purpose:** membuktikan rancangan Q10 memenuhi pengalaman kapal benar-benar bergerak sambil membuat gameplay repair tetap dapat dipakai. **Status: UNTESTED / NOT IMPLEMENTED.** Prototipe adalah keputusan *gating*, bukan izin coding otomatis.

**Prototype minimum (Antigravity + Roblox Studio MCP, setelah Owner mengizinkan micro-phase):**

- [ ] Kapal berpindah world position dan berbelok berdasarkan steering/throttle; tidak bergantung pada Terrain Water voxel.
- [ ] Mesh Ocean visual, simulated pitch/roll/buoyancy terkontrol, tidak mengklaim real liquid simulation.
- [ ] Pemain dapat **berjalan, melompat, berbalik, naik tangga (jika masuk desain), duduk/mengemudi, dan menggunakan satu station repair** di atas dek/interior bergerak.
- [ ] Uji **1, 2, 4 pemain** pada server/client, termasuk latency/jitter dan reconnect.
- [ ] Uji kapal belok tajam, melambat/mempercepat, pitching/rolling, obstacle near-collision; tidak ada karakter terlempar tanpa sebab, melewati lantai, atau desync yang mengganggu.
- [ ] Server authority dan security validated: client tidak dapat mengubah world-position seen by all atau memalsukan Arrival.
- [ ] Ukur FPS, server step, network/physics load, memory pada perangkat kelas bawah dan PC standar; angka KPI final perlu persetujuan.
- [ ] Hasil `PASS / PASS WITH RISKS / FAIL`, rekomendasi alternatif, rollback evidence; keputusan architecture final **hanya dengan Owner**.

**Jangan mengeklaim** `PivotTo` tiap frame otomatis menjaga karakter melekat dek. Metode kinematic, constraints, anchor/assembly, dan ship-relative motion adalah **pilihan implementasi yang akan divalidasi**, bukan arsitektur terkonfirmasi. Jika gagal, opsi alternatif harus diajukan sebagai Change Request; dilarang diam-diam kembali ke kapal statis seperti dokumen development lama.

## 10. Vertical Slice (VS) — batas yang benar-benar terkonfirmasi

| Area | Terikat keputusan interview | Detail yang belum diotorisasi |
|---|---|---|
| Mission | **Harbor Delivery** satu varian (L1-Q08) | Cargo sub-objectives/jenis pengiriman |
| Party | **1–4 crew** (L1-Q09) | matchmaking/late join implementasi final |
| Difficulty | **Normal only** untuk VS (L1-Q09) | parameter numerik Normal |
| Durasi | Target **6–8 menit** (L1-Q04, L2-Q11) | panjang rute/speed cap/hard timeout |
| Fase | Preparation→Departure→Voyage→Final Approach→Resolution, emergency Evacuation (L1-Q05) | semua transition guards detail |
| Kapal/laut | Kapal benar-benar bergerak + mesh ocean, controlled physics (L2-Q10) | controller belum lolos spike |
| Navigasi | Guided corridor, Approach Zone + validasi (L2-Q12/Q13) | layout map, waypoint, radius dan checkpoint |
| Kedatangan | Assisted arrival, simplified docking (L2-Q14) | speed threshold, duration cinematic, tie cases |
| Kondisi kalah | Critical/PONR, evakuasi, unified 5-star (L1-Q06/Q07) | rating detail, disconnected crew semantics |
| Solo | Bantuan terbatas, tidak full autopilot (L1-Q15) | pump auto, tuning repair dan event rate |
| UI | Layered awareness & contextual guidance (L1-Q18/Q20) | wireframes, device acceptance |

**Keputusan scope (PENTING):** Baseline desain **bukan** kewajiban implementasi seluruh sistem dalam first technical spike. VS harus menjadi satu loop yang representatif, tetapi phase/microphase tetap dibangun sempit. Daftar deliverables, acceptance, dan exclusions per micro-phase harus disetujui secara terpisah.

**Tidak otomatis masuk VS:** open ocean tanpa batas, simulasi fluida nyata, gelombang 100% fisik, manual precision docking, lebih dari satu varian misi, difficulty lain, full role/class tree, kompleksitas career/monetization, Sea Monster AI, multiple ships, inventory panjang, economy lengkap sebelum fun gate, semua 18 sistem sekaligus.

**Change impact:** perubahan dari `main physical ship anchored` pada Master Development v1.1 ke **moving hybrid ship** adalah *architecture delta* terbesar: checkpoint, collision, walkable interior, streaming, camera dan spatial layout harus disesuaikan. Catat ADR/CR ketika menyelaraskan dokumen lama. Jangan menyebut sudah sinkron hingga bukti diff/review tersedia.

## 11. OPEN RISK REGISTER / DEPENDENCY LOG

| ID | Status | Risiko / ketidakpastian | Mitigasi/gate | Owner sistem |
|---|---|---|---|---|
| R-01 | OPEN | Ship world movement menyebabkan pemain slip, jitter, clip, atau kehilangan kendali atas station | Spike 1–4 player; walking/jumping/repair/turn; fallback only via CR | SYS-02/11/15/16 |
| R-02 | OPEN | Physics/network replication dan ownership menghasilkan lag/desync atau exploit | Server validation, multiplayer profiling, lag test | SYS-15/16 |
| R-03 | **DESIGN RESOLVED — DOC SYNC OPEN** | ADR-001 Option C disetujui Owner 2026-11-23, tetapi development v1.1 masih memuat kapal statis/ilusi voyage dan belum dipindahkan/ditandai historis dalam repository | Sinkronkan seluruh referensi lama melalui PR Owner-reviewed, preservasi sumber historis, dan verifikasi link; jangan diam-diam mengubah roadmap aktif | PM + SYS-16 |
| R-04 | OPEN | Anti-stall salah menganggap broken engine sebagai idle atau menghapus valid loss melalui ABORTED | Dual signal + context; deterministic test | SYS-01/06/09 |
| R-05 | OPEN | Solo auto pump / crew scaling membuat game terlalu mudah/sulit | Blind solo/4p playtest + quantitative tuning | SYS-07/09 |
| R-06 | OPEN | Star rating crew status tidak adil saat disconnect, quit, spectate, late join | Eligible roster and resolution rules; Q21/Q23 and SYS-08/09 follow-up | SYS-08/09/10 |
| R-07 | OPEN | PONR bersamaan dengan arrival memberi win ganda atau salah | Atomic outcome arbitration; Q15/Q16 approved; L3 test pending | SYS-01/15 |
| R-08 | OPEN | Director menumpuk hazard di Final Approach tanpa recovery | Threat budget, phase guards, stress fairness | SYS-04 |
| R-09 | OPEN | Guided corridor/Approach Zone menolak rute sah atau soft-lock | Tolerance/valid path + recovery tests | SYS-02/11 |
| R-10 | OPEN | Cinematic/departure/docking handoff mengunci input atau menambah round delay | Handoff contracts, cancel tests | SYS-01/14 |
| R-11 | OPEN | Durasi 6–8 menit tidak tercapai pada crew/damage berbeda | Harbor Delivery tuning, no hidden speed boost | SYS-02/09/18 |
| R-12 | OPEN | VS berkembang menjadi semua sistem/bencana/port/economy sebelum playable | One deliverable per micro-phase, explicit exclusions & owner gate | SYS-18 |
| R-13 | OPEN | SYS-03–18 adalah katalog kerja, bisa berbeda dengan katalog Owner | Cocokkan sekali sebelum interview sistem berikutnya; pertahankan decision IDs sumber | PM |
| R-14 | OPEN | Angka 15–20/25/5 departure atau 30/60/90 anti-stall disalahartikan final | Mark initial hypothesis; tuning evidence & sign-off | SYS-01/18 |
| R-15 | OPEN | Asset mesh ocean/performance mobile tidak memadai tanpa Roblox Terrain Water | Tiered VFX, profiler, device test | SYS-11/16/17 |

**Gate tak boleh dilewati:** R-01/R-02 memerlukan bukti pengujian nyata; R-03 sudah memiliki keputusan arah arsitektur Owner pada ADR-001 tetapi **rekonsiliasi dokumen belum selesai** sebelum sistem moving ship dibangun secara penuh. R-07/R-09 wajib terjawab sebelum sign-off SYS-01 Level 3.

## 12. Interview Governance — format pertanyaan dan pencatatan

**Peran:** Owner menyetujui/menolak desain; ChatGPT adalah PM/Director/Game Designer/Agent Prompter; Antigravity melakukan implementasi dan bukti tes setelah diotorisasi; Roblox Studio MCP sumber pembuktian runtime, bukan sumber design approval.

**Template 1 giliran:**

```text
[SYS-XX-Ln-Qnn] <nama keputusan>
Status: IN REVIEW (belum approve)
Konteks terkunci: <maksimum 2–3 decision IDs relevan>
Pertanyaan: <satu keputusan saja>
A. <opsi nyata> — pro / kontra / dampak solo-multiplayer
B. <opsi nyata> — pro / kontra / dampak solo-multiplayer
C. <opsi nyata> — pro / kontra / dampak solo-multiplayer
Rekomendasi Game Director: <pilihan + alasan + risiko>
Batas: <yang ditunda ke SYS berikutnya>
Minta pilihan Owner; jangan anggap setuju sebelum jawaban eksplisit.
```

**Setelah jawaban Owner:**

1. Catat ID, opsi, modifikasi kata demi kata bila ada, aturan, pengecualian, risiko, dan referensi dependensi.
2. Perbarui status hanya bila Owner eksplisit memilih; jika bertanya/mengkritik, tetap `IN REVIEW`.
3. Jangan mengubah L1 LOCKED atau mengisi parameter/fitur tanpa persetujuan.
4. Singkat status dan tanyakan **hanya satu** next ID.
5. Jika permintaan mengarah ke sistem lain: catat `[DEFERRED SYS-XX]`, bukan ubah arah interview.
6. Semua pertanyaan yang disiapkan dalam bank belum disetujui; tandai `SKIPPED-COVERED`, `DEFERRED`, atau `ASKED-APPROVED` ketika dipakai.

**Definisi status:**

| Label | Arti |
|---|---|
| LOCKED | baseline disetujui Owner dan perubahan butuh CR |
| APPROVED | opsi sudah dipilih; detail tak disebut belum otomatis terkunci |
| APPROVED — TECH VALIDATION PENDING | desain dipilih, kelayakan Roblox masih belum terbukti |
| IN REVIEW / NEXT | pertanyaan aktif belum dijawab |
| PROPOSED QUESTION | pertanyaan calon, belum menjadi keputusan |
| DEFERRED | topik diparkir lintas sistem atau menunggu prasyarat |
| SUPERSEDED | interpretasi/keputusan lama digantikan persetujuan baru yang ditautkan |
| CR REQUIRED | perubahan menyentuh baseline/arsitektur locked, perlu owner sign-off |
| PASS/FAIL | bukti test, **bukan** status approval desain |

**Change Request minimal:** ID keputusan terdampak, alasan bisnis/gameplay, opsi lama vs baru, dampak lintas sistem, perubahan scope/timeline, evidence yang dibutuhkan, rollback, persetujuan Owner, versi dokumen. Jangan mengubah file repo, place Roblox, atau master development hanya karena catatan ini dibuat.

## 13. Agent Resume Prompt — salin untuk percakapan baru

```text
Anda adalah Project Manager, Game Director, Game Designer, dan Agent Prompter untuk Roblox SAVE THE SHIP! / Disaster Crew. Baca seluruh dokumen `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md` ini dan gunakan sebagai sumber status interview. Jangan menulis atau mengubah kode/game Roblox. Perubahan dokumentasi GitHub hanya melalui PR review yang diotorisasi Owner. Implementasi game hanya untuk Antigravity + Roblox Studio MCP setelah izin Owner.

Baselines: SYS-01 Level 1 Q01–Q22 LOCKED; SYS-01 Level 2 Q01–Q22 APPROVED. Pilihan Q10 = kapal BENAR-BENAR bergerak (Hybrid Physical Sailing, Mesh Ocean, simulated controlled buoyancy); prototype 1–4 player masih REQUIRED. Q11 Balanced Route + Dynamic Pacing; Q12 Guided Open-Water Corridor; Q13 Destination Approach Zone + Route Validation; Q14 Assisted Arrival + Simplified Docking; Q15 Crisis-Aware Arrival; Q16 Atomic Outcome/PONR Tie Priority; Q17 Validated Automatic Handoff; Q18 Adaptive Docking Recovery; Q19 Server Finalization; Q20 Automatic Evacuation + Active Escape; Q21 Protected Eligible Crew; Q22 No Mid-Round Join untuk VS.

Interview sekarang PAUSED untuk governance/repo bootstrap. NEXT = SYS-01-L2-Q23 Early Exit and AFK. Setelah repo baseline tersimpan dan Owner memerintahkan lanjut, ajukan hanya Q23 dalam 2–3 opsi dengan pro/kontra dan rekomendasi Director. Jangan ulangi yang sudah disetujui. Jangan menganggap bank pertanyaan/susunan SYS-03–18 sudah approved. Catat keputusan per giliran ke register percakapan, hanya ubah status saat Owner menyetujui. Lindungi scope Harbor Delivery Normal 1–4 player, 6–8 min target, micro-phases dan audit gate. Ingat bahwa dokumen development v1.1 masih memakai kapal anchored dan memerlukan reconciled CR sebelum dipakai implementasi.
```

## 14. Changelog & verifikasi internal

| Versi | Perubahan |
|---|---|
| v1 rekonstruksi sementara (unggahan) | L1/L2 Q01–Q11 placeholder; SYS-02–SYS-18 salah mapping; Q15 salah arah |
| v2.0 (sebelumnya) | Pulihkan 22 L1 locked + 14 L2 approved; perbaiki Q15; confirmed vs proposed; kontradiksi legacy moving ship; bank SYS-01–18 |
| **v2.1 (dokumen ini)** | Tambahkan Q15–Q22 yang di-approve Owner; tetapkan Q23 sebagai NEXT dan interview PAUSED sampai governance/repo baseline; kemudian sinkronkan status Draft PR #1 tanpa mengklaim perubahan Roblox Studio |

**Self-check content:** L1 decisions 22/22; L2 decisions 22/22; NEXT Q23 Early Exit and AFK; 17 subsystem bank (SYS-02…18); setiap subsystem memuat L1/L2/L3/Audit; Q10 technical gate eksplisit. Dokumen **tidak** merepresentasikan persetujuan untuk pertanyaan baru, implementasi kode game, atau perubahan Roblox Studio. Dokumen ini memang merupakan perubahan **dokumentasi GitHub** dalam Draft PR #1.


### 14.1 Owner architecture addendum (2026-11-23)

**ADR-001 — Option C OWNER APPROVED.** See [GitHub Draft PR #2](https://github.com/ikhwandika/save-the-ship-dev/pull/2). This is separate from the SYS-01-L2-Q01–Q22 count: **Level 2 remains 22/22 APPROVED**, Q23 remains PAUSED. Legacy stationary / 3-lane architecture direction is superseded for *design target* only; preservation, migration and PR merges are still pending. **R-01/R-02 technical feasibility remains OPEN; R-03 document reconciliation remains OPEN.**


## 15. Repository Sync Protocol (added v2.1)

- **Current state:** Master Interview ini telah di-commit ke branch `docs/setup-repo-01-preproduction-bootstrap` dan diajukan dalam **Draft PR #1**. Belum di-merge ke `main`; tidak ada implementasi atau QA Studio.
- **Path canonical saat ini:** `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md` di branch `docs/setup-repo-01-preproduction-bootstrap` (Draft PR #1). Perubahan keputusan berikutnya wajib mengikuti PR review dan verifikasi remote; `main` tetap terpisah sampai Owner menyetujui merge.
- Setiap keputusan berikutnya: (a) catat persetujuan dalam register, (b) ubah hanya bagian terdampak, (c) tandai file v2.x, (d) bukti commit/PR GitHub setelah benar-benar terverifikasi, (e) baru lanjut ke pertanyaan berikutnya ketika Owner mengizinkan.
- Pertanyaan **SYS-01-L2-Q23 — Early Exit and AFK** ditahan; tidak ada usulan otomatis yang dianggap APPROVED.