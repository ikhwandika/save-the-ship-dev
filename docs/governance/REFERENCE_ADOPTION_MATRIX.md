# SAVE THE SHIP! — Reference Adoption Matrix (DWTB Benchmark)

**Reference Repository (STRICTLY READ-ONLY):** `https://github.com/ikhwandika/dont-wake-the-baby-dev`  
**Inspected Snapshot:** `main @ 7ee510b` (2026-12-09)  
**Target Repository:** `https://github.com/ikhwandika/save-the-ship-dev`  
**Audit Date:** 2026-12-11  
**Status:** `ACTIVE GOVERNANCE REFERENCE`

---

## 1. Reference Adoption Policy & Authority Order

`ikhwandika/dont-wake-the-baby-dev` (DWTB) is audited **READ-ONLY** as the process and governance benchmark for SAVE THE SHIP!. Principles and workflows are adopted or adapted without blindly copying DWTB's scale, nursery mechanics, toy economy, or production backlog.

### Authority Priority Order for SAVE THE SHIP!
1. **Owner-approved decisions** (explicitly recorded in `DESIGN_DECISION_REGISTER.md` or Owner Change Requests)
2. **Raw Concept (`INITIAL_GAME_CONCEPT_v0.1.md`) & Active Game Design Documents**
3. **Approved Architecture Decision Records (`ADR_REGISTER.md`) & Project Specifications**
4. **SAVE THE SHIP! Project Governance (`AI_GOVERNANCE.md`)**
5. **DWTB Process Reference (`REFERENCE_ADOPTION_MATRIX.md`)**
6. **Antigravity / Game Director Recommendations** (never binding until approved by Owner)

---

## 2. Classification Legend

| Classification | Meaning |
|---|---|
| `ADOPT` | Used with the same core principle |
| `ADAPT` | Used after tailoring to SAVE THE SHIP!'s scale, genre, and stage |
| `EXCLUDE` | Not relevant or counterproductive for SAVE THE SHIP! |
| `REVIEW` | Requires further research or explicit Owner decision at a later stage |

---

## 3. Reference Adoption Matrix

