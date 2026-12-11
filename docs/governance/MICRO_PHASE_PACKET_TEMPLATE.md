# Micro-Phase Packet — TEMPLATE ONLY

**Status:** `TEMPLATE — NOT EXECUTION AUTHORIZATION`

| Field | Required Content |
|---|---|
| Phase ID | Unique, stable ID |
| Objective | Why this single deliverable matters |
| One Primary Deliverable | Precisely bounded outcome |
| Decision References | Owner-approved `GDI-*` / `ADR-*` IDs |
| Prerequisites | Verified dependencies and repo/Studio state |
| In Scope | Exact allowed changes |
| Out of Scope | Explicit prohibited work |
| Affected Files / Assets | Expected paths and Studio locations |
| Execution Plan | Small ordered steps with STOP conditions |
| Acceptance Criteria | Observable PASS/FAIL criteria |
| QA Matrix | Players, device, latency, security as relevant |
| Evidence | Actual logs, builds, screenshots, expected vs observed |
| Rollback | Git checkpoint and Studio recovery route |
| Risks / CR | Cross-scope discoveries and ownership |
| Status | `PLANNED` / `BLOCKED` / `IN REVIEW` / `ACCEPTED` |
| Owner Gate | Explicit Owner approval and date |

**Rule:** Isolated module/asset QA is not integrated gameplay acceptance. STOP after reporting evidence; never auto-chain phases.
