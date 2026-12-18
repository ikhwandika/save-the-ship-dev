--!strict
-- DifficultyConfig: Single Source of Truth for Normal / Hard / Sailor's Nightmare presets
-- and 3-tier 1p Solo / 2-3p Mid / 4-6p Full Crew auto-scaling.

local Workspace = game:GetService("Workspace")

export type DifficultyPreset = {
	Name: string,
	AutopilotSoloSec: number,
	AutopilotMidSec: number,
	AutopilotCoopSec: number,
	FloodInflowSoloMult: number,
	FloodInflowMidMult: number,
	FloodInflowCoopMult: number,
	MaxConcurrentSolo: number,
	MaxConcurrentMid: number, -- 2-3 players
	MaxConcurrentFull: number, -- 4-6 players
	BreathingCooldownSec: number,
	MercyWaterThreshold: number,
	WearAndTearSec: number,
	MaxKrakenTentaclesSolo: number,
	MaxKrakenTentaclesCoop: number,
	MaxKrakenTentaclesFull: number,
	KrakenTotalHPSolo: number,
	KrakenHPPerExtraPlayer: number,
	KrakenPhase2CrabsSolo: number,
	KrakenPhase2CrabsCoop: number,
	KrakenPhase2CrabsFull: number,
	KrakenSlamIntervalSec: number,
	CrabCountSolo: number,
	CrabCountMid: number,
	CrabCountFull: number,
	CrabSabotageSec: number,
	CrisisIntervalSoloMult: number,
	CrisisIntervalMidMult: number,
	CrisisIntervalCoopMult: number,
	RogueWaveTelegraphSec: number,
	AllowWaveDuringKraken: boolean,
	SuperstormDurationSec: number,
	ShallowCascadeWarningSec: number,
}

local DifficultyConfig = {}

DifficultyConfig.DefaultDifficulty = "Normal"

local DIFFICULTY_ALIASES: { [string]: string } = {
	Storm = "Sailor's Nightmare",
	Nightmare = "Sailor's Nightmare",
	["Mimpi Buruk Pelaut"] = "Sailor's Nightmare",
	["Sailor's Nightmare"] = "Sailor's Nightmare",
	Normal = "Normal",
	Hard = "Hard",
}

DifficultyConfig.Presets = {
	Normal = {
		Name = "Normal",
		AutopilotSoloSec = 25.0,
		AutopilotMidSec = 15.0,
		AutopilotCoopSec = 12.0,
		FloodInflowSoloMult = 0.35,
		FloodInflowMidMult = 0.75,
		FloodInflowCoopMult = 1.00,
		MaxConcurrentSolo = 2,
		MaxConcurrentMid = 3,
		MaxConcurrentFull = 4,
		BreathingCooldownSec = 20.0,
		MercyWaterThreshold = 58,
		WearAndTearSec = 0, -- Pure Cause-and-Effect (no random wear leaks)
		MaxKrakenTentaclesSolo = 1,
		MaxKrakenTentaclesCoop = 2,
		MaxKrakenTentaclesFull = 2,
		KrakenTotalHPSolo = 12,
		KrakenHPPerExtraPlayer = 4,
		KrakenPhase2CrabsSolo = 1,
		KrakenPhase2CrabsCoop = 2,
		KrakenPhase2CrabsFull = 2,
		KrakenSlamIntervalSec = 12.0,
		CrabCountSolo = 1,
		CrabCountMid = 2,
		CrabCountFull = 3,
		CrabSabotageSec = 16.0,
		CrisisIntervalSoloMult = 1.25,
		CrisisIntervalMidMult = 1.00,
		CrisisIntervalCoopMult = 0.85,
		RogueWaveTelegraphSec = 4.5,
		AllowWaveDuringKraken = false,
		SuperstormDurationSec = 450,
		ShallowCascadeWarningSec = 10.0,
	},
	Hard = {
		Name = "Hard",
		AutopilotSoloSec = 20.0,
		AutopilotMidSec = 13.0,
		AutopilotCoopSec = 10.0,
		FloodInflowSoloMult = 0.55,
		FloodInflowMidMult = 0.95,
		FloodInflowCoopMult = 1.20,
		MaxConcurrentSolo = 2,
		MaxConcurrentMid = 4,
		MaxConcurrentFull = 5,
		BreathingCooldownSec = 12.0,
		MercyWaterThreshold = 78,
		WearAndTearSec = 48.0,
		MaxKrakenTentaclesSolo = 1,
		MaxKrakenTentaclesCoop = 2,
		MaxKrakenTentaclesFull = 2,
		KrakenTotalHPSolo = 14,
		KrakenHPPerExtraPlayer = 5,
		KrakenPhase2CrabsSolo = 1,
		KrakenPhase2CrabsCoop = 2,
		KrakenPhase2CrabsFull = 3,
		KrakenSlamIntervalSec = 9.5,
		CrabCountSolo = 2,
		CrabCountMid = 3,
		CrabCountFull = 4,
		CrabSabotageSec = 13.0,
		CrisisIntervalSoloMult = 1.05,
		CrisisIntervalMidMult = 0.90,
		CrisisIntervalCoopMult = 0.78,
		RogueWaveTelegraphSec = 3.8,
		AllowWaveDuringKraken = false,
		SuperstormDurationSec = 420,
		ShallowCascadeWarningSec = 9.0,
	},
	["Sailor's Nightmare"] = {
		Name = "Sailor's Nightmare",
		AutopilotSoloSec = 15.0,
		AutopilotMidSec = 11.0,
		AutopilotCoopSec = 9.0,
		FloodInflowSoloMult = 0.72,
		FloodInflowMidMult = 1.15,
		FloodInflowCoopMult = 1.40,
		MaxConcurrentSolo = 3,
		MaxConcurrentMid = 5,
		MaxConcurrentFull = 6,
		BreathingCooldownSec = 6.0,
		MercyWaterThreshold = 100, -- OFF
		WearAndTearSec = 30.0,
		MaxKrakenTentaclesSolo = 2,
		MaxKrakenTentaclesCoop = 2,
		MaxKrakenTentaclesFull = 3,
		KrakenTotalHPSolo = 18,
		KrakenHPPerExtraPlayer = 6,
		KrakenPhase2CrabsSolo = 2,
		KrakenPhase2CrabsCoop = 2,
		KrakenPhase2CrabsFull = 3,
		KrakenSlamIntervalSec = 8.0,
		CrabCountSolo = 2,
		CrabCountMid = 4,
		CrabCountFull = 5,
		CrabSabotageSec = 11.0,
		CrisisIntervalSoloMult = 0.95,
		CrisisIntervalMidMult = 0.80,
		CrisisIntervalCoopMult = 0.65,
		RogueWaveTelegraphSec = 3.5,
		AllowWaveDuringKraken = true,
		SuperstormDurationSec = 390,
		ShallowCascadeWarningSec = 6.0,
	},
} :: { [string]: DifficultyPreset }

