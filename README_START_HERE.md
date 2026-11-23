# SAVE THE SHIP! — START HERE

**Project:** SAVE THE SHIP! / Disaster Crew · Roblox cooperative disaster survival  
**Stage:** PRE-PRODUCTION — GAME DESIGN INTERVIEW  
**As of:** 2026-11-23  
**NO implementation authorization.** A design approval is not code, nor QA proof.

## Current checkpoint

- SYS-01 Level 1: **Q01–Q22 APPROVED / BASELINE LOCKED**.
- SYS-01 Level 2: **Q01–Q22 APPROVED** (Q10 Hybrid Physical Sailing is **TECHNICAL VALIDATION PENDING**).
- Last approved: **SYS-01-L2-Q22 A — No Mid-Round Join for Vertical Slice**.
- **NEXT QUESTION — OWNER AUTHORIZED RESUME:** `SYS-01-L2-Q23 — Early Exit and AFK`.
- Scope anchor: **Harbor Delivery**, difficulty Normal only, crew **1–4**, voyage target **6–8 minutes**, actual moving ship on Mesh Ocean subject to spike.
- Reference repo `ikhwandika/dont-wake-the-baby-dev` is **READ ONLY**.
- [ADR-001](https://github.com/ikhwandika/save-the-ship-dev/pull/2) records Owner-approved Hybrid Physical Sailing and Dynamic Visual Ocean. The [legacy impact record](docs/archive/README.md) identifies the superseded static-deck assumptions.
- Documentation baseline is tracked in PRs #1 and #2. Gameplay execution requires a separate Owner-approved micro-phase.

## Required reading, in order

1. [`docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md`](docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md) — **active interview/decision authority** (only Approved/Locked entries are binding).
2. [`docs/02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md`](docs/02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md) — actual reference findings; **DRAFT**, Owner review required.
3. [`docs/03_AI_GOVERNANCE_DRAFT.md`](docs/03_AI_GOVERNANCE_DRAFT.md) — proposed governance; owner directive enforced; do not implement.
4. [`AGENTS.md`](AGENTS.md) — every agent's read/stop contract.

**Interview checkpoint:** ask exactly **SYS-01-L2-Q23**. One decision per turn. Record accepted changes in canonical interview document and sync through an approved documentation PR with verified GitHub readback. Do not silently turn future bank questions into approvals.
