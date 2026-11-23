# SAVE THE SHIP! — Reference Adoption Blueprint

**Version:** 1.0 (23 November 2026)  
**Status:** DRAFT FOR OWNER/PM REVIEW; documentation-only research; **not authorization to implement**  
**Reference:** `https://github.com/ikhwandika/dont-wake-the-baby-dev.git` **STRICTLY READ-ONLY**  
**Reference observed:** private GitHub repo, default `main`, actual REST HEAD `b1a0c10ebc9d89c311a02c5de2f6d475e02c1cb1` (`Merge PR #35: roadmap architecture, retention and monetization planning`, 2026-11-23T05:18:30Z). The snapshot is distinct from older commit references printed in some file headers.  
**SAVE THE SHIP! status:** Pre-production / Game Design Interview PAUSED; SYS-01 L1 Q01–Q22 LOCKED, SYS-01 L2 Q01–Q22 APPROVED, next Q23 Early Exit and AFK; repository `ikhwandika/save-the-ship-dev` created as PRIVATE; a documentation-only bootstrap is under review, with no game code authorized.  
**Integrity notice:** Repo inspection was read-only; no files/branches/commits/PRs in the reference repo were changed, nor was Roblox Studio touched.

**Owner architecture addendum (2026-11-23):** Owner has now explicitly approved **Option C — Hybrid Physical Sailing + Dynamic Visual Ocean** ("Setuju opsi c"), recorded in [ADR-001 Draft PR #2](https://github.com/ikhwandika/save-the-ship-dev/pull/2). This resolves the *choice of architecture direction* but **does not** close R-01/R-02/R-15 technical feasibility risks or complete R-03 legacy-document reconciliation. Both PRs are still unmerged, no game implementation is authorized, and the current interview remains paused at Q23.

## A. Reference Repository Findings — verified evidence

Inspected the actual GitHub default-branch tree through the connected GitHub integration (`GET` repository metadata, root, recursive tree, HEAD), and read selected canonical paths. **Paths and observations below concern Don't Wake the Baby!, not the proposed implementation of SAVE THE SHIP!.**

| ID | Evidence inspected (relative to reference repo root) | Observed practice | Finding for SAVE THE SHIP! |
|---|---|---|---|
| REF-01 | [`Dont_Wake_The_Baby_DevKit_v1/README_START_HERE.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/README_START_HERE.md) | Detailed current checkpoint, minimum agent reading contract, source-of-truth tiers, flags/QA caveats | **Adopt a compact resume README**; avoid the extensive operational repetition apparent in long reference README. |
| REF-02 | [`docs/10_AI_GOVERNANCE.md` §2, §4, §12](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/10_AI_GOVERNANCE.md) | READ → INVENTORY → PLAN → BACKUP → IMPLEMENT → WIRE → TEST → AUDIT → STOP; explicit **12-rule micro-scope protocol** | Adopt with only game-specific QA substitutions; no automatic next phase. |
| REF-03 | [`docs/37_REVISED_VERTICAL_SLICE_AND_MICRO_PHASE_ROADMAP.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/37_REVISED_VERTICAL_SLICE_AND_MICRO_PHASE_ROADMAP.md) | `DR2-00..36`, **41-node dependency DAG**, independently gated phases, vertical slice before expansion | Adopt dependency graph & phase gates; **do not inherit** 41-node count, nodes or schedule. |
| REF-04 | [`docs/41_PRODUCTION_TO_PUBLISH_MICRO_PHASE_ROADMAP.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/41_PRODUCTION_TO_PUBLISH_MICRO_PHASE_ROADMAP.md) | Post-VS release readiness; one deliverable per child, `EL-Tnn-A/B/C/D`, per-phase DoR/DoD | Adopt asset/model child gates and separate release ops; **avoid creating an excessive 68-task backlog** before fun gate. |
| REF-05 | [`docs/12_RISKS_AND_DECISIONS.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/12_RISKS_AND_DECISIONS.md) | Versioned decision IDs, open risk IDs, mitigation/owner/phase, formal CR trail | Adopt one canonical decision register and one risk register with exact approval lineage. |
| REF-06 | [`docs/40_LAUNCH_PRODUCT_CONTRACT_AND_OWNER_DECISIONS.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/40_LAUNCH_PRODUCT_CONTRACT_AND_OWNER_DECISIONS.md) | Owner choices are recorded with affected gates; design approval explicitly not implementation | Adapt; SAVE THE SHIP! has 22 L1 + 22 L2 decisions and unresolved next Q23. |
| REF-07 | [`docs/46_DOCUMENT_AUTHORITY_AND_ARCHIVE_AUDIT.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/46_DOCUMENT_AUTHORITY_AND_ARCHIVE_AUDIT.md) | Archive before deleting; move historically obsolete PRD/charter to `archive/preproduction`, verify links; prevent old prompts from being executed | Adopt single active pointer + **archive firewall**, minimize stale active documents. |
| REF-08 | [`prompts/PROMPT_INDEX.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/prompts/PROMPT_INDEX.md) | Old prompts archived; new prompts must identify exact phase, read contract and stop gate | Adopt an agent entry point, but avoid copy/paste of DWTB game code or outdated prompts. |
| REF-09 | [`docs/09_QA_AND_PLAYTEST.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/09_QA_AND_PLAYTEST.md) and [`docs/17_VERTICAL_SLICE_TEST_PLAN.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/17_VERTICAL_SLICE_TEST_PLAN.md) | Test IDs, environment/matrix, server/mobile/security/perf, blind human GO; device emulator ≠ real-phone FPS | Adopt evidence and blind player gates. Numeric DWTB thresholds are **reference**, not accepted SAVE THE SHIP! KPIs. |
| REF-10 | [`docs/43_ASSET_PRODUCTION_MASTER_PLAN.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/43_ASSET_PRODUCTION_MASTER_PLAN.md) and [`docs/44_ASSET_READINESS_AUDIT_AND_EXECUTION_PACKETS.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/44_ASSET_READINESS_AUDIT_AND_EXECUTION_PACKETS.md) | Asset manifest/rights/provenance/source/export/import QA, 37 narrow presentation packets; tool readiness is checked at execution, not presumed | Adopt packet discipline and rights ledger; create ONLY ship-specific assets when needed. |
| REF-11 | [`docs/06_UI_UX.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/06_UI_UX.md), [`docs/07_ART_AUDIO_ASSETS.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/07_ART_AUDIO_ASSETS.md) | Current UI and art direction separated from game rules and tool pipeline; mobile-first guidelines | Adopt separation, not nursery aesthetic, collectible toy UI or pipeline assumptions. |
| REF-12 | [`src/ServerScriptService/Services/`](https://github.com/ikhwandika/dont-wake-the-baby-dev/tree/main/src/ServerScriptService/Services) and [`src/ReplicatedStorage/Shared/`](https://github.com/ikhwandika/dont-wake-the-baby-dev/tree/main/src/ReplicatedStorage/Shared) | Service/controller and shared config/enums layout; tree includes large files e.g. `BabyAIService.luau` (~118 kB), `RoundService.luau` (~104 kB), `NoiseService.luau` (~85 kB) | Adopt modular responsibility boundaries, **do not copy implementation**; consider module-size/complexity audit *before* authorizing refactor. Size alone does not prove a defect. |
| REF-13 | [`docs/48_DESIGN_CONSISTENCY_RECONCILIATION_2026-11-23.md`](https://github.com/ikhwandika/dont-wake-the-baby-dev/blob/main/Dont_Wake_The_Baby_DevKit_v1/docs/48_DESIGN_CONSISTENCY_RECONCILIATION_2026-11-23.md) | New owner choices logged while QA, implementation and price tuning remain pending | Adopt distinct `DESIGN APPROVED`, `IMPLEMENTED`, `QA VERIFIED` states. |
| REF-14 | [`docs/archive/`](https://github.com/ikhwandika/dont-wake-the-baby-dev/tree/main/Dont_Wake_The_Baby_DevKit_v1/docs/archive) and [`prompts/archive/`](https://github.com/ikhwandika/dont-wake-the-baby-dev/tree/main/Dont_Wake_The_Baby_DevKit_v1/prompts/archive) | Historical documents preserved separately; explicitly not execution authority | Adopt. Do not move/delete old SAVE files without migration/CR. |

**Direct evidence limits:** This audit inspected source documentation and the repository tree, **not** live Roblox Studio, private asset binaries, Creator Hub, actual mobile hardware, or current Antigravity MCP sessions. GitHub README/QA reports describe their own recorded test evidence; this review does **not** independently re-run those tests. GitHub branch protection/settings were not independently verified. No `default.project.json` file was observed in the inspected reference root; do not assume a Rojo↔Studio sync method is configured for this new project.

### Reference lessons that need improvement

1. **Active-authority sprawl.** The reference has many historical and current files with overlapping warnings. The README explicitly needs a multi-tier priority contract and docs/46 archival audit. SAVE THE SHIP! should have one clear status landing page, one active interview/decision authority and role-specific reading subsets rather than sending every AI agent 40+ documents.
2. **Risk of ever-growing phase count.** 41 DAG nodes + 37 internal art packets + many post-VS child tasks prove discipline, but adopting similar counts before validating a 6–8-minute core loop would be planning overhead, not value. Generate only near-term phases; retain later work as milestone-level proposals.
3. **Isolated QA != integrated QA.** Reference itself distinguishes merged modules, synthetic tests, 2-client smoke, hardware-blocked 3/4-client matrix, owner attestation, and final E2E/human playtest. This distinction is mandatory for SAVE THE SHIP!, especially moving-deck physics.
4. **Large service complexity.** Service separation exists, but some individual services are large. Recommend interface contracts and responsibility/size review; avoid preventive rewrite until a specific maintainability or QA problem is demonstrated.
5. **Scope drift through document approval.** Numerous proposed post-VS systems remain gated in reference. SAVE THE SHIP! must be explicit that discussing fire, sea monsters, economy or heroic recovery does not mean authorizing any of them for the VS.

## B. Adoption Matrix (practice → adopt/adapt/exclude)

| Practice | Reference finding | Decision | SAVE THE SHIP! application |
|---|---|---|---|
| README resume checkpoint | Ref README §2/§3 | **ADAPT** | A short `README_START_HERE.md`: current next ID, authoritative links, current blockers, last approved decision. |
| Source-of-truth hierarchy | Ref README, docs/46 | **ADOPT** | Owner choice > decision register & approved specs > approved phase scope > test evidence; observed code/Studio is truth of implementation, not design authorization. |
| Design decision IDs | Ref docs/12, docs/40 | **ADOPT** | `SYS-XX-Ln-Qnn`, approval status, date, scope, dependencies, CR history. |
| Risk IDs and owner | Ref docs/12 | **ADOPT** | One risk table with P/I, mitigations, evidence gate; moving ship top P0/P1. |
| One-deliverable micro-phase | Ref docs/10 §12 | **ADOPT** | Explicit in/out, 1–2 owner modules preferred, rollback and acceptance per phase. |
| 41-node roadmap | Ref docs/37 | **EXCLUDE literal structure** | Create STS-specific dependency graph only after core game and tech feasibility sign-off. |
| Early greybox/feasibility | Ref docs/37 DR2-12 | **ADAPT** | First technical spike should prove actual moving deck + 1–4 players + repair station. |
| QA status layers | Ref docs/10, docs/09 | **ADOPT** | DESIGN APPROVED / IMPLEMENTED / SYNTHETIC QA / INTEGRATION QA / REAL-DEVICE QA / HUMAN FUN PASS. |
| 5 blind human sessions | Ref docs/17 | **ADAPT** | Minimum sample size/criteria for STS require Owner approval; independent human testing nonnegotiable. |
| Mobile 30 FPS target | Ref docs/09 | **PROPOSED**, not inherited | Select target hardware, profiler budget, and actual-device FPS gate in SYS-16. |
| Fixed asset packet discipline | Ref docs/43, docs/44 | **ADOPT** | Brief → concept → model/source → optimized Roblox import → gameplay-safe QA; one asset deliverable. |
| UI pipeline/tooling | Ref docs/06/07/10 | **ADAPT** | Mobile bridge/helm/repair/evac UI; test current Figma/RbxUiStudio/MCP skills before use; no assumption installed. |
| Versioned archive | Ref docs/46 | **ADOPT** | `/docs/archive/` read-only historical material, no executable old prompts; link checks before move. |
| Feature flags and rollback | Ref docs/10, README | **ADAPT** | Flags only for risky optional systems when justified; never flip production without PM gate. |
| Git short-lived branch/PR | Ref docs/10 §6 | **ADOPT** | `docs/...`, `feat/...`, `fix/...`; evidence attached; no direct production publish; owner review merge. |
| Secure data transactions | Ref docs/09/12/35 | **ADAPT** | Server-authoritative stars/rewards; future DataStore only when earned progression is approved. No DWTB toy schema. |
| Synchronized game architecture | Ref src modules | **ADAPT** | Define Voyage/Round, Navigation, Damage, Repair, Disaster, Crew, Evac contracts; no monolith. |
| Asset concepts / Baby code / toy economy | Genre specific | **EXCLUDE** | Never copy mechanics, proprietary assets, AI logic or coin schema from reference. |
| Paid gameplay advantages | Reference contains open post-launch CR | **EXCLUDE inheritance** | STS L1-Q12 currently says no pay-to-win; any change requires explicit Owner CR and policy/fairness review. |

## C. Recommended Documentation Architecture (lean source-of-truth)

**Do not build every file at once.** The starter package contains five core documentation files plus two procedural templates. Additional documents below should be created only when their owning system is ready for review. Use distinct purposes and links rather than copying the same decision repeatedly. The blueprint itself is DRAFT; the proposed future structure is not yet Owner-approved.

| Repository path | Purpose / document owner | Current status | Dependencies |
|---|---|---|---|
| `README_START_HERE.md` | Short checkpoint and authority pointer; PM | **IN STARTER PACKAGE** — index, not approval | Current interview register |
| `AGENTS.md` | Minimum agent read-only, STOP and source-of-truth rules; PM | **IN STARTER PACKAGE** — operating guardrail | Owner directive |
| `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md` | **Canonical** interview decisions Q01–Q22, unresolved Q23, design banks; Designer | **IN STARTER PACKAGE** — approved entries active, question banks proposed | Owner choices |
| `docs/02_REFERENCE_ADOPTION_BLUEPRINT_v1_0.md` | This source-verified comparison and recommended adoption; PM | **IN STARTER PACKAGE — DRAFT** | DWTB repo inspection |
| `docs/03_AI_GOVERNANCE_DRAFT.md` | Agent roles, git/PR, DoR/DoD, micro-phase stop policy; PM | **IN STARTER PACKAGE — DRAFT** | Owner governance approval |
| `docs/04_MICRO_PHASE_PACKET_TEMPLATE.md` | Standard one-deliverable plan + acceptance + rollback; PM | **IN STARTER PACKAGE — TEMPLATE** | Governance |
| `docs/05_GITHUB_REPOSITORY_SETUP.md` | Remote repo creation and verification runbook; Owner | **IN STARTER PACKAGE — PROCEDURAL** | GitHub repo creation permission |
| `docs/06_PROJECT_CHARTER_AND_PRD.md` | Vision, target audience, constraints, requirements, product KPIs; Director | **PROPOSED — NOT CREATED** | System signoff and target-user research |
| `docs/07_MASTER_GDD.md` | Consolidated core loop, disaster/damage/repair/evacuation, UX and outcomes; Designer | **PROPOSED — NOT CREATED** | Interview signoffs |
| `docs/08_TECHNICAL_ARCHITECTURE.md` | Moving ship ADR, networking, server authority, modular boundaries, save/data; Tech PM | **PROPOSED — NOT CREATED** | SYS-02/15/16, spike evidence |
| `docs/09_ROADMAP_AND_PHASES.md` | Dependency-safe milestones and microphase DAG; PM | **PROPOSED — NOT CREATED** | GDD, spike and scope gate |
| `docs/10_QA_AND_PLAYTEST.md` | Functional, 1–4p, physics, mobile, security and human fun evidence; QA Lead | **PROPOSED — NOT CREATED** | PRD, system contracts |
| `docs/11_ASSET_UI_AUDIO_PRODUCTION.md` | Ship/environment layout, asset ledger, UI UX, rig/animations, audio, rights; Art/UX | **PROPOSED — NOT CREATED** | SYS-11/12/14/17 |
| `docs/12_ECONOMY_RETENTION_AND_MONETIZATION.md` | Career, replay motivation, free/premium constraints; Product Design | **DEFERRED — NOT CREATED** | Fun gate, SYS-13 |
| `docs/13_DECISIONS_RISKS_AND_CR.md` | Cross-project risk and CR index, links into canonical interview decisions; PM | **PROPOSED — NOT CREATED** | Active interview, architecture evidence |
| `docs/14_RELEASE_AND_OPERATIONS.md` | Staging, Alpha, publishing, live ops; Owner | **DEFERRED — NOT CREATED** | QA release readiness |

**Anti-duplication:** Design approvals live in `docs/01...` until signed domain contracts take over; risk and CR index links to each source decision rather than rewriting it. Assets, performance and monetization sections may live as GDD/technical appendices until actual complexity justifies a separate file. The starter has intentionally **no** `src/` or unapproved production roadmap.

### Source-of-truth and lifecycle rules

**Authority of requirements:** (1) latest explicit Owner approval/change request, (2) approved `SYS-XX-Ln-Qnn` and signed GDD/PRD/ADR in their own domains, (3) specifically authorized micro-phase packet, (4) proposals, archived history. **Authority of observed state:** Git HEAD + actual Studio place/version + live test logs are separate factual evidence and can contradict a design target; never mark a feature QA VERIFIED from a doc alone.

Document states: `PROPOSED`, `DRAFT`, `ACTIVE — DESIGN APPROVED`, `HISTORICAL/ARCHIVED`, `IMPLEMENTED` (source evidence), `QA VERIFIED` (actual runtime evidence), and `BLOCKED`. Use fields: ID, version, owner, status, source decisions, dependencies, last validated commit/place, changelog, links. No speculative source duplication.

## D. Proposed Development Governance

### Four actors / separation of authority

- **Owner:** final product/major design/CR approvals; repository settings, Creator Hub, credentials, releases, irreversible actions.
- **ChatGPT PM/Director:** interrogates design, recommends tradeoffs, checks traceability and readiness, reviews evidence. Does not code.
- **Antigravity Implementation Agent:** executes **only** authorized, precisely bounded packets; reports diffs/tests, never fabricates Studio operations.
- **Roblox Studio MCP:** tool for authorized Studio observation/mutation/tests, not proof of QA until exact observed logs/videos/measurements are preserved.

### Workflow

`INTERVIEW → DESIGN SIGNOFF → PHASE PLAN → OWNER/PM GO → BACKUP → IMPLEMENT IN ISOLATION → GIT/ROBLOX SYNC VERIFY → QA → REVIEW/PR → OWNER MERGE/ACCEPT → STOP`

Each micro-phase **exactly ONE primary deliverable**, preferably 1–2 owned services/assets. Packet must include ID, objective, scope/inclusions, exclusions, dependencies/DoR, expected files, implementation rules, tests (Solo + multiplayer + mobile as relevant), observed evidence requirements, rollback/tag/Studio place backup, exact DoD, and STOP gate. No unrelated refactor, world rebuild, data write, unapproved plugins or monetization.

**Git proposal:** private `ikhwandika/save-the-ship-dev`, default `main`, short-lived branches `docs/<id>`, `feat/<id>`, `fix/<id>`, `spike/<id>`; PR with linked Decision/Phase/Test IDs, changed paths, actual evidence, risk deltas, rollback instructions. Do not force-push protected branches. GitHub branch protection/ruleset is **not yet verified or configured**.

**Evidence labels:** `NOT STARTED`, `SPEC APPROVED`, `IMPLEMENTED — UNVERIFIED`, `SYNTHETIC QA PASS`, `MULTI-CLIENT QA PASS`, `REAL-DEVICE PERF PASS`, `BLIND-HUMAN FUN PASS`, `BLOCKED`, `DEFERRED`. These are not interchangeable.

### Dependencies and correct starting order

1. Finish and ratify SYS-01 L2, L3 and minimum relevant cross-system decisions (interview currently deliberately PAUSED at Q23 for repo/governance). No giant full build authorization.
2. **Priority technical risk**: hybrid moving ship feasibility spike **after Owner approves that micro-phase**; prototype must test actual world translation, heading/roll, 1/2/4 crew walking/jumping, station operation, steering, latency, mobile FPS; measured PASS/FAIL, no fallback change without Owner CR.
3. Contract interactions: navigation ↔ damage ↔ repair ↔ Disaster Director ↔ evacuation ↔ results; each state/event server authority and no double terminal outcome.
4. Greybox Harbor Delivery first, then representative co-op crisis loop. **Human fun gate** before expanding disasters, fancy assets or progression.
5. Integrate UI/audio/asset polish after core proof (subject to minimum playtest presentation needed for accurate evaluation); then persistent career, monetization decisions, performance/security regression, Alpha, release gates.

### QA and optimization gates

- Isolated unit/synthetic validation proves one function, not an entire multiplayer system.
- Test matrix: 1p/2p/4p, real Roblox multi-client and lag/reconnect, ship moving/turning/roll/pitch, deck+interior walk/jump/station use, hazard cleanup/round reset, terminal tie=PONR, star/eligible crew, anti-stall vs engine damage, UI touch/PC, actual low-end phone FPS/memory/network. Numbers are TBD by owner.
- Design fun proof: comprehension without verbal coaching; repair not tedious; navigation significant; teammates actually help; near-loss recovery creates memorable moments; players voluntarily replay; observe, don't infer.
- Security: validate remotes, distance, state/role, rate limits, ownership and authoritative transformations, idempotent results and rewards, separate staging DataStores. No live production DataStore tests.
- Art: source/export license evidence, playable-greybox parity, device-specific LOD budgets; present collision should not change due to cosmetic VFX.

### DoR / DoD / stop

**Definition of Ready:** owner-approved decision refs + one bounded deliverable + dependencies passed + existing source/Studio state verified + owned paths + baseline/rollback + QA recipe + no conflicts/unreviewed CR.  
**Definition of Done:** intended behavior verified in exact environment, evidence archived, no P0/P1 defects, regression tests, measured performance as required, PR/changed paths reviewed, rollback viable, PM signoff.  
**STOP:** agent reports results and waits; next phase needs new GO. No automated chain.

## E. Game Design Interview Gap Analysis

Source of known approvals: `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md` (starter package), which reconstructs SYS-01 L1 Q01–Q22 LOCKED and L2 Q01–Q22 APPROVED. Other system question banks are **PROPOSED**, not owner decisions.

| Priority | Open interview/design gap | Why it blocks/affects production | Owning place |
|---|---|---|---|
| P0 | Q23 AFK, early exit, legitimate disconnect vs roster fairness | Impacts stars, solo scaling, ABORTED abuse | SYS-01-L2-Q23; SYS-08/10 |
| P0 | Evacuation eligibility/reconnect timing and simultaneous end outcomes | 5 stars must be determined exactly once | SYS-01 L2 Q24+; SYS-08/09/15 |
| P0 | Technical feasibility and movement controller implementation | Moving deck invalidates legacy anchored architecture and impacts all stations | SYS-02/11/15/16 + prototype gate |
| P0 | Formal change/architecture reconciliation with `SAVE_THE_SHIP_Master_Development_v1_1.md` | Legacy ADR-01 uses anchored stationary deck + virtual navigation; violates L2-Q10 | PM ADR/CR before technical plan |
| P1 | Exact voyage/docking/route guard tolerances and recovery | Prevent softlocks, exploits and unjustified wins | SYS-01 L3 + SYS-02 |
| P1 | Flooding, engine, pump, repair, hazard minimal representative mechanics | Determines if co-op loop is fun, solo feasible | SYS-03/04/05/06/07 |
| P1 | Real device profile and perf thresholds | Mesh ocean, motion and multiplayer physics may not scale | SYS-15/16/18 |
| P1 | Layout/repair traversal/evac route at tilt | Players could clip/slide or become trapped during PONR | SYS-11/08 |
| P1 | Minimal VS acceptance and player research criteria | Protects against scope creep | SYS-18 |
| P2 | Career retention and cosmetics, without pay-to-win drift | Cannot justify economy until fun measured | SYS-13 |
| P2 | Monetization options and applicable Roblox rules | Existing L1 no-P2W baseline; new paid advantages require CR | SYS-13, Owner |
| P2 | Audio/asset/UI content tiers | Must support gameplay readability without derailing prototype | SYS-12/14/17 |

**Design contradiction:** The new owner directive mentions evaluating paid convenience/gameplay advantages, while current SYS-01 L1-Q12 states persistent career without P2W advantage. Treat paid advantages as **PROPOSED/CR REQUIRED**, not automatically approved. Monetization plans are not the immediate blocker.  
**Scope ambiguity:** The name and numbering SYS-03–SYS-18 remain PROPOSED except explicitly historical SYS-02 Navigation, SYS-11 Ship & Environment and SYS-14 cinematic follow-up. Confirm the catalog once before SYS-02 interview; do not assume all bank entries have approval.

## F. Risks and Recommendations (priority-ranked)

| Risk | Severity | Owner / needed evidence | Director recommendation |
|---|---|---|---|
| Moving deck/avatar sync on Roblox | **CRITICAL** | SYS-02/15/16, measured 1–4p spike + real mobile | No large map/repair build until credible moving-ship spike passes. |
| Legacy anchored architecture conflicts with Q10 | **CRITICAL** | PM ADR/CR diff and signoff | Supersede implementation assumptions explicitly; preserve old file in archive. |
| 6–8 minute route too static or too hectic | HIGH | SYS-01/02/04/18, playtest telemetry | Balance distance/route speed, hazards and recovery windows, not hidden speed boosts. |
| Results/Roster/rating exploit | HIGH | SYS-01/08/09/10/15 QA edge matrix | Eligible roster, finalization atomic, PONR tie priority, multi-client replay tests. |
| Overengineering before proof of fun | HIGH | PM scoped roadmap, blind novice test | Limit VS to single Harbor Delivery Normal 1–4p. |
| Excessive governance documents | HIGH | PM README/source-of-truth validation | Lean 13-doc architecture; one active authority per domain. |
| Mobile perf/visual water cost | HIGH | SYS-16/17 hardware profile | Start lightweight mesh ocean, budgets from profiler, no real-fluid simulation. |
| AI-agent uncontrolled changes | HIGH | Git diff, phase packet, rollback, owner audit | Read-only default, PR only, STOP on new work, no production publishing. |
| Missing proof treated as PASS | HIGH | Observed Studio, device and QA logs | Separate docs-only approval, synthetic QA and real-client verification. |

## G. Next Recommended Action — exactly one bounded task

**NEXT: SETUP-REPO-01 — Owner review and acceptance of documentation-only Draft PR #1.**

- **Verified repo:** `ikhwandika/save-the-ship-dev` was created PRIVATE after the initial inspection; default branch `main` initialized with `README_START_HERE.md` (commit `dad7d560b9bee1a0ae959e5db131ac7de178b9d3`).
- **In scope:** review [Draft PR #1](https://github.com/ikhwandika/save-the-ship-dev/pull/1) for the canonical nine-file documentation bootstrap, including `docs/01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md`, this blueprint, agent contract and governance draft. Verify main/branch identities and actual remote file readback; request changes or approve for merge.
- **Explicit exclusions:** no Roblox Studio changes, no scripts, no place publication, no cloned DWTB implementation, no PR merge into reference repo, no game-feature spec signoff beyond Q22.
- **Acceptance:** private repository accessible, Draft PR files and links audited, Q22 appears as APPROVED and Q23 PAUSED, no gameplay/code/Studio/Creator Hub/DataStore mutation, reference repository untouched, Owner explicitly decides whether to merge. Governance blueprint remains DRAFT until separately ratified.
- **Status:** `REPOSITORY CREATED / DOCS PR #1 OPEN — DRAFT / PENDING OWNER REVIEW`. Initial repository creation and branch upload have already occurred. **No merge and no gameplay implementation authorized.**

**After SETUP-REPO-01:** Owner may approve governance separately, then explicitly resume SYS-01-L2-Q23. The legacy anchored-ship architecture must be reconciled by Owner-approved ADR/CR before moving-ship-dependent implementation; the feasibility spike itself requires its own authorization. This is not permission for any automatic game implementation.