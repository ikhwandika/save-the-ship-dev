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
	Patch = { MinInterval = 0.18, MaxPerSec = 32, Burst = 25 },
	Electrical = { MinInterval = 0.18, MaxPerSec = 34, Burst = 25 },
	Engine = { MinInterval = 0.18, MaxPerSec = 34, Burst = 25 },
	Pump = { MinInterval = 0.18, MaxPerSec = 28, Burst = 18 },
	Fire = { MinInterval = 0.22, MaxPerSec = 26, Burst = 16 },
} :: { [StationKind]: { MinInterval: number, MaxPerSec: number, Burst: number } }

-- Progress gained per hit (out of 100%).
MiniGameConfig.Gains = {
	Patch = { Perfect = 25, Great = 25, Good = 20, Normal = 15 },
	Electrical = { FastFlip = 25, Perfect = 20, Good = 20, Normal = 15 },
	Engine = { Great = 25, Good = 12, PassiveTick = 5, Perfect = 20, TurboTick = 12, Tick = 8, Normal = 8 },
	Pump = { TurboTick = 14, Tick = 9, Perfect = 16, Good = 12, Normal = 8 },
	Fire = { Perfect = 16, Good = 14, Normal = 14 },
}

MiniGameConfig.MissPenalty = {
	Normal = 6,
	Overheat = 12,
}

-- Per-mode feel & difficulty tuning (used by VS05MiniGameClient)
MiniGameConfig.Tuning = {
	-- 1. ENGINE (Violence District Circular Skill Check + Passive Progress)
	Engine = {
		PassiveTickInterval = 0.50,
		CheckIntervalMin = 1.4,
		CheckIntervalMax = 2.2,
		WarnLeadSec = 0.42,
		NeedleDegPerSec = 235,
		ZoneMinDeg = 115,
		ZoneMaxDeg = 285,
		GoodArcDeg = 52,
		GreatArcDeg = 16,
		MissPenalty = 12,
	},
	-- 2. PATCH (5-Nail Multi-Spot Wood Plank Tap/Click)
	Patch = {
		TargetNails = 5,
		NailPositions = {
			Vector2.new(0.18, 0.34),
			Vector2.new(0.50, 0.64),
			Vector2.new(0.80, 0.32),
			Vector2.new(0.32, 0.70),
			Vector2.new(0.68, 0.60),
		},
		StartSpeed = 0.88,
		MaxSpeed = 1.55,
		PerfectSpeedStep = 0.12,
		GoodSpeedStep = 0.08,
		MissSpeedDrop = 0.10,
		BullseyeMin = 0.42,
		BullseyeMax = 0.58,
		GoodMin = 0.32,
		GoodMax = 0.68,
	},
	-- 3. ELECTRICAL (Doors 4-Breaker Whack-a-Switch)
	Electrical = {
		BreakerCount = 4,
		StartWindowSec = 1.65,
		MinWindowSec = 1.05,
		FastFlipThresholdSec = 0.48,
	},
	-- 4. PUMP (Pressure Valve Hold & Release)
	Pump = {
		PressureRiseRate = 0.62,
		PressureFallRate = 0.52,
		SweetZoneMin = 0.45,
		SweetZoneMax = 0.78,
		OverpressureThreshold = 0.90,
		JamCooldownSec = 0.80,
		TickIntervalSec = 0.32,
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
