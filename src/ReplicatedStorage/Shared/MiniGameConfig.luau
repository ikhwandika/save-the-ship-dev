--!strict
-- MiniGameConfig: Single Source of Truth for all repair mini-games (Server & Client).
-- Edit gains, penalties, speeds, or zone widths here — zero client/server desync!

export type StationKind = "Patch" | "Engine" | "Electrical" | "Fire" | "Pump"

local MiniGameConfig = {}

MiniGameConfig.MaxStationDistance = 22

MiniGameConfig.MatchTool = {
	Patch = "Hammer",
	Engine = "Wrench",
	Electrical = "Wrench",
	Fire = "Extinguisher",
	Pump = nil,
} :: { [StationKind]: string? }

MiniGameConfig.StepLimits = {
	Patch = { MinInterval = 0.22, MaxPerSec = 28, Burst = 20 },
	Electrical = { MinInterval = 0.22, MaxPerSec = 28, Burst = 20 },
	Engine = { MinInterval = 0.20, MaxPerSec = 26, Burst = 16 },
	Pump = { MinInterval = 0.20, MaxPerSec = 26, Burst = 16 },
	Fire = { MinInterval = 0.22, MaxPerSec = 26, Burst = 16 },
} :: { [StationKind]: { MinInterval: number, MaxPerSec: number, Burst: number } }

-- Progress gained per hit (out of 100%). 5x Perfect on Patch/Electrical = exact 100%!
MiniGameConfig.Gains = {
	Patch = { Perfect = 20, Good = 15, Normal = 10 },
	Electrical = { Perfect = 20, Good = 15, Normal = 10 },
	Engine = { Perfect = 18, Good = 14, TurboTick = 14, Tick = 9, Normal = 8 },
	Pump = { Perfect = 18, Good = 14, TurboTick = 14, Tick = 9, Normal = 8 },
	Fire = { Perfect = 16, Good = 14, Normal = 14 },
}

MiniGameConfig.MissPenalty = {
	Normal = 6,
	Overheat = 12,
}

-- Per-mode feel & difficulty tuning (used by VS05MiniGameClient)
MiniGameConfig.Tuning = {
	Patch = {
		TargetSteps = 5,
		StartSpeed = 0.92,
		MaxSpeed = 1.65,
		PerfectSpeedStep = 0.14,
		GoodSpeedStep = 0.10,
		MissSpeedDrop = 0.10,
		BullseyeMin = 0.43,
		BullseyeMax = 0.59,
		GoodMin = 0.34,
		GoodMax = 0.68,
	},
	Engine = {
		BandWidth = 0.24,
		BandDriftSpeed = 0.28,
		HeatRiseRate = 0.64,
		HeatFallRate = 0.58,
		OverheatThreshold = 0.89,
		OverheatCooldownSec = 0.85,
		TickIntervalSec = 0.34,
	},
	Electrical = {
		TargetSteps = 5,
		StartSpeed = 1.05,
		MaxSpeed = 1.72,
		SpeedPerStep = 0.15,
		StartZoneWidth = 0.36,
		MinZoneWidth = 0.24,
		WidthShrinkPerStep = 0.025,
	},
	Pump = {
		ZoneWidth = 0.26,
		ZoneDriftSpeed = 0.22,
		TapBoost = 0.21,
		DecayRate = 0.42,
		JamThreshold = 0.98,
		JamCooldownSec = 0.65,
		TickIntervalSec = 0.34,
	},
}

function MiniGameConfig.ComputeGain(kind: string, quality: string): number
	local row = (MiniGameConfig.Gains :: any)[kind]
	if row then
		local val = row[quality]
		if type(val) == "number" then
			return val
		end
		if type(row.Normal) == "number" then
			return row.Normal
		end
	end
	return 12
end

return table.freeze(MiniGameConfig)
