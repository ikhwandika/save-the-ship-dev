# ADR-002 — Multi-Place Social Dock Lobby & Isolated Gameplay Place Architecture

**Project:** SAVE THE SHIP!  
**Status:** `PROPOSED FOR OWNER APPROVAL` (`GAME IMPLEMENTATION: NOT AUTHORIZED`)  
**Date:** 2026-12-15  
**Source Decisions:** `GDI-L5-Q03` (Multi-Place Lobby ↔ Gameplay + Persistent Party + 1-Tap Rematch), `GDI-L1-Q06` (1–6p), `GDI-L1-Q08` (10–15m), `GDI-L3-Q04` (Closed Round Roster + Reconnect Grace), `GDI-L5-Q01` (Friend Co-op), `GDI-L5-Q02` (<30s Onboarding)  
**Mitigated Risks:** `RSK-05`, `RSK-06`, `RSK-10`

---

## 1. Context & Problem

SAVE THE SHIP! runs **10–15 minute** expeditions (`GDI-L1-Q08`) for **1–6 players** (`GDI-L1-Q06`) with **Full Uncapped Ragdoll** physics (`GDI-L3-Q03`), **PC-First Visuals** (`GDI-L3-Q06`), and a **Closed Round Roster** (`GDI-L3-Q04`). Running multiple 10–15 minute ships inside one public server causes severe problems:
1. New players joining mid-round would wait up to 15 minutes (`GDI-L5-Q02`/`L5-Q03` failure).
2. Simulating multiple moving ships + ragdoll crews in one server degrades mobile FPS and physics stability (`RSK-05`, `RSK-06`).

---

## 2. Architectural Decision

Split the Roblox Universe into **two dedicated Places** connected via `TeleportService`:

### Place A — Social Dock Lobby Place
- **Capacity:** 20–30 players per server.
- **Responsibilities:**
  - Social gathering, cosmetic/ship showcase, `Invite Friend` (`SocialService`), party formation (1–6 players), Roblox Group & Code Redeem (`L5-Q07`), and post-VS Shop / Quests / Voyage Pass (`L5-Q04`, `L5-Q05`).
  - **Multi-Berth Boarding Docks:** Multiple fast-departure berths (<30s launch window) + 1-tap Solo/Quick Join so players never wait for another crew's 15-minute voyage.
- **No active ocean physics or ship crisis simulation** runs here.

### Place B — Gameplay Place (`TeleportService:ReserveServer`)
- **Capacity:** Strictly **1–6 players** (`Closed Round Roster`), 1 active ship, 1 expedition instance.
- **Responsibilities:**
  - Full `ADR-001` moving ship, ragdoll physics, 5 crisis systems, Pacing Director, PONR + Shared Lifeboat, and End-Screen Photo/Slapstick Awards.
  - **1-Tap Rematch:** At the end of a voyage, the surviving party can immediately trigger an **in-place round reset** ("Sail Again!") inside the same reserved Gameplay server without re-teleporting, or return to the Social Dock Lobby Place.

### Development Place Topology (Owner Decision — 2026-12-15)
- **Single Private Development Universe:** No separate Staging Experience is used during VS; development runs inside one Private Universe backed by Git `main` + Roblox Studio Version History.
- **Start Place (Place Induk):** Reserved cleanly for **Place A — Social Dock Lobby** (built in **`VS-09`**).
- **Gameplay Sub-Place (`SaveTheShip_Gameplay`):** Created inside the Universe from the start and used directly for **`VS-01` .. `VS-08`** (using a local *Studio Dev Start* bypass so Play Solo and Local Server testing work without `TeleportService:ReserveServer`, with zero migration rework when `VS-09` connects the Start Place).

---

## 3. Security, Resilience & Anti-Exploit Contract (`RSK-10`)

1. **Zero Trust on Client `TeleportData`:** Never trust client-supplied `TeleportData` for currency, permissions, difficulty unlocks, or VIP status. Pass only a signed/server-created `partyId` / `matchId` token validated via `MemoryStoreService` (short TTL) or server-authoritative `TeleportOptions` + DataStore (post-VS).
2. **Closed Round Roster & Reconnect Grace (`GDI-L3-Q04`):**
   - Gameplay Place locks the eligible `UserId` roster upon voyage departure.
   - Disconnected eligible players can rejoin the reserved server within the reconnect grace window (via Lobby "Rejoin Active Voyage" prompt backed by `MemoryStoreService` active-session pointer).
   - Non-eligible players attempting to join are rejected or returned safely to Lobby Place.
3. **Teleport Failure & Partial Arrival Handling:**
   - Wrap `TeleportAsync` with exponential retry/backoff on `TeleportInitFailed`.
   - Gameplay Place waits up to a bounded arrival timeout (e.g., 15–20s) for expected party members; if a member fails to arrive, start cleanly with arrived players and apply `Dynamic Crew Scaling` (`GDI-L2-Q11`).
4. **Telemetry (`GDI-L5-Q08`):** Track `LobbyBoarded`, `TeleportInitiated`, `GameplayArrived`, `TeleportFailed`, and `RematchTriggered` via `AnalyticsService`.
