--!strict
-- ShipBuilderService (R3B Studio-First): Clones the Studio-authored S.S. MAYDAY vessel
-- (`ReplicatedStorage.Assets.Vehicles.SS_Mayday`) and MapKit world props (`ReplicatedStorage.Assets.MapKit.*`).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local ShipBuilderService = {}

local function getAssetsSubfolder(subName: string): Folder?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sub = if assets then assets:FindFirstChild(subName) else nil
	return if sub and sub:IsA("Folder") then sub else nil
end

local function getMapKitAsset(name: string): Instance?
	local kit = getAssetsSubfolder("MapKit")
	return if kit then kit:FindFirstChild(name) else nil
end

local function ensureWeldedToRoot(root: BasePart, part: BasePart)
	if part == root then
		return
	end
	if part:FindFirstChild("WaterWeld") or part:FindFirstChildOfClass("WeldConstraint") or part:FindFirstChildOfClass("Weld") then
		return
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

function ShipBuilderService.ApplyMaritimeLighting()
	-- Studio Lighting is preserved as the authoritative Act 1 baseline (Step 3 Hybrid LightingPresets).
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
		model:SetAttribute("VS08_Detonated", false)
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

local function makeBuoy(parent: Folder, name: string, x: number, z: number, color: Color3)
	local tpl = getMapKitAsset("NauticalBuoy")
	if not (tpl and tpl:IsA("Model")) then
		warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.NauticalBuoy")
		return
	end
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

	local oceanTpl = getMapKitAsset("OceanPlane")
	if oceanTpl and oceanTpl:IsA("BasePart") then
		local oceanPlane = oceanTpl:Clone()
		oceanPlane.Name = "OceanPlane"
		oceanPlane.CFrame = CFrame.new(0, ShipConfig.OceanY - 0.52, -800)
		oceanPlane.Parent = folder
	else
		warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.OceanPlane")
	end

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

	local gp = Workspace:FindFirstChild("Gameplay")
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	local hasMaritimeWorld = mw ~= nil
	for _, container in ipairs({ gp, mw }) do
		if container then
			for _, subName in ipairs({ "CorridorBounds", "Markers" }) do
				local sub = container:FindFirstChild(subName)
				if sub then
					for _, d in ipairs(sub:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Transparency = 1
							d.CanCollide = false
							d.CanQuery = false
							d.CanTouch = false
						end
					end
				end
			end
		end
	end
	if mw then
		for _, d in ipairs(mw:GetDescendants()) do
			if d:IsA("BasePart") then
				if d:GetAttribute("CollisionProxy") == true then
					d.Transparency = 1
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				elseif d.Transparency >= 0.9 or string.find(d.Name, "Emitter") or string.find(d.Name, "Mist") or d.Name == "PivotRoot" then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
		end
	end

	if not hasMaritimeWorld then
		local forkTpl = getMapKitAsset("ForkSign")
		if forkTpl and forkTpl:IsA("Model") then
			local fs = forkTpl:Clone()
			fs:PivotTo(CFrame.new(0, ShipConfig.OceanY + 14, RouteCourse.Zones.ForkSignZ))
			fs.Parent = folder
		else
			warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.ForkSign")
		end
	end

	-- Stylized Blender Reefs
	local reefsFolder = Instance.new("Folder")
	reefsFolder.Name = "Reefs"
	reefsFolder.Parent = folder
	local reefTpl = getMapKitAsset("StylizedReefRock")
	if reefTpl and reefTpl:IsA("Model") then
		for idx, reef in ipairs(RouteCourse.Reefs) do
			local isIsland = reef.Kind == "Island"
			if isIsland and hasMaritimeWorld then
				continue
			end
			local c = reefTpl:Clone()
			c.Name = reef.Id
			local sc = math.clamp(reef.Radius / 13.5, 0.85, 1.45)
			c:ScaleTo(sc)
			c:PivotTo(CFrame.new(reef.X, ShipConfig.OceanY - 0.3, reef.Z) * CFrame.Angles(0, math.rad(idx * 53), 0))
			c.Parent = reefsFolder
		end
	else
		warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.StylizedReefRock")
	end

	-- Shootable Naval Sea Mines
	local minesFolder = Instance.new("Folder")
	minesFolder.Name = "SeaMines"
	minesFolder.Parent = folder
	local mineTpl = getMapKitAsset("SeaMine") or getMapKitAsset("NavalSeaMine")
	if mineTpl and mineTpl:IsA("Model") then
		for _, mine in ipairs(RouteCourse.GetActiveSeaMines()) do
			local mc = mineTpl:Clone()
			mc.Name = mine.Id
			mc:SetAttribute("VS08_SeaMineId", mine.Id)
			mc:ScaleTo(1.25)
			for _, d in ipairs(mc:GetDescendants()) do
				if d:IsA("BasePart") and d.Name ~= "PivotRoot" then
					d:SetAttribute("VS08_SeaMineId", mine.Id)
					d.CanQuery = true
				elseif d:IsA("TextLabel") and (d.Name == "Label" or (d.Parent and d.Parent.Name == "MineTag")) then
					d.Text = string.format("MINE • SHOOT [2] (+%d)", mine.BonusPoints)
				end
			end
			mc:PivotTo(CFrame.new(mine.X, ShipConfig.OceanY - 1.2, mine.Z))
			mc.Parent = minesFolder
		end
	else
		warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.SeaMine")
	end

	-- Shootable Floating Supply Barrels
	local barrelsFolder = Instance.new("Folder")
	barrelsFolder.Name = "SupplyBarrels"
	barrelsFolder.Parent = folder
	local barrelTpl = getMapKitAsset("SupplyBarrel")
	if barrelTpl and barrelTpl:IsA("Model") then
		for _, b in ipairs(RouteCourse.GetActiveSupplyBarrels()) do
			local bm = barrelTpl:Clone()
			bm.Name = b.Id
			bm:SetAttribute("VS08_SupplyBarrelId", b.Id)
			for _, d in ipairs(bm:GetDescendants()) do
				if d:IsA("BasePart") then
					d:SetAttribute("VS08_SupplyBarrelId", b.Id)
				elseif d:IsA("TextLabel") and (d.Name == "Label" or (d.Parent and d.Parent.Name == "BarrelTag")) then
					d.Text = string.format("SUPPLY [2] (+%d / -20%% HEAT)", b.BonusPoints)
				end
			end
			bm:PivotTo(CFrame.new(b.X, ShipConfig.OceanY + 2.8, b.Z) * CFrame.Angles(0, 0, math.rad(90)))
			bm.Parent = barrelsFolder
		end
	else
		warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.SupplyBarrel")
	end

	-- Floating Salvage Crates
	local cratesFolder = Instance.new("Folder")
	cratesFolder.Name = "SalvageCrates"
	cratesFolder.Parent = folder
	local crateTpl = getMapKitAsset("SalvageCrate")
	if crateTpl and crateTpl:IsA("BasePart") then
		for _, crate in ipairs(RouteCourse.GetActiveSalvageCrates()) do
			local box = crateTpl:Clone()
			box.Name = crate.Id
			box.CFrame = CFrame.new(crate.X, ShipConfig.OceanY + 3.2, crate.Z) * CFrame.Angles(0, math.rad(25), 0)
			local ring = box:FindFirstChild("Ring")
			if ring and ring:IsA("BasePart") then
				ring.Name = crate.Id .. "_Ring"
				ring.CFrame = CFrame.new(crate.X, ShipConfig.OceanY + 0.2, crate.Z)
			end
			for _, d in ipairs(box:GetDescendants()) do
				if d:IsA("TextLabel") then
					d.Text = string.format("+%d", crate.Points)
				end
			end
			box.Parent = cratesFolder
		end
	else
		warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.SalvageCrate")
	end

	if not hasMaritimeWorld then
		local gateTpl = getMapKitAsset("ArrivalGate")
		if gateTpl and gateTpl:IsA("Model") then
			local ag = gateTpl:Clone()
			ag:PivotTo(CFrame.new(0, ShipConfig.OceanY + 46, -RouteCourse.RouteLength))
			ag.Parent = folder
		else
			warn("[ShipBuilderService] Missing template ReplicatedStorage.Assets.MapKit.ArrivalGate")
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

	local vehicles = getAssetsSubfolder("Vehicles")
	local tpl = if vehicles then vehicles:FindFirstChild("SS_Mayday") else nil
	assert(tpl and tpl:IsA("Model"), "[ShipBuilderService] Missing template ReplicatedStorage.Assets.Vehicles.SS_Mayday")

	local model = tpl:Clone()
	model.Name = ShipConfig.VesselName
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local hullRoot = model.PrimaryPart or model:FindFirstChild("HullRoot") :: BasePart?
	assert(hullRoot and hullRoot:IsA("BasePart"), "[ShipBuilderService] SS_Mayday template missing PrimaryPart/HullRoot")
	model.PrimaryPart = hullRoot

	model:PivotTo(ShipConfig.StartCFrame)

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= hullRoot then
			desc.Anchored = false
			ensureWeldedToRoot(hullRoot, desc)
		end
	end

	model.Parent = Workspace
	return model
end

function ShipBuilderService.EnsureBuilt(): Model
	local oc = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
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
