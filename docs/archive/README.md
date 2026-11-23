# Historical Documentation

Historical records provide provenance. Active sailing and ocean design follows SYS-01-L2-Q10 and [ADR-001 Option C](https://github.com/ikhwandika/save-the-ship-dev/pull/2), approved by the Owner on 2026-11-23.

## Master Development v1.1 impact record

| Legacy reference | Disposition under ADR-001 |
|---|---|
| ADR-01 | Supersede the stationary authoritative interior, fixed collision deck, virtual course and moving sea/reef illusion. The ship's position and heading change in world space. Deck stability, interactions and replication require validation. |
| D-019 | Supersede three-lane virtual navigation as the architecture baseline. Plan steering, routing, reef encounters and docking around the actual ship transform. |
| DEC-02 | Supersede the static collision workaround. Evaluate movement adapters and character stability in a separately authorized spike. |
| P-1 | Retain as historical anchored-ship proof criteria. Use ADR-001's moving-deck validation plan for the active target. |
| ADR-02 through ADR-05 | Preserve the existing design intent for numeric compartment flooding, allowlisted Remote inputs, bounded feature flags and modular responsibilities. Gameplay tuning and final ownership remain subject to their own reviews. |

Ship motion and gameplay authority stay on the server, with bounded wave sampling and controlled buoyancy. The client owns ocean rendering and quality tiers. R-01, R-02 and R-15 remain open pending technical evidence.

**Source preservation:** The original `SAVE_THE_SHIP_Master_Development_v1_1.md` dated 20 Nov 2026 is identified in the existing interview and ADR but was unavailable in the repository and workspace during reconciliation. This index records documented impacts. Add the original verbatim and verify its provenance when available. R-03 active documentation alignment is complete. Historical source preservation remains open.
