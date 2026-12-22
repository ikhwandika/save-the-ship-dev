--!strict
-- ShipConfig: Tuned baseline constants for VS-01 S.S. MAYDAY v4 (148x60 15-Module Vessel),
-- smooth weighty maritime motion, Hybrid Ship-Relative Carry, Client-Smooth Ragdoll, & 10 Hz OOB Watchdog.

local RouteCourse = require(script.Parent:WaitForChild("RouteCourse"))

local ShipConfig = {
	VesselName = "SaveTheShip_Vessel",
	OceanFolderName = "OceanReference",

	-- S.S. MAYDAY v4 148x60 Vessel dimensions (studs)
	ShipLength = 148,
	ShipBeam = 60,
	DeckUpperY = 13.5,
	DeckLowerY = -2.5,
	BridgeDeckY = 25.5,
	ContainmentHalfX = 31.0,
	ContainmentMinY = -6.0,
	ContainmentMaxY = 54,
	ContainmentHalfZ = 74.0,

	-- Smooth, weighty calm-voyage wave response (ADR-001; storms surge higher in VS-02)
	StartCFrame = CFrame.new(0, 7, 0),
	BaseSpeed = 12,
	SimTickHz = 10,
	MaxRollDeg = 2.2,
	MaxPitchDeg = 1.2,
	WaveHeaveAmp = 0.45,
	WaveRollPeriod = 7.5,
	WavePitchPeriod = 6.2,

	-- Hybrid Ship-Relative Carry (PreSimulation)
	CarryRayLength = 8.5,
	CarryMaxStepStuds = 12,

	-- Full Ragdoll safety cap (GDI-L3-Q03, RSK-05)
	RagdollMinDuration = 1.5,
	RagdollMaxDuration = 2.5,

	-- OOB Watchdog (10 Hz)
	OOBCheckHz = 10,
	OceanY = 0,
	OOBKillOffsetY = -5,

	-- Remote rate limit
	RemoteCooldownSec = 1.0,

	-- VS-02 navigation: Helm + Reverse + Momentum Coasting/Anchor + Reef/Salvage.
	RouteLength = RouteCourse.RouteLength, -- Single Source of Truth from RouteCourse.luau!
	CorridorHalfWidth = 120,
	ThrottleSpeeds = { -6, 0, 6, 12, 18 }, -- REV, STOP, SLOW, CRUISE, FULL (legacy index reference)
	ReverseMaxSpeed = 9.0,
	CruiseMaxSpeed = RouteCourse.GetActivePreset().CruiseMaxSpeed,
	OverdriveExtraPerFrac = RouteCourse.GetActivePreset().OverdriveExtraPerFrac, -- At 1.3 throttle = 21.5 + 0.3 * 24 = 28.7 st/s (Fast30)
	OverdriveThreshold = 1.02,
	BoilerHeatRatePerSec = 6.5,
	BoilerCoolRatePerSec = 15.0,
	BoilerOverheatResetHeat = 40,
	BoilerOverheatThrottle = 0.65,
	SteerResponseRate = 6.8,
	WaterDragMaxPenalty = 0.35,
	SonarRangeStuds = 110,
	DefaultThrottle = 3,
	NavAccel = 6.5,
	MaxTurnRateDeg = 22,
	MaxHeadingDeg = 70,
	UnattendedGuideRateDeg = 1.6,
	UnattendedDriftAmpDeg = 1.8,
	HelmMaxDistance = 18,
	HelmInputMinInterval = 0.04,
	ShipCollisionRadius = 26,
	ReefHitCooldownSec = 4.0,
	ReefBounceSpeed = -4,
	SalvagePickupRadius = 42,

	-- VS-03 Hull Damage, 2-Stage Progressive Flooding & Bilge Pump/Bucket (GDI-L2-Q04, L2-Q05). [ASSUMPTION]
	MaxBreaches = 4,
	BreachInflowPerSec = 2.2,
	PumpDrainPerSec = 5.5,
	PumpRunDurationSec = 12.0,
	BucketBailAmount = 4.0,
	BucketBailCooldownSec = 1.5,
	BucketBailMinWater = 10.0,
	WetSlipMinWater = 25.0,
	WetSlipCooldownSec = 10.0,
	WetSlipChancePerSec = 0.22,
}

return table.freeze(ShipConfig)
