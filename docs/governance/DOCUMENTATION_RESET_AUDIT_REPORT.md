# SAVE THE SHIP! — Phase 0 Documentation Reset Audit Report

**Audit Date:** 2026-12-11  
**Auditor:** Antigravity (Senior Game Director / Technical PM / Documentation & Governance Architect)  
**Target Repository:** `https://github.com/ikhwandika/save-the-ship-dev`  
**Reference Repository (READ-ONLY):** `https://github.com/ikhwandika/dont-wake-the-baby-dev`  
**Status:** `APPROVED BY OWNER FOR EXECUTION (2026-12-11)`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`

---

## 1. Repository Baseline

### A. Target Repository (`ikhwandika/save-the-ship-dev`)
- **Active branch at audit:** `main` (clean working tree, synced with `origin/main`)
- **Latest commit on `main`:** `a27e512` — `Merge pull request #2 from ikhwandika/docs/adr-001-moving-ship-dynamic-ocean-proposal`
- **Source code / Roblox assets / `src/`:** None (100% documentation-only)
- **Tags / Issues:** 0 tags, 0 issues
- **Remote Branches (4):**
  1. `main` (`a27e512`)
  2. `docs/setup-repo-01-preproduction-bootstrap` (`ec399bf` — merged via PR #1)
  3. `docs/adr-001-moving-ship-dynamic-ocean-proposal` (`ed7f267` — merged via PR #2)
  4. `docs/sys-01-l2-q23-owner-decision` (`4cca955` — unmerged, PR #3 OPEN at audit)
- **Pull Requests (3):**
  - **PR #1** (`MERGED`, 2026-11-23): `docs: SETUP-REPO-01 — master interview and preproduction governance`
  - **PR #2** (`MERGED`, 2026-11-23): `docs: ADR-001 Owner-approved architecture — Hybrid Sailing + Dynamic Ocean`
  - **PR #3** (`OPEN` at audit, 2026-11-23): `docs: record Owner approval of SYS-01-L2-Q23 option C` — closed without merge per Owner approval (2026-12-11)

### B. Reference Repository (`ikhwandika/dont-wake-the-baby-dev` — READ-ONLY)
- **Latest commit on `main` at audit:** `7ee510b` (2026-12-09) — `merge(v11-hotfix-persistence-8p)`
- **Key observations vs prior 2026-11-23 audit (`b1a0c10`):**
  - DWTB evolved through `docs/49`–`docs/61`, adding performance architecture/budget specs (`docs/49`), modular decomposition RFC (`docs/52`), and a Cloud-only recovery workflow (`docs/10`, `README_START_HERE.md`).
  - DWTB's stacked precedence banners in `README_START_HERE.md` and `12_RISKS_AND_DECISIONS.md` demonstrate why SAVE THE SHIP! must keep a single clean active pointer and archive superseded decisions cleanly.

---

## 2. Document Inventory (Pre-Reset `main @ a27e512`)

Total **10 files** on `main`:

| No | Path | Lines | Pre-Reset Status | Category |
|---|---|---:|---|---|
| 1 | `.gitignore` | 12 | Active | Repo config |
| 2 | `README_START_HERE.md` | 26 | Active (pointing to Q23 & ADR-001) | Entry point |
| 3 | `AGENTS.md` | 20 | Active (pointing to Q23 & ADR-001) | Agent contract |
| 4 | `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md` | 998 | Active (L1 Q01–22 LOCKED, L2 Q01–22 APPROVED) | Legacy design / interview |
| 5 | `docs/02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md` | 185 | DRAFT (based on DWTB `b1a0c10`) | Legacy reference blueprint |
| 6 | `docs/03_AI_GOVERNANCE_DRAFT.md` | 36 | DRAFT (contains Physical Sailing prerequisite) | Governance |
| 7 | `docs/04_MICRO_PHASE_PACKET_TEMPLATE.md` | 24 | TEMPLATE | Governance / Template |
| 8 | `docs/05_GITHUB_REPOSITORY_SETUP.md` | 17 | Completed bootstrap runbook | Historical setup |
| 9 | `docs/06_ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP_PROPOSAL.md` | 126 | OWNER APPROVED (Tech Validation Pending) | Legacy ADR |
| 10 | `docs/archive/README.md` | 17 | Active (v1.1 impact index + ADR-001 refs) | Archive index |

---

## 3. Active, Duplicate, and Conflicting Documents Found

### Active Pre-Reset Authority
- `README_START_HERE.md`, `AGENTS.md`, `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md`, and `docs/06_ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP_PROPOSAL.md` all asserted that legacy decisions (`SYS-01` L1 Q01–22, L2 Q01–22, ADR-001 Option C) were active and instructed agents to resume at `SYS-01-L2-Q23`.

### Duplications
1. **Checkpoint & next question (`Q23`/`Q24`)** duplicated across 6 files (`README_START_HERE.md`, `AGENTS.md`, `docs/01`, `docs/02`, `docs/05`, `docs/06`).
2. **Risk Register** fragmented across 3 files (`docs/01 §11` R-01..R-15, `docs/02 §F`, `docs/06 §6`) with no single canonical `RISK_REGISTER.md`.
3. **Role separation & governance rules** overlapped across `AGENTS.md`, `docs/02 §D`, `docs/03`, and `docs/01 §12`.

### Conflicts
1. **PR #3 (`OPEN`) vs Design Reset:** PR #3 locked `SYS-01-L2-Q23` Option C and advanced to `Q24`. Resolved by closing PR #3 without merge and recording it as historical superseded design.
2. **Legacy Design Assumptions vs Reset:** Legacy baseline (`Harbor Delivery`, `Normal` only, `1–4` crew, `6–8 min`, `5-star rating`, `Hybrid Physical Sailing`, `SYS-01..SYS-18` catalog) was marked `LOCKED/APPROVED` across 6 files. Resolved by archiving and marking `SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY`.
3. **Governance vs ADR-001:** `docs/03_AI_GOVERNANCE_DRAFT.md` line 36 hardcoded a `Physical Sailing spike` prerequisite. Resolved by decoupling governance from unvalidated architecture assumptions.
4. **Outdated DWTB Blueprint:** `docs/02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md` reflected DWTB `2026-11-23` (`b1a0c10`) and mixed in legacy `Q23`/`SYS-01..18` gaps. Resolved by archiving it and creating `docs/governance/REFERENCE_ADOPTION_MATRIX.md` against DWTB `7ee510b`.
5. **Internal Legacy Contradiction:** `docs/02 §E` flagged a contradiction between `L1-Q12` (no P2W) and paid convenience discussions; cleared by full design reset.
6. **Raw Concept v0.1 Availability:** Not present in repo at Phase 0; provided by Owner during Phase 0 sign-off and established in `docs/design/INITIAL_GAME_CONCEPT_v0.1.md`.

---

## 4. Disposition of Legacy Design & Architecture Decisions

### Legacy Design Decisions → `SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY`
- `SYS-01-L1-Q01` through `SYS-01-L1-Q22` (22 decisions, formerly `LOCKED`)
- `SYS-01-L2-Q01` through `SYS-01-L2-Q22` (22 decisions on `main`, formerly `APPROVED`)
- `SYS-01-L2-Q23` Option C (PR #3 `OPEN` — closed without merge, preserved in Git history)
- Legacy VS scope (`Harbor Delivery`, `Normal`, `1–4p`, `6–8 min`) and `SYS-01..SYS-18` catalog

### Legacy Architecture Decision (ADR-001) → `REQUIRES REVALIDATION`
- `ADR-001` (`Hybrid Physical Sailing + Dynamic Visual Ocean`, approved 2026-11-23):
  - Retained for historical traceability; **not deleted**.
  - Marked **`REQUIRES REVALIDATION`**; **not active final architecture**.
  - **No technical spike (`SPIKE-SAIL-01` etc.) authorized** until new interview decisions (`GDI-*`) clarify ship movement requirements and Owner revalidates or replaces ADR-001.

---

## 5. Reset Risks & Mitigations

| ID | Risk | Mitigation |
|---|---|---|
| RST-01 | AI agents smuggle legacy assumptions (`Harbor Delivery`, `6–8 min`, `1–4p`, `Hybrid Physical Sailing`) into the new interview | Archive legacy docs under `docs/archive/pre-design-reset/` with `SUPERSEDED` banners; enforce `GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md`. |
| RST-02 | PR #3 accidentally merged after reset | Close PR #3 without merge with explicit historical note. |
| RST-03 | ADR-001 treated as active architecture or triggers unauthorized spike | Mark `REQUIRES REVALIDATION` in ADR-001 and `ADR_REGISTER.md`; remove spike prerequisite from `AI_GOVERNANCE.md`. |
| RST-04 | Raw Concept v0.1 modified or treated as final specification | Store verbatim (formatting/typos only) in `docs/design/INITIAL_GAME_CONCEPT_v0.1.md` with explicit `PRE-INTERVIEW / NOT APPROVED GAME DESIGN` status. |

---

## 6. Executed Cleanup Plan

1. **Archived to `docs/archive/pre-design-reset/`** (via `git mv`, preserving Git history):
   - `01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md`
   - `02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md`
   - `05_GITHUB_REPOSITORY_SETUP.md`
2. **Retained & Reclassified:**
   - `docs/architecture/ADR_001_DYNAMIC_OCEAN_AND_MOVING_SHIP.md` (`REQUIRES REVALIDATION`)
   - `docs/governance/AI_GOVERNANCE.md` (clean, DWTB-calibrated, design-agnostic)
   - `docs/governance/MICRO_PHASE_PACKET_TEMPLATE.md` (template retained)
   - `docs/archive/README.md` (updated archive index)
   - `.gitignore` (unchanged)
3. **Newly Established Structure:**
   - Entry points: `README_START_HERE.md`, `AGENTS.md`
   - Design: `docs/design/INITIAL_GAME_CONCEPT_v0.1.md`, `MASTER_GAME_DESIGN_DOCUMENT.md`, `GAME_DESIGN_INTERVIEW.md`, `GAME_DESIGN_INTERVIEW_QUALITY_AUDIT.md`
   - Registers: `docs/registers/DESIGN_DECISION_REGISTER.md`, `OPEN_DECISIONS_REGISTER.md`, `ADR_REGISTER.md`, `RISK_REGISTER.md`
   - Governance: `docs/governance/REFERENCE_ADOPTION_MATRIX.md`, `DOCUMENTATION_RESET_AUDIT_REPORT.md`, `DOCUMENTATION_CHANGELOG.md`
