# AI Development & Git Governance — DRAFT

**Status:** DRAFT FOR OWNER REVIEW. Documentation bootstrap does not authorize gameplay implementation.

## Role separation

Owner approves product decisions, locked-baseline changes, repository security and publication. ChatGPT PM / Director plans, records decisions and reviews evidence. Antigravity implements only a separately authorized micro-phase with Roblox Studio MCP and must stop after reporting proof. DWTB reference repository is strictly read-only.

## 12-rule micro-scope protocol — proposed adaptation

1. One primary deliverable per task.
2. Prefer 1–2 owned services/controllers/assets where practical.
3. Require PM approval for cross-service/shared-contract edits.
4. No unrelated refactor, balancing, map, UI or monetization changes.
5. Log out-of-scope discoveries as risks or Change Requests.
6. Verify Git backup and Studio rollback checkpoint before mutation.
7. Define acceptance criteria and required proof before executing.
8. Run relevant regression checks and real runtime tests.
9. Child micro-phase PASS never implies parent integration PASS.
10. STOP; never auto-continue to next micro-phase.
11. Label evidence accurately: synthetic ≠ multiplayer ≠ device ≠ human fun.
12. Owner/PM explicitly approves every phase and merge.

## Workflow

`DESIGN → PLAN → APPROVE → PREFLIGHT + BACKUP → IMPLEMENT → OBSERVED QA → PR REVIEW → ACCEPT / MERGE → STOP`

**Definition of Ready:** decision IDs approved; prerequisites; one deliverable; in/out scope; owned paths; tests; risk and rollback; owner GO.

**Definition of Done:** observed evidence, reproducible test matrix, security/performance review, no severe regressions, diff summary, PM sign-off.

**Evidence vocabulary:** PROPOSED, DRAFT, APPROVED DESIGN, IMPLEMENTED UNVERIFIED, SYNTHETIC QA PASS, MULTI-CLIENT QA PASS, REAL-DEVICE PERF PASS, HUMAN FUN PASS, BLOCKED, DEFERRED.

Use short-lived `docs/`, `spike/`, `feat/`, `fix/` branches and PM-reviewed PRs. Never claim branch protection is already configured.

**Critical technical prerequisite:** Physical Sailing spike must validate actual world-space ship motion, mesh ocean, character walking/jumping/interactions, 1/2/4 clients, lag and mobile performance before gameplay systems depend on that architecture. Do not silently revert to the anchored-ship model in legacy documents.
