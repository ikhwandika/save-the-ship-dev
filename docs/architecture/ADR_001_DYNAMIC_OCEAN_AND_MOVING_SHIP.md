> **STATUS: REVALIDATED — PROPOSED FOR OWNER APPROVAL (2026-12-15)**  
> **GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
> **Revalidation Addendum (2026-12-15):** Revalidated against the completed 48-decision GDI (`GDI-L2-Q01`, `L2-Q02`, `L3-Q03`, `L3-Q06`, `L4-Q04`, `L5-Q03`).  
> - **Multi-Place Isolation (`GDI-L5-Q03`, `ADR-002`):** Moving-ship simulation runs inside an isolated `ReserveServer` Gameplay Place (1 ship, **1–6 players**), reducing physics & replication contention.
> - **Full Uncapped Ragdoll & Anti-Clipping Envelope (`GDI-L3-Q03`, `RSK-05`):** Because characters can ragdoll/slide freely on tilted decks, the ship hull & interior MUST include an **Anti-Clipping Safety Envelope** (thickened invisible collision shells + ship-relative OOB recovery fallback) so ragdolling players never clip into the ocean void.
> - **PC-First Visuals + Mobile Low-Settings (`GDI-L3-Q06`, `RSK-06`):** Client ocean rendering supports aggressive Low-Settings downgrades on mobile while keeping gameplay hazard signals (3D icons, simplified water plane, fire/leak indicators) 100% visible.
> - **Direct VS Build Override (`GDI-L4-Q04`):** The Owner waived the separate pre-VS spike phase (`SPIKE-SAIL-01`). Moving-ship + ragdoll stability is built and verified directly in **`VS-02`** of [`VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md`](../roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md), retaining an explicit fallback switch to anchored-deck/moving-world if fatal clipping/desync occurs.  
> *(The historical 2026-11-23 ADR-001 text below is preserved for provenance; pre-reset `SYS-01` references therein are `SUPERSEDED`.)*

---

# ADR-001 — Hybrid Physical Sailing & Dynamic Ocean Architecture

**Project:** SAVE THE SHIP!  
**Status:** **REVALIDATED — PROPOSED FOR OWNER APPROVAL (Aligned with GDI-L2-Q01, L3-Q03, L3-Q06, L4-Q04, L5-Q03)**  
**Date:** 2026-11-23  
**Owner:** Project Owner (final decision); Game Director / Technical PM (proposal)  
**Type:** Architecture Decision Record + risk mitigation plan; **DOCUMENTATION ONLY**  
**Owner decision:** 2026-11-23, explicit approval: "Setuju opsi c" in SAVE THE SHIP! architecture decision conversation. Scope: Option C, dynamic visual ocean, scoped supersession of legacy static-ship/3-lane assumptions. Implementation requires a separate execution GO. The Owner subsequently authorized the documentation merges.  
**Source decision:** SYS-01-L2-Q10 **APPROVED DESIGN — TECH VALIDATION PENDING**, SYS-01-L2-Q11–Q18 and SYS-01-L1-Q04/Q09/Q21.  
**Dependency:** [Master Interview v2.1](01_MASTER_GAME_DESIGN_INTERVIEW_v2_1.md), established by PR #1. The Owner’s explicit decision is the approval record.

## 1. Problem to solve / factual baseline

The previously drafted `SAVE_THE_SHIP_Master_Development_v1_1.md` (20 Nov 2026; outside this new GitHub repo) prescribes:
- **ADR-01** stationary authoritative interior, anchored collision deck, `VirtualCourseState` and moving sea/reef illusion.
- **D-019** starting 3-lane abstract navigation instead of physical ship movement.
- **DEC-02** keep static collision deck and virtual voyage to avoid avatar drift.
- Previous `P-1` measures an **anchored-ship** proof, not the newly approved moving-ship concept.

Owner later approved SYS-01-L2-Q10: **ship world position AND heading actually move** based on steering/throttle. Mesh ocean, simulated/controlled buoyancy and no mandatory Terrain Water. It is a DESIGN decision, not proof of Studio feasibility.

