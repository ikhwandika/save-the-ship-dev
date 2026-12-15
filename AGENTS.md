# AI Agent Contract — SAVE THE SHIP!

**READ FIRST:** [`README_START_HERE.md`](README_START_HERE.md), [`docs/governance/AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md), [`docs/design/MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md), [`docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md), and [`docs/registers/DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md).

---

## Non-Negotiable Rules

1. **GAME IMPLEMENTATION: NOT AUTHORIZED.** Do not create or edit Roblox scripts, `src/`, assets, maps, DataStores, Creator Hub settings, or call Roblox Studio MCP until Technical Architecture & Micro-Phase Packets are approved and the Owner issues explicit development authorization.
2. **Owner is final authority.** All 48 `GDI-L1-Q01..GDI-L5-Q08` decisions are `LOCKED`. Any change to a locked decision requires a formal Owner Change Request (`AI_GOVERNANCE.md §6`).
3. **Archive Firewall:** All files in `docs/archive/` are `SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY`. Never import legacy `SYS-01` assumptions into active work.
4. **ADR Gate:** [`ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md`](docs/architecture/ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md) (`REQUIRES REVALIDATION`) and planned `ADR-002` (Multi-Place Architecture) must be formally updated/approved before implementation authorization.
5. **Reference Repo Isolation:** `ikhwandika/dont-wake-the-baby-dev` is **STRICTLY READ-ONLY**. Never modify, branch, commit, PR, or copy game code/assets from it.
6. **GitHub Workflow:** Never work directly on `main`. Use short-lived `docs/`, `feat/`, `fix/` branches and PRs; verify actual remote state before claiming completion. Never merge without Owner approval.
