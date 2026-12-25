--!strict
-- SectorConfig (V2.1): Data-driven Multi-Port Sector definitions (Sectors 1..N)
-- ready for Post-Launch Sector 4+ (Frozen Sea, Volcanic Caldera) and BossId expansion.

export type SectorDef = {
	Id: number,
	Name: string,
	ThemeKey: string,
	BossId: string,
	CoinMult: number,
	FishPoolTag: string,
	DifficultyScale: number,
	StormTimeMult: number,
}

local SectorConfig = {}

SectorConfig.Sectors = {
	[1] = {
		Id = 1,
		Name = "Sunlit Passage",
		ThemeKey = "S1",
		BossId = "AbyssalKraken",
		CoinMult = 1.0,
		FishPoolTag = "Sector1",
		DifficultyScale = 1.0,
		StormTimeMult = 1.0,
	},
	[2] = {
		Id = 2,
		Name = "Stormy Seas",
		ThemeKey = "S2",
		BossId = "AbyssalKraken",
		CoinMult = 1.75,
		FishPoolTag = "Sector2",
		DifficultyScale = 1.28,
		StormTimeMult = 0.92,
	},
	[3] = {
		Id = 3,
		Name = "Abyssal Gauntlet",
		ThemeKey = "S3",
		BossId = "AbyssalKraken",
		CoinMult = 2.75,
		FishPoolTag = "Sector3",
		DifficultyScale = 1.55,
		StormTimeMult = 0.85,
	},
} :: { [number]: SectorDef }

local _maxSector = 3

function SectorConfig.Get(sectorId: number?): SectorDef
	local idx = if type(sectorId) == "number" then math.clamp(math.floor(sectorId), 1, _maxSector) else 1
	return SectorConfig.Sectors[idx] or SectorConfig.Sectors[1]
end

function SectorConfig.GetMaxSector(): number
	return _maxSector
end

function SectorConfig.HasNext(sectorId: number): boolean
	return sectorId < _maxSector
end

return table.freeze(SectorConfig)