**OWNER-APPROVED architecture supersession scope (see [legacy impact and provenance](archive/README.md)):** replace legacy ADR-01/D-019/DEC-02 and only moving/route/reef assumptions that depend on a static deck. Preserve historical source unchanged as evidence, and **retain relevant separate contracts**: server-authoritative validation, numeric flood-by-compartment model (ADR-02 until its own design review), whitelist Remote input (ADR-03), bounded feature flags (ADR-04), and modular service responsibilities (ADR-05, subject to service ownership review). No old numerical flood limit automatically becomes a newly approved gameplay value.

## 2. Choice and Director recommendation

| Option | Description | Benefits | Major risk |
|---|---|---|---|
| A — Stationary illusion | Anchored deck, virtual lanes, visual scenery motion. | Easier walking, network and mobile | **Conflicts with approved L2-Q10; cannot adopt without Owner CR.** |
| B — Fully physical fluid vessel | Real-time water-fluid interaction, unbounded ship physics. | High simulation ambition | Excessive multiplayer/mobile cost, instability, unnecessary for co-op repair. |
| **C — Hybrid Physical Sailing + Dynamic Visual Ocean (OWNER APPROVED)** | Actual moving ship; authoritative simplified navigation/physics; dynamic ocean rendered on clients; deterministic wave sampling and capped buoyancy/roll. | Genuine steering + stable co-op gameplay + controllable visual cost | Moving deck/avatar sync still requires a measured spike. |

**OWNER APPROVED ADR decision:** Option C for the **target architecture**, including actual world-space sailing, authoritative simplified ship movement, Dynamic Visual Ocean, deterministic/bounded wave sampling and controlled buoyancy. **Physics implementation is NOT validated or selected.** This approval supersedes conflicting legacy static-deck/3-lane *architecture direction* only; active documentation follows this decision. The historical source is tracked for preservation when available.

## 3. Layered architecture — clear simulation boundaries

1. **Voyage/Nav State (server authority)**: holds ship world transform (position/heading), speed/throttle/steering, active phase, route validity and obstacle/arrival checks. No client may claim final transform, hit or docking outcome. Roblox's 2026 server-authority features may be investigated, but actual availability/behavior in the target test place must be verified rather than assumed.
2. **Ship Movement Adapter (implementation selected by spike)**: moves an actual ship in world space, respecting physics/character stability. **Candidate A:** non-anchored rigid assembly with welded decks/stations, constraint-based movement and conservative server physics ownership. **Candidate B:** server-driven kinematic moving collision shell with explicitly engineered character carrying and replication smoothing. Compare empirically, never assume `PivotTo()` automatically carries walking avatars.
3. **Wave State/Sampler (shared numerical contract; server decides gameplay)**: deterministic analytical wave height/slope from bounded parameters (seed, time, wind/storm state) used for approximate buoyancy/tilt at a few ship sample locations. Gerstner-like waves are an **option**, not an approved specific algorithm. This is **not** full liquid physics.
4. **Ocean Renderer (client cosmetics)**: a local animated mesh around the viewing area/ship, coarse far horizon and tiered LOD. First candidate: skinned MeshPart / bones or other cheap mesh-based wave animation. `EditableMesh` is **conditional**, not a requirement: device memory budgets and enabling/access permissions must be checked. Never stream per-vertex wave positions from server or create thousands of replicated water parts.
5. **Controlled Seakeeping (server gameplay)**: finite, capped pitch/roll/heave response from wave samples. Smooth changes, clamp extreme tilts, separate accessibility camera motion from actual walkable deck physics. In Vertical Slice, prefer mild/medium motion and readable storm telegraph; extreme capsize behavior requires its own approved phase.
6. **Ship Damage/Flooding (server numeric)**: impact/hull leak creates compartment flood state; no assumption that rendered ocean physically flows into interior. Client-local water visuals follow server flood values. No per-droplet network physics.
7. **Interaction & Character Safety**: repair panels/helm/escape stations remain aligned with moving ship, server revalidates distance/phase/station IDs. Character walk/jump/land/interact must work while cruising, turning, accelerating and after an interruption. No welded or teleported character shortcut without rigorous QA and approved UX.
8. **Networking**: server-authoritative ship and damage; client input is *intent*, rate/type/phase/location checked. Physics network ownership must be inspected; `SetNetworkOwner(nil)` can improve trust but may add jitter. Ownership/latency/replication strategy chosen after measured 1/2/4-client experiments.
9. **Mobile safety**: simple far-water, limited transparency/foam/particles, skinned/mesh animation near camera only, static fallback visuals and reduced wave-detail tier. Changing quality tier must **not change server wave mechanics, ship route or failure outcome**.

