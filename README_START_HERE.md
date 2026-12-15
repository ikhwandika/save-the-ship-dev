# SAVE THE SHIP! — START HERE

**Stage:** `PRE-PRODUCTION — TECH ARCH & VS ROADMAP IN REVIEW (PR #6)`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Last Updated:** 2026-12-15  
**Next Exact Step:** `OWNER REVIEW & MERGE PR #6 -> EXPLICIT GO FOR VS-01`

---

## 1. Current Project State

- **Game Design Interview Complete (2026-12-15):** Seluruh **48 keputusan (`GDI-L1-Q01` .. `GDI-L5-Q08`)** telah disetujui Owner dan dikunci di [`DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md).
- **Master Design & Growth Baseline:**
  - [`docs/design/MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md) (`GDD v1.0 — DESIGN APPROVED`)
  - [`docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md) (`Growth, Retention & LiveOps Strategy`)
- **Legacy Archive:** Keputusan pra-reset (`SYS-01` dkk.) berstatus `SUPERSEDED` di [`docs/archive/pre-design-reset/`](docs/archive/pre-design-reset/).
- **Reference Repository:** `https://github.com/ikhwandika/dont-wake-the-baby-dev` tetap **STRICTLY READ-ONLY**.

---

## 2. Authority Priority Order

1. **Owner-approved decisions** ([`DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md))
2. **Active GDD, Growth Strategy & Raw Concept** ([`MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md), [`GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md), [`INITIAL_GAME_CONCEPT_v0.1.md`](docs/design/INITIAL_GAME_CONCEPT_v0.1.md))
3. **Approved ADRs** ([`ADR_REGISTER.md`](docs/registers/ADR_REGISTER.md))
4. **Project Governance** ([`AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md))
5. **DWTB Process Benchmark** ([`REFERENCE_ADOPTION_MATRIX.md`](docs/governance/REFERENCE_ADOPTION_MATRIX.md))
6. **Game Director / Antigravity Recommendations** (advisory only)

---

## 3. Active Documentation Map

| Area | Document | Purpose |
|---|---|---|
| Entry & Rules | [`AGENTS.md`](AGENTS.md) | AI agent operating contract and boundaries |
| Raw Concept | [`docs/design/INITIAL_GAME_CONCEPT_v0.1.md`](docs/design/INITIAL_GAME_CONCEPT_v0.1.md) | Starting concept baseline |
| Active GDD | [`docs/design/MASTER_GAME_DESIGN_DOCUMENT.md`](docs/design/MASTER_GAME_DESIGN_DOCUMENT.md) | Consolidated design baseline v1.0 (48/48 locked) |
| Growth & LiveOps | [`docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md`](docs/design/GROWTH_AND_LIVEOPS_STRATEGY.md) | Viral loop, multi-place, retention, monetization, LiveOps, analytics |
| Interview | [`docs/design/GAME_DESIGN_INTERVIEW.md`](docs/design/GAME_DESIGN_INTERVIEW.md) | Completed 5-level interview (`GDI-L1-Q01`..`L5-Q08`) |
| Decisions | [`docs/registers/DESIGN_DECISION_REGISTER.md`](docs/registers/DESIGN_DECISION_REGISTER.md) | Canonical log of 48 Owner-approved decisions |
| Open Gates | [`docs/registers/OPEN_DECISIONS_REGISTER.md`](docs/registers/OPEN_DECISIONS_REGISTER.md) | Next pre-dev gates (`ADR-001`, `ADR-002`, Tech Arch, VS Roadmap) |
| ADRs | [`docs/registers/ADR_REGISTER.md`](docs/registers/ADR_REGISTER.md) | [`ADR-001`](docs/architecture/ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md) & [`ADR-002`](docs/architecture/ADR_002_MULTI_PLACE_LOBBY_AND_GAMEPLAY.md) |
| Tech Arch | [`docs/architecture/TECHNICAL_ARCHITECTURE.md`](docs/architecture/TECHNICAL_ARCHITECTURE.md) | Modular services, server authority, cascades, mobile budget, analytics |
| VS Roadmap | [`docs/roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md`](docs/roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md) | Dependency-ordered micro-phases `VS-01` .. `VS-10` + post-VS track |
| Risks | [`docs/registers/RISK_REGISTER.md`](docs/registers/RISK_REGISTER.md) | Active governance, technical, and LiveOps risks (`RSK-01`..`RSK-11`) |
| Governance | [`docs/governance/AI_GOVERNANCE.md`](docs/governance/AI_GOVERNANCE.md) | Roles, micro-scope protocol, CR rules, PR workflow |
| Changelog | [`docs/governance/DOCUMENTATION_CHANGELOG.md`](docs/governance/DOCUMENTATION_CHANGELOG.md) | Documentation version & PR history |
