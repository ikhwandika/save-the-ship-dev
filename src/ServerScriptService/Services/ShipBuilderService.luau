--!strict
-- ShipBuilderService: Builds the 148x60 "S.S. MAYDAY" 3-Tier Snug Collider Architecture (zero floating outer boxes),
-- balanced maritime lighting (zero white bloom glare), and attaches the 15-module Blender VisualShell with Glass.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local ShipBuilderService = {}

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanTouch: boolean?,
	CanQuery: boolean?,
	Anchored: boolean?,
	Massless: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.fromRGB(160, 160, 160)
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = if props.Transparency ~= nil then props.Transparency else 1
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.CanTouch = if props.CanTouch ~= nil then props.CanTouch else false
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	part.Anchored = if props.Anchored ~= nil then props.Anchored else false
	part.Massless = if props.Massless ~= nil then props.Massless else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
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
	Lighting.Brightness = 1.35
	Lighting.ExposureCompensation = -0.25
	Lighting.ClockTime = 10.5
	Lighting.GeographicLatitude = 22
	Lighting.Ambient = Color3.fromRGB(72, 90, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(92, 114, 136)
	Lighting.FogColor = Color3.fromRGB(168, 212, 238)
	Lighting.FogStart = 350
	Lighting.FogEnd = 1900

	-- Tame any default BloomEffect so white cabin walls & deck never flashbang the camera
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("BloomEffect") then
			child.Intensity = 0.06
			child.Threshold = 1.85
			child.Size = 12
		elseif child:IsA("SunRaysEffect") then
			child.Intensity = 0.04
		end
	end
end

function ShipBuilderService.ResetSalvageVisuals()
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local crates = if ocean then ocean:FindFirstChild("SalvageCrates") else nil
	if not crates then
		return
	end
	for _, crate in ipairs(crates:GetChildren()) do
		if crate:IsA("BasePart") then
			crate.Transparency = 0
			for _, desc in ipairs(crate:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.Transparency = 0.25
				elseif desc:IsA("BillboardGui") then
					desc.Enabled = true
				end
			end
		end
	end
end

function ShipBuilderService.ResetSeaMines()
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local mines = if ocean then ocean:FindFirstChild("SeaMines") else nil
	if not mines then
		return
	end
	for _, model in ipairs(mines:GetChildren()) do
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Name ~= "PivotRoot" then
				desc.Transparency = 0
				desc.CanQuery = true
			elseif desc:IsA("BillboardGui") then
				desc.Enabled = true
			end
		end
	end
end

function ShipBuilderService.ResetSupplyBarrels()
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local barrels = if ocean then ocean:FindFirstChild("SupplyBarrels") else nil
	if not barrels then
		return
	end
	for _, model in ipairs(barrels:GetChildren()) do
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Name ~= "PivotRoot" then
				desc.Transparency = 0
				desc.CanQuery = true
			elseif desc:IsA("BillboardGui") then
				desc.Enabled = true
			end
		end
	end
end

local function getMapKitAsset(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local kit = assets and assets:FindFirstChild("MapKit")
	local m = kit and kit:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

local function makeBuoy(parent: Folder, name: string, x: number, z: number, color: Color3)
	local tpl = getMapKitAsset("NauticalBuoy")
	if tpl then
		local c = tpl:Clone()
		c.Name = name
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "PivotRoot" then
				if d.Name == "Buoy_FloatBase" or string.find(d.Name, "Buoy_Strut", 1, true) then
					d.Color = color
				elseif d.Name == "Buoy_Beacon" then
					d.Color = color
					d.Material = Enum.Material.Neon
				end
			end
		end
		c:PivotTo(CFrame.new(x, ShipConfig.OceanY - 0.6, z))
		c.Parent = parent
		return
	end
	local buoy = Instance.new("Part")
	buoy.Name = name
	buoy.Size = Vector3.new(10, 4, 4)
	buoy.CFrame = CFrame.new(x, ShipConfig.OceanY + 3.5, z) * CFrame.Angles(0, 0, math.rad(90))
	buoy.Color = color
	buoy.Material = Enum.Material.SmoothPlastic
	buoy.Shape = Enum.PartType.Cylinder
	buoy.CanCollide = false
	buoy.CanQuery = false
	buoy.Anchored = true
	buoy.Parent = parent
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

	local oceanPlane = createPart({
		Name = "OceanPlane",
		Size = Vector3.new(2048, 1, 2048),
		CFrame = CFrame.new(0, ShipConfig.OceanY - 0.52, -800),
		Color = Color3.fromRGB(24, 138, 192),
		Material = Enum.Material.Foil,
		Transparency = 0.06,
		CanCollide = false,
		CanQuery = false,
		Anchored = true,
		Massless = false,
		Parent = folder,
	})
	oceanPlane.Reflectance = 0.08

	-- Curved outer channel buoys + Fork Island inner buoys
	local stepZ = 120
	for i = 0, math.ceil(RouteCourse.RouteLength / stepZ) do
		local zPos = 60 - i * stepZ
		if zPos <= RouteCourse.Zones.ForkBuoyStartZ and zPos >= RouteCourse.Zones.ForkBuoyEndZ then
			local _, rMin, rMax = RouteCourse.GetBounds(zPos, -80)
			local _, sMin, sMax = RouteCourse.GetBounds(zPos, 80)
			makeBuoy(folder, string.format("Buoy_RL_%d", i), rMin, zPos, Color3.fromRGB(242, 82, 68))
			makeBuoy(folder, string.format("Buoy_RR_%d", i), rMax, zPos, Color3.fromRGB(255, 206, 56))
			makeBuoy(folder, string.format("Buoy_SL_%d", i), sMin, zPos, Color3.fromRGB(242, 82, 68))
			makeBuoy(folder, string.format("Buoy_SR_%d", i), sMax, zPos, Color3.fromRGB(255, 206, 56))
		else
			local _, minX, maxX = RouteCourse.GetBounds(zPos, 0)
			makeBuoy(folder, string.format("Buoy_L_%d", i), minX, zPos, Color3.fromRGB(242, 82, 68))
			makeBuoy(folder, string.format("Buoy_R_%d", i), maxX, zPos, Color3.fromRGB(255, 206, 56))
		end
	end

	local mw = Workspace:FindFirstChild("MaritimeWorld")
	local hasMaritimeWorld = mw ~= nil
	-- Safety: ensure all transparent FX/emitter/pivot parts in MaritimeWorld never collide or block raycasts
	if mw then
		for _, d in ipairs(mw:GetDescendants()) do
			if d:IsA("BasePart") and (d.Transparency >= 0.9 or string.find(d.Name, "Emitter") or string.find(d.Name, "Mist") or d.Name == "PivotRoot") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
	end

	-- Fork signpost at Z = -1960 (only if MaritimeWorld isn't providing the giant upgraded Fork Sign!)
	if not hasMaritimeWorld then
	local signBoard = createPart({
		Name = "ForkSign",
		Size = Vector3.new(44, 10, 2),
		CFrame = CFrame.new(0, ShipConfig.OceanY + 14, RouteCourse.Zones.ForkSignZ),
		Color = Color3.fromRGB(28, 38, 58),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0,
		CanCollide = false,
		CanQuery = false,
		Anchored = true,
		Massless = false,
		Parent = folder,
	})
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Back
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 20
	signGui.Parent = signBoard
	local signLbl = Instance.new("TextLabel")
	signLbl.Size = UDim2.fromScale(1, 1)
	signLbl.BackgroundTransparency = 1
	signLbl.TextColor3 = Color3.fromRGB(255, 224, 110)
	signLbl.Font = Enum.Font.GothamBold
	signLbl.TextScaled = true
	signLbl.Text = "◀ RISKY (+SALVAGE)   |   SAFE DETOUR ▶"
	signLbl.Parent = signGui
	end

	-- Stylized Blender Reefs (skip placeholder ForkIsland boxes when MaritimeWorld provides sculpted Fork Cliff!)
	local reefsFolder = Instance.new("Folder")
	reefsFolder.Name = "Reefs"
	reefsFolder.Parent = folder
	local reefTpl = getMapKitAsset("StylizedReefRock")
	for idx, reef in ipairs(RouteCourse.Reefs) do
		local isIsland = reef.Kind == "Island"
		if isIsland and hasMaritimeWorld then
			continue
		end
		if not isIsland and reefTpl then
			local c = reefTpl:Clone()
			c.Name = reef.Id
			local sc = math.clamp(reef.Radius / 13.5, 0.85, 1.45)
			c:ScaleTo(sc)
			c:PivotTo(CFrame.new(reef.X, ShipConfig.OceanY - 0.3, reef.Z) * CFrame.Angles(0, math.rad(idx * 53), 0))
			c.Parent = reefsFolder
		else
			local rock = createPart({
				Name = reef.Id,
				Size = Vector3.new(reef.Radius * 2, reef.Height, reef.Radius * 2),
				CFrame = CFrame.new(reef.X, ShipConfig.OceanY + reef.Height * 0.35, reef.Z),
				Color = if isIsland then Color3.fromRGB(76, 138, 86) else Color3.fromRGB(92, 104, 118),
				Material = Enum.Material.Slate,
				Transparency = 0,
				CanCollide = false,
				CanQuery = false,
				Anchored = true,
				Massless = false,
				Parent = reefsFolder,
			})
			createPart({
				Name = reef.Id .. "_Foam",
				Size = Vector3.new(reef.Radius * 2.35, 0.35, reef.Radius * 2.35),
				CFrame = CFrame.new(reef.X, ShipConfig.OceanY + 0.15, reef.Z),
				Color = Color3.fromRGB(230, 248, 255),
				Transparency = 0.25,
				CanCollide = false,
				CanQuery = false,
				Anchored = true,
				Massless = false,
				Parent = rock,
			})
		end
	end

	-- Shootable Naval Sea Mines in Act 3 Risky Lane (Blender MapKit)
	local minesFolder = Instance.new("Folder")
	minesFolder.Name = "SeaMines"
	minesFolder.Parent = folder
	local mineTpl = getMapKitAsset("NavalSeaMine")
	for _, mine in ipairs(RouteCourse.SeaMines) do
		if mineTpl then
			local mc = mineTpl:Clone()
			mc.Name = mine.Id
			mc:SetAttribute("VS08_SeaMineId", mine.Id)
			mc:ScaleTo(1.25)
			for _, d in ipairs(mc:GetDescendants()) do
				if d:IsA("BasePart") and d.Name ~= "PivotRoot" then
					d:SetAttribute("VS08_SeaMineId", mine.Id)
					d.CanQuery = true
				end
			end
			mc:PivotTo(CFrame.new(mine.X, ShipConfig.OceanY - 1.2, mine.Z))
			mc.Parent = minesFolder
			local rp = mc.PrimaryPart or mc:FindFirstChildWhichIsA("BasePart")
			if rp then
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.fromOffset(152, 26)
				bb.StudsOffset = Vector3.new(0, 11, 0)
				bb.MaxDistance = 300
				bb.Parent = rp
				local ml = Instance.new("TextLabel")
				ml.Size = UDim2.fromScale(1, 1)
				ml.BackgroundTransparency = 1
				ml.Font = Enum.Font.FredokaOne
				ml.TextScaled = true
				ml.TextColor3 = Color3.fromRGB(255, 86, 76)
				ml.TextStrokeTransparency = 0.2
				ml.Text = string.format("MINE • SHOOT [2] (+%d)", mine.BonusPoints)
				ml.Parent = bb
			end
		end
	end

	-- Shootable Floating Supply Barrels (+40 Gold, -10% Water, -20% Heat)
	local barrelsFolder = Instance.new("Folder")
	barrelsFolder.Name = "SupplyBarrels"
	barrelsFolder.Parent = folder
	for _, b in ipairs(RouteCourse.SupplyBarrels) do
		local bm = Instance.new("Model")
		bm.Name = b.Id
		bm:SetAttribute("VS08_SupplyBarrelId", b.Id)
		local body = Instance.new("Part")
		body.Name = "BarrelBody"
		body.Shape = Enum.PartType.Cylinder
		body.Size = Vector3.new(7.5, 6.2, 6.2)
		body.CFrame = CFrame.new(b.X, ShipConfig.OceanY + 2.8, b.Z) * CFrame.Angles(0, 0, math.rad(90))
		body.Color = Color3.fromRGB(168, 102, 48)
		body.Material = Enum.Material.WoodPlanks
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = true
		body:SetAttribute("VS08_SupplyBarrelId", b.Id)
		body.Parent = bm
		local band = Instance.new("Part")
		band.Name = "BarrelGoldBand"
		band.Shape = Enum.PartType.Cylinder
		band.Size = Vector3.new(2.2, 6.6, 6.6)
		band.CFrame = body.CFrame
		band.Color = Color3.fromRGB(255, 206, 62)
		band.Material = Enum.Material.Neon
		band.Anchored = true
		band.CanCollide = false
		band.CanQuery = true
		band:SetAttribute("VS08_SupplyBarrelId", b.Id)
		band.Parent = bm
		bm.PrimaryPart = body
		bm.Parent = barrelsFolder

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(182, 26)
		bb.StudsOffset = Vector3.new(0, 7.5, 0)
		bb.MaxDistance = 300
		bb.Parent = body
		local bl = Instance.new("TextLabel")
		bl.Size = UDim2.fromScale(1, 1)
		bl.BackgroundTransparency = 1
		bl.Font = Enum.Font.FredokaOne
		bl.TextScaled = true
		bl.TextColor3 = Color3.fromRGB(118, 245, 168)
		bl.TextStrokeTransparency = 0.2
		bl.Text = string.format("SUPPLY [2] (+%d / -20%% HEAT)", b.BonusPoints)
		bl.Parent = bb
	end

	-- Floating Salvage Crates
	local cratesFolder = Instance.new("Folder")
	cratesFolder.Name = "SalvageCrates"
	cratesFolder.Parent = folder
	for _, crate in ipairs(RouteCourse.SalvageCrates) do
		local box = createPart({
			Name = crate.Id,
			Size = Vector3.new(9, 7, 9),
			CFrame = CFrame.new(crate.X, ShipConfig.OceanY + 3.2, crate.Z) * CFrame.Angles(0, math.rad(25), 0),
			Color = Color3.fromRGB(244, 184, 52),
			Material = Enum.Material.WoodPlanks,
			Transparency = 0,
			CanCollide = false,
			CanQuery = false,
			Anchored = true,
			Massless = false,
			Parent = cratesFolder,
		})
		createPart({
			Name = crate.Id .. "_Ring",
			Size = Vector3.new(16, 0.4, 16),
			CFrame = CFrame.new(crate.X, ShipConfig.OceanY + 0.2, crate.Z),
			Color = Color3.fromRGB(255, 224, 102),
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			CanQuery = false,
			Anchored = true,
			Massless = false,
			Parent = box,
		})
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(90, 28)
		bb.StudsOffset = Vector3.new(0, 7, 0)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 260
		bb.Parent = box
		local bLbl = Instance.new("TextLabel")
		bLbl.Size = UDim2.fromScale(1, 1)
		bLbl.BackgroundTransparency = 1
		bLbl.TextColor3 = Color3.fromRGB(255, 232, 118)
		bLbl.TextStrokeTransparency = 0.2
		bLbl.Font = Enum.Font.GothamBold
		bLbl.TextScaled = true
		bLbl.Text = string.format("+%d", crate.Points)
		bLbl.Parent = bb
	end

	-- Harbor Arrival Gate at Z = -RouteLength (skip primitive boxes when MaritimeWorld provides Welcome Arch!)
	if not hasMaritimeWorld then
	local gateZ = -RouteCourse.RouteLength
	local gateFolder = Instance.new("Folder")
	gateFolder.Name = "ArrivalGate"
	gateFolder.Parent = folder
	for _, xSide in ipairs({ -95, 95 }) do
		createPart({
			Name = if xSide < 0 then "GateTower_L" else "GateTower_R",
			Size = Vector3.new(16, 48, 16),
			CFrame = CFrame.new(xSide, ShipConfig.OceanY + 24, gateZ),
			Color = Color3.fromRGB(235, 76, 62),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0,
			CanCollide = false,
			CanQuery = false,
			Anchored = true,
			Massless = false,
			Parent = gateFolder,
		})
		createPart({
			Name = if xSide < 0 then "GateBeacon_L" else "GateBeacon_R",
			Size = Vector3.new(10, 10, 10),
			CFrame = CFrame.new(xSide, ShipConfig.OceanY + 52, gateZ),
			Color = Color3.fromRGB(255, 236, 120),
			Material = Enum.Material.Neon,
			Transparency = 0,
			CanCollide = false,
			CanQuery = false,
			Anchored = true,
			Massless = false,
			Parent = gateFolder,
		})
	end
	local arch = createPart({
		Name = "GateArch",
		Size = Vector3.new(206, 12, 8),
		CFrame = CFrame.new(0, ShipConfig.OceanY + 46, gateZ),
		Color = Color3.fromRGB(34, 152, 92),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0,
		CanCollide = false,
		CanQuery = false,
		Anchored = true,
		Massless = false,
		Parent = gateFolder,
	})
	local archGui = Instance.new("SurfaceGui")
	archGui.Face = Enum.NormalId.Back
	archGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	archGui.PixelsPerStud = 20
	archGui.Parent = arch
	local archLbl = Instance.new("TextLabel")
	archLbl.Size = UDim2.fromScale(1, 1)
	archLbl.BackgroundTransparency = 1
	archLbl.TextColor3 = Color3.new(1, 1, 1)
	archLbl.Font = Enum.Font.GothamBold
	archLbl.TextScaled = true
	archLbl.Text = "HARBOR ARRIVAL"
	archLbl.Parent = archGui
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
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local baseCF = ShipConfig.StartCFrame
	local partsToWeld: { BasePart } = {}

	local hullRoot = createPart({
		Name = "HullRoot",
		Size = Vector3.new(44, 3, 120),
		CFrame = baseCF,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Massless = false,
		Parent = model,
	})
	hullRoot.CustomPhysicalProperties = PhysicalProperties.new(2.0, 0.7, 0.0, 1.0, 1.0)
	model.PrimaryPart = hullRoot

	local collidersFolder = Instance.new("Folder")
	collidersFolder.Name = "Colliders"
	collidersFolder.Parent = model

	local function addCollider(name: string, offset: CFrame, size: Vector3, canQuery: boolean?): Part
		local p = createPart({
			Name = name,
			Size = size,
			CFrame = baseCF * offset,
			Transparency = 1,
			CanCollide = true,
			CanTouch = false,
			CanQuery = if canQuery ~= nil then canQuery else true,
			Anchored = false,
			Massless = true,
			Parent = collidersFolder,
		})
		table.insert(partsToWeld, p)
		return p
	end

	-- Exact hull beam curve matching build_ss_mayday.py (guarantees 1:1 snug colliders, ZERO invisible walls or gaps!)
	local function hullHalfWidth(z: number): number
		if z < -20 then
			local t = math.clamp((z + 74) / 54, 0, 1)
			return 1.5 + 28.5 * (math.sin(t * math.pi * 0.5) ^ 0.72)
		elseif z > 36 then
			local t = math.clamp((74 - z) / 38, 0, 1)
			return 8.0 + 22.0 * (math.sin(t * math.pi * 0.5) ^ 0.58)
		end
		return 30.0
	end

	local function addWallSegment(name: string, p0: Vector3, p1: Vector3, height: number, thickness: number, centerY: number)
		local mid = (p0 + p1) * 0.5
		local dist = (p1 - p0).Magnitude
		if dist < 0.2 then
			return
		end
		local cf = CFrame.lookAt(Vector3.new(mid.X, centerY, mid.Z), Vector3.new(p1.X, centerY, p1.Z))
		addCollider(name, cf, Vector3.new(thickness, height, dist + 0.6), false)
	end

	-- === TIER 0: LOWER DECK (Y = -2.5 top, 4-stud thick anti-tunneling floor + sub-hull safety catch!) ===
	addCollider("Col_LowerDeck_Mid", CFrame.new(0, -4.5, 6), Vector3.new(44, 4, 96))
	addCollider("Col_LowerDeck_Fwd", CFrame.new(0, -4.5, -45), Vector3.new(28, 4, 18))
	addCollider("Col_LowerDeck_Aft", CFrame.new(0, -4.5, 58), Vector3.new(32, 4, 22))
	addCollider("Col_HullSafetyFloor", CFrame.new(0, -8.5, 4), Vector3.new(48, 4, 132))

	local lowerZ = { -50, -40, -28, -16, 0, 18, 36, 50, 60, 68 }
	for _, side in ipairs({ -1, 1 }) do
		for i = 1, #lowerZ - 1 do
			local z0, z1 = lowerZ[i], lowerZ[i + 1]
			local p0 = Vector3.new(side * (hullHalfWidth(z0) * 0.76), 0, z0)
			local p1 = Vector3.new(side * (hullHalfWidth(z1) * 0.76), 0, z1)
			addWallSegment("Col_LowerHullSeg", p0, p1, 16, 1.8, 5.2)
		end
	end
	addCollider("Col_LowerHullWall_Bow", CFrame.new(0, 5.2, -51), Vector3.new(26, 16, 2), false)
	addCollider("Col_LowerHullWall_Stern", CFrame.new(0, 5.2, 69), Vector3.new(30, 16, 2), false)

	-- Bulkhead Archway flanking walls (Y = -22 and Y = +30, leaving 16-stud wide x 11.5-stud tall center passage)
	for _, zArch in ipairs({ -22, 30 }) do
		for _, side in ipairs({ -1, 1 }) do
			addCollider("Col_LowerArchWall", CFrame.new(side * 16, 5.2, zArch), Vector3.new(14.5, 15, 1.8))
		end
	end
	-- Lower Deck Solid Props
	addCollider("Col_EngineBoiler", CFrame.new(0, 2.0, 46), Vector3.new(16.5, 9.5, 14.5))
	-- Note: glTF Y-up mirrors Blender X -> Roblox X = -Blender X (BilgePump +16.5, ElectricalPanel -20.5, BridgeStairs +6.8)
	addCollider("Col_BilgePump", CFrame.new(16.5, 1.0, -32), Vector3.new(6.5, 6.5, 7.5))
	addCollider("Col_ElectricalPanel", CFrame.new(-20.5, 1.5, 8), Vector3.new(2.4, 7.4, 6.2))
	for _, side in ipairs({ -1, 1 }) do
		addCollider("Col_ToolRack", CFrame.new(side * 15.5, 0.6, -42), Vector3.new(2.6, 6.2, 6.8))
	end

	-- === TIER 1: MAIN DECK (Y = +13.5 top, 2.4-stud thick anti-tunneling strips) ===
	local function addCurvedDeckStrips(prefix: string, zStart: number, zEnd: number, stepZ: number, deckY: number)
		local z = zStart
		local idx = 1
		while z < zEnd do
			local zNext = math.min(z + stepZ, zEnd)
			local zMid = (z + zNext) * 0.5
			local halfW = math.max(hullHalfWidth(z), hullHalfWidth(zNext)) - 0.5
			addCollider(prefix .. "_" .. tostring(idx), CFrame.new(0, deckY, zMid), Vector3.new(halfW * 2, 2.4, (zNext - z) + 0.8))
			z = zNext
			idx += 1
		end
	end
	addCurvedDeckStrips("Col_MainDeck_Bow", -72, -17, 6, 12.3)
	-- Mid-Deck flanking central wide stairwell (X in [-7.5, 7.5], Z in [-17, +17] open)
	for _, side in ipairs({ -1, 1 }) do
		addCollider(if side < 0 then "Col_MainDeck_MidPort" else "Col_MainDeck_MidStbd", CFrame.new(side * 18.5, 12.3, 0), Vector3.new(23, 2.4, 35.0))
	end
	addCurvedDeckStrips("Col_MainDeck_Stern", 17, 73, 6, 12.3)

	-- Wide Interior Staircase Ramp (Lower Deck Y=-2.5, Z=+15.8 -> Main Deck Y=+13.5, Z=-14.8, 2.2-stud thick!)
	local mainBot = Vector3.new(0, -3.1, 15.8)
	local mainTop = Vector3.new(0, 12.9, -14.8)
	addCollider("Col_MainStairRamp", CFrame.lookAt((mainBot + mainTop) * 0.5, mainTop), Vector3.new(14.6, 2.2, (mainTop - mainBot).Magnitude + 1.4))

	-- Tier 1 Walk-In Deckhouse Walls (open 7-stud side doors & 9-stud rear door)
	addCollider("Col_Deckhouse_Front", CFrame.new(0, 19.25, -19.5), Vector3.new(33.2, 11.5, 1.1))
	for _, side in ipairs({ -1, 1 }) do
		addCollider("Col_Deckhouse_Rear", CFrame.new(side * 10.5, 19.25, 29.5), Vector3.new(12.2, 11.5, 1.1))
		addCollider("Col_Deckhouse_SideFwd", CFrame.new(side * 16.0, 19.25, -14.25), Vector3.new(1.1, 11.5, 11.5))
		addCollider("Col_Deckhouse_SideAft", CFrame.new(side * 16.0, 19.25, 14.25), Vector3.new(1.1, 11.5, 31.5))
	end
	addCollider("Col_BridgeDeckFloor", CFrame.new(0, 24.5, 5.0), Vector3.new(35.0, 2.0, 52.0))

	-- Forward Exterior Staircase Ramp at Roblox X = +6.8 (2.0-stud thick anti-tunneling!)
	local extBot = Vector3.new(6.8, 13.0, -33.4)
	local extTop = Vector3.new(6.8, 24.5, -20.2)
	addCollider("Col_BridgeStairRamp", CFrame.lookAt((extBot + extTop) * 0.5, extTop), Vector3.new(7.0, 2.0, (extTop - extBot).Magnitude + 1.4))

	-- === TIER 2: WALK-IN WHEELHOUSE (open side & rear doorways) ===
	addCollider("Col_Wheelhouse_Front", CFrame.new(0, 30.6, -16.0), Vector3.new(23.0, 10.2, 1.2))
	for _, side in ipairs({ -1, 1 }) do
		addCollider("Col_Wheelhouse_SideFwd", CFrame.new(side * 11.2, 30.6, -10.4), Vector3.new(1.0, 10.2, 10.4))
		addCollider("Col_Wheelhouse_SideAft", CFrame.new(side * 11.2, 30.6, 2.2), Vector3.new(1.0, 10.2, 3.0))
		addCollider("Col_Wheelhouse_Rear", CFrame.new(side * 7.5, 30.6, 3.3), Vector3.new(8.0, 10.2, 1.0))
	end
	addCollider("Col_Wheelhouse_Roof", CFrame.new(0, 35.8, -6.8), Vector3.new(26.4, 1.4, 23.6))
	addCollider("Col_HelmConsole", CFrame.new(0, 27.6, -12.4), Vector3.new(4.8, 4.2, 2.6))

	-- === CURVE-HUGGING PERIMETER BULWARK & RAILING COLLIDERS (exact CFrame.lookAt along hullHalfWidth!) ===
	local railZ = { -72, -64, -54, -44, -32, -20, -6, 10, 26, 38, 50, 60, 68, 73 }
	for _, side in ipairs({ -1, 1 }) do
		for i = 1, #railZ - 1 do
			local z0, z1 = railZ[i], railZ[i + 1]
			local p0 = Vector3.new(side * (hullHalfWidth(z0) - 0.6), 0, z0)
			local p1 = Vector3.new(side * (hullHalfWidth(z1) - 0.6), 0, z1)
			addWallSegment("Col_BulwarkSeg", p0, p1, 7.0, 1.6, 17.0)
		end
	end
	-- Solid Stern Transom & Bow Stem closures
	addWallSegment("Col_BulwarkStern", Vector3.new(-hullHalfWidth(73) + 0.6, 0, 73), Vector3.new(hullHalfWidth(73) - 0.6, 0, 73), 7.0, 1.6, 17.0)
	addWallSegment("Col_BulwarkBow", Vector3.new(-hullHalfWidth(-72) + 0.6, 0, -72), Vector3.new(hullHalfWidth(-72) - 0.6, 0, -72), 7.0, 1.6, 17.5)

	-- Solid Deck Props Colliders (Yellow Towing Bollards & Bow Anchor Winch)
	addCollider("Col_Bollard_BowPort", CFrame.new(-11.5, 15.2, -46.0), Vector3.new(5.0, 3.4, 2.4))
	addCollider("Col_Bollard_BowStbd", CFrame.new(11.5, 15.2, -46.0), Vector3.new(5.0, 3.4, 2.4))
	addCollider("Col_Bollard_Stern", CFrame.new(0.0, 15.2, 56.0), Vector3.new(5.0, 3.4, 2.4))
	addCollider("Col_BowAnchorWinch", CFrame.new(0.0, 15.2, -58.0), Vector3.new(7.4, 3.6, 4.4))

	-- === SOFT BALANCED MARITIME INTERIOR LIGHTING (Zero flashbang glare!) ===
	local lightsFolder = Instance.new("Folder")
	lightsFolder.Name = "ShipLights"
	lightsFolder.Parent = model
	for _, lightSpec in ipairs({
		{ Name = "LowerFwdLight", Offset = CFrame.new(0, 10.5, -34), Range = 28, Brightness = 0.55 },
		{ Name = "LowerMidLight", Offset = CFrame.new(0, 10.5, 0), Range = 28, Brightness = 0.50 },
		{ Name = "LowerAftLight", Offset = CFrame.new(0, 10.5, 44), Range = 28, Brightness = 0.55 },
		{ Name = "DeckhouseLight", Offset = CFrame.new(0, 23.0, 6), Range = 26, Brightness = 0.32 },
		{ Name = "BridgeLight", Offset = CFrame.new(0, 33.5, -6), Range = 24, Brightness = 0.32 },
	}) do
		local lp = createPart({
			Name = lightSpec.Name,
			Size = Vector3.new(1, 1, 1),
			CFrame = baseCF * lightSpec.Offset,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
			Parent = lightsFolder,
		})
		local pl = Instance.new("PointLight")
		pl.Range = lightSpec.Range
		pl.Brightness = lightSpec.Brightness
		pl.Shadows = true
		pl.Color = Color3.fromRGB(255, 232, 190)
		pl.Parent = lp
		table.insert(partsToWeld, lp)
	end

	-- === ATTACH BLENDER 15-MODULE VISUAL SHELL + TRANSPARENT GLASS ===
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local visualTemplate = if assetsFolder then assetsFolder:FindFirstChild("SS_Mayday_Visuals") else nil
	if visualTemplate and visualTemplate:IsA("Model") then
		local visualShell = visualTemplate:Clone()
		visualShell.Name = "VisualShell"

		local hullMesh = visualShell:FindFirstChild("SM_Ship_HullExterior", true)
		local upperDeckMesh = visualShell:FindFirstChild("SM_Ship_UpperDeck2", true) or visualShell:FindFirstChild("SM_Ship_UpperDeck", true)
		if hullMesh and hullMesh:IsA("BasePart") and upperDeckMesh and upperDeckMesh:IsA("BasePart") then
			local deckLocal = hullMesh.CFrame:PointToObjectSpace(upperDeckMesh.Position)
			local yShift = deckLocal.Y - 13.05
			visualShell.WorldPivot = hullMesh.CFrame * CFrame.new(0, yShift, 0)
		elseif hullMesh and hullMesh:IsA("BasePart") then
			visualShell.WorldPivot = hullMesh.CFrame * CFrame.new(0, -5.85, 0)
		end
		visualShell:PivotTo(baseCF)
		visualShell.Parent = model

		for _, desc in ipairs(visualShell:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				desc.Anchored = false
				desc.Massless = true

				if desc.Name == "SM_Ship_BridgeGlass" then
					for _, child in ipairs(desc:GetChildren()) do
						if child:IsA("SurfaceAppearance") then
							child:Destroy()
						end
					end
					if desc:IsA("MeshPart") then
						desc.TextureID = ""
					end
					desc.Material = Enum.Material.Glass
					desc.Color = Color3.fromRGB(165, 224, 248)
					desc.Transparency = 0.72
				end

				table.insert(partsToWeld, desc)
			end
		end
	else
		warn("[ShipBuilderService] ReplicatedStorage.Assets.SS_Mayday_Visuals not found; running collider-only shell.")
	end

	-- === SPAWN, RECOVERY & MOVER ATTACHMENTS ===
	local spawnsFolder = Instance.new("Folder")
	spawnsFolder.Name = "DeckSpawns"
	spawnsFolder.Parent = hullRoot

	local spawnOffsets = {
		Vector3.new(-10, 17.8, 42),
		Vector3.new(10, 17.8, 42),
		Vector3.new(-10, 17.8, -36),
		Vector3.new(10, 17.8, -36),
		Vector3.new(-6, 17.8, 50),
		Vector3.new(6, 17.8, 50),
	}
	for idx, offset in ipairs(spawnOffsets) do
		local att = Instance.new("Attachment")
		att.Name = "CrewSpawn_" .. tostring(idx)
		att.Position = offset
		att.Parent = spawnsFolder
	end

	local recoveryAtt = Instance.new("Attachment")
	recoveryAtt.Name = "SafeRecoveryPoint"
	recoveryAtt.Position = Vector3.new(0, 17.8, 44)
	recoveryAtt.Parent = hullRoot

	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "ShipMoverAttachment"
	rootAtt.Parent = hullRoot

	local alignPos = Instance.new("AlignPosition")
	alignPos.Name = "ShipAlignPosition"
	alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	alignPos.Attachment0 = rootAtt
	alignPos.MaxForce = 8e8
	alignPos.Responsiveness = 10
	alignPos.Position = hullRoot.Position
	alignPos.Parent = hullRoot

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "ShipAlignOrientation"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.MaxTorque = 8e8
	alignOri.Responsiveness = 8
	alignOri.CFrame = hullRoot.CFrame
	alignOri.Parent = hullRoot

	-- === VS-03 BREACH POINTS & FLOOD WATER ===
	local breachFolder = Instance.new("Folder")
	breachFolder.Name = "BreachPoints"
	breachFolder.Parent = model

	local breachDefs = {
		{ Name = "Breach_Port_Fwd", Offset = CFrame.new(-19.5, 1.8, -12) },
		{ Name = "Breach_Stbd_Fwd", Offset = CFrame.new(19.5, 1.8, -6) },
		{ Name = "Breach_Port_Aft", Offset = CFrame.new(-19.5, 1.8, 22) },
		{ Name = "Breach_Stbd_Aft", Offset = CFrame.new(19.5, 1.8, 40) },
	}
	for _, def in ipairs(breachDefs) do
		local bp = createPart({
			Name = def.Name,
			Size = Vector3.new(2.2, 5.2, 5.2),
			CFrame = baseCF * def.Offset,
			Color = Color3.fromRGB(22, 28, 36),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
			Parent = breachFolder,
		})
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "LeakSpray"
		emitter.Color = ColorSequence.new(Color3.fromRGB(165, 226, 255))
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 2.2) })
		emitter.Lifetime = NumberRange.new(0.45, 0.8)
		emitter.Rate = 28
		emitter.Speed = NumberRange.new(8, 14)
		emitter.SpreadAngle = Vector2.new(24, 24)
		emitter.Enabled = false
		emitter.Parent = bp

		local bb = Instance.new("BillboardGui")
		bb.Name = "LeakSign"
		bb.Size = UDim2.fromOffset(118, 32)
		bb.StudsOffset = Vector3.new(0, 4.5, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 240
		bb.Enabled = false
		bb.Parent = bp
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = Color3.fromRGB(255, 102, 82)
		lbl.TextStrokeTransparency = 0.15
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true
		lbl.Text = "! LEAK"
		lbl.Parent = bb

		table.insert(partsToWeld, bp)
	end

	local waterFolder = Instance.new("Folder")
	waterFolder.Name = "FloodWaterVolumes"
	waterFolder.Parent = model

	local waterZ = { -51, -43, -35, -27, -19, -11, -3, 5, 13, 21, 29, 37, 45, 53, 61, 69 }
	for i = 1, #waterZ - 1 do
		local z0 = waterZ[i]
		local z1 = waterZ[i + 1]
		local midZ = (z0 + z1) * 0.5
		local lenZ = z1 - z0
		local widthX = math.min(hullHalfWidth(z0), hullHalfWidth(z1)) * 0.86 * 2
		local wp = createPart({
			Name = "WaterStrip_" .. tostring(i),
			Size = Vector3.new(widthX, 0.4, lenZ),
			CFrame = baseCF * CFrame.new(0, -2.3, midZ),
			Color = Color3.fromRGB(24, 138, 192),
			Material = Enum.Material.Foil,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
			Parent = waterFolder,
		})
		wp.Reflectance = 0.08
		wp:SetAttribute("BaseX", widthX)
		wp:SetAttribute("BaseZSize", lenZ)
		wp:SetAttribute("BaseZOffset", midZ)
		local weld = Instance.new("Weld")
		weld.Name = "WaterWeld"
		weld.Part0 = hullRoot
		weld.Part1 = wp
		weld.C0 = CFrame.new(0, -2.3, midZ)
		weld.Parent = wp
	end

	local bowSprayPart = createPart({
		Name = "BowSprayPart",
		Size = Vector3.new(10, 1, 4),
		CFrame = baseCF * CFrame.new(0, -1.2, -68),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Massless = true,
		Parent = model,
	})
	local bowSpray = Instance.new("ParticleEmitter")
	bowSpray.Name = "BowSpray"
	bowSpray.Color = ColorSequence.new(Color3.fromRGB(225, 246, 255))
	bowSpray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4.2) })
	bowSpray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	bowSpray.Lifetime = NumberRange.new(0.6, 1.1)
	bowSpray.Rate = 0
	bowSpray.Speed = NumberRange.new(10, 18)
	bowSpray.SpreadAngle = Vector2.new(45, 25)
	bowSpray.EmissionDirection = Enum.NormalId.Top
	bowSpray.Enabled = false
	bowSpray.Parent = bowSprayPart
	table.insert(partsToWeld, bowSprayPart)

	local sternWakePart = createPart({
		Name = "SternWakePart",
		Size = Vector3.new(16, 1, 4),
		CFrame = baseCF * CFrame.new(0, -1.5, 68),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Massless = true,
		Parent = model,
	})
	local sternWake = Instance.new("ParticleEmitter")
	sternWake.Name = "SternWake"
	sternWake.Color = ColorSequence.new(Color3.fromRGB(210, 240, 255))
	sternWake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 6.0) })
	sternWake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	sternWake.Lifetime = NumberRange.new(0.9, 1.6)
	sternWake.Rate = 0
	sternWake.Speed = NumberRange.new(6, 12)
	sternWake.SpreadAngle = Vector2.new(35, 15)
	sternWake.EmissionDirection = Enum.NormalId.Back
	sternWake.Enabled = false
	sternWake.Parent = sternWakePart
	table.insert(partsToWeld, sternWakePart)

	for _, part in ipairs(partsToWeld) do
		weldToRoot(hullRoot, part)
	end

	model.Parent = Workspace
	return model
end

function ShipBuilderService.EnsureBuilt(): Model
	local oc = Workspace:FindFirstChild("OceanReference")
	if not oc or not oc:FindFirstChild("Reefs") or not oc:FindFirstChild("SeaMines") or not oc:FindFirstChild("SalvageCrates") then
		ShipBuilderService.BuildOceanReference()
	end
	local existing = Workspace:FindFirstChild(ShipConfig.VesselName)
	if existing and existing:IsA("Model") and existing.PrimaryPart then
		return existing
	end
	return ShipBuilderService.BuildVessel()
end

return ShipBuilderService
