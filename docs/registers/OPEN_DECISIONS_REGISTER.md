# SAVE THE SHIP! — Open Decisions Register

**Status:** `PRE-PRODUCTION — INTERVIEW RESET`  
**Next Exact Question:** `GDI-L1-Q01`

---

## Open Decision Queue

| Scope / ID | Topik | Status | Blocking / Dependencies |
|---|---|---|---|
| `GDI-L1-Q01` .. `GDI-L1-Q12` | Level 1 — Game Identity & Core Experience (12 pertanyaan) | `OPEN — NEXT: GDI-L1-Q01` | Mengunci identitas, target audiens, win/loss, loop, ukuran kru, durasi |
| `GDI-L2-Q01` .. `GDI-L2-Q13` | Level 2 — Core Gameplay Architecture (13 pertanyaan) | `OPEN — BLOCKED BY L1` | Menentukan kontrol kapal, sistem krisis terpilih, repair, bencana, evakuasi, progression |
| `ADR-001` Revalidation | Revalidasi arsitektur gerak kapal & laut (`Hybrid Physical Sailing + Dynamic Visual Ocean`) | `REQUIRES REVALIDATION` | Menunggu hasil `GDI-L2-Q01` & `GDI-L3-Q03` |
| `GDI-L3-Q01` .. `GDI-L3-Q09` | Level 3 — System Design & Technical Feasibility (9 pertanyaan) | `OPEN — BLOCKED BY L2` | Menentukan batas server authority, kelayakan fisika/mobile, performa, keamanan |
| `GDI-L4-Q01` .. `GDI-L4-Q06` | Level 4 — Vertical Slice Definition (6 pertanyaan) | `OPEN — BLOCKED BY L3` | Menentukan fitur wajib VS, technical spike, acceptance criteria, GO/NO-GO gate |
