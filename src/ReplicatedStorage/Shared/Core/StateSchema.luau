--!strict
-- StateSchema: Declarative, read-only single source of truth for cross-place state constants & attributes.

export type VoyagePhase = "WAITING" | "DOCKED" | "VOYAGE" | "PORT_PITSTOP" | "RESETTING"

export type HUDMode = "LOBBY" | "DOCKED" | "HELM" | "FISHING" | "CRISIS" | "PORT" | "PONR"

export type PortPurchaseStatus =
	"OK"
	| "INSUFFICIENT_FUNDS"
	| "ALREADY_OWNED"
	| "MAX_LEVEL"
	| "INVALID_PHASE"
	| "IN_FLIGHT"
	| "INVALID_ITEM"

local VoyagePhase = table.freeze({
	WAITING = "WAITING" :: VoyagePhase,
	DOCKED = "DOCKED" :: VoyagePhase,
	VOYAGE = "VOYAGE" :: VoyagePhase,
	PORT_PITSTOP = "PORT_PITSTOP" :: VoyagePhase,
	RESETTING = "RESETTING" :: VoyagePhase,
})

local HUDMode = table.freeze({
	LOBBY = "LOBBY" :: HUDMode,
	DOCKED = "DOCKED" :: HUDMode,
	HELM = "HELM" :: HUDMode,
	FISHING = "FISHING" :: HUDMode,
	CRISIS = "CRISIS" :: HUDMode,
	PORT = "PORT" :: HUDMode,
	PONR = "PONR" :: HUDMode,
})

local PortPurchaseStatus = table.freeze({
	OK = "OK" :: PortPurchaseStatus,
	INSUFFICIENT_FUNDS = "INSUFFICIENT_FUNDS" :: PortPurchaseStatus,
	ALREADY_OWNED = "ALREADY_OWNED" :: PortPurchaseStatus,
	MAX_LEVEL = "MAX_LEVEL" :: PortPurchaseStatus,
	INVALID_PHASE = "INVALID_PHASE" :: PortPurchaseStatus,
	IN_FLIGHT = "IN_FLIGHT" :: PortPurchaseStatus,
	INVALID_ITEM = "INVALID_ITEM" :: PortPurchaseStatus,
})

-- Canonical server-owned Workspace attributes (verified against b19356b).
local WorkspaceAttr = table.freeze({
	-- Round, Sector & Phase
	RoundId = "VS01_RoundId",
	VoyagePhase = "VS08_VoyagePhase",
	-- DEPRECATED (AR-7 cleanup): duplicate of VS08_VoyagePhase; kept for backward compatibility until AR-7.
	LegacyPhase = "VS01_Phase",
	CurrentSector = "STS_CurrentSector",
	SectorThemeKey = "STS_SectorThemeKey",
	PortCountdown = "STS_PortCountdown",
	RunUpgradeReinforcedHull = "STS_RunUpgrade_ReinforcedHull",
	Difficulty = "VS06_Difficulty",
	OnboardingPatchDone = "VS08_OnboardingPatchDone",

	-- Navigation & Ship Telemetry
	DevShipPos = "VS02_DevShipPos",
	ProgressPct = "VS02_ProgressPct",
	AnchorDropped = "VS08_AnchorDropped",
	BoilerHeat = "VS08_BoilerHeat",
	DockingGrade = "VS08_DockingGrade",
	ReefWarnDir = "VS08_ReefWarnDir",
	ShipSpeed = "VS08_ShipSpeed",
	SmoothSteer = "VS08_SmoothSteer",
	ThrottleFrac = "VS08_ThrottleFrac",

	-- Fishing & Boosts
	ActiveFishingZoneName = "STS_ActiveFishingZoneName",
	ShipInFishingZone = "STS_ShipInFishingZone",
	ShipWide2xBoost = "STS_ShipWide2xBoost",
	ShipWide2xBuyer = "STS_ShipWide2xBuyer",
	-- DEAD READ (AR-6/AR-7 cleanup): never written on server; retained here for audit traceability only.
	DeprecatedShipLuckStorm = "STS_ShipLuckStorm",

	-- Weather & Forecast
	StormName = "STS_StormName",
	StormStage = "STS_StormStage",
	SuperstormWarnStage = "VS08_SuperstormWarnStage",
	VoyageForecast = "VS08_VoyageForecast",
	-- DEAD READ (AR-6/AR-7 cleanup): superseded by VS08_VoyageForecast.
	DeprecatedForecast = "VS08_Forecast",

	-- Crisis, Hull & Combat
	ActiveBreachCount = "VS03_ActiveBreachCount",
	WaterLevel = "VS03_WaterLevel",
	ForceSlip = "VS03_ForceSlip",
	PumpBlocked = "VS03_PumpBlocked",
	PumpBlockReason = "VS03_PumpBlockReason",
	ActiveFires = "VS04_ActiveFires",
	EngineFailed = "VS04_EngineFailed",
	PowerCutByCrab = "VS04_PowerCutByCrab",
	PowerOutage = "VS04_PowerOutage",
	ElectrifiedWater = "VS05_ElectrifiedWater",
	ActiveCrabs = "VS06_ActiveCrabs",
	ActiveMonsters = "VS06_ActiveMonsters",
	DisasterActive = "VS06_DisasterActive",
	BossBountyTotal = "VS06_BossBountyTotal",
	CrabSabotageWarn = "VS06_CrabSabotageWarn",
	KrakenListBias = "VS06_KrakenListBias",
	KrakenSpeedFactor = "VS06_KrakenSpeedFactor",
	WaveRollBias = "VS06_WaveRollBias",
	KrakenWindowPct = "VS10_KrakenWindowPct",

	-- PONR / Sinking
	PONRActive = "VS07_PONRActive",
	SinkDepthStuds = "VS07_SinkDepthStuds",
	SinkPitchDeg = "VS07_SinkPitchDeg",
	SinkRollDeg = "VS07_SinkRollDeg",
})

