--!strict
-- RodCatalog (V2.1): 10-Tier Rod Progression (2 Vanta starters + 8 Blender slots for V2.5)
-- with LuckMult, MaxWeightKg, ReelSpeed, Sector unlock gates, and Vanta RodPose/RodFlex metadata.

export type RodFlexDef = {
	Freq: number,
	Damping: number,
	Max: number,
	Gain: number,
	Side: number,
	Sag: number,
	Wave: number,
	Twist: number,
}

export type RodDef = {
	Id: string,
	Tier: number,
	DisplayName: string,
	Price: number,
	LuckMult: number,
	LureSpeed: number,
	MaxWeightKg: number,
	ReelSpeed: number,
	RequiredSector: number,
	VisualModel: string,
	TargetModel: string,
	Bobber: string,
	BobberSpin: number,
	Hold: number,
	Butt: number,
	Knob: Vector3,
	Flex: RodFlexDef,
}

local DEFAULT_FLEX: RodFlexDef = {
	Freq = 2.6,
	Damping = 0.32,
	Max = 55,
	Gain = 1.5,
	Side = 0.45,
	Sag = 0.03,
	Wave = 0.012,
	Twist = 3,
}

local VANTA_FLEX: RodFlexDef = {
	Freq = 4.0,
	Damping = 0.4,
	Max = 80,
	Gain = 1.9,
	Side = 0.7,
	Sag = 0.012,
	Wave = 0.01,
	Twist = 0,
}

local RodCatalog = {}

RodCatalog.DefaultRodId = "DriftwoodRod"

