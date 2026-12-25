--!strict
-- RouteCourse: Deterministic 4,800-stud curved voyage course with S-Curve, Safe/Risky Island Fork,
-- reefs/island obstacles, floating salvage crates, and Final Harbor Sprint (GDI-L2-Q02, L1-Q08).

export type ReefDef = {
	Id: string,
	X: number,
	Z: number,
	Radius: number,
	Height: number,
	Kind: "Island" | "Reef",
}

export type SalvageDef = {
	Id: string,
	X: number,
	Z: number,
	Points: number,
}

export type SeaMineDef = {
	Id: string,
	X: number,
	Z: number,
	Radius: number,
	BonusPoints: number,
}

export type BlockadeDef = {
	Id: string,
	X: number,
	Z: number,
	Radius: number,
	HP: number,
	SectorMin: number,
	BonusPoints: number,
}

local RouteCourse = {}

RouteCourse.Presets = {
	Standard = { RouteLength = 6800, CruiseMaxSpeed = 16.5, OverdriveExtraPerFrac = 20.0 },
	Fast15   = { RouteLength = 7800, CruiseMaxSpeed = 19.0, OverdriveExtraPerFrac = 22.0 },
	Fast20   = { RouteLength = 8200, CruiseMaxSpeed = 20.0, OverdriveExtraPerFrac = 23.0 },
	Fast30   = { RouteLength = 8800, CruiseMaxSpeed = 21.5, OverdriveExtraPerFrac = 24.0 },
}
RouteCourse.ActivePreset = "Standard"

function RouteCourse.GetActivePreset()
	return RouteCourse.Presets[RouteCourse.ActivePreset] or RouteCourse.Presets.Fast30
end

RouteCourse.RouteLength = RouteCourse.GetActivePreset().RouteLength

-- Single Source of Truth for all Route Zone boundaries (edit here -> updates Bounds, Buoys, Minimap & Lighting!)
local ACT4_SHIFT_Z = -(RouteCourse.RouteLength - 4800)
RouteCourse.Zones = {
	BayEndZ = -800,
	SCurveEndZ = -2000,
	ForkEndZ = -3800,
	AbyssalEndZ = -3800 + ACT4_SHIFT_Z, -- -5800 at 6,800 RouteLength
	ForkSignZ = -1960,
	ForkBuoyStartZ = -2060,
	ForkBuoyEndZ = -3740,
	ForkPreviewStartZ = -1650,
}

function RouteCourse.GetActIndex(z: number): number
	if z > RouteCourse.Zones.BayEndZ then
		return 1 -- BAY (Morning)
	elseif z > RouteCourse.Zones.SCurveEndZ then
		return 2 -- S-CURVE (Afternoon)
	elseif z > RouteCourse.Zones.ForkEndZ then
		return 3 -- FORK (Dusk)
	elseif z > RouteCourse.Zones.AbyssalEndZ then
		return 4 -- ABYSSAL (Night + Searchlights)
	end
	return 5 -- SPRINT / HARBOR (Warm Dawn)
end

