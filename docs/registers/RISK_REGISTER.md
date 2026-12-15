# SAVE THE SHIP! — Risk Register

**Status:** `ACTIVE — POST-GDI PRE-PRODUCTION`  
**Rule:** Pisahkan risiko teknis dari preferensi desain. Risiko berstatus `ACCEPTED BY OWNER` tetap wajib dimitigasi saat implementasi.

---

## 1. Governance & Scope Risks

| Risk ID | Kategori | Deskripsi Risiko | Dampak | Mitigasi | Status |
|---|---|---|---|---|---|
| `RSK-01` | Governance | Asumsi pra-reset (`SYS-01`) terbawa ke dokumen baru | Tinggi | Arsip `docs/archive/pre-design-reset/` + 48 keputusan baru terkunci di `DESIGN_DECISION_REGISTER.md` | `MITIGATED — CLOSED` |
| `RSK-02` | Architecture | `ADR-001` lama dipakai tanpa penyelarasan dengan `L3-Q03` & `L4-Q04` | Tinggi | Revalidasi `ADR-001` & susun `ADR-002` sebelum otorisasi kode | `OPEN — NEXT GATE` |
| `RSK-03` | Scope | 5 sistem krisis + mini-game + final art sekaligus di VS memperpanjang jadwal & kompleksitas QA | Tinggi | Tetap menunda toko/DataStore/multi-rute pasca-VS (`L4-Q02`) & gunakan arsitektur modular (`L3-Q09`) | `OPEN — MONITOR` |
| `RSK-04` | Authority | Implementasi/Studio dimulai sebelum dokumen arsitektur & micro-phase disetujui | Tinggi | `GAME IMPLEMENTATION: NOT AUTHORIZED` dikunci hingga Owner memberi GO micro-phase | `MITIGATED — MONITOR` |

---

## 2. Technical, Gameplay & LiveOps Risks

| Risk ID | Kategori | Deskripsi Risiko | Dampak | Mitigasi / Rencana Validasi | Status |
|---|---|---|---|---|---|
| `RSK-05` | Tech / Physics | **Moving Ship + Full Uncapped Ragdoll (1–6p) + Full Final Art tanpa Spike terpisah** (`L2-Q01`, `L3-Q03`, `L4-Q03`, `L4-Q04`) berisiko tinggi memicu *clipping* menembus dek/dinding, gangguan mini-game mobile, dan *rework* aset | **CRITICAL** | **Owner-Accepted Risk (`L4-Q04`).** Wajib menerapkan *anti-clipping bounds*, pemulihan ragdoll cepat, dan menjaga jalur *fallback* ke dek stabil bila kendala fatal muncul saat build VS. | `OPEN — CRITICAL (OWNER ACCEPTED)` |
| `RSK-06` | Tech / Mobile | **PC-First Visuals + Aggressive Low-Settings Downgrade** (`L3-Q06`) berisiko crash RAM di HP kelas bawah atau hilangnya visibilitas bahaya (bocor/api/listrik) | Tinggi | Mode Low wajib mempertahankan *3D Hazard Icons*, indikator air/api sederhana, dan diuji di perangkat mobile nyata saat QA internal. | `OPEN — MONITOR` |
| `RSK-07` | Design / Solo | Kapal ukuran 1–6p dengan 5 krisis tetap berisiko terlalu berat atau terlalu mudah saat dimainkan Solo (`L1-Q07`) | Tinggi | Tuning *Dynamic Crew Scaling* (`L2-Q11`) & batas bantuan otomasi saat playtest VS 1p vs 6p. | `OPEN — GATED BY VS` |
| `RSK-08` | Design / QA | **Developer-Only Internal Playtest** (`L4-Q05`) berisiko bias pengembang sehingga kebingungan pemain baru terhadap 5 krisis + mini-game + ronde 10–15 menit tidak terdeteksi | Tinggi | Gunakan checklist *Zero-Text-Wall* (`L5-Q02`), pantau *Onboarding Funnel* via `AnalyticsService` (`L5-Q08`) segera setelah uji publik awal. | `OPEN — MONITOR` |
| `RSK-09` | Security / Co-op | Griefing kru (menimbun alat, sabotase kemudi, AFK) atau remote exploit merusak sesi 10–15 menit | Tinggi | *Strict Server Authority* (`L3-Q02`), alat respawn ke rak, kemudi koridor, auto-AFK scaling (`L3-Q07`). | `OPEN — GATED BY TECH` |
| `RSK-10` | Security / Multi-Place | Pemisahan Lobby Place & Gameplay Place (`L5-Q03`) membuka risiko spoofing `TeleportData`, party terpisah, atau gagal teleport | Tinggi | Jangan pernah percaya `TeleportData` dari klien untuk reward/izin; verifikasi state party/server di `ADR-002`. | `OPEN — GATED BY ADR-002` |
| `RSK-11` | Economy / Compliance | **Co-op Balanced P2W + Maximized Monetization Suite** (`L5-Q05`) berisiko persepsi P2W, griefing *Chaos Trigger*, duplikasi transaksi, atau pelanggaran aturan paid-random Roblox | Tinggi | `MonetizationEnabled = false` selama VS; zero paid lootbox; cooldown anti-grief pada Chaos Triggers; wajib DataStore idempotency & Receipt QA PASS sebelum aktivasi rilis. | `OPEN — DEFERRED POST-VS` |
