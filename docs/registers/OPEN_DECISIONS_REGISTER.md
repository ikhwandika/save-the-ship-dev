# SAVE THE SHIP! — Open Decisions Register

**Status:** `TRACK 1 COMPLETE (VS-01..VS-10 STEPS 0–6) — CLOUD QA GATE`  
**GAME IMPLEMENTATION:** `AUTHORIZED (TRACK 1 COMPLETE / TRACK 2 SOFT LAUNCH v1.0)`  
**Active Blueprint:** [`docs/roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md`](../roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md)

---

## Completed Gates

| Scope / Gate ID | Status | Reference |
|---|---|---|
| `GDI-L1-Q01` .. `GDI-L5-Q08` | `COMPLETED (48/48 LOCKED)` | [`DESIGN_DECISION_REGISTER.md`](DESIGN_DECISION_REGISTER.md) |
| `GATE-ADR-001` & `GATE-ADR-002` | `APPROVED & IMPLEMENTED` | [`ADR_REGISTER.md`](ADR_REGISTER.md) |
| `GATE-TECH-ARCH` & `GATE-VS-ROADMAP` | `APPROVED & IMPLEMENTED` | [`TECHNICAL_ARCHITECTURE.md`](../architecture/TECHNICAL_ARCHITECTURE.md) |
| `GATE-DEV-AUTH` | `AUTHORIZED (TRACK 1 COMPLETE)` | [`FINAL_EXECUTION_BLUEPRINT_V1_2.md`](../roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md) |

---

## Open Soft Launch v1.0 Gates (Track 2)

| Gate ID | Topik | Status | Blocking / Next Action |
|---|---|---|---|
| `GATE-VS10-CLOUD-QA` | 5-Min Cloud QA di DEV Staging (`10788134121`, PC + Mobile) | `READY FOR OWNER` | Uji live `TeleportAsync` Lobby ↔ Gameplay, `LOCK PARTY`, `SMART QUICK PLAY`, `SOLO CHALLENGE` |
| `GATE-ANIM-PUBLISH` | Publish animasi baru (`Anim_Helm_Steer` + 5 Kraken clips) & import `AbyssalKraken_FullBody.glb` | `READY FOR OWNER` | Owner publish dari `ServerStorage.AnimDrafts_Priority1` & import `.glb` ke `RS.Assets.VS06.AbyssalKrakenFull` |
| `GATE-PROD-GROUP-UNIVERSE` | Isi ID PROD Group Universe (`UniverseId`, `LobbyPlaceId`, `GameplayPlaceId`, `GroupId`) | `PENDING STEP 8/9` | Tambahkan entry PROD di `PlaceConfig.luau` |
| `GATE-MONETIZATION-RECEIPT-QA` | Uji `ProcessReceipt` & DataStore di DEV Staging sebelum `MonetizationEnabled = true` | `PENDING STEP 8/9` | Wajib `0` error sebelum Soft Launch publik |