-- Single Source of Truth for Time-of-Day & Atmosphere per Voyage Zone (1..5)
-- Edit ClockTime, Colors, or Floodlights here to customize every zone's mood without touching client scripts!
RouteCourse.BiomeProfiles = {
	[1] = { -- Zone 1: Sunlit Departure Port (BAY)
		ClockTime = 10.5,
		Brightness = 1.45,
		Ambient = Color3.fromRGB(74, 92, 112),
		OutdoorAmbient = Color3.fromRGB(96, 118, 140),
		Density = 0.24, Haze = 1.0,
		AtmosColor = Color3.fromRGB(186, 218, 242),
		AtmosDecay = Color3.fromRGB(98, 126, 152),
		Sat = 0.04, Contrast = 0.02, Tint = Color3.fromRGB(255, 255, 255),
		OceanColor = Color3.fromRGB(22, 132, 178),
		Floodlights = false,
	},
	[2] = { -- Zone 2: Shipwreck Strait (S-CURVE)
		ClockTime = 15.8,
		Brightness = 1.32,
		Ambient = Color3.fromRGB(64, 80, 98),
		OutdoorAmbient = Color3.fromRGB(84, 102, 120),
		Density = 0.34, Haze = 1.6,
		AtmosColor = Color3.fromRGB(122, 148, 168),
		AtmosDecay = Color3.fromRGB(58, 76, 92),
		Sat = -0.10, Contrast = 0.05, Tint = Color3.fromRGB(234, 242, 250),
		OceanColor = Color3.fromRGB(16, 86, 114),
		Floodlights = false,
	},
	[3] = { -- Zone 3: Sea-Stack Fork (SAFE / RISKY Dusk)
		ClockTime = 17.6,
		Brightness = 1.25,
		Ambient = Color3.fromRGB(58, 70, 92),
		OutdoorAmbient = Color3.fromRGB(78, 92, 116),
		Density = 0.40, Haze = 2.0,
		AtmosColor = Color3.fromRGB(96, 92, 124),
		AtmosDecay = Color3.fromRGB(48, 42, 68),
		Sat = -0.14, Contrast = 0.08, Tint = Color3.fromRGB(232, 224, 246),
		OceanColor = Color3.fromRGB(11, 52, 86),
		Floodlights = false,
	},
	[4] = { -- Zone 4: Abyssal Reach (Deep Night + Auto Ship Searchlights)
		ClockTime = 21.0,
		Brightness = 0.85,
		Ambient = Color3.fromRGB(42, 54, 76),
		OutdoorAmbient = Color3.fromRGB(52, 66, 92),
		Density = 0.46, Haze = 2.3,
		AtmosColor = Color3.fromRGB(48, 62, 92),
		AtmosDecay = Color3.fromRGB(22, 30, 50),
		Sat = -0.18, Contrast = 0.10, Tint = Color3.fromRGB(205, 222, 248),
		OceanColor = Color3.fromRGB(8, 32, 62),
		Floodlights = true,
	},
	[5] = { -- Zone 5: Grand Lighthouse Harbor (Warm Dawn Arrival)
		ClockTime = 6.3,
		Brightness = 1.40,
		Ambient = Color3.fromRGB(84, 78, 92),
		OutdoorAmbient = Color3.fromRGB(112, 98, 108),
		Density = 0.28, Haze = 1.3,
		AtmosColor = Color3.fromRGB(218, 168, 128),
		AtmosDecay = Color3.fromRGB(96, 68, 62),
		Sat = 0.06, Contrast = 0.05, Tint = Color3.fromRGB(255, 242, 224),
		OceanColor = Color3.fromRGB(20, 88, 134),
		Floodlights = false,
	},
}

function RouteCourse.IsInFork(z: number): boolean
	return z <= RouteCourse.Zones.SCurveEndZ and z >= RouteCourse.Zones.ForkEndZ
end

