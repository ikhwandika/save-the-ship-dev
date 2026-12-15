--!strict
-- ShipConfig: Tuned baseline constants for VS-01 S.S. MAYDAY v4 (148x60 15-Module Vessel),
-- smooth weighty maritime motion, Hybrid Ship-Relative Carry, Client-Smooth Ragdoll, & 10 Hz OOB Watchdog.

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

	-- VS-02 navigation: Guided Course + Manual Speed/Evasion (GDI-L2-Q02). [ASSUMPTION] starting numbers
	RouteLength = 3000,
	CorridorHalfWidth = 120,
	ThrottleSpeeds = { 0, 6, 12, 18 }, -- STOP, SLOW, CRUISE, FULL (index = level + 1)
	DefaultThrottle = 2,
	NavAccel = 3,
	MaxTurnRateDeg = 9,
	GuideTurnRateDeg = 6,
	MaxHeadingDeg = 40,
	HelmMaxDistance = 18,
	HelmInputMinInterval = 0.04,
}

return table.freeze(ShipConfig)
