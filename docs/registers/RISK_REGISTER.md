# SAVE THE SHIP! — Risk Register

**Status:** `ACTIVE — POST-RESET PRE-PRODUCTION`  
**Rule:** Pisahkan risiko teknis (hipotesis yang butuh bukti/spike) dari preferensi desain.

---

## 1. Governance & Design-Reset Risks

| Risk ID | Kategori | Deskripsi Risiko | Dampak | Mitigasi | Status |
|---|---|---|---|---|---|
| `RSK-01` | Governance | Asumsi desain lama (`Harbor Delivery`, `6–8 min`, `1–4p`, `5-star`, `Hybrid Physical Sailing`) terbawa ke interview baru | Tinggi | Arsipkan dokumen lama di `docs/archive/pre-design-reset/` + lakukan `GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md` sebelum mulai | `MITIGATED — MONITOR` |
| `RSK-02` | Architecture | `ADR-001` disalahartikan sebagai arsitektur aktif atau memicu spike prematur | Tinggi | Status `REQUIRES REVALIDATION` pada `ADR-001` & `ADR_REGISTER.md`; tidak ada spike tanpa otorisasi Owner | `MITIGATED — MONITOR` |
| `RSK-03` | Scope | Semua 11 sistem kandidat di `INITIAL_GAME_CONCEPT_v0.1.md` dipaksakan masuk ke Vertical Slice sekaligus | Tinggi | Interview memaksa seleksi sistem inti (`GDI-L2-Q04`) dan pemisahan fitur wajib vs ditunda (`GDI-L4-Q02`) | `OPEN — GATED BY GDI` |
| `RSK-04` | Authority | Implementasi gameplay/Studio dimulai sebelum desain & acceptance disetujui | Tinggi | `GAME IMPLEMENTATION: NOT AUTHORIZED` dikunci di `README_START_HERE.md`, `AGENTS.md`, `AI_GOVERNANCE.md` | `MITIGATED — MONITOR` |

---

## 2. Core Product & Technical Feasibility Risks (To Validate in GDI-L3/L4)

| Risk ID | Kategori | Deskripsi Risiko | Dampak | Rencana Validasi | Status |
|---|---|---|---|---|---|
| `RSK-05` | Tech / Physics | Jika desain memilih kapal bergerak di world space, karakter bisa slip, jitter, atau clip di Roblox multiplayer | Kritis | Dievaluasi di `GDI-L2-Q01` & `GDI-L3-Q03`; jika dipilih, wajib technical spike 1–4 klien sebelum produksi | `OPEN — RESEARCH/SPIKE` |
| `RSK-06` | Tech / Mobile | Efek laut, partikel bencana, dan interior kapal melampaui batas performa/memori perangkat mobile low-end | Tinggi | Dievaluasi di `GDI-L3-Q05` & `GDI-L3-Q06`; wajib real-device profiling pada fase pengujian | `OPEN — RESEARCH/SPIKE` |
| `RSK-07` | Design / Solo | Game co-op yang mengandalkan multi-tugas berpotensi tidak menyenangkan atau mustahil dimainkan solo | Tinggi | Dievaluasi secara eksplisit di `GDI-L1-Q07` dan `GDI-L2-Q11` | `OPEN — GATED BY GDI` |
| `RSK-08` | Design / Clarity | Kekacauan banyak insiden membuat pemain baru atau pemain tanpa voice chat bingung harus berbuat apa | Tinggi | Dievaluasi di `GDI-L1-Q12`, `GDI-L2-Q07`, dan blind playtest gate (`GDI-L4-Q05`) | `OPEN — GATED BY GDI` |
| `RSK-09` | Security / Co-op | Griefing kru, AFK, disconnect, atau remote exploit merusak sesi co-op dan progres | Tinggi | Dievaluasi di `GDI-L3-Q04` dan `GDI-L3-Q07` | `OPEN — GATED BY GDI` |