function RouteCourse.GetBounds(z: number, currentX: number): (number, number, number, number, string)
	local Z = RouteCourse.Zones
	local centerX, minX, maxX, halfW, laneName: string
	if z > Z.BayEndZ then
		-- Gentle curve past the Departure Port exit gate (-180..BayEndZ) for natural early steering onboarding
		local t = math.clamp((-180 - z) / math.max(1, -180 - Z.BayEndZ), 0, 1)
		centerX = 28 * math.sin(math.pi * t)
		halfW = 115
		minX, maxX, laneName = centerX - halfW, centerX + halfW, "BAY"
	elseif z > Z.SCurveEndZ then
		local t = math.clamp((Z.BayEndZ - z) / math.max(1, Z.BayEndZ - Z.SCurveEndZ), 0, 1)
		centerX = 95 * math.sin(2 * math.pi * t)
		halfW = 115
		minX, maxX, laneName = centerX - halfW, centerX + halfW, "S-CURVE"
	elseif z > Z.ForkEndZ then
		local t = math.clamp((Z.SCurveEndZ - z) / math.max(1, Z.SCurveEndZ - Z.ForkEndZ), 0, 1)
		local s = math.sin(math.pi * t)
		local islandHalf = 48 * s
		local innerPad = 8 * s
		if currentX < 0 then
			minX = -120 - 55 * s
			maxX = -islandHalf - innerPad
			centerX = (minX + maxX) * 0.5
			halfW = (maxX - minX) * 0.5
			laneName = "RISKY"
		else
			minX = islandHalf + innerPad
			maxX = 120 + 145 * s
			centerX = (minX + maxX) * 0.5
			halfW = (maxX - minX) * 0.5
			laneName = "SAFE"
		end
	elseif z > Z.AbyssalEndZ then
		-- Abyssal Reach (ForkEndZ .. AbyssalEndZ): wide sweeping ocean trench with reefs, sea mines & high-value salvage
		local t = math.clamp((Z.ForkEndZ - z) / math.max(1, Z.ForkEndZ - Z.AbyssalEndZ), 0, 1)
		centerX = 105 * math.sin(2 * math.pi * t)
		halfW = 120
		minX, maxX, laneName = centerX - halfW, centerX + halfW, "ABYSSAL"
	else
		centerX, minX, maxX, halfW, laneName = 0, -120, 120, 120, "SPRINT"
	end

	-- Optional Studio-editable CorridorBounds walls (LeftWall* / RightWall*, supports multi-segment LeftWall_1..N / RightWall_1..N)
	local ws = game:GetService("Workspace")
	local gp = ws:FindFirstChild("Gameplay")
	local mw = ws:FindFirstChild("MaritimeWorld")
	local cb = (gp and gp:FindFirstChild("CorridorBounds")) or (mw and mw:FindFirstChild("CorridorBounds"))
	if cb then
		local bestLeftX: number? = nil
		local bestLeftDist = math.huge
		local bestRightX: number? = nil
		local bestRightDist = math.huge

		for _, d in ipairs(cb:GetDescendants()) do
			if d:IsA("BasePart") then
				local isLeft = string.sub(d.Name, 1, 8) == "LeftWall"
				local isRight = string.sub(d.Name, 1, 9) == "RightWall"
				if isLeft or isRight then
					local cf = d.CFrame
					local hz = (math.abs(cf.RightVector.Z) * d.Size.X + math.abs(cf.UpVector.Z) * d.Size.Y + math.abs(cf.LookVector.Z) * d.Size.Z) * 0.5
					local zMin = d.Position.Z - hz
					local zMax = d.Position.Z + hz
					if z >= zMin and z <= zMax then
						local dist = math.abs(z - d.Position.Z)
						if isLeft and dist < bestLeftDist then
							bestLeftDist = dist
							bestLeftX = d.Position.X
						elseif isRight and dist < bestRightDist then
							bestRightDist = dist
							bestRightX = d.Position.X
						end
					end
				end
			end
		end

		if bestLeftX ~= nil and laneName ~= "SAFE" then
			minX = bestLeftX
		end
		if bestRightX ~= nil and laneName ~= "RISKY" then
			maxX = bestRightX
		end
		if bestLeftX ~= nil or bestRightX ~= nil then
			if minX > maxX then
				minX, maxX = maxX, minX
			end
			centerX = (minX + maxX) * 0.5
			halfW = math.max(20, (maxX - minX) * 0.5)
		end
	end

	return centerX, minX, maxX, halfW, laneName
end