### 3.1 Dynamic Ocean design contract — what it IS and IS NOT

**IS:** bounded procedural/dynamic ocean **visuals**, wave height/slope sampler, storm presets, horizon/fog/foam feedback, local mesh movement and small controlled ship response. Ocean visual and mathematical sample may use the same bounded parameters/time base but are not guaranteed pixel-perfect under latency.

**NOT:** full water volume, voxel Terrain Water requirement, accurate hydrodynamics, unlimited ocean geometry, physical water particles, full ship destruction or infinite storm physics. No entire-ocean replicated collision mesh. In early spike, a flat sea visual placeholder is acceptable while proving the moving deck.

**Illustrative quality levels (PROPOSED; not locked):** LOW = coarse local animated wave/limited foam/static horizon; MEDIUM = standard near-ship wave visuals + foam/particles budget; HIGH = more detailed local shading/wave deformation without different ship gameplay. Verify wave mesh/bone counts and distance LOD on real devices before selecting values.

### 3.2 Why physical vessel is the highest-risk dependency

Roblox uses distributed physics; client ownership of physics parts can be exploited or desynchronize. Server-owned non-anchored assemblies may be less responsive and more jittery on clients. Moving an anchored model with `PivotTo` changes transform but is **not evidence** that characters stay attached to a deck during turns. Modern mover constraints such as `AlignPosition`, `AlignOrientation`, `LinearVelocity` and `VectorForce` are valid **candidates**, not a universal solution. Dedicated test place and actual 1/2/4 clients are mandatory.

## 4. Decision gate: narrow micro-phases; no implementation yet

**No spike is authorized by this proposal.** Start only after Owner separately approves a specific task packet and Antigravity preflight/rollback.

| Proposed task | ONE primary deliverable | Explicit exclusions | Required evidence |
|---|---|---|---|
| **ADR-001** (this document) | Reconcile/decide sailing/ocean architecture | No Studio mutation, no gameplay code | Owner selects option and approves the supersession scope |
| **SPIKE-SAIL-01** | Disposable real-world moving-deck test rig with one character/station | No ocean procedural mesh, damage, flooding, full ship art, release | Ship world pos+heading changes; stable walk/jump/interact; logs |
| **SPIKE-SAIL-02 (conditional)** | Second movement method **only if** first fails design thresholds | No unrelated systems | Side-by-side movement stability, replication and cost evidence |
| **SPIKE-OCEAN-01** | One client-rendered dynamic ocean visual layer | No server ship gameplay changes, flood/impact mechanics | Real-device LOD/memory/FPS + visual quality evidence |
| **SPIKE-WAVE-01** | Shared wave-sample to **capped ship pitch/roll/heave** contract | No full fluid simulation, capsize gameplay | Bounded response, stable deck interactions, repeatability |
| **QA-SAIL-INTEGRATION-01** | Integrated technical acceptance report | No feature expansion | 1/2/4-player multi-client, latency, Android baseline, 10-minute soak, security and rollback proof |

Do not require an expensive Ocean Renderer in order to start testing whether a moving ship can safely carry avatars. If movement fails and no candidate solution passes, STOP with **NO-GO / Owner CR required**, not an unauthorized anchored-ship fallback.

## 5. Provisional QA matrix / proposed acceptance

The test team must record device, Studio/place build, branch/commit, players, expected/observed, screenshots/recordings, frame rate, memory, network and source of actual evidence.

- 1, 2 and **4 human/player clients**: walk/jump while accelerating, braking, turning both directions, changing throttle; operate one repair station and helm during motion.
- Repeat exit/boarding, character respawn or recovery and disconnection/rejoin as applicable to approved roster rules. Avoid fatal falling-through-deck or unexplained violent impulse under expected sailing.
- Apply controlled wave sample across still water and storm preset; no client can spoof ship position, arrival, hazard hit, flood or wave severity.
- No unaudited performance collapse on baseline real mobile device. **30 FPS on a declared low-end Android** is a *proposed* starting QA target, not yet an Owner-approved performance budget.
- Verify 10-minute observation period, repeated tests, cleanup/no leak, ship resets to valid starting state, no new severe console errors.
- Track jitter/slip quantitatively if practical (relative player-versus-deck drift, unexpected falls, latency, simulation step timing); exact numeric pass thresholds **TBD by Owner/Tech QA**, do not invent PASS.
- No claiming Roblox Studio Device Emulator proves real phone performance; test actual Android/iOS device.

