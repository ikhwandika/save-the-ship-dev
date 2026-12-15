--!strict
-- ShipConfig: Starting [ASSUMPTION] baseline numbers for VS-01 Ship Shell, Motion, Ragdoll & OOB Watchdog.

local ShipConfig = {
	VesselName = "SaveTheShip_Vessel",
	OceanFolderName = "OceanReference",

	-- Compact Multi-Zone Vessel dimensions (studs)
	ShipLength = 76,
	ShipBeam = 34,
	DeckUpperY = 10,
	DeckLowerY = 1,
	ContainmentHalfX = 18.5,
	ContainmentMinY = -3.5,
	ContainmentMaxY = 26,
	ContainmentHalfZ = 39.5,

	-- World-space motion & wave response (ADR-001)
	StartCFrame = CFrame.new(0, 6, 0),
	BaseSpeed = 14,
	SimTickHz = 10,
	MaxRollDeg = 10,
	MaxPitchDeg = 5,
	WaveHeaveAmp = 1.4,
	WaveRollPeriod = 5.5,
	WavePitchPeriod = 4.2,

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