RouteCourse.Reefs = {
	-- S-Curve Reef Channel (-800 .. -2000)
	{ Id = "Reef_SC1", X = 42, Z = -1050, Radius = 16, Height = 12, Kind = "Reef" },
	{ Id = "Reef_SC2", X = 25, Z = -1400, Radius = 18, Height = 14, Kind = "Reef" },
	{ Id = "Reef_SC3", X = -135, Z = -1720, Radius = 16, Height = 12, Kind = "Reef" },

	-- Central Fork Island (-2000 .. -3800)
	{ Id = "ForkIsland_1", X = 0, Z = -2300, Radius = 24, Height = 26, Kind = "Island" },
	{ Id = "ForkIsland_2", X = 0, Z = -2600, Radius = 36, Height = 34, Kind = "Island" },
	{ Id = "ForkIsland_3", X = 0, Z = -2900, Radius = 44, Height = 42, Kind = "Island" },
	{ Id = "ForkIsland_4", X = 0, Z = -3200, Radius = 36, Height = 34, Kind = "Island" },
	{ Id = "ForkIsland_5", X = 0, Z = -3500, Radius = 24, Height = 26, Kind = "Island" },

	-- Risky Shortcut Reefs (left channel)
	{ Id = "Reef_Risky1", X = -88, Z = -2450, Radius = 14, Height = 12, Kind = "Reef" },
	{ Id = "Reef_Risky2", X = -142, Z = -2900, Radius = 14, Height = 12, Kind = "Reef" },
	{ Id = "Reef_Risky3", X = -85, Z = -3350, Radius = 14, Height = 12, Kind = "Reef" },

	-- Safe Detour Reefs (right channel, wide clearance)
	{ Id = "Reef_Safe1", X = 185, Z = -2650, Radius = 15, Height = 12, Kind = "Reef" },
	{ Id = "Reef_Safe2", X = 135, Z = -3200, Radius = 15, Height = 12, Kind = "Reef" },

	-- Abyssal Reach Reefs (-3800 .. -7800)
	{ Id = "Reef_Ab1", X = 52,   Z = -4120, Radius = 17, Height = 14, Kind = "Reef" },
	{ Id = "Reef_Ab2", X = 128,  Z = -4480, Radius = 18, Height = 15, Kind = "Reef" },
	{ Id = "Reef_Ab3", X = -28,  Z = -4860, Radius = 17, Height = 14, Kind = "Reef" },
	{ Id = "Reef_Ab4", X = -126, Z = -5240, Radius = 18, Height = 15, Kind = "Reef" },
	{ Id = "Reef_Ab5", X = -42,  Z = -5560, Radius = 16, Height = 13, Kind = "Reef" },
	{ Id = "Reef_Ab6", X = 86,   Z = -4680, Radius = 17, Height = 14, Kind = "Reef" },
	{ Id = "Reef_Ab7", X = -72,  Z = -5050, Radius = 18, Height = 15, Kind = "Reef" },
	{ Id = "Reef_Ab8", X = 38,   Z = -5420, Radius = 16, Height = 13, Kind = "Reef" },

	-- Final Harbor Sprint (auto-aligned to RouteLength via ACT4_SHIFT_Z!)
	{ Id = "Reef_Sprint1", X = -55, Z = -4050 + ACT4_SHIFT_Z, Radius = 16, Height = 12, Kind = "Reef" },
	{ Id = "Reef_Sprint2", X = 55, Z = -4350 + ACT4_SHIFT_Z, Radius = 16, Height = 12, Kind = "Reef" },
	{ Id = "Reef_Sprint3", X = 0, Z = -4600 + ACT4_SHIFT_Z, Radius = 15, Height = 12, Kind = "Reef" },
} :: { ReefDef }

RouteCourse.SalvageCrates = {
	{ Id = "Salvage_Bay1", X = 18, Z = -480, Points = 75 },
	{ Id = "Salvage_SC1", X = 135, Z = -1120, Points = 100 },
	{ Id = "Salvage_SC2", X = -125, Z = -1680, Points = 100 },
	{ Id = "Salvage_Risky1", X = -125, Z = -2320, Points = 150 },
	{ Id = "Salvage_Risky2", X = -100, Z = -2700, Points = 150 },
	{ Id = "Salvage_Risky3", X = -115, Z = -3100, Points = 150 },
	{ Id = "Salvage_Risky4", X = -120, Z = -3480, Points = 150 },
	{ Id = "Salvage_Safe1", X = 210, Z = -2950, Points = 100 },
	{ Id = "Salvage_Ab1", X = 95, Z = -4280, Points = 150 },
	{ Id = "Salvage_Ab2", X = -10, Z = -4800, Points = 175 },
	{ Id = "Salvage_Ab3", X = -95, Z = -5360, Points = 200 },
	{ Id = "Salvage_Ab4", X = 48,  Z = -5120, Points = 200 },
	{ Id = "Salvage_Ab5", X = -64, Z = -5620, Points = 225 },
	{ Id = "Salvage_Sprint1", X = 0, Z = -4220 + ACT4_SHIFT_Z, Points = 100 },
} :: { SalvageDef }