**GO condition:** all non-negotiable deck/input/security checks PASS with recorded real multi-client and mobile evidence. **PASS WITH RISK:** only manageable cosmetic/low-impact issues with accepted bounded follow-ups; no critical player fall/desync or security bypass. **NO-GO:** core walk/repair/steer on the moving deck unsafe or infeasible within mobile budget.

## 6. Risk disposition after writing this proposal

| Risk | Before | Now | Closure condition |
|---|---|---|---|
| R-01 moving deck/player slip/fall | OPEN | **OPEN — MITIGATION PROPOSED** | Accepted movement spike with 1/2/4 players, stable interactions and real-device checks |
| R-02 physics/network ownership/lag/exploit | OPEN | **OPEN — MITIGATION PROPOSED** | Server authority, ownership and latency/security validation passes |
| R-03 anchored legacy doc conflict | OPEN | **ACTIVE DOCS RECONCILED; SOURCE ARCHIVE OPEN** | Preserve and verify the original v1.1 when available. See the [impact record](archive/README.md). |
| R-15 mobile ocean performance | OPEN | **OPEN — LOD/QA PLAN PROPOSED** | Actual device performance evidence, documented graphics tiers |

**DO NOT mark technical risk CLOSED just because ADR-001 is accepted.** Acceptance resolves design ambiguity, not feasibility.

## 7. Official Roblox technical research references (checked 2026-11-23)

- Roblox [Network Ownership](https://create.roblox.com/docs/physics/network-ownership): automatic/explicit ownership, server ownership tradeoff and client-physics trust concerns.
- Roblox [Mover Constraints](https://create.roblox.com/docs/physics/mover-constraints): LinearVelocity, AlignPosition, AlignOrientation, VectorForce candidates.
- Roblox [EditableMesh](https://create.roblox.com/docs/reference/engine/classes/EditableMesh): runtime editing, required permissions for published experiences, client memory budgets.
- Roblox [Bone](https://create.roblox.com/docs/reference/engine/classes/Bone): skinned mesh transform options.
- Roblox [Design for Performance](https://create.roblox.com/docs/performance-optimization/design): low-end mobile memory, streaming, draw calls, real-device profiling.
- Roblox [Test on Hardware](https://create.roblox.com/docs/performance-optimization/test-on-hardware): actual client FPS, memory, ping tests.
- Roblox [Server Authority Model](https://create.roblox.com/docs/projects/server-authority): new platform capability to evaluate in actual Studio version; **not automatically an implemented feature**.

## 8. Owner sign-off / separate GO

**Owner decision recorded:** Option C explicitly approved for target architecture and scoped supersession of the legacy static-deck / 3-lane navigation assumptions. Dynamic Ocean remains primarily visual; physics techniques must still be tested. Approval authorizes documentation alignment only, not game code/Studio work.

- [x] **APPROVED by Owner, 2026-11-23 — "Setuju opsi c".**
- [ ] Technical feasibility verified (NOT YET).
- [x] Reconcile the active baseline and record legacy impact.
- [ ] Archive the unmodified historical source when available.
- [ ] Authorize SPIKE-SAIL-01 through a **separate** execution gate (NOT YET).

**Separate, later authorization required** to execute `SPIKE-SAIL-01`. Approval of this ADR never grants the implementation agent permission to start coding or to alter Roblox Studio.

**Production status:** PRE-PRODUCTION. The Owner authorized the documentation merges in sequence (#1, #2) and resumption at `SYS-01-L2-Q23`. R-01/R-02/R-15 await technical validation.

## 9. Approval amendment log

- **2026-11-23 — OWNER APPROVED Option C** (exact statement: "Setuju opsi c"). The chosen architecture and scoped legacy supersession are accepted at **DESIGN** level.
- The dynamic ocean renderer, ship controller, final wave math, mobile performance and physics replication remain **technical hypotheses** until independent spikes and acceptance evidence.
- **Roblox Studio, source game code, Creator Hub and DataStore changes** require separate execution authorization. Project proceeds only on separate explicit phase GO.
