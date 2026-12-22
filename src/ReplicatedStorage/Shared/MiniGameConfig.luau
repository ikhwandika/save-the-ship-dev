--!strict
-- MiniGameConfig: Single Source of Truth for all repair mini-games (Server & Client).
-- Tuned per Owner /grill-me spec (2026-12-22):
--   Engine     -> 15-18s (~7-8 skill checks), 220x220 dial, Miss = 1.2s stun + exit prompt
--   Electrical -> Asymmetric Monitor (3-step code) + 4 Neutral Breakers, Miss = 1.2s stun + exit prompt
--   Patch      -> 6 random nails, 2 clicks/taps per nail (NO Space shortcut!)
--   Pump       -> Hybrid Circular Crank (touch/mouse drag + Scroll Wheel + alternating Q/E)

export type StationKind = "Patch" | "Engine" | "Electrical" | "Fire" | "Pump"

local MiniGameConfig = {}

MiniGameConfig.MaxStationDistance = 22
MiniGameConfig.StunDurationSec = 1.2

MiniGameConfig.MatchTool = {
	Patch = "Hammer",
	Engine = "Wrench",
	Electrical = "Wrench",
	Fire = "Extinguisher",
	Pump = nil,
} :: { [StationKind]: string? }

MiniGameConfig.StepLimits = {
	Patch = { MinInterval = 0.12, MaxPerSec = 36, Burst = 25 },
	Electrical = { MinInterval = 0.16, MaxPerSec = 34, Burst = 25 },
	Engine = { MinInterval = 0.18, MaxPerSec = 28, Burst = 18 },
	Pump = { MinInterval = 0.18, MaxPerSec = 26, Burst = 18 },
	Fire = { MinInterval = 0.22, MaxPerSec = 26, Burst = 16 },
} :: { [StationKind]: { MinInterval: number, MaxPerSec: number, Burst: number } }

MiniGameConfig.Gains = {
	Engine = {
		PassiveTick = 2,
		Good = 6,
		Great = 18,
		Perfect = 18,
		Normal = 6,
	},
	Electrical = {
		SeqStep = 11,
		SeqFast = 13,
		Good = 11,
		Normal = 10,
	},
	Patch = {
		NailHalf = 5,
		NailFull = 12,
		Good = 10,
		Normal = 8,
	},
	Pump = {
		Tick = 7,
		TurboTick = 11,
		Good = 8,
		Normal = 7,
	},
	Fire = {
		Perfect = 16,
		Good = 14,
		Normal = 14,
	},
}

MiniGameConfig.MissPenalty = {
	Normal = 6,
	Overheat = 10,
	StunClose = 10,
}

MiniGameConfig.Tuning = {
	Engine = {
		DialSizePx = 220,
		DialRadiusPx = 92,
		PassiveTickInterval = 0.65,
		CheckIntervalMin = 1.4,
		CheckIntervalMax = 2.0,
		WarnLeadSec = 0.42,
		NeedleDegPerSec = 230,
		ZoneMinDeg = 110,
		ZoneMaxDeg = 290,
		GoodArcDeg = 46,
		GreatArcDeg = 8,
		StunSec = 1.2,
	},
	Electrical = {
		BreakerCount = 4,
		SequenceLength = 3,
		TimePerStepSec = 2.2,
		FastThresholdSec = 0.85,
		StunSec = 1.2,
	},
	Patch = {
		NailCount = 6,
		HitsPerNail = 2,
		RingStartSpeed = 1.05,
		RingMaxSpeed = 1.55,
		RingSpeedStep = 0.08,
		GoodMin = 0.28,
		GoodMax = 0.72,
		GreatMin = 0.42,
		GreatMax = 0.58,
	},
	Pump = {
		WheelSizePx = 126,
		DragRpmGain = 0.24, -- per full 90 deg rotation
		ScrollRpmGain = 0.16,
		DecayRate = 0.36,
		SweetZoneMin = 0.40,
		SweetZoneMax = 0.78,
		OverpressureThreshold = 0.92,
		JamCooldownSec = 0.90,
		TickIntervalSec = 0.35,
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
	return 8
end

return table.freeze(MiniGameConfig)
