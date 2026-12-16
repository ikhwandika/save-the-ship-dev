--!strict
-- DifficultyConfig (VS-06): Data-driven difficulty presets & 1-6p / Solo auto-scaling.
-- Built so future Normal / Hard / Storm modes require zero gameplay code rewrites.

export type DifficultyPreset = {
	Name: string,
	MaxConcurrentSolo: number,
	MaxConcurrentMid: number, -- 2-3 players
	MaxConcurrentFull: number, -- 4-6 players
	MaxKrakenTentaclesSolo: number,
	MaxKrakenTentaclesCoop: number,
	KrakenBaseHP: number,
	KrakenHPPerExtraPlayer: number,
	CrabCountSolo: number,
	CrabCountMid: number,
	CrabCountFull: number,
	CrisisIntervalSoloMult: number,
	CrisisIntervalCoopMult: number,
	FloodInflowSoloMult: number,
	FloodInflowCoopMult: number,
	RogueWaveTelegraphSec: number,
	KrakenSlamIntervalSec: number,
	CrabSabotageSec: number,
}

local DifficultyConfig = {}

DifficultyConfig.DefaultDifficulty = "Normal"

DifficultyConfig.Presets = {
	Normal = {
		Name = "Normal",
		MaxConcurrentSolo = 2,
		MaxConcurrentMid = 3,
		MaxConcurrentFull = 4,
		MaxKrakenTentaclesSolo = 1,
		MaxKrakenTentaclesCoop = 2,
		KrakenBaseHP = 4,
		KrakenHPPerExtraPlayer = 1,
		CrabCountSolo = 1,
		CrabCountMid = 2,
		CrabCountFull = 3,
		CrisisIntervalSoloMult = 1.35,
		CrisisIntervalCoopMult = 1.0,
		FloodInflowSoloMult = 0.70,
		FloodInflowCoopMult = 1.0,
		RogueWaveTelegraphSec = 3.2,
		KrakenSlamIntervalSec = 12.0,
		CrabSabotageSec = 16.0,
	},
	Hard = {
		Name = "Hard",
		MaxConcurrentSolo = 3,
		MaxConcurrentMid = 4,
		MaxConcurrentFull = 5,
		MaxKrakenTentaclesSolo = 2,
		MaxKrakenTentaclesCoop = 2,
		KrakenBaseHP = 5,
		KrakenHPPerExtraPlayer = 1,
		CrabCountSolo = 2,
		CrabCountMid = 3,
		CrabCountFull = 4,
		CrisisIntervalSoloMult = 1.0,
		CrisisIntervalCoopMult = 0.80,
		FloodInflowSoloMult = 0.90,
		FloodInflowCoopMult = 1.15,
		RogueWaveTelegraphSec = 2.8,
		KrakenSlamIntervalSec = 9.5,
		CrabSabotageSec = 13.0,
	},
	Storm = {
		Name = "Storm",
		MaxConcurrentSolo = 3,
		MaxConcurrentMid = 5,
		MaxConcurrentFull = 6,
		MaxKrakenTentaclesSolo = 2,
		MaxKrakenTentaclesCoop = 2,
		KrakenBaseHP = 6,
		KrakenHPPerExtraPlayer = 2,
		CrabCountSolo = 2,
		CrabCountMid = 4,
		CrabCountFull = 5,
		CrisisIntervalSoloMult = 0.85,
		CrisisIntervalCoopMult = 0.65,
		FloodInflowSoloMult = 1.0,
		FloodInflowCoopMult = 1.30,
		RogueWaveTelegraphSec = 2.4,
		KrakenSlamIntervalSec = 8.0,
		CrabSabotageSec = 11.0,
	},
} :: { [string]: DifficultyPreset }

function DifficultyConfig.GetPreset(name: string?): DifficultyPreset
	local key = if type(name) == "string" and DifficultyConfig.Presets[name] then name else DifficultyConfig.DefaultDifficulty
	return DifficultyConfig.Presets[key]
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

function DifficultyConfig.GetKrakenHP(preset: DifficultyPreset, playerCount: number): number
	return preset.KrakenBaseHP + math.max(0, playerCount - 1) * preset.KrakenHPPerExtraPlayer
end

return table.freeze(DifficultyConfig)
