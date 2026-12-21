# VS-09 — Start Place Social Dock Lobby & Multi-Place Integration Spec

**Status:** `LOCKED FOR VS-09 IMPLEMENTATION (REVISED)`  
**References:** [`ADR-002`](../architecture/ADR_002_MULTI_PLACE_LOBBY_AND_GAMEPLAY.md), [`VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md`](../roadmap/VERTICAL_SLICE_MICRO_PHASE_ROADMAP.md)  
**Universe ID:** `10788134121`  
**Gameplay Sub-Place ID (`SaveTheShip_Permainan`):** `86179772544852`  
**Start Place ID (`Selamatkan Kapal` — Social Dock Lobby):** `138030655940625`

---

## 1. Topology & Development Bypass (`ADR-002`)
- **Place A — Start Place (`Social Dock Lobby`):** Up to 50 players (`Players.MaxPlayers = 50`), social gathering, physical signpost from Spawn to 3 transparent boarding boxes, role/how-to-play stand, group & code redeem stand, and locked Shop / Voyage Pass `"Coming Soon"` stands.
- **Place B — Gameplay Sub-Place (`86179772544852`):** 1–6 players (`Closed Round Roster`), isolated `ReserveServer` instance running `VS-01`..`VS-08`.
- **Studio Dev Start Bypass:** When running Play Solo or Local Server inside Studio (`RunService:IsStudio()` or empty `TeleportData`), Gameplay Sub-Place bypasses roster rejection and starts normally with the local player(s).

---

## 2. Multi-Depart Boarding Boxes (`ZoneBox`, Walk-In / Walk-Out, No Prompts)
Three transparent physical boarding boxes (`Workspace.LobbyBerths` -> `ZoneBox`) along the Port Mayday Social Dock, guided by a **physical Signpost** from Spawn (no HUD quick-play shortcut):
1. **`SOLO 1/1` (`Berth_Solo`):**
   - Parallel per-player: any player stepping into the transparent box gets their own personal `3s` depart countdown (multiple solo players never block each other).
   - Player can pick Difficulty (`Normal` / `Hard` / `Sailor's Nightmare`), click `DEPART NOW`, or walk out of the box to cancel.
2. **`RANDOM TEAM 1/6` (`Berth_QuickJoin`):**
   - Shared public queue (`1–6` players), `18s` countdown (drops to `3s` when `6/6` full).
   - First player in box acts as **Captain** for Difficulty selection; walking out leaves the queue.
3. **`PARTY 1/6` (`Berth_Party`):**
   - First player entering the transparent box opens the room and becomes **Captain**.
   - **Captain** sets **Max Players (`1–6`)**, picks **Difficulty**, invites other Lobby players (or Roblox Friends), and can click **`DEPART NOW`**.
   - Other players touching/walking into the transparent box join the room up to `MaxPlayers` (or via accepted invite).
   - When room reaches `MaxPlayers` (and `>= 2` or solo `1/1`), countdown drops to `5s`; includes a `30s` fail-safe depart timer so the room never stalls if Captain forgets to click Depart.
   - Walking out of any transparent box immediately leaves that room/depart queue.

---

## 3. Lobby UI & World Elements (`VS-09` Scope)
- **Clean HUD (`VS09_LobbyHUD`):**
  - **No permanent PartyPanel:** Screen stays clean while exploring the Lobby.
  - **Room HUD (`RoomPanel`):** Appears **only** while the player is inside a `ZoneBox`, displaying active room (`SOLO 1/1` / `RANDOM TEAM` / `PARTY`), member list (`★ Captain`), `Max Players (1–6)` (Captain in Party), `Difficulty`, `Invite Crew`, `DEPART NOW`, and `LEAVE`.
  - **Invite Toast** (`ACCEPT` / `DECLINE`), **Rejoin Active Voyage** banner, **Roles Modal** (`Stand_HowToPlay`), and **Group Verify & Promo Code Modal** (`Stand_CodeRedeem`).
- **World Stands (`Workspace.LobbyStands`):**
  - `Stand_HowToPlay`, `Stand_CodeRedeem`, `Stand_ShopPreview` (`COMING SOON`), `Stand_VoyagePassPreview` (`COMING SOON`), plus `Signpost` guiding from Spawn to the 3 boarding boxes.

---

## 4. Security, Teleport & End-Screen Flow (`RSK-10`)
- **Zero-Trust `TeleportData`:**
  - Lobby creates a `matchId` in `MemoryStoreService` (`STS_VS09_Matches_v1`) storing `{ AccessCode, RosterUserIds, LeaderUserId, Difficulty, CreatedAt }`.
  - `TeleportOptions:SetTeleportData({ MatchId = matchId })` passes only `MatchId`; Gameplay validates `player.UserId` against `RosterUserIds` and waits up to `15s` for expected crew arrival before starting.
- **Teleport Retry & Telemetry:** `TeleportAsync` retries up to `3` attempts; `AnalyticsService` tracks `VS09_LobbyBoarded`, `VS09_TeleportInitiated`, `VS09_TeleportFailed`, and `VS09_GameplayArrived`.
- **End-Screen Newspaper (`VS-07` Integration):**
  - `Sail Again!` (in-place reset) vs `Return to Lobby` (teleports back to `138030655940625`).
