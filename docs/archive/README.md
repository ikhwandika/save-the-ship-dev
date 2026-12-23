# Historical Documentation Archive

**Status:** `HISTORICAL ONLY — NOT ACTIVE DESIGN AUTHORITY`

This directory preserves superseded design documents and historical provenance without deleting Git history. **AI agents must not treat any file or decision in `docs/archive/` as active requirements.**

---

## 1. Pre-Design-Reset Archive (`docs/archive/pre-design-reset/`)

Archived on **2026-12-11** following the Owner-approved Design Reset:

| Archived File | Superseded Contents | Disposition |
|---|---|---|
| [`01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md`](pre-design-reset/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md) | `SYS-01-L1-Q01..Q22`, `SYS-01-L2-Q01..Q22`, `SYS-01..SYS-18` catalog, legacy VS scope (`Harbor Delivery`, `6–8 min`, `1–4p`, `5-star`) | `SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY` |
| [`02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md`](pre-design-reset/02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md) | Pre-reset DWTB blueprint (`b1a0c10`) & legacy Q23 gap analysis | `SUPERSEDED` — replaced by [`REFERENCE_ADOPTION_MATRIX.md`](../governance/REFERENCE_ADOPTION_MATRIX.md) |
| [`05_GITHUB_REPOSITORY_SETUP.md`](pre-design-reset/05_GITHUB_REPOSITORY_SETUP.md) | Bootstrap runbook for PR #1 and PR #2 | `SUPERSEDED` — historical setup record |
| **GitHub PR #3** (`docs/sys-01-l2-q23-owner-decision`, commit `4cca955`) | `SYS-01-L2-Q23` Option C approval draft | Closed without merge (2026-12-11); preserved in Git history as `SUPERSEDED` |

### Note on `ADR-001`
[`docs/architecture/ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md`](../architecture/ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md) is retained outside `archive/` for architectural traceability with status **`REQUIRES REVALIDATION`**. It is **not** active final architecture and **no technical spike is authorized**.

---

## 2. Legacy Master Development v1.1 Impact Record (20 Nov 2026)

`SAVE_THE_SHIP_Master_Development_v1_1.md` (20 Nov 2026) was referenced in pre-reset documents (`ADR-001` / `01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md`) but was never present in this repository. Its static-deck / 3-lane assumptions (`ADR-01`, `D-019`, `DEC-02`, `P-1`) were already superseded prior to the 2026-12-11 Design Reset, and the entire pre-reset design is now superseded by the new Game Design Interview starting from [`INITIAL_GAME_CONCEPT_v0.1.md`](pre-soft-launch/INITIAL_GAME_CONCEPT_v0.1.md).

---

## 3. Pre-Soft-Launch Archive (`docs/archive/pre-soft-launch/`)

Archived on **2026-12-23** during final Soft Launch v1.0 Docs Hygiene (`main` @ `f18c8c5` / `ba1400a`), preserving Git history for drafts/audits superseded by the active Soft Launch codebase and Blueprint v1.2:

| Archived File | Superseded Contents | Active Replacement |
|---|---|---|
| [`INITIAL_GAME_CONCEPT_v0.1.md`](pre-soft-launch/INITIAL_GAME_CONCEPT_v0.1.md) | Raw post-reset pitch & early concept notes | [`MASTER_GAME_DESIGN_DOCUMENT.md`](../design/MASTER_GAME_DESIGN_DOCUMENT.md) & [`FINAL_EXECUTION_BLUEPRINT_V1_2.md`](../roadmap/FINAL_EXECUTION_BLUEPRINT_V1_2.md) |
| [`GAME_DESIGN_INTERVIEW.md`](pre-soft-launch/GAME_DESIGN_INTERVIEW.md) | Completed 48-question interview transcript (`GDI-L1..L5`) | [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md) |
| [`GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md`](pre-soft-launch/GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md) | Pre-interview quality audit report | [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md) |
| [`VS06_MONSTERS_DISASTERS_OVERHAUL_PLAN.md`](pre-soft-launch/VS06_MONSTERS_DISASTERS_OVERHAUL_PLAN.md) | Pre-implementation VS-06 overhaul draft | [`VS06_PACING_MONSTERS_DISASTERS_SPEC.md`](../design/VS06_PACING_MONSTERS_DISASTERS_SPEC.md) & `MonsterEventService.luau` |
| [`DOCUMENTATION_RESET_AUDIT_REPORT.md`](pre-soft-launch/DOCUMENTATION_RESET_AUDIT_REPORT.md) | 2026-12-11 Phase 0 reset audit snapshot | [`DOCUMENTATION_CHANGELOG.md`](../governance/DOCUMENTATION_CHANGELOG.md) |
