--!strict
-- PlaceConfig (VS-10B): Single Source of Truth for Universe / Multi-Place IDs,
-- auto-detecting DEV Staging vs PROD Group Universe via game.GameId.

export type EnvConfig = {
	Name: "DEV" | "PROD",
	UniverseId: number,
	LobbyPlaceId: number,
	GameplayPlaceId: number,
	GroupId: number,
}

local DEV_UNIVERSE_ID = 10788134121

local Environments: { [number]: EnvConfig } = {
	-- DEV / Staging (Personal Universe 10788134121)
	[DEV_UNIVERSE_ID] = {
		Name = "DEV",
		UniverseId = DEV_UNIVERSE_ID,
		LobbyPlaceId = 138030655940625, -- "Selamatkan Kapal"
		GameplayPlaceId = 86179772544852, -- "SaveTheShip_Permainan"
		GroupId = 0,
	},
	-- PROD (Group Universe — fill UniverseId, PlaceIds, and GroupId before Soft Launch publish):
	-- [PROD_UNIVERSE_ID] = {
	-- 	Name = "PROD",
	-- 	UniverseId = PROD_UNIVERSE_ID,
	-- 	LobbyPlaceId = PROD_LOBBY_PLACE_ID,
	-- 	GameplayPlaceId = PROD_GAMEPLAY_PLACE_ID,
	-- 	GroupId = PROD_GROUP_ID,
	-- },
}

local activeEnv = Environments[game.GameId] or Environments[DEV_UNIVERSE_ID]

local PlaceConfig = {
	Environment = activeEnv.Name,
	UniverseId = activeEnv.UniverseId,
	LobbyPlaceId = activeEnv.LobbyPlaceId,
	GameplayPlaceId = activeEnv.GameplayPlaceId,
	GroupId = activeEnv.GroupId,
	Environments = Environments,

	MatchStoreName = "STS_VS09_Matches_v1",
	ActiveSessionStoreName = "STS_VS09_Sessions_v1",
	MatchTTLSeconds = 1200, -- 20 min (aligned with SessionTTLSeconds)
	SessionTTLSeconds = 1200, -- 20 min reconnect grace

	MaxPartySize = 6,
	SoloCountdownSec = 3,
	QuickJoinCountdownSec = 18,
	PartyFailSafeCountdownSec = 30,
	PartyFullCountdownSec = 5,
	TeleportMaxRetries = 3,

	DefaultDifficulty = "Normal",
	Difficulties = { "Normal", "Hard", "Sailor's Nightmare" },
}

return table.freeze(PlaceConfig)