-- Shootable Naval Sea Mines across Zone 1-4 (steer around OR shoot with [2] for +50!)
RouteCourse.SeaMines = {
	{ Id = "SeaMine_Bay1", X = -34,  Z = -560,  Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_SC1",  X = 72,   Z = -1260, Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_R1",   X = -112, Z = -2380, Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_R2", X = -134, Z = -2680, Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_R3", X = -96,  Z = -2960, Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_R4", X = -128, Z = -3240, Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_R5", X = -104, Z = -3490, Radius = 11, BonusPoints = 50 },
	{ Id = "SeaMine_Ab1", X = 88,  Z = -4360, Radius = 11, BonusPoints = 60 },
	{ Id = "SeaMine_Ab2", X = -18, Z = -4940, Radius = 11, BonusPoints = 60 },
	{ Id = "SeaMine_Ab3", X = -92, Z = -5420, Radius = 11, BonusPoints = 60 },
	{ Id = "SeaMine_Ab4", X = 54,  Z = -5180, Radius = 11, BonusPoints = 65 },
	{ Id = "SeaMine_Ab5", X = -48, Z = -5660, Radius = 11, BonusPoints = 65 },
} :: { SeaMineDef }

-- Shootable Floating Supply Barrels across Acts 1-3 (+40 Gold, -10% Water, -20% Boiler Heat)
RouteCourse.SupplyBarrels = {
	{ Id = "Barrel_Bay1",   X = 28,   Z = -320,  Radius = 10, BonusPoints = 40 },
	{ Id = "Barrel_SC1",    X = -22,  Z = -960,  Radius = 10, BonusPoints = 40 },
	{ Id = "Barrel_SC2",    X = 88,   Z = -1520, Radius = 10, BonusPoints = 40 },
	{ Id = "Barrel_Fork1",  X = 12,   Z = -2020, Radius = 10, BonusPoints = 40 },
	{ Id = "Barrel_Safe1",  X = 165,  Z = -2820, Radius = 10, BonusPoints = 40 },
	{ Id = "Barrel_Risky1", X = -118, Z = -3390, Radius = 10, BonusPoints = 40 },
	{ Id = "Barrel_Ab1",    X = 76,   Z = -4180, Radius = 10, BonusPoints = 50 },
	{ Id = "Barrel_Ab2",    X = -58,  Z = -5040, Radius = 10, BonusPoints = 50 },
	{ Id = "Barrel_Ab3",    X = 24,   Z = -5680, Radius = 10, BonusPoints = 50 },
	{ Id = "Barrel_Ab4",    X = -28,  Z = -5280, Radius = 10, BonusPoints = 50 },
	{ Id = "Barrel_Ab5",    X = 62,   Z = -5540, Radius = 10, BonusPoints = 50 },
} :: { SeaMineDef }

-- Large MaritimeWorld Landmarks & Structures (Act 1 Wharfs/Beacons, Act 2 Wrecks/Cliffs, Act 3 Arches/Fork/Pillars, Act 4 Breakwaters)
export type WorldBoxDef = {
	Id: string,
	MinX: number,
	MaxX: number,
	MinZ: number,
	MaxZ: number,
	CX: number?,
	CZ: number?,
	HalfX: number?,
	HalfZ: number?,
	RightX: number?,
	RightZ: number?,
}

RouteCourse.WorldBoxObstacles = {
	-- Act 1 Twin Timber Wharfs & Warehouses
	{ Id = "Wharf_Port", MinX = -96, MaxX = -55, MinZ = -120, MaxZ = 116 },
	{ Id = "Wharf_Stbd", MinX = 55, MaxX = 96, MinZ = -120, MaxZ = 116 },
	-- Act 4 Twin Stone Breakwaters (auto-aligned to RouteLength!)
	{ Id = "Breakwater_Port", MinX = -146, MaxX = -110, MinZ = -4750 + ACT4_SHIFT_Z, MaxZ = -4275 + ACT4_SHIFT_Z },
	{ Id = "Breakwater_Stbd", MinX = 110, MaxX = 146, MinZ = -4750 + ACT4_SHIFT_Z, MaxZ = -4275 + ACT4_SHIFT_Z },
	-- Act 4 Harbor Quay / Village Backstop
	{ Id = "Harbor_QuayWall", MinX = -220, MaxX = 220, MinZ = -5100 + ACT4_SHIFT_Z, MaxZ = -4865 + ACT4_SHIFT_Z },
} :: { WorldBoxDef }