RodCatalog.Rods = {
	{
		Id = "DriftwoodRod", Tier = 1, DisplayName = "Driftwood Rod", Price = 0,
		LuckMult = 1.0, LureSpeed = 0.0, MaxWeightKg = 25, ReelSpeed = 1.00, RequiredSector = 1,
		VisualModel = "DriftwoodRod", TargetModel = "DriftwoodRod", Bobber = "VantaFloat", BobberSpin = 0,
		Hold = 1.1, Butt = 1.1, Knob = Vector3.new(-0.38, -0.3, 0.05), Flex = VANTA_FLEX,
	},
	{
		Id = "BambooSkiffRod", Tier = 2, DisplayName = "Bamboo Skiff Rod", Price = 350,
		LuckMult = 1.2, LureSpeed = 0.04, MaxWeightKg = 45, ReelSpeed = 1.06, RequiredSector = 1,
		VisualModel = "VantaRod", TargetModel = "BambooSkiffRod", Bobber = "VantaFloat", BobberSpin = 0,
		Hold = 1.1, Butt = 1.1, Knob = Vector3.new(-0.38, -0.3, 0.05), Flex = VANTA_FLEX,
	},
	{
		Id = "VantaRod", Tier = 3, DisplayName = "Vanta Rod", Price = 850,
		LuckMult = 1.45, LureSpeed = 0.08, MaxWeightKg = 85, ReelSpeed = 1.14, RequiredSector = 1,
		VisualModel = "VantaRod", TargetModel = "VantaRod", Bobber = "VantaFloat", BobberSpin = 0,
		Hold = 1.1, Butt = 1.1, Knob = Vector3.new(-0.38, -0.3, 0.05), Flex = VANTA_FLEX,
	},
	{
		Id = "MarinerBrassRod", Tier = 4, DisplayName = "Mariner Brass Rod", Price = 1600,
		LuckMult = 1.75, LureSpeed = 0.12, MaxWeightKg = 180, ReelSpeed = 1.22, RequiredSector = 1,
		VisualModel = "VantaRod", TargetModel = "MarinerBrassRod", Bobber = "VantaFloat", BobberSpin = 0.4,
		Hold = 1.1, Butt = 1.1, Knob = Vector3.new(-0.38, -0.3, 0.05), Flex = VANTA_FLEX,
	},
	{
		Id = "HarpoonCasterRod", Tier = 5, DisplayName = "Harpoon Caster Rod", Price = 3200,
		LuckMult = 2.1, LureSpeed = 0.16, MaxWeightKg = 300, ReelSpeed = 1.30, RequiredSector = 1,
		VisualModel = "VantaRod", TargetModel = "HarpoonCasterRod", Bobber = "VantaFloat", BobberSpin = 0.6,
		Hold = 1.1, Butt = 1.1, Knob = Vector3.new(-0.38, -0.3, 0.05), Flex = VANTA_FLEX,
	},
	{
		Id = "SaturnRod", Tier = 6, DisplayName = "Saturn Rod", Price = 5800,
		LuckMult = 2.55, LureSpeed = 0.20, MaxWeightKg = 600, ReelSpeed = 1.38, RequiredSector = 1,
		VisualModel = "SaturnRod", TargetModel = "SaturnRod", Bobber = "StarFloat", BobberSpin = 0.9,
		Hold = 0, Butt = 0.8, Knob = Vector3.new(-0.78, -0.15, -0.32), Flex = DEFAULT_FLEX,
	},
	{
		Id = "StormcallerRod", Tier = 7, DisplayName = "Stormcaller Rod", Price = 9500,
		LuckMult = 3.1, LureSpeed = 0.25, MaxWeightKg = 1200, ReelSpeed = 1.46, RequiredSector = 1,
		VisualModel = "SaturnRod", TargetModel = "StormcallerRod", Bobber = "StarFloat", BobberSpin = 1.0,
		Hold = 0, Butt = 0.8, Knob = Vector3.new(-0.78, -0.15, -0.32), Flex = DEFAULT_FLEX,
	},
	{
		Id = "CoralReefSovereign", Tier = 8, DisplayName = "Coral Reef Sovereign", Price = 14500,
		LuckMult = 3.7, LureSpeed = 0.30, MaxWeightKg = 15000, ReelSpeed = 1.54, RequiredSector = 2,
		VisualModel = "SaturnRod", TargetModel = "CoralReefSovereign", Bobber = "StarFloat", BobberSpin = 1.1,
		Hold = 0, Butt = 0.8, Knob = Vector3.new(-0.78, -0.15, -0.32), Flex = DEFAULT_FLEX,
	},
	{
		Id = "AbyssalLanternRod", Tier = 9, DisplayName = "Abyssal Lantern Rod", Price = 22000,
		LuckMult = 4.4, LureSpeed = 0.35, MaxWeightKg = 50000, ReelSpeed = 1.62, RequiredSector = 2,
		VisualModel = "SaturnRod", TargetModel = "AbyssalLanternRod", Bobber = "StarFloat", BobberSpin = 1.2,
		Hold = 0, Butt = 0.8, Knob = Vector3.new(-0.78, -0.15, -0.32), Flex = DEFAULT_FLEX,
	},
	{
		Id = "LeviathanBaneRod", Tier = 10, DisplayName = "Leviathan Bane Rod", Price = 35000,
		LuckMult = 5.2, LureSpeed = 0.42, MaxWeightKg = 100000, ReelSpeed = 1.72, RequiredSector = 3,
		VisualModel = "SaturnRod", TargetModel = "LeviathanBaneRod", Bobber = "StarFloat", BobberSpin = 1.4,
		Hold = 0, Butt = 0.8, Knob = Vector3.new(-0.78, -0.15, -0.32), Flex = DEFAULT_FLEX,
	},
} :: { RodDef }

local _byId: { [string]: RodDef } = {}
for _, rod in ipairs(RodCatalog.Rods) do
	_byId[rod.Id] = rod
end

function RodCatalog.Get(rodId: string?): RodDef
	if type(rodId) == "string" and _byId[rodId] then
		return _byId[rodId]
	end
	return _byId[RodCatalog.DefaultRodId]
end

function RodCatalog.GetAll(): { RodDef }
	return RodCatalog.Rods
end

function RodCatalog.CanUnlock(rodId: string, highestSector: number): boolean
	local rod = _byId[rodId]
	if not rod then
		return false
	end
	return highestSector >= rod.RequiredSector
end

return table.freeze(RodCatalog)
