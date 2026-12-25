--!strict
-- SignpostingConfig: Centralized color palette, thresholds, deck geometry, and highlight styles
-- for the reactive Signposting & Action Cues system.

local SignpostingConfig = {
	Colors = {
		PONR = Color3.fromRGB(255, 56, 56),
		Fire = Color3.fromRGB(255, 112, 42),
		Electrified = Color3.fromRGB(72, 212, 255),
		Monster = Color3.fromRGB(255, 76, 132),
		BoilerOverheat = Color3.fromRGB(255, 186, 48),
		Breach = Color3.fromRGB(255, 92, 72),
		Engine = Color3.fromRGB(255, 174, 52),
		Power = Color3.fromRGB(255, 224, 72),
		Pump = Color3.fromRGB(64, 198, 255),
		PumpBlocked = Color3.fromRGB(255, 126, 62),
		ToolRack = Color3.fromRGB(68, 232, 138),
		Helm = Color3.fromRGB(255, 214, 72),
		Chest = Color3.fromRGB(255, 218, 64),
		StatusOk = Color3.fromRGB(52, 212, 118),
		StatusWarn = Color3.fromRGB(245, 72, 62),
		StatusWarnDim = Color3.fromRGB(165, 42, 42),
		StatusAmber = Color3.fromRGB(255, 186, 48),
	},

	Thresholds = {
		PumpAlertWaterPct = 20,
		BailMinWaterPct = 10,
		CriticalWaterPct = 60,
		BoilerHeatWarn = 75,
		BoilerHeatCritical = 85,
		HarborApproachPct = 92,
		AlarmCooldownSec = 6.0,
		OverheatSoundCooldownSec = 3.2,
		StairProximityStuds = 12,
	},

	DeckLevels = {
		LowerMaxY = 7.5,
		MainMaxY = 20.5,
	},

	StairWaypoints = {
		BridgeTop = Vector3.new(6.8, 26.5, -20.2),
		BridgeBot = Vector3.new(6.8, 15.0, -33.4),
		MainTop = Vector3.new(0, 15.0, -14.8),
		MainBot = Vector3.new(0, 1.5, 15.8),
	},

	HighlightStyle = {
		TechnicalFillTransparency = 0.60,
		TechnicalOutlineTransparency = 0.05,
		WayfindFillTransparency = 0.72,
		WayfindOutlineTransparency = 0.10,
	},

	CockpitKeys = { "HULL", "ENG", "PWR", "FIRE", "HEAT", "PUMP" },
}

return SignpostingConfig