RouteCourse.WorldCircleObstacles = {
	-- Act 1 Bay Exit Lighthouse Beacons & Sea-Wall Wings
	{ Id = "GateBeacon_Port", X = -114, Z = -185, Radius = 14 },
	{ Id = "GateBeacon_Stbd", X = 114, Z = -185, Radius = 14 },
	{ Id = "SisterShip", X = -124, Z = 10, Radius = 24 },
	{ Id = "Act1_Isl_P1", X = -225, Z = -350, Radius = 64 },
	{ Id = "Act1_Isl_S1", X = 245, Z = -430, Radius = 70 },
	{ Id = "Act1_Isl_P2", X = -210, Z = -680, Radius = 60 },
	{ Id = "Act1_Isl_S2", X = 265, Z = -730, Radius = 66 },
	-- Act 2 Split Leviathan Wrecks & Basalt Cliffs
	{ Id = "Leviathan_Bow", X = -102, Z = -1340, Radius = 30 },
	{ Id = "Leviathan_Stern", X = 106, Z = -1425, Radius = 30 },
	{ Id = "TiltedBeacon", X = 221, Z = -1060, Radius = 14 },
	{ Id = "Act2_Cliff_1", X = -210, Z = -930, Radius = 64 },
	{ Id = "Act2_Cliff_2", X = 285, Z = -1100, Radius = 72 },
	{ Id = "Act2_Cliff_3", X = -165, Z = -1260, Radius = 68 },
	{ Id = "Act2_Cliff_4", X = 175, Z = -1540, Radius = 70 },
	{ Id = "Act2_Cliff_5", X = -315, Z = -1700, Radius = 74 },
	{ Id = "Act2_Cliff_6", X = 185, Z = -1880, Radius = 66 },
	-- Act 3 Sea-Stack Arch Legs & Safe Pillars
	{ Id = "ArchN_LegL", X = -208, Z = -2580, Radius = 26 },
	{ Id = "ArchN_LegR", X = -28, Z = -2580, Radius = 24 },
	{ Id = "ArchS_LegL", X = -208, Z = -3140, Radius = 26 },
	{ Id = "ArchS_LegR", X = -28, Z = -3140, Radius = 24 },
	{ Id = "SafePillar_1", X = 78, Z = -2380, Radius = 12 },
	{ Id = "SafePillar_2", X = 252, Z = -2460, Radius = 12 },
	{ Id = "SafePillar_3", X = 82, Z = -2820, Radius = 12 },
	{ Id = "SafePillar_4", X = 268, Z = -2900, Radius = 12 },
	{ Id = "SafePillar_5", X = 80, Z = -3260, Radius = 12 },
	{ Id = "SafePillar_6", X = 248, Z = -3360, Radius = 12 },
	-- Act 4 Welcome Arch Piers & Lighthouse Headland (auto-aligned to RouteLength!)
	{ Id = "WelcomePier_Port", X = -96, Z = -4740 + ACT4_SHIFT_Z, Radius = 13 },
	{ Id = "WelcomePier_Stbd", X = 96, Z = -4740 + ACT4_SHIFT_Z, Radius = 13 },
	{ Id = "Lighthouse_Headland", X = 148, Z = -4740 + ACT4_SHIFT_Z, Radius = 44 },
} :: { { Id: string, X: number, Z: number, Radius: number } }

export type WorldCircleDef = {
	Id: string,
	X: number,
	Z: number,
	Radius: number,
}

local _cachedWorldCircles: { WorldCircleDef }? = nil
local _cachedWorldBoxes: { WorldBoxDef }? = nil

function RouteCourse.HasMaritimeWorld(): boolean
	return game:GetService("Workspace"):FindFirstChild("MaritimeWorld") ~= nil
end