function DifficultyConfig.GetPreset(name: string?): DifficultyPreset
	local mapped = if type(name) == "string" then (DIFFICULTY_ALIASES[name] or name) else nil
	local key = if mapped and DifficultyConfig.Presets[mapped] then mapped else DifficultyConfig.DefaultDifficulty
	return DifficultyConfig.Presets[key]
end

function DifficultyConfig.GetActivePreset(): DifficultyPreset
	local attr = Workspace:GetAttribute("VS06_Difficulty")
	return DifficultyConfig.GetPreset(if type(attr) == "string" then attr else nil)
end

function DifficultyConfig.GetAutopilotDuration(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.AutopilotSoloSec
	elseif playerCount <= 3 then
		return preset.AutopilotMidSec
	end
	return preset.AutopilotCoopSec
end

function DifficultyConfig.GetFloodInflowMult(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.FloodInflowSoloMult
	elseif playerCount <= 3 then
		return preset.FloodInflowMidMult
	end
	return preset.FloodInflowCoopMult
end

function DifficultyConfig.GetCrisisIntervalMult(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.CrisisIntervalSoloMult
	elseif playerCount <= 3 then
		return preset.CrisisIntervalMidMult
	end
	return preset.CrisisIntervalCoopMult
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

function DifficultyConfig.GetMaxKrakenTentacles(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.MaxKrakenTentaclesSolo
	elseif playerCount <= 3 then
		return preset.MaxKrakenTentaclesCoop
	end
	return preset.MaxKrakenTentaclesFull
end

function DifficultyConfig.GetKrakenTotalHP(preset: DifficultyPreset, playerCount: number): number
	return preset.KrakenTotalHPSolo + math.max(0, playerCount - 1) * preset.KrakenHPPerExtraPlayer
end

function DifficultyConfig.GetKrakenHP(preset: DifficultyPreset, playerCount: number): number
	return DifficultyConfig.GetKrakenTotalHP(preset, playerCount)
end

function DifficultyConfig.GetPhase2CrabCount(preset: DifficultyPreset, playerCount: number): number
	if playerCount <= 1 then
		return preset.KrakenPhase2CrabsSolo
	elseif playerCount <= 3 then
		return preset.KrakenPhase2CrabsCoop
	end
	return preset.KrakenPhase2CrabsFull
end

return table.freeze(DifficultyConfig)
