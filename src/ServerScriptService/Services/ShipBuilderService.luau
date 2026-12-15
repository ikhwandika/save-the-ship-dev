--!strict
-- ShipBuilderService: Builds the Stylized Cartoon-Arcade "S.S. MAYDAY" Compact Multi-Zone Vessel
-- with Thickened Invisible Hull Containment Shell, detailed interior/exterior landmarks, and maritime lighting.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShipConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShipConfig"))

local ShipBuilderService = {}

local function createPart(props: {
	ClassName: string?,
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Anchored: boolean?,
	Massless: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): BasePart
	local className = props.ClassName or "Part"
	local part = Instance.new(className) :: BasePart
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.Anchored = if props.Anchored ~= nil then props.Anchored else false
	part.Massless = if props.Massless ~= nil then props.Massless else true
	if part:IsA("Part") then
		if props.Shape then
			part.Shape = props.Shape
		end
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	part.Parent = props.Parent
	return part
end

local function weldToRoot(root: BasePart, part: BasePart)
	if part == root then
		return
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

function ShipBuilderService.ApplyMaritimeLighting()
	Lighting.Brightness = 2.4
	Lighting.ClockTime = 10.5
	Lighting.GeographicLatitude = 22
	Lighting.Ambient = Color3.fromRGB(110, 145, 175)
	Lighting.OutdoorAmbient = Color3.fromRGB(130, 165, 195)
	Lighting.FogColor = Color3.fromRGB(172, 222, 248)
	Lighting.FogStart = 280
	Lighting.FogEnd = 1600
end

function ShipBuilderService.BuildOceanReference(): Folder
	ShipBuilderService.ApplyMaritimeLighting()

	local existing = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = ShipConfig.OceanFolderName
	folder.Parent = Workspace

	createPart({
		Name = "OceanPlane",
		Size = Vector3.new(2400, 1, 2400),
		CFrame = CFrame.new(0, ShipConfig.OceanY - 0.5, -700),
		Color = Color3.fromRGB(28, 134, 206),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.1,
		CanCollide = false,
		Anchored = true,
		Massless = false,
		Parent = folder,
	})

	for i = 1, 16 do
		local zPos = -i * 80
		for _, sideX in ipairs({ -48, 48 }) do
			local buoyColor = if sideX < 0 then Color3.fromRGB(242, 82, 68) else Color3.fromRGB(255, 206, 56)
			createPart({
				Name = string.format("ChannelBuoy_%d_%s", i, if sideX < 0 then "L" else "R"),
				Size = Vector3.new(9, 3.5, 3.5),
				CFrame = CFrame.new(sideX, ShipConfig.OceanY + 3, zPos) * CFrame.Angles(0, 0, math.rad(90)),
				Color = buoyColor,
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Anchored = true,
				Massless = false,
				Parent = folder,
			})
			createPart({
				Name = string.format("BuoyFoam_%d_%s", i, if sideX < 0 then "L" else "R"),
				Size = Vector3.new(6, 0.3, 6),
				CFrame = CFrame.new(sideX, ShipConfig.OceanY + 0.1, zPos),
				Color = Color3.fromRGB(235, 248, 255),
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.35,
				CanCollide = false,
				Anchored = true,
				Massless = false,
				Parent = folder,
			})
		end
	end

	return folder
end

function ShipBuilderService.BuildVessel(): Model
	local existing = Workspace:FindFirstChild(ShipConfig.VesselName)
	if existing then
		existing:Destroy()
	end

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn then
		defaultSpawn:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = ShipConfig.VesselName

	local baseCF = ShipConfig.StartCFrame
	local partsToWeld: { BasePart } = {}

	local function addPart(props: {
		ClassName: string?,
		Name: string,
		Offset: CFrame,
		Size: Vector3,
		Color: Color3,
		Material: Enum.Material?,
		Transparency: number?,
		CanCollide: boolean?,
		Massless: boolean?,
		Shape: Enum.PartType?,
	}): BasePart
		local p = createPart({
			ClassName = props.ClassName,
			Name = props.Name,
			Size = props.Size,
			CFrame = baseCF * props.Offset,
			Color = props.Color,
			Material = props.Material,
			Transparency = props.Transparency,
			CanCollide = props.CanCollide,
			Anchored = false,
			Massless = props.Massless,
			Shape = props.Shape,
			Parent = model,
		})
		table.insert(partsToWeld, p)
		return p
	end

	local cNavy = Color3.fromRGB(32, 68, 126)
	local cRed = Color3.fromRGB(204, 52, 48)
	local cWhite = Color3.fromRGB(244, 247, 252)
	local cWoodLight = Color3.fromRGB(206, 152, 92)
	local cWoodDark = Color3.fromRGB(134, 88, 52)
	local cBrass = Color3.fromRGB(224, 178, 62)
	local cYellow = Color3.fromRGB(255, 204, 46)
	local cSteel = Color3.fromRGB(92, 104, 118)
	local cGlass = Color3.fromRGB(122, 206, 246)

	-- 1. Hull Root Keel (non-massless core body)
	local hullRoot = addPart({
		Name = "HullRoot",
		Offset = CFrame.new(0, -4, 0),
		Size = Vector3.new(30, 3, 72),
		Color = cRed,
		Material = Enum.Material.SmoothPlastic,
		Massless = false,
	})
	hullRoot.CustomPhysicalProperties = PhysicalProperties.new(2.0, 0.7, 0.0, 1.0, 1.0)
	model.PrimaryPart = hullRoot

	-- Tapered Pointed V-Bow Prow (WedgeParts rotated ±90° around Z so they taper horizontally to a sharp prow at -Z)
	addPart({
		ClassName = "WedgePart",
		Name = "BowProw_Port",
		Offset = CFrame.new(-7.5, 2.5, -43) * CFrame.Angles(0, 0, math.rad(-90)),
		Size = Vector3.new(10, 15, 14),
		Color = cNavy,
		CanCollide = true,
	})
	addPart({
		ClassName = "WedgePart",
		Name = "BowProw_Starboard",
		Offset = CFrame.new(7.5, 2.5, -43) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(10, 15, 14),
		Color = cNavy,
		CanCollide = true,
	})
	addPart({
		ClassName = "WedgePart",
		Name = "BowProw_KeelPort",
		Offset = CFrame.new(-7.5, -4, -43) * CFrame.Angles(0, 0, math.rad(-90)),
		Size = Vector3.new(3, 15, 14),
		Color = cRed,
		CanCollide = false,
	})
	addPart({
		ClassName = "WedgePart",
		Name = "BowProw_KeelStarboard",
		Offset = CFrame.new(7.5, -4, -43) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(3, 15, 14),
		Color = cRed,
		CanCollide = false,
	})
	addPart({
		ClassName = "WedgePart",
		Name = "BowProw_DeckPort",
		Offset = CFrame.new(-7.5, 7.5, -42.5) * CFrame.Angles(0, 0, math.rad(-90)),
		Size = Vector3.new(1, 15, 13),
		Color = cWoodLight,
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
	})
	addPart({
		ClassName = "WedgePart",
		Name = "BowProw_DeckStarboard",
		Offset = CFrame.new(7.5, 7.5, -42.5) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(1, 15, 13),
		Color = cWoodLight,
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
	})

	-- White Waterline Accent Stripe along both hull sides & stern
	for _, side in ipairs({ -1, 1 }) do
		addPart({
			Name = if side < 0 then "HullStripe_Port" else "HullStripe_Starboard",
			Offset = CFrame.new(side * 16.3, -1.8, 0),
			Size = Vector3.new(0.4, 1.2, 72),
			Color = cWhite,
			CanCollide = false,
		})
		addPart({
			Name = if side < 0 then "HullWall_Port" else "HullWall_Starboard",
			Offset = CFrame.new(side * 15.5, 2.5, 0),
			Size = Vector3.new(1.5, 10, 72),
			Color = cNavy,
		})
		addPart({
			Name = if side < 0 then "RubRail_Port" else "RubRail_Starboard",
			Offset = CFrame.new(side * 16.5, 7.2, 0),
			Size = Vector3.new(0.9, 1.1, 73),
			Color = Color3.fromRGB(48, 54, 62),
			CanCollide = false,
		})
	end

	-- Hull Portholes (Brass ring + warm glowing glass along Port & Starboard — Cylinder X-axis faces ±X)
	for _, side in ipairs({ -1, 1 }) do
		for _, zOff in ipairs({ -22, -10, 4, 18, 28 }) do
			addPart({
				Name = "PortholeFrame",
				Offset = CFrame.new(side * 16.35, 3.2, zOff),
				Size = Vector3.new(0.35, 2.6, 2.6),
				Color = cBrass,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
			})
			addPart({
				Name = "PortholeGlass",
				Offset = CFrame.new(side * 16.45, 3.2, zOff),
				Size = Vector3.new(0.25, 1.8, 1.8),
				Color = Color3.fromRGB(255, 232, 154),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
			})
		end
	end

	-- Bow & Stern Hull Walls + "S.S. MAYDAY" Stern Nameplate
	addPart({
		Name = "HullWall_Bow",
		Offset = CFrame.new(0, 2.5, -36),
		Size = Vector3.new(32, 10, 2),
		Color = cNavy,
	})
	local sternWall = addPart({
		Name = "HullWall_Stern",
		Offset = CFrame.new(0, 2.5, 36),
		Size = Vector3.new(32, 10, 2),
		Color = cNavy,
	})
	local nameGui = Instance.new("SurfaceGui")
	nameGui.Face = Enum.NormalId.Back
	nameGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	nameGui.PixelsPerStud = 20
	nameGui.Parent = sternWall
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.fromScale(1, 0.5)
	nameLbl.Position = UDim2.fromScale(0, 0.25)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = "S.S. MAYDAY"
	nameLbl.TextColor3 = cYellow
	nameLbl.TextStrokeTransparency = 0.2
	nameLbl.Font = Enum.Font.FredokaOne
	nameLbl.TextScaled = true
	nameLbl.Parent = nameGui

	-- 2. Lower Deck Floor + Interior Structural Ribs
	addPart({
		Name = "LowerDeckFloor",
		Offset = CFrame.new(0, -2, 0),
		Size = Vector3.new(30, 1, 70),
		Color = cWoodDark,
		Material = Enum.Material.WoodPlanks,
	})
	for _, zRib in ipairs({ -28, -16, 16, 28 }) do
		for _, side in ipairs({ -1, 1 }) do
			addPart({
				Name = "HullRib",
				Offset = CFrame.new(side * 14.3, 2.5, zRib),
				Size = Vector3.new(1, 9, 1.4),
				Color = Color3.fromRGB(96, 64, 38),
				Material = Enum.Material.Wood,
				CanCollide = false,
			})
		end
	end

	-- Engine Room (Aft Lower Deck) — Stylized Green/Brass Boiler, Pipes, Red Valve Wheel & Breaker Box
	local engineBoiler = addPart({
		Name = "EngineZonePlaceholder",
		Offset = CFrame.new(0, 1.5, 25),
		Size = Vector3.new(10, 6, 9),
		Color = Color3.fromRGB(64, 132, 98),
		Material = Enum.Material.SmoothPlastic,
	})
	local engLight = Instance.new("PointLight")
	engLight.Range = 50
	engLight.Brightness = 1.8
	engLight.Color = Color3.fromRGB(255, 236, 188)
	engLight.Parent = engineBoiler

	addPart({
		Name = "BoilerTank",
		Offset = CFrame.new(0, 2.8, 25) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(5.5, 8, 5.5),
		Color = cBrass,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	addPart({
		Name = "EnginePipe_Port",
		Offset = CFrame.new(-4, 5, 25) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(5, 1.2, 1.2),
		Color = Color3.fromRGB(196, 118, 62),
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	addPart({
		Name = "EngineValveWheel",
		Offset = CFrame.new(0, 2, 20.2) * CFrame.Angles(0, math.rad(90), 0),
		Size = Vector3.new(0.5, 2.6, 2.6),
		Color = cRed,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	addPart({
		Name = "ElectricalBreakerBox",
		Offset = CFrame.new(13.8, 3, 18),
		Size = Vector3.new(1.5, 4.2, 3.2),
		Color = cYellow,
	})
	addPart({
		Name = "BilgePumpUnit",
		Offset = CFrame.new(-11.5, 0.5, -18),
		Size = Vector3.new(4, 4, 5),
		Color = Color3.fromRGB(52, 152, 219),
	})

	local forwardLightPart = addPart({
		Name = "LowerForwardLight",
		Offset = CFrame.new(0, 6.2, -20),
		Size = Vector3.new(3, 0.5, 3),
		Color = Color3.fromRGB(255, 244, 204),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local fwdLight = Instance.new("PointLight")
	fwdLight.Range = 50
	fwdLight.Brightness = 1.8
	fwdLight.Color = Color3.fromRGB(255, 240, 200)
	fwdLight.Parent = forwardLightPart

	-- 3. Upper Deck Floor + Wide Low-Slope Stair Ramp with Brass Handrails
	addPart({
		Name = "UpperDeck_Bow",
		Offset = CFrame.new(0, 7.5, -20),
		Size = Vector3.new(30, 1, 30),
		Color = cWoodLight,
		Material = Enum.Material.WoodPlanks,
	})
	addPart({
		Name = "UpperDeck_Stern",
		Offset = CFrame.new(0, 7.5, 23),
		Size = Vector3.new(30, 1, 24),
		Color = cWoodLight,
		Material = Enum.Material.WoodPlanks,
	})
	for _, side in ipairs({ -1, 1 }) do
		addPart({
			Name = if side < 0 then "UpperDeck_SidePort" else "UpperDeck_SideStarboard",
			Offset = CFrame.new(side * 11.5, 7.5, 3),
			Size = Vector3.new(7, 1, 16),
			Color = cWoodLight,
			Material = Enum.Material.WoodPlanks,
		})
		addPart({
			Name = "StairHandrail",
			Offset = CFrame.new(side * 5.2, 5.2, 3) * CFrame.Angles(math.rad(-28), 0, 0),
			Size = Vector3.new(0.5, 2.2, 19),
			Color = cBrass,
			CanCollide = false,
		})
	end
	addPart({
		Name = "MainStairRamp",
		Offset = CFrame.new(0, 2.8, 3) * CFrame.Angles(math.rad(-28), 0, 0),
		Size = Vector3.new(10, 1, 19),
		Color = Color3.fromRGB(168, 120, 72),
		Material = Enum.Material.WoodPlanks,
	})

	-- 4. Upper Deck Railings, Lifebuoys & Yellow Brace Bollards
	for _, side in ipairs({ -1, 1 }) do
		addPart({
			Name = if side < 0 then "UpperRail_TopPort" else "UpperRail_TopStarboard",
			Offset = CFrame.new(side * 15, 10.6, 0),
			Size = Vector3.new(0.9, 0.7, 70),
			Color = cWhite,
		})
		addPart({
			Name = if side < 0 then "UpperRail_MidPort" else "UpperRail_MidStarboard",
			Offset = CFrame.new(side * 15, 9.2, 0),
			Size = Vector3.new(0.6, 0.5, 70),
			Color = cWoodDark,
			CanCollide = false,
		})
		for zPost = -32, 32, 8 do
			addPart({
				Name = "RailStanchion",
				Offset = CFrame.new(side * 15, 9.2, zPost),
				Size = Vector3.new(0.7, 2.8, 0.7),
				Color = cWhite,
				CanCollide = false,
			})
		end
		-- Hanging Lifebuoys (Cylinder X-axis faces ±X)
		for _, zRing in ipairs({ -8, 14 }) do
			addPart({
				Name = "LifebuoyRing",
				Offset = CFrame.new(side * 16.1, 9.4, zRing),
				Size = Vector3.new(0.7, 2.8, 2.8),
				Color = Color3.fromRGB(255, 102, 48),
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
			})
		end
		-- Brace Handles / Bollards on Upper Deck
		for _, zBollard in ipairs({ -12, 16 }) do
			addPart({
				Name = "BraceBollard",
				Offset = CFrame.new(side * 12, 8.8, zBollard) * CFrame.Angles(0, 0, math.rad(90)),
				Size = Vector3.new(1.8, 1.4, 1.4),
				Color = cYellow,
				Shape = Enum.PartType.Cylinder,
			})
		end
	end

	-- 5. Stylized Walk-In Wheelhouse / Bridge Cabin, Striped Smokestack Funnel & Mast
	addPart({
		Name = "BridgeFloor",
		Offset = CFrame.new(0, 8.2, -23),
		Size = Vector3.new(18, 0.8, 12),
		Color = cWoodDark,
		Material = Enum.Material.WoodPlanks,
	})
	addPart({
		Name = "BridgeFrontWall",
		Offset = CFrame.new(0, 10.2, -28.6),
		Size = Vector3.new(18, 3.6, 0.8),
		Color = cWhite,
	})
	for _, side in ipairs({ -1, 1 }) do
		addPart({
			Name = if side < 0 then "BridgeSideWall_Port" else "BridgeSideWall_Starboard",
			Offset = CFrame.new(side * 8.6, 10.2, -23),
			Size = Vector3.new(0.8, 3.6, 12),
			Color = cWhite,
		})
	end
	addPart({
		Name = "BridgeGlassFront",
		Offset = CFrame.new(0, 13.5, -28.6),
		Size = Vector3.new(17.2, 3.2, 0.4),
		Color = cGlass,
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		CanCollide = false,
	})
	addPart({
		Name = "BridgeRoof",
		Offset = CFrame.new(0, 15.6, -23),
		Size = Vector3.new(19.5, 1.2, 13.5),
		Color = cWhite,
	})
	addPart({
		Name = "HelmPedestal",
		Offset = CFrame.new(0, 10.2, -26.5),
		Size = Vector3.new(3.2, 3.2, 2),
		Color = cWoodDark,
		Material = Enum.Material.Wood,
	})
	-- Red & White Striped Tugboat Smokestack Funnel (Vertical Cylinder via 90° Z-rotation)
	addPart({
		Name = "Smokestack_Base",
		Offset = CFrame.new(0, 18.2, -19.5) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(4.5, 4.2, 4.2),
		Color = cRed,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	addPart({
		Name = "Smokestack_Stripe",
		Offset = CFrame.new(0, 19.6, -19.5) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(1.2, 4.3, 4.3),
		Color = cWhite,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	addPart({
		Name = "Smokestack_Rim",
		Offset = CFrame.new(0, 20.6, -19.5) * CFrame.Angles(0, 0, math.rad(90)),
		Size = Vector3.new(0.8, 4.5, 4.5),
		Color = Color3.fromRGB(45, 48, 54),
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	-- Mast + Navigation Beacons
	addPart({
		Name = "BridgeMast",
		Offset = CFrame.new(0, 20, -25.5),
		Size = Vector3.new(0.8, 8, 0.8),
		Color = cBrass,
		CanCollide = false,
	})
	addPart({
		Name = "MastCrossbar",
		Offset = CFrame.new(0, 22, -25.5),
		Size = Vector3.new(7, 0.6, 0.6),
		Color = cWhite,
		CanCollide = false,
	})
	addPart({
		Name = "Beacon_PortRed",
		Offset = CFrame.new(-3.4, 22.5, -25.5),
		Size = Vector3.new(0.9, 0.9, 0.9),
		Color = cRed,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
	})
	addPart({
		Name = "Beacon_StarboardGreen",
		Offset = CFrame.new(3.4, 22.5, -25.5),
		Size = Vector3.new(0.9, 0.9, 0.9),
		Color = Color3.fromRGB(64, 232, 112),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
	})

	-- 6. Stern Lifeboat Davits (Port & Starboard)
	for _, side in ipairs({ -1, 1 }) do
		for _, zDavit in ipairs({ 24, 32 }) do
			addPart({
				Name = "LifeboatDavitPost",
				Offset = CFrame.new(side * 14.5, 10.8, zDavit),
				Size = Vector3.new(1, 5.5, 1),
				Color = cSteel,
				CanCollide = false,
			})
		end
	end

	-- 7. THICKENED INVISIBLE HULL CONTAINMENT SHELL (RSK-05 Anti-Clipping for Full Ragdoll)
	for _, side in ipairs({ -1, 1 }) do
		addPart({
			Name = if side < 0 then "Containment_Port" else "Containment_Starboard",
			Offset = CFrame.new(side * 17.5, 11, 0),
			Size = Vector3.new(3, 30, 78),
			Color = Color3.fromRGB(255, 0, 0),
			Transparency = 1,
			CanCollide = true,
		})
	end
	addPart({
		Name = "Containment_Bow",
		Offset = CFrame.new(0, 11, -38),
		Size = Vector3.new(38, 30, 3),
		Color = Color3.fromRGB(255, 0, 0),
		Transparency = 1,
		CanCollide = true,
	})
	addPart({
		Name = "Containment_Stern",
		Offset = CFrame.new(0, 11, 38),
		Size = Vector3.new(38, 30, 3),
		Color = Color3.fromRGB(255, 0, 0),
		Transparency = 1,
		CanCollide = true,
	})
	addPart({
		Name = "Containment_KeelFloor",
		Offset = CFrame.new(0, -4.5, 0),
		Size = Vector3.new(38, 3, 78),
		Color = Color3.fromRGB(255, 0, 0),
		Transparency = 1,
		CanCollide = true,
	})

	-- 8. Spawn, Recovery & Mover Attachments on HullRoot
	local spawnsFolder = Instance.new("Folder")
	spawnsFolder.Name = "DeckSpawns"
	spawnsFolder.Parent = hullRoot

	local spawnOffsets = {
		Vector3.new(-6, 12.5, -14),
		Vector3.new(6, 12.5, -14),
		Vector3.new(-6, 12.5, 18),
		Vector3.new(6, 12.5, 18),
		Vector3.new(-8, 12.5, 25),
		Vector3.new(8, 12.5, 25),
	}
	for idx, offset in ipairs(spawnOffsets) do
		local att = Instance.new("Attachment")
		att.Name = "CrewSpawn_" .. tostring(idx)
		att.Position = offset
		att.Parent = spawnsFolder
	end

	local recoveryAtt = Instance.new("Attachment")
	recoveryAtt.Name = "SafeRecoveryPoint"
	recoveryAtt.Position = Vector3.new(0, 13.5, 20)
	recoveryAtt.Parent = hullRoot

	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "ShipMoverAttachment"
	rootAtt.Parent = hullRoot

	local alignPos = Instance.new("AlignPosition")
	alignPos.Name = "ShipAlignPosition"
	alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	alignPos.Attachment0 = rootAtt
	alignPos.MaxForce = 5e8
	alignPos.Responsiveness = 14
	alignPos.Position = hullRoot.Position
	alignPos.Parent = hullRoot

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "ShipAlignOrientation"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.MaxTorque = 5e8
	alignOri.Responsiveness = 12
	alignOri.CFrame = hullRoot.CFrame
	alignOri.Parent = hullRoot

	for _, part in ipairs(partsToWeld) do
		weldToRoot(hullRoot, part)
	end

	model.Parent = Workspace
	return model
end

function ShipBuilderService.EnsureBuilt(): Model
	ShipBuilderService.BuildOceanReference()
	local existing = Workspace:FindFirstChild(ShipConfig.VesselName)
	if existing and existing:IsA("Model") and existing.PrimaryPart then
		return existing
	end
	return ShipBuilderService.BuildVessel()
end

return ShipBuilderService
