# VS-09 — Start Place Social Dock Lobby & Multi-Place Integration Spec

**Status:** `LOCKED FOR VS-09 IMPLEMENTATION`  
**References:** [`ADR-002`](../architecture/ADR_002_MULTI_PLACE_LOBBY_AND_GAMEPLAY.md), [`VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md`](../roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md)  
**Universe ID:** `10788134121`  
**Gameplay Sub-Place ID (`SaveTheShip_Permainan`):** `86179772544852`  
**Start Place ID (Social Dock Lobby):** *To be bound in `PlaceConfig.luau` once Start Place is opened/linked in Studio*

---

## 1. Topology & Development Bypass (`ADR-002`)
- **Place A — Start Place (`Social Dock Lobby`):** 20–30 players, social gathering, cosmetic/ship showcase, 3 physical boarding berths, party formation (1–6p), Invite Friends, Role/How-To-Play board, Group/Code Redeem preview, and Locked Shop / Voyage Pass `"Coming Soon"` stands.
- **Place B — Gameplay Sub-Place (`86179772544852`):** 1–6 players (`Closed Round Roster`), isolated `ReserveServer` instance running `VS-01`..`VS-08`.
- **Studio Dev Start Bypass:** When running Play Solo or Local Server inside Studio (`RunService:IsStudio()` or empty `TeleportData`), Gameplay Sub-Place bypasses roster rejection and starts normally with the local player(s).

---

## 2. Multi-Berth Boarding Docks (`<30s` Departure)
Three physical boarding berths along the Port Mayday Social Dock:
1. **Berth 1 — Solo Berth (`1p`):**
   - Step into zone → quick `3s` countdown (or instant `"Depart Now"` button) → reserves isolated Gameplay server for 1 player with chosen Difficulty (`Normal` / `Hard` / `Sailor's Nightmare`).
2. **Berth 2 — Quick-Join Crew Berth (`2–6p`):**
   - Step into zone → `<20s` departure countdown; starts early if 6 players board or when countdown hits `0` with `>= 1` player (auto-scales via `Dynamic Crew Scaling`).
   - Difficulty selectable via berth podium / HUD vote (default `Normal`).
3. **Berth 3 — Private Party Berth (`1–6p`):**
   - Party leader steps in (or triggers `"Set Sail"` from Party HUD) → brings all party members within the Lobby together into one `ReserveServer` with the leader's selected Difficulty.

---

## 3. Lobby UI & World Elements (`VS-09` Scope)
- **World (Port Mayday Social Dock):**
  - Stylized Port Mayday pier, moored decorative steamship(s), lighthouse, harbor lanterns, social seating/hangout spots.
  - **3D How-To-Play / Crew Roles Board:** Visual summary of Captain (Helm), Engineer (Engine/Electrical), Bosun/Repair (Hull/Fire/Pump), and Kraken/Monster defense.
  - **Group & Code Redeem Stand:** UI/prompt for Group verification & test promo codes (non-DataStore / session-safe preview until Track 2).
  - **Locked Shop & Voyage Pass `"Coming Soon"` Stands:** Physical harbor stalls showing `"COMING SOON — TRACK 2"` preview plaques (economy & monetization spec deferred to Post-VS Track 2).
- **HUD:**
  - Corner **Party HUD (`1–6p`)** + **Invite Friends** (`SocialService:PromptGameInvite`) + **Difficulty Selector** (`Normal` / `Hard` / `Sailor's Nightmare`).
  - **Rejoin Active Voyage** banner when `MemoryStoreService` detects an active disconnected session for the player within the reconnect grace window.

---

## 4. Security, Teleport & End-Screen Flow (`RSK-10`)
- **Zero-Trust `TeleportData`:**
  - Lobby server creates a `matchId` in `MemoryStoreService` (`SortedMap` / `HashMap`, short TTL ~15 min) storing `{ AccessCode, RosterUserIds, LeaderUserId, Difficulty, CreatedAt }`.
  - `TeleportOptions:SetTeleportData({ MatchId = matchId })` passes only the `MatchId` token; Gameplay server validates `player.UserId` against `RosterUserIds` in `MemoryStoreService`.
  - Unauthorized joiners in live Cloud servers are teleported back to Start Place Lobby.
- **Teleport Retry:** Wrap `TeleportService:TeleportAsync` with bounded exponential backoff (`3` attempts) and clear status feedback (`"Reserving Ship..."`, `"Boarding..."`, `"Retrying..."`).
- **End-Screen Newspaper (`VS-07` Integration):**
  - **`Sail Again!` (1-Tap Rematch):** Host/majority vote resets the ship in-place inside the same `ReserveServer` (`VoyageSessionService.ResetRound`) without re-teleporting.
  - **`Return to Lobby`:** Teleports the clicking player (or remaining non-rematch players) cleanly back to Start Place Lobby (`PlaceId`).