function RouteCourse.GetWorldObstacles(forceRefresh: boolean?): ({ WorldCircleDef }, { WorldBoxDef })
	if not forceRefresh and _cachedWorldCircles and _cachedWorldBoxes then
		return _cachedWorldCircles, _cachedWorldBoxes
	end

	-- On Client, prefer Server-replicated obstacle snapshot (unaffected by StreamingEnabled!)
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	if RunService:IsClient() then
		local json = ReplicatedStorage:GetAttribute("VS08_WorldObstaclesJson")
		if type(json) == "string" and json ~= "" then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(json)
			end)
			if ok and type(decoded) == "table" and type(decoded.C) == "table" and type(decoded.B) == "table" then
				_cachedWorldCircles = decoded.C
				_cachedWorldBoxes = decoded.B
				return _cachedWorldCircles :: { WorldCircleDef }, _cachedWorldBoxes :: { WorldBoxDef }
			end
		end
	end

	local mw = game:GetService("Workspace"):FindFirstChild("MaritimeWorld")
	if not mw then
		return RouteCourse.WorldCircleObstacles, RouteCourse.WorldBoxObstacles
	end

	local circles: { WorldCircleDef } = {}
	local boxes: { WorldBoxDef } = {}
	for _, act in ipairs(mw:GetChildren()) do
		if act.Name ~= "OceanTiles" and act.Name ~= "ParallaxHorizon" and act.Name ~= "LightingPresets" and act.Name ~= "Markers" and act.Name ~= "CorridorBounds" then
			for _, cat in ipairs(act:GetChildren()) do
				if cat.Name == "Macro" or cat.Name == "Meso" then
					for _, d in ipairs(cat:GetDescendants()) do
						if d:IsA("BasePart")
							and (d.Transparency < 0.85 or d:GetAttribute("CollisionProxy") == true)
							and d.Name ~= "PivotRoot"
							and not string.find(d.Name, "Foam")
							and not string.find(d.Name, "Mist")
							and not string.find(d.Name, "Emitter")
						then
							local minY = d.Position.Y - d.Size.Y * 0.5
							local maxY = d.Position.Y + d.Size.Y * 0.5
							if minY <= 18 and maxY >= -6 then
								local sx, sz = d.Size.X, d.Size.Z
								if math.abs(sx - sz) <= 10 and sx <= 280 then
									table.insert(circles, {
										Id = d.Name,
										X = d.Position.X,
										Z = d.Position.Z,
										Radius = math.max(sx, sz) * 0.40,
									})
								else
									local cf = d.CFrame
									local rx, ux, lz = cf.RightVector, cf.UpVector, cf.LookVector
									local hx = (math.abs(rx.X) * d.Size.X + math.abs(ux.X) * d.Size.Y + math.abs(lz.X) * d.Size.Z) * 0.5
									local hz = (math.abs(rx.Z) * d.Size.X + math.abs(ux.Z) * d.Size.Y + math.abs(lz.Z) * d.Size.Z) * 0.5
									local r2Len = math.sqrt(rx.X * rx.X + rx.Z * rx.Z)
									local rightX = if r2Len > 0.01 then (rx.X / r2Len) else 1
									local rightZ = if r2Len > 0.01 then (rx.Z / r2Len) else 0
									table.insert(boxes, {
										Id = d.Name,
										MinX = d.Position.X - hx,
										MaxX = d.Position.X + hx,
										MinZ = d.Position.Z - hz,
										MaxZ = d.Position.Z + hz,
										CX = d.Position.X,
										CZ = d.Position.Z,
										HalfX = d.Size.X * 0.5 * 0.92,
										HalfZ = d.Size.Z * 0.5 * 0.92,
										RightX = rightX,
										RightZ = rightZ,
									})
								end
							end
						end
					end
				end
			end
		end
	end

	if not RunService:IsClient() then
		_cachedWorldCircles = circles
		_cachedWorldBoxes = boxes
	end
	return circles, boxes
end

local function readMarkersFolder(subfolderName: string): { Instance }?
	local ws = game:GetService("Workspace")
	local gp = ws:FindFirstChild("Gameplay")
	local mw = ws:FindFirstChild("MaritimeWorld")
	local markers = (gp and gp:FindFirstChild("Markers")) or (mw and mw:FindFirstChild("Markers"))
	local sub = markers and markers:FindFirstChild(subfolderName)
	if not sub then
		return nil
	end
	local items = sub:GetChildren()
	if #items == 0 then
		return nil
	end
	return items
end

