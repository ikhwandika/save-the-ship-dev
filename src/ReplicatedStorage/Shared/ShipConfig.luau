--!strict
-- ShipConfig: Baseline constants for VS-01 S.S. MAYDAY v4 (148x60 15-Module Blender Vessel),
-- Hybrid Ship-Relative Carry, Client-Smooth Ragdoll, & 10 Hz OOB Watchdog.

local ShipConfig = {
	VesselName = "SaveTheShip_Vessel",
	OceanFolderName = "OceanReference",

	-- S.S. MAYDAY v4 148x60 Vessel dimensions (studs)
	ShipLength = 148,
	ShipBeam = 60,
	DeckUpperY = 13.5,
	DeckLowerY = -2.5,
	BridgeDeckY = 25.5,
	ContainmentHalfX = 31.5,
	ContainmentMinY = -8.5,
	ContainmentMaxY = 54,
	ContainmentHalfZ = 75.5,

	-- World-space motion & wave response (ADR-001)
	StartCFrame = CFrame.new(0, 7, 0),
	BaseSpeed = 14,
	SimTickHz = 10,
	MaxRollDeg = 8,
	MaxPitchDeg = 4,
	WaveHeaveAmp = 1.4,
	WaveRollPeriod = 5.8,
	WavePitchPeriod = 4.4,

	-- Hybrid Ship-Relative Carry (PreSimulation)
	CarryRayLength = 8.5,
	CarryMaxStepStuds = 12,

	-- Full Ragdoll safety cap (GDI-L3-Q03, RSK-05)
	RagdollMinDuration = 1.5,
	RagdollMaxDuration = 2.5,

	-- OOB Watchdog (10 Hz)
	OOBCheckHz = 10,
	OceanY = 0,
	OOBKillOffsetY = -8,

	-- Remote rate limit
	RemoteCooldownSec = 1.0,
}

return table.freeze(ShipConfig)
