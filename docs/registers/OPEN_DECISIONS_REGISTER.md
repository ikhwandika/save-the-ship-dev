# SAVE THE SHIP! — Open Decisions Register

**Status:** `PRE-PRODUCTION — GDI L1–L5 COMPLETE (48/48 LOCKED)`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Next Phase:** `TECHNICAL ARCHITECTURE & ADR REVALIDATION`

---

## Completed Interview Scope

| Scope | Status | Reference |
|---|---|---|
| `GDI-L1-Q01` .. `GDI-L1-Q12` | `COMPLETED (12/12 LOCKED)` | [`DESIGN_DECISION_REGISTER.md`](DESIGN_DECISION_REGISTER.md) |
| `GDI-L2-Q01` .. `GDI-L2-Q13` | `COMPLETED (13/13 LOCKED; L2-Q13 superseded by L5-Q05)` | [`DESIGN_DECISION_REGISTER.md`](DESIGN_DECISION_REGISTER.md) |
| `GDI-L3-Q01` .. `GDI-L3-Q09` | `COMPLETED (9/9 LOCKED)` | [`DESIGN_DECISION_REGISTER.md`](DESIGN_DECISION_REGISTER.md) |
| `GDI-L4-Q01` .. `GDI-L4-Q06` | `COMPLETED (6/6 LOCKED)` | [`DESIGN_DECISION_REGISTER.md`](DESIGN_DECISION_REGISTER.md) |
| `GDI-L5-Q01` .. `GDI-L5-Q08` | `COMPLETED (8/8 LOCKED)` | [`DESIGN_DECISION_REGISTER.md`](DESIGN_DECISION_REGISTER.md) |

---

## Open Pre-Development Gates

| Gate ID | Topik | Status | Blocking / Dependencies |
|---|---|---|---|
| `GATE-ADR-001` | Revalidasi & pembaruan `ADR-001` terhadap `GDI-L2-Q01`, `L3-Q03`, dan `L4-Q04` | `OPEN — NEXT` | Memastikan kontrak gerak kapal & ragdoll siap diimplementasi (beserta rencana fallback) |
| `GATE-ADR-002` | Penyusunan `ADR-002` (Multi-Place Architecture: Lobby Place ↔ Gameplay Place) | `OPEN — NEXT` | Menetapkan kontrak `TeleportService`, `ReserveServer`, & validasi `TeleportData` (`L5-Q03`) |
| `GATE-TECH-ARCH` | Dokumen Technical Architecture, Module Contracts & Performance Budget | `OPEN — BLOCKED BY ADRs` | Kontrak antar-modul (`L3-Q09`) & definisi Low-Settings mobile (`L3-Q06`) |
| `GATE-VS-ROADMAP` | Penyusunan Micro-Phase Roadmap untuk Full 5-Crisis Vertical Slice | `OPEN — BLOCKED BY TECH ARCH` | Urutan micro-phase sesuai 12-rule protocol |
| `GATE-DEV-AUTH` | Otorisasi Eksekusi Development & Roblox Studio MCP oleh Owner | `NOT AUTHORIZED` | Wajib persetujuan eksplisit Owner per micro-phase |