local function getMarkerPosition(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Attachment") then
		return inst.WorldPosition
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

function RouteCourse.GetActiveSeaMines(): { SeaMineDef }
	local items = readMarkersFolder("SeaMines")
	if not items then
		return RouteCourse.SeaMines
	end
	local out: { SeaMineDef } = {}
	for i, inst in ipairs(items) do
		local pos = getMarkerPosition(inst)
		if pos then
			table.insert(out, {
				Id = inst.Name ~= "" and inst.Name or ("MarkerMine_" .. tostring(i)),
				X = pos.X,
				Z = pos.Z,
				Radius = tonumber(inst:GetAttribute("Radius")) or 11,
				BonusPoints = tonumber(inst:GetAttribute("BonusPoints")) or 50,
			})
		end
	end
	return if #out > 0 then out else RouteCourse.SeaMines
end

function RouteCourse.GetActiveSupplyBarrels(): { SeaMineDef }
	local items = readMarkersFolder("SupplyBarrels")
	if not items then
		return RouteCourse.SupplyBarrels
	end
	local out: { SeaMineDef } = {}
	for i, inst in ipairs(items) do
		local pos = getMarkerPosition(inst)
		if pos then
			table.insert(out, {
				Id = inst.Name ~= "" and inst.Name or ("MarkerBarrel_" .. tostring(i)),
				X = pos.X,
				Z = pos.Z,
				Radius = tonumber(inst:GetAttribute("Radius")) or 10,
				BonusPoints = tonumber(inst:GetAttribute("BonusPoints")) or 40,
			})
		end
	end
	return if #out > 0 then out else RouteCourse.SupplyBarrels
end

function RouteCourse.GetActiveSalvageCrates(): { SalvageDef }
	local items = readMarkersFolder("SalvageCrates")
	if not items then
		return RouteCourse.SalvageCrates
	end
	local out: { SalvageDef } = {}
	for i, inst in ipairs(items) do
		local pos = getMarkerPosition(inst)
		if pos then
			table.insert(out, {
				Id = inst.Name ~= "" and inst.Name or ("MarkerSalvage_" .. tostring(i)),
				X = pos.X,
				Z = pos.Z,
				Points = tonumber(inst:GetAttribute("Points")) or 125,
			})
		end
	end
	return if #out > 0 then out else RouteCourse.SalvageCrates
end

RouteCourse.Blockades = {
	-- Act 2 S-Curve (-800 .. -2000)
	{ Id = "Blockade_SC1", X = -58, Z = -1260, Radius = 16, HP = 1, SectorMin = 1, BonusPoints = 80 },
	{ Id = "Blockade_SC2", X = 42, Z = -1680, Radius = 16, HP = 2, SectorMin = 1, BonusPoints = 90 },
	-- Act 3 RISKY Fork (-2000 .. -3800)
	{ Id = "Blockade_Risky1", X = -105, Z = -2550, Radius = 17, HP = 1, SectorMin = 1, BonusPoints = 100 },
	{ Id = "Blockade_Risky2", X = -112, Z = -3180, Radius = 18, HP = 2, SectorMin = 1, BonusPoints = 120 },
	-- Act 4 Abyssal Reach (-3800 .. -5800)
	{ Id = "Blockade_Abyss1", X = 64, Z = -4350, Radius = 17, HP = 2, SectorMin = 2, BonusPoints = 140 },
} :: { BlockadeDef }

function RouteCourse.GetActiveBlockades(sectorNumber: number?): { BlockadeDef }
	local sec = sectorNumber or 1
	local items = readMarkersFolder("BlockadeSpawns")
	local source: { BlockadeDef } = {}
	if items then
		for i, inst in ipairs(items) do
			local pos = getMarkerPosition(inst)
			if pos then
				table.insert(source, {
					Id = if inst.Name ~= "" then inst.Name else ("MarkerBlockade_" .. tostring(i)),
					X = pos.X,
					Z = pos.Z,
					Radius = tonumber(inst:GetAttribute("Radius")) or 16,
					HP = math.max(1, math.floor(tonumber(inst:GetAttribute("HP")) or 1)),
					SectorMin = math.max(1, math.floor(tonumber(inst:GetAttribute("SectorMin")) or 1)),
					BonusPoints = tonumber(inst:GetAttribute("BonusPoints")) or 80,
				})
			end
		end
	end
	if #source == 0 then
		source = RouteCourse.Blockades
	end
	local out: { BlockadeDef } = {}
	for _, b in ipairs(source) do
		if b.SectorMin <= sec then
			table.insert(out, b)
		end
	end
	return out
end

return table.freeze(RouteCourse)
