--!strict
-- PlaceConfig (VS-09): Single Source of Truth for Universe / Multi-Place IDs,
-- MemoryStore keys, Berth countdowns, and Difficulty list.

local PlaceConfig = {
	UniverseId = 10788134121,
	LobbyPlaceId = 138030655940625, -- Start Place: "Selamatkan Kapal" (Social Dock Lobby)
	GameplayPlaceId = 86179772544852, -- Sub-Place: "SaveTheShip_Permainan"
	GroupId = 0, -- Set Roblox Group ID here when published to group

	MatchStoreName = "STS_VS09_Matches_v1",
	ActiveSessionStoreName = "STS_VS09_Sessions_v1",
	MatchTTLSeconds = 900, -- 15 min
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
