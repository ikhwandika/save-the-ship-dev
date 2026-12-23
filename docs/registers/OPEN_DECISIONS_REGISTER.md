# SAVE THE SHIP! — Open Decisions Register

**Status:** `STEPS 0–9.8B CODE COMPLETE (0 P0 / 0 P1) — OWNER REBUILD & GROUP TRANSFER GATE`  
**GAME IMPLEMENTATION:** `CODE COMPLETE (TRACK 1 + TRACK 2 SOFT LAUNCH v1.0)`  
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
| `GATE-VS10-CLOUD-QA` | Save Gameplay & Lobby (`TextChatService`), plus final Cloud QA (PC + Mobile) | `READY FOR OWNER` | Save both Studio places (`ChatVersion = TextChatService` in Lobby), then test live `TeleportAsync` & `ProcessReceipt` |
| `GATE-ANIM-PUBLISH` | Publish `Anim_Helm_Steer` + 5 Kraken clips & import `AbyssalKrakenFull` | `PUBLISHED (PENDING GROUP PERM)` | All 6 clips published (`80431761871729, 81000346223808, 107768566011251, 90969092265742, 112760893040167, 126838509925976`); Owner adds IDs in *Creator Hub → Permissions → Assets* after Group transfer |
| `GATE-MAP-REBUILD` | Manual rebuild of `MaritimeWorld` & `ShipFacade_Mayday` (Map Contract v2) | `PENDING OWNER` | Owner rebuilds map visually; Agent runs Map Contract v2 audit before launch |
| `GATE-PROD-GROUP-UNIVERSE` | Transfer Experience to Roblox Group & fill `GroupId` + 5 Creator Hub IDs | `PENDING OWNER` | Owner transfers experience, creates 3 Gamepasses + 2 DevProducts, sends IDs for `PlaceConfig.luau` & `MonetizationConfig.luau` |
| `GATE-MONETIZATION-RECEIPT-QA` | Uji `ProcessReceipt` & DataStore di Experience Group sebelum `MonetizationEnabled = true` | `PENDING OWNER IDs` | Wajib `0` error sebelum Soft Launch publik |