| ID | Reference DWTB | Principle Found | Utility for SAVE THE SHIP! | Adaptation Form | Risk if Applied | Adoption Status |
|---|---|---|---|---|---|---|
| DWTB-01 | `README_START_HERE.md` | Single operational entry point with current stage, source-of-truth links, and next exact action | Prevents AI agents from guessing state or reading stale docs | Keep lean (1 page); avoid DWTB's stacked historical precedence banners | Stale README misleads agents if not updated with PRs | `ADAPT` |
| DWTB-02 | `docs/46_DOCUMENT_AUTHORITY_AND_ARCHIVE_AUDIT.md` & `docs/archive/` | Archive firewall: move superseded docs to `archive/`, preserve Git history, prohibit executing old prompts | Eliminates ambiguity after Design Reset | Move pre-reset interview/blueprint to `docs/archive/pre-design-reset/` with `SUPERSEDED` banners | Broken relative links if moves aren't audited | `ADOPT` |
| DWTB-03 | `docs/10_AI_GOVERNANCE.md` (§1–§7) | Clear separation of Owner, Director/PM, Implementation Agent, and Roblox Studio MCP | Prevents unauthorized coding, Studio edits, or silent scope creep | Explicit `GAME IMPLEMENTATION: NOT AUTHORIZED` gate until design sign-off | Slows ad-hoc prototyping if Owner wants rapid un-gated experiments | `ADOPT` |
| DWTB-04 | `docs/10_AI_GOVERNANCE.md` (§12) | 12-rule micro-scope protocol: 1 primary deliverable, 1–2 modules, explicit in/out scope, STOP after QA | Keeps future implementation and spikes verifiable and reversible | Retain all 12 rules; replace DWTB regression examples with STS-specific ones later | Overhead if applied to trivial doc edits | `ADOPT` |
| DWTB-05 | `docs/12_RISKS_AND_DECISIONS.md` | Versioned decision IDs, open risk register with P/I, mitigation, owner, and gate | Ensures traceability from design choice to technical risk and QA | Split into dedicated `DESIGN_DECISION_REGISTER.md`, `OPEN_DECISIONS_REGISTER.md`, `RISK_REGISTER.md` | Register drift if updated inconsistently | `ADOPT` |
| DWTB-06 | `docs/10_AI_GOVERNANCE.md` (§9) | Formal Change Request (CR) for modifying locked baselines | Protects locked decisions from silent drift | Require Owner CR to alter any `LOCKED` `GDI-*` decision | Friction if used before decisions are actually locked | `ADOPT` |
| DWTB-07 | `docs/09_QA_AND_PLAYTEST.md`, `docs/17_VERTICAL_SLICE_TEST_PLAN.md` | Honest evidence vocabulary separating Design Approved, Implemented, Synthetic QA, Multi-Client QA, Real-Device Perf, and Blind Human Fun | Prevents treating doc approval or Play Solo as multiplayer/mobile proof | Adopt exact evidence tier labels in `AI_GOVERNANCE.md`; defer numeric KPIs until GDI-L3/L4 | None if labels are enforced honestly | `ADOPT` |
| DWTB-08 | `docs/37` (DR2-12 Greybox) | Design-first + greybox/feasibility validation before art/polish or system expansion | Critical for testing Roblox ship/crew mechanics before full production | Define feasibility spikes only *after* GDI-L2/L3 establishes movement/gameplay needs | Premature spike before design clarity wastes effort | `ADAPT` |
| DWTB-09 | `docs/37_REVISED_VERTICAL_SLICE_AND_MICRO_PHASE_ROADMAP.md` | Dependency-gated Vertical Slice methodology before post-VS expansion | Keeps scope focused on proving core fun first | Adopt VS-first gate; exclude DWTB's 41-node DAG until STS design is signed off | Over-planning before core loop is defined | `ADAPT` |
| DWTB-10 | `docs/41_PRODUCTION_TO_PUBLISH_MICRO_PHASE_ROADMAP.md` | Post-VS release readiness, store/compliance, and launch ops backlog (68 tasks) | Useful pattern only after VS fun gate passes | Exclude 68-task backlog during Pre-Production; revisit post-VS | Massive planning overhead and premature lock-in | `EXCLUDE` |
| DWTB-11 | `docs/43` & `docs/44` (37 Asset Packets) | Asset brief, rights/license ledger, export/import QA per packet | Prevents unlicensed assets or unoptimized meshes | Adopt rights/QA principle when art production starts; exclude 37-packet template now | Heavy process for greybox stage | `ADAPT` |
| DWTB-12 | `docs/49_OPT_01_PERFORMANCE_ARCHITECTURE_AND_BUDGET_SPECIFICATION.md` | Explicit performance budgets and real-device mobile profiling targets | Valuable for mobile-friendly Roblox target in Raw Concept v0.1 | Create STS-specific budgets during GDI-L3/L4; do not copy DWTB nursery numbers | Inheriting wrong budgets for a ship/ocean game | `ADAPT` |
| DWTB-13 | `docs/52_ARC_02_MODULAR_DECOMPOSITION_RFC_AND_MODULE_STANDARD.md` | Modular service/controller boundaries and size/complexity governance | Prevents monolithic scripts when coding begins | Adopt modular boundary principle at technical architecture phase | Premature refactoring rules before any code exists | `ADAPT` |
| DWTB-14 | `docs/10_AI_GOVERNANCE.md` (§6) & PR workflow | Short-lived feature/doc branches (`docs/`, `feat/`, `fix/`, `spike/`), PR evidence, no direct `main` edits | Full auditability and rollback safety on GitHub | Adopt branch naming and PR review rules; verify branch protection separately | Minor overhead for doc-only iterations | `ADOPT` |
| DWTB-15 | `docs/10` / `README_START_HERE.md` (Cloud-only workflow, 2026-11-24+) | Git `main` as canonical code + Roblox Staging Cloud Version History (no local `.rbxl` backup churn) | Avoids local binary clutter while keeping recovery clean | Single Private Development Universe + Git `main` + Studio Version History (no separate Staging Experience during VS per Owner 2026-12-15); separate Production Experience only at public launch | Needs disciplined Version History before public launch | `ADAPT` |
| DWTB-16 | `docs/18_CHANGELOG_AND_INTEGRATION.md` | Dedicated changelog tracking baseline overrides and integration state | Keeps history clear without cluttering `README_START_HERE.md` | Maintain lean `DOCUMENTATION_CHANGELOG.md` | Extra file to maintain on major doc milestones | `ADAPT` |
| DWTB-17 | `prompts/PROMPT_INDEX.md` | Central active prompt index + archived legacy prompts | Prevents running stale phase prompts | Not needed in Pre-Production; `AGENTS.md` + `GAME_DESIGN_INTERVIEW.md` suffice now | Unnecessary folder complexity during interview | `EXCLUDE` |
| DWTB-18 | `docs/48` & `README` stacked precedence banners | Multiple historical "SUPERSEDED" checkpoint blocks kept inline at top of active docs | Causes cognitive clutter and agent confusion | Strictly exclude; move superseded state to `docs/archive/` and `DOCUMENTATION_CHANGELOG.md` | Agents misread old inline blocks as active | `EXCLUDE` |
| DWTB-19 | `docs/14`, `docs/35`, `docs/42` (Toy collection & monetization) | DWTB-specific collectible toy catalog, economy, and M1 SKU design | None — wrong genre and monetization model | Strictly exclude; STS economy/monetization must be decided in GDI | Genre/monetization bleed into STS | `EXCLUDE` |
| DWTB-20 | `src/` Luau implementation & `BabyAIService` | DWTB's actual Luau code, AI, and nursery maps | None — strictly isolated | Strictly exclude; zero code/asset copying | Copyright/architecture mismatch and violation of isolation | `EXCLUDE` |
| DWTB-21 | `docs/17` Blind human playtest gate (`>= 5` sessions) | Requiring independent human players to prove fun before expansion | Directly validates Raw Concept v0.1 ("Easy to Understand", "Fun Cooperative Chaos") | Adopt principle for VS fun gate; Owner sets exact sample size in GDI-L4 | None | `ADAPT` |

---

## 4. Verification of Isolation

- **DWTB mutations:** `0` (zero branches, commits, PRs, or file changes in `ikhwandika/dont-wake-the-baby-dev`).
- **Conflict check:** No DWTB standard overrides SAVE THE SHIP!'s Raw Concept v0.1 or Owner authority. All DWTB-specific game content is excluded.
