--!strict
-- DifficultyConfig (Phase A): Single Source of Truth for Normal / Hard / Storm presets
-- and 1-6p / Solo auto-scaling. Zero hardcoded difficulty multipliers in services.

local Workspace = game:GetService("Workspace")

export type DifficultyPreset = {
	Name: string,
	AutopilotSoloSec: number,
	AutopilotCoopSec: number,
	FloodInflowSoloMult: number,
	FloodInflowCoopMult: number,
	MaxConcurrentSolo: number,
	MaxConcurrentMid: number, -- 2-3 players
	MaxConcurrentFull: number, -- 4-6 players
	BreathingCooldownSec: number,
	MercyWaterThreshold: number,
	WearAndTearSec: number,
	MaxKrakenTentaclesSolo: number,
	MaxKrakenTentaclesCoop: number,
	KrakenTotalHPSolo: number,
	KrakenHPPerExtraPlayer: number,
	KrakenPhase2CrabsSolo: number,
	KrakenPhase2CrabsCoop: number,
	KrakenSlamIntervalSec: number,
	CrabCountSolo: number,
	CrabCountMid: number,
	CrabCountFull: number,
	CrabSabotageSec: number,
	CrisisIntervalSoloMult: number,
	CrisisIntervalCoopMult: number,
	RogueWaveTelegraphSec: number,
	AllowWaveDuringKraken: boolean,
	SuperstormDurationSec: number,
	ShallowCascadeWarningSec: number,
}

local DifficultyConfig = {}

DifficultyConfig.DefaultDifficulty = "Normal"

DifficultyConfig.Presets = {
	Normal = {
		Name = "Normal",
		AutopilotSoloSec = 25.0,
		AutopilotCoopSec = 13.0,
		FloodInflowSoloMult = 0.50,
		FloodInflowCoopMult = 1.00,
		MaxConcurrentSolo = 2,
		MaxConcurrentMid = 3,
		MaxConcurrentFull = 4,
		BreathingCooldownSec = 20.0,
		MercyWaterThreshold = 58,
		WearAndTearSec = 0, -- Pure Cause-and-Effect (no random wear leaks)
		MaxKrakenTentaclesSolo = 1,
		MaxKrakenTentaclesCoop = 2,
		KrakenTotalHPSolo = 12,
		KrakenHPPerExtraPlayer = 4,
		KrakenPhase2CrabsSolo = 1,
		KrakenPhase2CrabsCoop = 2,
		KrakenSlamIntervalSec = 12.0,
		CrabCountSolo = 1,
		CrabCountMid = 2,
		CrabCountFull = 3,
		CrabSabotageSec = 16.0,
		CrisisIntervalSoloMult = 1.35,
		CrisisIntervalCoopMult = 1.00,
		RogueWaveTelegraphSec = 4.5,
		AllowWaveDuringKraken = false,
		SuperstormDurationSec = 600,
		ShallowCascadeWarningSec = 10.0,
	},
	Hard = {
		Name = "Hard",
		AutopilotSoloSec = 18.0,
		AutopilotCoopSec = 13.0,
		FloodInflowSoloMult = 0.75,
		FloodInflowCoopMult = 1.15,
		MaxConcurrentSolo = 3,
		MaxConcurrentMid = 4,
		MaxConcurrentFull = 5,
		BreathingCooldownSec = 12.0,
		MercyWaterThreshold = 82,
		WearAndTearSec = 42.0,
		MaxKrakenTentaclesSolo = 2,
		MaxKrakenTentaclesCoop = 2,
		KrakenTotalHPSolo = 16,
		KrakenHPPerExtraPlayer = 5,
		KrakenPhase2CrabsSolo = 2,
		KrakenPhase2CrabsCoop = 2,
		KrakenSlamIntervalSec = 9.5,
		CrabCountSolo = 2,
		CrabCountMid = 3,
		CrabCountFull = 4,
		CrabSabotageSec = 13.0,
		CrisisIntervalSoloMult = 1.00,
		CrisisIntervalCoopMult = 0.80,
		RogueWaveTelegraphSec = 3.8,
		AllowWaveDuringKraken = false,
		SuperstormDurationSec = 600,
		ShallowCascadeWarningSec = 10.0,
	},
	Storm = {
		Name = "Storm",
		AutopilotSoloSec = 12.0,
		AutopilotCoopSec = 10.0,
		FloodInflowSoloMult = 0.95,
		FloodInflowCoopMult = 1.30,
		MaxConcurrentSolo = 3,
		MaxConcurrentMid = 5,
		MaxConcurrentFull = 6,
		BreathingCooldownSec = 6.0,
		MercyWaterThreshold = 100, -- OFF
		WearAndTearSec = 28.0,
		MaxKrakenTentaclesSolo = 2,
		MaxKrakenTentaclesCoop = 2,
		KrakenTotalHPSolo = 20,
		KrakenHPPerExtraPlayer = 6,
		KrakenPhase2CrabsSolo = 2,
		KrakenPhase2CrabsCoop = 3,
		KrakenSlamIntervalSec = 8.0,
		CrabCountSolo = 2,
		CrabCountMid = 4,
		CrabCountFull = 5,
		CrabSabotageSec = 11.0,
		CrisisIntervalSoloMult = 0.85,
		CrisisIntervalCoopMult = 0.65,
		RogueWaveTelegraphSec = 3.2,
		AllowWaveDuringKraken = true,
		SuperstormDurationSec = 600,
		ShallowCascadeWarningSec = 6.0,
	},
} :: { [string]: DifficultyPreset }

function DifficultyConfig.GetPreset(name: string?): DifficultyPreset
	local key = if type(name) == "string" and DifficultyConfig.Presets[name] then name else DifficultyConfig.DefaultDifficulty
	return DifficultyConfig.Presets[key]
end

function DifficultyConfig.GetActivePreset(): DifficultyPreset
	local attr = Workspace:GetAttribute("VS06_Difficulty")
	return DifficultyConfig.GetPreset(if type(attr) == "string" then attr else nil)
end

function DifficultyConfig.GetAutopilotDuration(preset: DifficultyPreset, playerCount: number): number
	return if playerCount <= 1 then preset.AutopilotSoloSec else preset.AutopilotCoopSec
end

function DifficultyConfig.GetFloodInflowMult(preset: DifficultyPreset, playerCount: number): number
	return if playerCount <= 1 then preset.FloodInflowSoloMult else preset.FloodInflowCoopMult
end

function DifficultyConfig.GetMaxConcurrent(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.MaxConcurrentSolo
	elseif playerCount <= 3 then
		return preset.MaxConcurrentMid
	end
	return preset.MaxConcurrentFull
end

function DifficultyConfig.GetCrabWaveSize(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.CrabCountSolo
	elseif playerCount <= 3 then
		return preset.CrabCountMid
	end
	return preset.CrabCountFull
end

function DifficultyConfig.GetKrakenTotalHP(preset: DifficultyPreset, playerCount: number): number
	return preset.KrakenTotalHPSolo + math.max(0, playerCount - 1) * preset.KrakenHPPerExtraPlayer
end

function DifficultyConfig.GetKrakenHP(preset: DifficultyPreset, playerCount: number): number
	return DifficultyConfig.GetKrakenTotalHP(preset, playerCount)
end

function DifficultyConfig.GetPhase2CrabCount(preset: DifficultyPreset, playerCount: number): number
	return if playerCount <= 1 then preset.KrakenPhase2CrabsSolo else preset.KrakenPhase2CrabsCoop
end

return table.freeze(DifficultyConfig)
