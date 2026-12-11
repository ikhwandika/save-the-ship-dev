# AI Development & Git Governance — SAVE THE SHIP!

**Status:** `ACTIVE GOVERNANCE` (Calibrated with DWTB `main @ 7ee510b` on 2026-12-11)  
**Stage:** `PRE-PRODUCTION — GAME DESIGN INTERVIEW`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`

---

## 1. Authority Priority Order

1. **Owner-approved decisions** (`docs/registers/DESIGN_DECISION_REGISTER.md` & Owner Change Requests)
2. **Raw Concept (`docs/design/INITIAL_GAME_CONCEPT_v0.1.md`) & Active Game Design Documents**
3. **Approved Architecture Decision Records (`docs/registers/ADR_REGISTER.md`) & Project Specifications**
4. **SAVE THE SHIP! Project Governance** (this document)
5. **DWTB Reference Benchmark** (`docs/governance/REFERENCE_ADOPTION_MATRIX.md`)
6. **Antigravity / Game Director Recommendations** (advisory only until Owner approves)

---

## 2. Role Separation

- **Owner:** Final authority on all product, design, scope, architecture, repository, Creator Hub, and release decisions.
- **Game Director / Technical PM / Interview Facilitator:** Conducts design interviews, surfaces trade-offs and risks, maintains governance/registers, reviews evidence. Never writes gameplay code without explicit micro-phase authorization.
- **Implementation Agent (future):** Executes only an explicitly Owner-approved micro-phase packet, reports observed evidence, and STOPs.
- **Roblox Studio MCP:** Runtime observation/execution tool — never treated as proof of QA without recorded runtime evidence, and strictly **NOT AUTHORIZED** during Pre-Production Design Reset.

---

## 3. Repository Isolation & Archive Firewall

- `ikhwandika/dont-wake-the-baby-dev` is **STRICTLY READ-ONLY**. Never commit, branch, edit, PR, merge, or copy game code/assets from DWTB.
- Documents under `docs/archive/` are **HISTORICAL ONLY** (`SUPERSEDED — HISTORICAL DECISION — NOT ACTIVE DESIGN AUTHORITY`). Never treat archived decisions, parameters, or prompts as active requirements.
- Unvalidated legacy ADRs marked `REQUIRES REVALIDATION` (e.g., `ADR-001`) do not authorize technical spikes or architectural assumptions.

---

## 4. 12-Rule Micro-Scope Protocol (For Future Authorized Phases)

*(Adopted from DWTB `docs/10_AI_GOVERNANCE.md §12` — applies only once implementation/spikes are explicitly authorized by the Owner.)*

1. **One Primary Deliverable Per Task:** Exactly one gameplay, UI, map, asset, spike, or QA deliverable per micro-phase.
2. **1–2 Service/Module Target:** Prefer 1–2 owned services/controllers/assets where practical.
3. **Justify Cross-Service Edits:** Touching shared contracts or >2 services requires explicit PM/Owner approval before editing.
4. **No Unrelated Refactor or Balancing:** Never mix refactors, balancing, map edits, UI, or monetization into an unrelated task.
5. **Log Out-of-Scope Discoveries:** Record as a Risk or Change Request; never silently expand scope.
6. **Recovery Gate:** Verify Git commit and Studio backup/checkpoint before any destructive mutation.
7. **Explicit Acceptance Criteria:** Define observable PASS/FAIL criteria before execution; child PASS never implies parent integration PASS.
8. **Risk-Based Regression Verification:** Run relevant regression and runtime checks (solo, multi-client, mobile, security as applicable).
9. **Single-Phase Closure:** PASS closes only the active micro-phase packet.
10. **No Automatic Continuation:** STOP after reporting QA evidence; never auto-chain to the next phase.
11. **Honest Evidence Labeling:** Never conflate Play Solo, synthetic tests, multi-client tests, real-device mobile tests, and blind human fun tests.
12. **Owner/PM Review Gate:** Explicit Owner/PM acceptance required before merging or starting the next phase.

---

## 5. Honest Evidence Vocabulary

`PROPOSED` · `DRAFT` · `APPROVED DESIGN` · `REQUIRES REVALIDATION` · `IMPLEMENTED — UNVERIFIED` · `SYNTHETIC QA PASS` · `MULTI-CLIENT QA PASS` · `REAL-DEVICE PERF PASS` · `BLIND-HUMAN FUN PASS` · `BLOCKED` · `DEFERRED`

---

## 6. Change Request (CR) Rule

Any modification to a `LOCKED` decision in `DESIGN_DECISION_REGISTER.md` requires a documented Change Request containing:
- CR ID & Trigger / Problem
- Affected Decision IDs / Docs / Systems
- Current vs Proposed Option
- Gameplay, Technical, Mobile & Security Impact
- Required QA & Rollback Plan
- Explicit Owner Approval & Date

---

## 7. GitHub Branch & PR Governance

- Never work directly on `main`.
- Use short-lived branches: `docs/<topic>`, `spike/<id>`, `feat/<id>`, `fix/<id>`.
- Every PR must list changed/moved/archived/created files, linked Decision/Phase IDs, verification evidence, and explicit authorization status.
- Never merge a PR or claim remote sync without verifying actual GitHub state and Owner approval.