-- Canonical server-owned Player attributes (33 total — strictly below the 64 Server Authority cap).
-- Client-local UI/settings/physics attributes (e.g. STS_FloodMoveMode, VS05_MiniGameActive,
-- VS08_LowSettings, VS08_ShakeScale, etc.) are intentionally excluded and migrate to ClientState in AR-2..AR-5.
local PlayerAttr = table.freeze({
	-- Monetization / GamePasses
	MasterToolbelt = "GP_MasterToolbelt",
	TwoXCoinsXP = "GP_TwoXCoinsXP",
	VIPCaptain = "GP_VIPCaptain",

	-- Persistent Profile & Inventory
	Coins = "STS_Coins",
	XP = "STS_XP",
	Level = "STS_Level",
	HighestSector = "STS_HighestSector",
	GroupMember = "STS_GroupMember",
	OwnedItems = "STS_OwnedItems",
	EquippedHat = "STS_EquippedHat",
	EquippedHorn = "STS_EquippedHorn",
	EquippedRod = "STS_EquippedRod",
	EquippedShip = "STS_EquippedShip",
	EquippedWeapon = "STS_EquippedWeapon",
	Lang = "VS08_Lang",

	-- Fishing & Extraction Bag
	FishCap = "STS_FishCap",
	FishCount = "STS_FishCount",
	TotalFishCaught = "STS_TotalFishCaught",
	VoyageFishCount = "STS_VoyageFishCount",
	CashOutPending = "STS_CashOutPending",

	-- Lobby Berth State
	InBerth = "STS_InBerth",
	Launching = "STS_Launching",

	-- Active Voyage Gameplay State
	IsHelmsman = "VS02_IsHelmsman",
	ActiveTool = "VS05_ActiveTool",
	ActiveSlot = "VS06_ActiveSlot",
	Ammo = "VS06_Ammo",
	Bracing = "VS06_Bracing",
	MagSize = "VS06_MagSize",
	MonsterId = "VS06_MonsterId",
	Reloading = "VS06_Reloading",
	WeaponId = "VS06_WeaponId",
	CarryingChest = "VS07_CarryingChest",
	InLifeboat = "VS07_InLifeboat",
})

local _validHUDModes: { [string]: boolean } = {
	LOBBY = true,
	DOCKED = true,
	HELM = true,
	FISHING = true,
	CRISIS = true,
	PORT = true,
	PONR = true,
}

local _validVoyagePhases: { [string]: boolean } = {
	WAITING = true,
	DOCKED = true,
	VOYAGE = true,
	PORT_PITSTOP = true,
	RESETTING = true,
}

local _validPortPurchaseStatuses: { [string]: boolean } = {
	OK = true,
	INSUFFICIENT_FUNDS = true,
	ALREADY_OWNED = true,
	MAX_LEVEL = true,
	INVALID_PHASE = true,
	IN_FLIGHT = true,
	INVALID_ITEM = true,
}

local StateSchema = {}

StateSchema.VoyagePhase = VoyagePhase
StateSchema.HUDMode = HUDMode
StateSchema.PortPurchaseStatus = PortPurchaseStatus
StateSchema.WorkspaceAttr = WorkspaceAttr
StateSchema.PlayerAttr = PlayerAttr

function StateSchema.IsValidHUDMode(v: unknown): boolean
	return type(v) == "string" and _validHUDModes[v] == true
end

function StateSchema.IsValidVoyagePhase(v: unknown): boolean
	return type(v) == "string" and _validVoyagePhases[v] == true
end

function StateSchema.IsValidPortPurchaseStatus(v: unknown): boolean
	return type(v) == "string" and _validPortPurchaseStatuses[v] == true
end

return table.freeze(StateSchema)
