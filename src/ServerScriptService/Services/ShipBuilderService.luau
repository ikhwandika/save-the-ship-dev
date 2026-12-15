--!strict
-- ShipBuilderService: Builds the Compact Multi-Zone Vessel with Thickened Invisible Hull Containment Shell
-- and stylized ocean/corridor reference markers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShipConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShipConfig"))

local ShipBuilderService = {}

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Anchored: boolean?,
	Massless: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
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

function ShipBuilderService.BuildOceanReference(): Folder
	local existing = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = ShipConfig.OceanFolderName
	folder.Parent = Workspace

	-- Stylized ocean surface (anchored, non-colliding visual reference)
	createPart({
		Name = "OceanPlane",
		Size = Vector3.new(2000, 1, 2000),
		CFrame = CFrame.new(0, ShipConfig.OceanY - 0.5, -600),
		Color = Color3.fromRGB(32, 130, 198),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.12,
		CanCollide = false,
		Anchored = true,
		Massless = false,
		Parent = folder,
	})

	-- Corridor distance buoys along -Z so ship world movement is clearly visible
	for i = 1, 14 do
		local zPos = -i * 80
		for _, sideX in ipairs({ -48, 48 }) do
			createPart({
				Name = string.format("ChannelBuoy_%d_%s", i, if sideX < 0 then "L" else "R"),
				Size = Vector3.new(4, 9, 4),
				CFrame = CFrame.new(sideX, ShipConfig.OceanY + 3, zPos),
				Color = if sideX < 0 then Color3.fromRGB(255, 107, 74) else Color3.fromRGB(255, 209, 64),
				Material = Enum.Material.Plastic,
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

	-- Remove default template Baseplate / SpawnLocation if present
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
	local partsToWeld: { Part } = {}

	local function addShipPart(props: {
		Name: string,
		Offset: CFrame,
		Size: Vector3,
		Color: Color3,
		Material: Enum.Material?,
		Transparency: number?,
		CanCollide: boolean?,
		Massless: boolean?,
	}): Part
		local p = createPart({
			Name = props.Name,
			Size = props.Size,
			CFrame = baseCF * props.Offset,
			Color = props.Color,
			Material = props.Material,
			Transparency = props.Transparency,
			CanCollide = props.CanCollide,
			Anchored = false,
			Massless = props.Massless,
			Parent = model,
		})
		table.insert(partsToWeld, p)
		return p
	end

	-- Root Hull Keel (only non-massless core body for AlignPosition/AlignOrientation)
	local hullRoot = addShipPart({
		Name = "HullRoot",
		Offset = CFrame.new(0, -4, 0),
		Size = Vector3.new(30, 3, 72),
		Color = Color3.fromRGB(190, 48, 48),
		Material = Enum.Material.Metal,
		Massless = false,
	})
	hullRoot.CustomPhysicalProperties = PhysicalProperties.new(2.0, 0.7, 0.0, 1.0, 1.0)
	model.PrimaryPart = hullRoot

	-- Lower Deck Floor (Hull & Engine Zone)
	addShipPart({
		Name = "LowerDeckFloor",
		Offset = CFrame.new(0, -2, 0),
		Size = Vector3.new(30, 1, 70),
		Color = Color3.fromRGB(132, 92, 58),
		Material = Enum.Material.WoodPlanks,
	})

	-- Hull Side Walls (Lower -> Upper Deck)
	for _, side in ipairs({ -1, 1 }) do
		addShipPart({
			Name = if side < 0 then "HullWall_Port" else "HullWall_Starboard",
			Offset = CFrame.new(side * 15.5, 2.5, 0),
			Size = Vector3.new(1.5, 10, 72),
			Color = Color3.fromRGB(36, 72, 128),
			Material = Enum.Material.SmoothPlastic,
		})
	end

	-- Bow & Stern Hull Walls
	addShipPart({
		Name = "HullWall_Bow",
		Offset = CFrame.new(0, 2.5, -36),
		Size = Vector3.new(32, 10, 2),
		Color = Color3.fromRGB(36, 72, 128),
	})
	addShipPart({
		Name = "HullWall_Stern",
		Offset = CFrame.new(0, 2.5, 36),
		Size = Vector3.new(32, 10, 2),
		Color = Color3.fromRGB(36, 72, 128),
	})

	-- Upper Deck Floor split around wide central stairwell opening (Z: -4 to +10)
	addShipPart({
		Name = "UpperDeck_Bow",
		Offset = CFrame.new(0, 7.5, -20),
		Size = Vector3.new(30, 1, 30),
		Color = Color3.fromRGB(204, 152, 94),
		Material = Enum.Material.WoodPlanks,
	})
	addShipPart({
		Name = "UpperDeck_Stern",
		Offset = CFrame.new(0, 7.5, 23),
		Size = Vector3.new(30, 1, 24),
		Color = Color3.fromRGB(204, 152, 94),
		Material = Enum.Material.WoodPlanks,
	})
	for _, side in ipairs({ -1, 1 }) do
		addShipPart({
			Name = if side < 0 then "UpperDeck_SidePort" else "UpperDeck_SideStarboard",
			Offset = CFrame.new(side * 11.5, 7.5, 3),
			Size = Vector3.new(7, 1, 16),
			Color = Color3.fromRGB(204, 152, 94),
			Material = Enum.Material.WoodPlanks,
		})
	end

	-- Wide Low-Slope Ramp Stairs (mobile & 6-player friendly)
	addShipPart({
		Name = "MainStairRamp",
		Offset = CFrame.new(0, 2.8, 3) * CFrame.Angles(math.rad(-28), 0, 0),
		Size = Vector3.new(10, 1, 19),
		Color = Color3.fromRGB(165, 118, 72),
		Material = Enum.Material.WoodPlanks,
	})

	-- Bridge / Wheelhouse Marker at Bow
	addShipPart({
		Name = "BridgePlatform",
		Offset = CFrame.new(0, 10, -24),
		Size = Vector3.new(16, 4, 10),
		Color = Color3.fromRGB(240, 244, 248),
		Material = Enum.Material.SmoothPlastic,
	})
	addShipPart({
		Name = "HelmPedestal",
		Offset = CFrame.new(0, 13.5, -26),
		Size = Vector3.new(2.5, 3, 2),
		Color = Color3.fromRGB(92, 62, 38),
		Material = Enum.Material.Wood,
	})

	-- Lifeboat Bay Markers at Stern (visual landmark for future VS-07)
	for _, side in ipairs({ -1, 1 }) do
		addShipPart({
			Name = if side < 0 then "LifeboatMarker_Port" else "LifeboatMarker_Starboard",
			Offset = CFrame.new(side * 12, 9.2, 29),
			Size = Vector3.new(4, 2.5, 9),
			Color = Color3.fromRGB(255, 200, 48),
			Material = Enum.Material.SmoothPlastic,
		})
	end

	-- Lower Deck Interior Landmarks (Engine Room Aft & Pump/Hull Bay Forward)
	local engineBlock = addShipPart({
		Name = "EngineZonePlaceholder",
		Offset = CFrame.new(0, 1.5, 25),
		Size = Vector3.new(10, 6, 10),
		Color = Color3.fromRGB(82, 92, 104),
		Material = Enum.Material.Metal,
	})
	local light = Instance.new("PointLight")
	light.Range = 45
	light.Brightness = 1.6
	light.Color = Color3.fromRGB(255, 238, 196)
	light.Parent = engineBlock

	local forwardLightPart = addShipPart({
		Name = "LowerForwardLight",
		Offset = CFrame.new(0, 6, -20),
		Size = Vector3.new(2, 0.5, 2),
		Color = Color3.fromRGB(255, 244, 204),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local fwdLight = Instance.new("PointLight")
	fwdLight.Range = 45
	fwdLight.Brightness = 1.6
	fwdLight.Color = Color3.fromRGB(255, 240, 200)
	fwdLight.Parent = forwardLightPart

	-- Visible Upper Railings (Low cartoon railings)
	for _, side in ipairs({ -1, 1 }) do
		addShipPart({
			Name = if side < 0 then "UpperRail_Port" else "UpperRail_Starboard",
			Offset = CFrame.new(side * 15, 9.5, 0),
			Size = Vector3.new(0.8, 3, 70),
			Color = Color3.fromRGB(244, 246, 250),
		})
	end

	-- THICKENED INVISIBLE HULL CONTAINMENT SHELL (RSK-05 Anti-Clipping for Full Ragdoll)
	for _, side in ipairs({ -1, 1 }) do
		addShipPart({
			Name = if side < 0 then "Containment_Port" else "Containment_Starboard",
			Offset = CFrame.new(side * 17.5, 11, 0),
			Size = Vector3.new(3, 30, 78),
			Color = Color3.fromRGB(255, 0, 0),
			Transparency = 1,
			CanCollide = true,
		})
	end
	addShipPart({
		Name = "Containment_Bow",
		Offset = CFrame.new(0, 11, -38),
		Size = Vector3.new(38, 30, 3),
		Color = Color3.fromRGB(255, 0, 0),
		Transparency = 1,
		CanCollide = true,
	})
	addShipPart({
		Name = "Containment_Stern",
		Offset = CFrame.new(0, 11, 38),
		Size = Vector3.new(38, 30, 3),
		Color = Color3.fromRGB(255, 0, 0),
		Transparency = 1,
		CanCollide = true,
	})
	addShipPart({
		Name = "Containment_KeelFloor",
		Offset = CFrame.new(0, -4.5, 0),
		Size = Vector3.new(38, 3, 78),
		Color = Color3.fromRGB(255, 0, 0),
		Transparency = 1,
		CanCollide = true,
	})

	-- Spawn & Safe Recovery Attachments on HullRoot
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

	-- Physics Mover Attachments & Constraints on HullRoot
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

	-- Weld all ship parts rigidly to HullRoot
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
