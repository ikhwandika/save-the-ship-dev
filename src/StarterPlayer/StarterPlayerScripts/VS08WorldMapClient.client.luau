--!strict
-- VS08WorldMapClient (/roblox-ui): Open-World Interactive Sea Chart modal.
-- Opens by clicking/tapping NauticalRadar (minimap) or pressing [M].
-- Features: North-up full-voyage ViewportFrame (0..RouteLength), drag pan, zoom (+/- & wheel),
-- Center-on-Ship button, live rotated Ship ▲, Route & Fork preview, Zone labels, Mines/Loot/Kraken.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- 1. Attach non-intrusive click trigger over Studio's NauticalRadar (zero overwrite of Studio UI!)
local routeGuiInst = playerGui:WaitForChild("VS02_RouteHUD", 15)
local routeGui = if routeGuiInst and routeGuiInst:IsA("ScreenGui") then routeGuiInst else nil
local voyageCompass = if routeGui then routeGui:FindFirstChild("HUD_VoyageCompass") else nil
local radarFrame = if voyageCompass then voyageCompass:FindFirstChild("NauticalRadar") :: Frame? else nil

-- 2. Bind Studio Edit ScreenGui (VS08_WorldMapHUD)
local mapGuiInst = playerGui:WaitForChild("VS08_WorldMapHUD", 15)
if not (mapGuiInst and mapGuiInst:IsA("ScreenGui")) then
	warn("[VS08WorldMapClient] Missing VS08_WorldMapHUD in StarterGui; aborting.")
	return
end
local mapGui = mapGuiInst
UIManager.RegisterScreenGui(mapGui)

local dimBackdrop = mapGui:WaitForChild("DimBackdrop") :: Frame
local modalRoot = mapGui:WaitForChild("WorldMapModal") :: Frame
local modalScale = modalRoot:WaitForChild("ModalScale") :: UIScale
local shell = modalRoot:WaitForChild("StudShell") :: Frame
local body = shell:WaitForChild("InnerBody") :: Frame

local hdrShell = modalRoot:WaitForChild("HeaderRibbon") :: Frame
local hdrFace = hdrShell:WaitForChild("Face") :: Frame
local hdrTitle = hdrFace:WaitForChild("TitleLabel") :: TextLabel
hdrTitle.Text = Localization.T("HDR_WORLD_MAP")

local closeBtn = modalRoot:WaitForChild("Btn_Close") :: TextButton
local mapFrame = body:WaitForChild("MapCanvas") :: Frame
local vp = mapFrame:WaitForChild("WorldViewport") :: ViewportFrame
local worldModel = vp:FindFirstChildOfClass("WorldModel") or Instance.new("WorldModel")
worldModel.Name = "WorldModel"
worldModel.Parent = vp
local mapCam = vp:FindFirstChildOfClass("Camera") or Instance.new("Camera")
mapCam.Name = "MapCamera"
mapCam.FieldOfView = 40
mapCam.Parent = vp
vp.CurrentCamera = mapCam
local overlay = mapFrame:WaitForChild("Overlay") :: Frame

local ctrlCol = mapFrame:WaitForChild("Controls") :: Frame
local zoomInBtn = ctrlCol:WaitForChild("Btn_ZoomIn") :: TextButton
local zoomOutBtn = ctrlCol:WaitForChild("Btn_ZoomOut") :: TextButton
local centerBtn = ctrlCol:WaitForChild("Btn_Center") :: TextButton

-- Gamepad focus links
closeBtn.NextSelectionDown = zoomInBtn
zoomInBtn.NextSelectionUp = closeBtn
zoomInBtn.NextSelectionDown = zoomOutBtn
zoomOutBtn.NextSelectionUp = zoomInBtn
zoomOutBtn.NextSelectionDown = centerBtn
centerBtn.NextSelectionUp = zoomOutBtn

local northBadge = overlay:WaitForChild("NorthBadge") :: TextLabel
local legendBar = body:WaitForChild("LegendBar") :: Frame

local legendItems: { { Name: string, TextKey: string, Label: TextLabel? } } = {
	{ Name = "Legend_Ship", TextKey = "MAP_LEGEND_SHIP" },
	{ Name = "Legend_Route", TextKey = "MAP_LEGEND_ROUTE" },
	{ Name = "Legend_Fork", TextKey = "MAP_LEGEND_FORK" },
	{ Name = "Legend_Loot", TextKey = "MAP_LEGEND_LOOT" },
	{ Name = "Legend_Mine", TextKey = "MAP_LEGEND_MINE" },
	{ Name = "Legend_Harbor", TextKey = "MAP_LEGEND_HARBOR" },
}
for _, item in ipairs(legendItems) do
	local cell = legendBar:FindFirstChild(item.Name)
	local lbl = if cell then cell:FindFirstChild("Label") :: TextLabel? else nil
	if lbl then
		lbl.Text = Localization.T(item.TextKey)
		item.Label = lbl
	end
end

-- 3. Overlay Pools (Route, Fork, Hazards, Loot, Zones, Ship, Harbor)
local routeDots: { Frame } = {}
for i = 1, 60 do
	local d = Instance.new("Frame")
	d.Size = UDim2.fromOffset(6, 6)
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.BackgroundColor3 = UITheme.Layout.Minimap.RouteDotColor
	d.BorderSizePixel = 0
	d.Visible = false
	d.ZIndex = 6
	Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
	d.Parent = overlay
	routeDots[i] = d
end

local hazardDots: { Frame } = {}
for i = 1, 24 do
	local d = Instance.new("Frame")
	d.Size = UDim2.fromOffset(10, 10)
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.BackgroundColor3 = UITheme.Layout.Minimap.HazardDotColor
	d.BorderSizePixel = 0
	d.Visible = false
	d.ZIndex = 7
	Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
	UITheme.AddStroke(d, UITheme.Colors.OutlineBlack, 1.8)
	d.Parent = overlay
	hazardDots[i] = d
end

local lootDots: { Frame } = {}
for i = 1, 28 do
	local d = Instance.new("Frame")
	d.Size = UDim2.fromOffset(9, 9)
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Rotation = 45
	d.BackgroundColor3 = UITheme.Layout.Minimap.LootDotColor
	d.BorderSizePixel = 0
	d.Visible = false
	d.ZIndex = 7
	Instance.new("UICorner", d).CornerRadius = UDim.new(0, 2)
	UITheme.AddStroke(d, UITheme.Colors.OutlineBlack, 1.5)
	d.Parent = overlay
	lootDots[i] = d
end

local zoneLabels: { { Key: string, Z: number, Label: TextLabel } } = {}
local zoneDefs = {
	{ Key = "ZONE_BAY", Z = -400 },
	{ Key = "ZONE_SCURVE", Z = -1400 },
	{ Key = "ZONE_FORK", Z = -2900 },
	{ Key = "ZONE_ABYSSAL", Z = (RouteCourse.Zones.ForkEndZ + RouteCourse.Zones.AbyssalEndZ) * 0.5 },
	{ Key = "ZONE_HARBOR", Z = -RouteCourse.RouteLength },
}
for _, zd in ipairs(zoneDefs) do
	local l = UITheme.MakeOutlinedText(overlay, Localization.T(zd.Key), 12, Color3.fromRGB(220, 236, 255), 2.2)
	l.Size = UDim2.fromOffset(110, 18)
	l.AnchorPoint = Vector2.new(0, 0.5)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTransparency = 0.12
	l.ZIndex = 8
	table.insert(zoneLabels, { Key = zd.Key, Z = zd.Z, Label = l })
end

local harborPin = UITheme.MakeOutlinedText(overlay, "⚓", 20, Color3.fromRGB(92, 248, 162), 2.5)
harborPin.Size = UDim2.fromOffset(26, 26)
harborPin.AnchorPoint = Vector2.new(0.5, 0.5)
harborPin.ZIndex = 8

local shipPin = Instance.new("Frame")
shipPin.Name = "ShipPin"
shipPin.Size = UDim2.fromOffset(24, 24)
shipPin.AnchorPoint = Vector2.new(0.5, 0.5)
shipPin.BackgroundColor3 = UITheme.Colors.GlossGold
shipPin.BorderSizePixel = 0
shipPin.ZIndex = 9
shipPin.Parent = overlay
Instance.new("UICorner", shipPin).CornerRadius = UDim.new(1, 0)
UITheme.AddStroke(shipPin, UITheme.Colors.OutlineBlack, 2.5)

local shipArrow = UITheme.MakeOutlinedText(shipPin, "▲", 14, UITheme.Colors.White, 2)
shipArrow.Size = UDim2.fromScale(1, 1)
shipArrow.ZIndex = 10

-- 4. Build 3D WorldModel once from Server-replicated MaritimeWorld obstacles
local worldBuilt = false
local function ensureWorldBuilt()
	if worldBuilt then return end
	worldBuilt = true
	task.spawn(function()
		local deadline = os.clock() + 4.0
		while not ReplicatedStorage:GetAttribute("VS08_WorldObstaclesJson") and os.clock() < deadline do
			task.wait(0.1)
		end
		local hasMW = RouteCourse.HasMaritimeWorld()
		local circles, boxes = RouteCourse.GetWorldObstacles(true)
		for _, r in ipairs(RouteCourse.Reefs) do
			if hasMW and r.Kind == "Island" then continue end
			local p = Instance.new("Part")
			p.Anchored = true
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(18, r.Radius * 2, r.Radius * 2)
			p.CFrame = CFrame.new(r.X, 6, r.Z) * CFrame.Angles(0, 0, math.rad(90))
			p.Color = if r.Kind == "Island" then Color3.fromRGB(84, 174, 88) else Color3.fromRGB(168, 122, 84)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = worldModel
		end
		for _, obs in ipairs(circles) do
			local p = Instance.new("Part")
			p.Anchored = true
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(20, obs.Radius * 2, obs.Radius * 2)
			p.CFrame = CFrame.new(obs.X, 6, obs.Z) * CFrame.Angles(0, 0, math.rad(90))
			p.Color = if string.find(obs.Id, "Isl") or string.find(obs.Id, "Shore") or string.find(obs.Id, "Grass")
				then Color3.fromRGB(84, 174, 88)
				elseif string.find(obs.Id, "Cliff") or string.find(obs.Id, "Pillar") or string.find(obs.Id, "Butt") then Color3.fromRGB(112, 124, 142)
				else Color3.fromRGB(196, 152, 92)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = worldModel
		end
		for _, box in ipairs(boxes) do
			local p = Instance.new("Part")
			p.Anchored = true
			p.Size = Vector3.new(box.MaxX - box.MinX, 16, box.MaxZ - box.MinZ)
			p.Position = Vector3.new((box.MinX + box.MaxX) * 0.5, 6, (box.MinZ + box.MaxZ) * 0.5)
			p.Color = if string.find(box.Id, "Wharf") then Color3.fromRGB(172, 118, 64) else Color3.fromRGB(124, 134, 148)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = worldModel
		end
	end)
end

-- 5. Interactive State (Open/Close, Pan & Zoom)
local isOpen = false
local focusX = 0
local focusZ = -RouteCourse.RouteLength * 0.5
local camHeight = 4600
local MIN_HEIGHT = 900
local MAX_HEIGHT = 12500
local dragging = false
local lastDragPos: Vector2? = nil

local function getShipRoot(): BasePart?
	local v = Workspace:FindFirstChild("SaveTheShip_Vessel")
	return if v and v:IsA("Model") then v.PrimaryPart else nil
end

local function centerOnShip()
	local r = getShipRoot()
	if r then
		focusX = math.clamp(r.Position.X, -800, 800)
		focusZ = math.clamp(r.Position.Z - 260, -RouteCourse.RouteLength - 300, 200)
		camHeight = 2600
	else
		focusX = 0
		focusZ = -RouteCourse.RouteLength * 0.5
		camHeight = 5200
	end
end

local function fitWholeRoute()
	focusX = 0
	focusZ = -RouteCourse.RouteLength * 0.5
	camHeight = math.clamp(RouteCourse.RouteLength * 1.15, MIN_HEIGHT, MAX_HEIGHT)
end

local function setMapOpen(open: boolean)
	if isOpen == open then return end
	isOpen = open
	if open then
		ensureWorldBuilt()
		-- Start centered on whole route if docked, or near ship if sailing
		local r = getShipRoot()
		if r and r.Position.Z < -120 then
			centerOnShip()
		else
			fitWholeRoute()
		end
		dimBackdrop.Visible = true
		modalRoot.Visible = true
		UIManager.NotifyModalOpened("WorldMap")
		Sfx.play("ui_click", nil, 0.06)
		if GuiService.ReducedMotionEnabled then
			modalScale.Scale = 1
		else
			modalScale.Scale = 0.86
			TweenService:Create(modalScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		local pref = UserInputService.PreferredInput
		if pref == Enum.PreferredInput.Gamepad or pref == Enum.PreferredInput.MicroGamepad then
			task.spawn(function()
				RunService.PreRender:Wait()
				if isOpen then GuiService.SelectedObject = closeBtn end
			end)
		end
	else
		dragging = false
		lastDragPos = nil
		dimBackdrop.Visible = false
		modalRoot.Visible = false
		UIManager.NotifyModalClosed("WorldMap")
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(modalRoot) then
			GuiService.SelectedObject = nil
		end
	end
end

UIManager.RegisterModal("WorldMap", function()
	isOpen = false
	dragging = false
	lastDragPos = nil
	dimBackdrop.Visible = false
	modalRoot.Visible = false
end)

-- Attach click button over Studio's NauticalRadar
if radarFrame then
	local trigger = Instance.new("TextButton")
	trigger.Name = "WorldMapOpenBtn"
	trigger.Size = UDim2.fromScale(1, 1)
	trigger.BackgroundTransparency = 1
	trigger.Text = ""
	trigger.ZIndex = 15
	trigger.Parent = radarFrame

	local badge = Instance.new("Frame")
	badge.Name = "MapHintBadge"
	badge.AnchorPoint = Vector2.new(0.5, 1)
	badge.Position = UDim2.new(0.5, 0, 1, -6)
	badge.Size = UDim2.fromOffset(82, 22)
	badge.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
	badge.BackgroundTransparency = 0.12
	badge.BorderSizePixel = 0
	badge.ZIndex = 16
	badge.Parent = trigger

	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 8)
	bc.Parent = badge

	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(240, 186, 62)
	bs.Thickness = 2
	bs.Parent = badge

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "Label"
	badgeLbl.Size = UDim2.fromScale(1, 1)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.FredokaOne
	badgeLbl.TextColor3 = Color3.new(1, 1, 1)
	badgeLbl.TextSize = 12
	badgeLbl.ZIndex = 17
	badgeLbl.Parent = badge

	local function refreshMapBadgeText()
		local isTouch = UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
		badgeLbl.Text = if isTouch then "🗺 MAP" else "[M] MAP"
	end
	refreshMapBadgeText()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshMapBadgeText)

	trigger.Activated:Connect(function()
		setMapOpen(not isOpen)
	end)
end

closeBtn.Activated:Connect(function() setMapOpen(false) end)
dimBackdrop.InputBegan:Connect(function(inp: InputObject)
	if not isOpen then return end
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		local p = inp.Position
		local mPos = modalRoot.AbsolutePosition
		local mSize = modalRoot.AbsoluteSize
		local insideModal = (p.X >= mPos.X and p.X <= mPos.X + mSize.X and p.Y >= mPos.Y and p.Y <= mPos.Y + mSize.Y)
		if not insideModal then
			setMapOpen(false)
		end
	end
end)
zoomInBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.06)
	camHeight = math.clamp(camHeight * 0.72, MIN_HEIGHT, MAX_HEIGHT)
end)
zoomOutBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.06)
	camHeight = math.clamp(camHeight * 1.38, MIN_HEIGHT, MAX_HEIGHT)
end)
centerBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.06)
	centerOnShip()
end)

-- Drag to Pan & Wheel to Zoom
mapFrame.InputBegan:Connect(function(inp: InputObject)
	if not isOpen then return end
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		lastDragPos = Vector2.new(inp.Position.X, inp.Position.Y)
	end
end)
UserInputService.InputChanged:Connect(function(inp: InputObject)
	if not isOpen then return end
	if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		local pos = Vector2.new(inp.Position.X, inp.Position.Y)
		if lastDragPos then
			local delta = pos - lastDragPos
			local sz = mapFrame.AbsoluteSize
			local halfSpanY = camHeight * math.tan(math.rad(20))
			local studsPerPx = (2 * halfSpanY) / math.max(1, sz.Y)
			focusX = math.clamp(focusX - delta.X * studsPerPx, -1400, 1400)
			focusZ = math.clamp(focusZ - delta.Y * studsPerPx, -RouteCourse.RouteLength - 600, 500)
		end
		lastDragPos = pos
	elseif inp.UserInputType == Enum.UserInputType.MouseWheel then
		local factor = if inp.Position.Z > 0 then 0.82 else 1.22
		camHeight = math.clamp(camHeight * factor, MIN_HEIGHT, MAX_HEIGHT)
	end
end)
UserInputService.InputEnded:Connect(function(inp: InputObject)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		dragging = false
		lastDragPos = nil
	end
end)

-- [M] toggle & [Escape] close
UserInputService.InputBegan:Connect(function(inp: InputObject, processed: boolean)
	if UserInputService:GetFocusedTextBox() ~= nil then return end
	if inp.KeyCode == Enum.KeyCode.Escape and isOpen then
		setMapOpen(false)
		return
	end
	if not processed and inp.KeyCode == Enum.KeyCode.M then
		if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then return end
		if localPlayer:GetAttribute("VS07_CutsceneActive") == true then return end
		setMapOpen(not isOpen)
	end
end)

-- Auto-close if mini-game or cutscene starts
localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(function()
	if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" and isOpen then
		setMapOpen(false)
	end
end)
localPlayer:GetAttributeChangedSignal("VS07_CutsceneActive"):Connect(function()
	if localPlayer:GetAttribute("VS07_CutsceneActive") == true and isOpen then
		setMapOpen(false)
	end
end)

Localization.OnChanged(function()
	hdrTitle.Text = Localization.T("HDR_WORLD_MAP")
	for _, item in ipairs(legendItems) do
		if item.Label then item.Label.Text = Localization.T(item.TextKey) end
	end
	for _, zl in ipairs(zoneLabels) do
		zl.Label.Text = Localization.T(zl.Key)
	end
end)

-- 6. Render Loop (only active while WorldMap is open!)
local cachedOcRef: Instance? = nil
local cachedMines: Instance? = nil
local cachedSalvage: Instance? = nil
local cachedBarrels: Instance? = nil
local cachedMonsters: Instance? = nil

local function isVisualActive(folder: Instance?, id: string): boolean
	if not folder then return true end
	local inst = folder:FindFirstChild(id)
	if not inst then return true end
	local part = if inst:IsA("BasePart") then inst elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")) else nil
	return not (part and part.Transparency >= 0.9)
end

RunService.RenderStepped:Connect(function()
	if not isOpen then return end
	local sz = mapFrame.AbsoluteSize
	if sz.X <= 1 or sz.Y <= 1 then return end

	local aspect = sz.X / sz.Y
	local halfSpanY = camHeight * math.tan(math.rad(20))
	local halfSpanX = halfSpanY * aspect

	-- North-up Camera (-Z is UP on screen)
	mapCam.CFrame = CFrame.lookAt(
		Vector3.new(focusX, camHeight, focusZ),
		Vector3.new(focusX, 0, focusZ),
		Vector3.new(0, 0, -1)
	)

	local function toScreen(wx: number, wz: number): (number, number, boolean)
		local ux = 0.5 + (wx - focusX) / (2 * halfSpanX)
		local uy = 0.5 + (wz - focusZ) / (2 * halfSpanY)
		return ux, uy, (ux >= -0.05 and ux <= 1.05 and uy >= -0.05 and uy <= 1.05)
	end

	-- Ship marker
	local root = getShipRoot()
	if root then
		local sx, sy, sVis = toScreen(root.Position.X, root.Position.Z)
		shipPin.Visible = sVis
		if sVis then
			shipPin.Position = UDim2.fromScale(sx, sy)
			local fwd = root.CFrame.LookVector
			local deg = math.deg(math.atan2(fwd.X, -fwd.Z))
			shipArrow.Rotation = deg
		end
	else
		shipPin.Visible = false
	end

	-- Harbor anchor marker
	local hx, hy, hVis = toScreen(0, -RouteCourse.RouteLength)
	harborPin.Visible = hVis
	if hVis then
		harborPin.Position = UDim2.fromScale(hx, hy)
	end

	-- Zone labels along right edge of shipping channel
	for _, zl in ipairs(zoneLabels) do
		local ux, uy, vis = toScreen(220, zl.Z)
		zl.Label.Visible = vis
		if vis then
			zl.Label.Position = UDim2.fromScale(math.clamp(ux, 0.04, 0.80), uy)
		end
	end

	-- Route centerline + Fork split
	local rIdx = 0
	local steps = 44
	local stepZ = RouteCourse.RouteLength / steps
	local shipX = if root then root.Position.X else 0
	for i = 0, steps do
		if rIdx >= #routeDots then break end
		local sampleZ = -i * stepZ
		local cX = RouteCourse.GetBounds(sampleZ, shipX)
		local ux, uy, vis = toScreen(cX, sampleZ)
		if vis then
			rIdx += 1
			local d = routeDots[rIdx]
			d.BackgroundColor3 = UITheme.Layout.Minimap.RouteDotColor
			d.Size = UDim2.fromOffset(5, 5)
			d.Position = UDim2.fromScale(ux, uy)
			d.Visible = true
		end
	end
	local altBiasX = if shipX >= 0 then -120 else 120
	for i = 1, 12 do
		if rIdx >= #routeDots then break end
		local sampleZ = RouteCourse.Zones.ForkBuoyStartZ - (i - 1) * 140
		if RouteCourse.IsInFork(sampleZ) then
			local altX = RouteCourse.GetBounds(sampleZ, altBiasX)
			local ux, uy, vis = toScreen(altX, sampleZ)
			if vis then
				rIdx += 1
				local d = routeDots[rIdx]
				d.BackgroundColor3 = UITheme.Layout.Minimap.AltForkDotColor
				d.Size = UDim2.fromOffset(5, 5)
				d.Position = UDim2.fromScale(ux, uy)
				d.Visible = true
			end
		end
	end
	for i = rIdx + 1, #routeDots do
		routeDots[i].Visible = false
	end

	-- Dynamic Objects (Mines, Monsters, Salvage, Barrels)
	if not cachedOcRef or not cachedOcRef.Parent then
		cachedOcRef = Workspace:FindFirstChild("OceanReference")
		cachedMines = nil
		cachedSalvage = nil
		cachedBarrels = nil
	end
	if cachedOcRef then
		if not cachedMines or not cachedMines.Parent then cachedMines = cachedOcRef:FindFirstChild("SeaMines") end
		if not cachedSalvage or not cachedSalvage.Parent then cachedSalvage = cachedOcRef:FindFirstChild("SalvageCrates") end
		if not cachedBarrels or not cachedBarrels.Parent then cachedBarrels = cachedOcRef:FindFirstChild("SupplyBarrels") end
	end
	if not cachedMonsters or not cachedMonsters.Parent then
		cachedMonsters = Workspace:FindFirstChild("VS06_ActiveMonsters")
	end

	local hIdx = 0
	for _, m in ipairs(RouteCourse.SeaMines) do
		if hIdx >= #hazardDots then break end
		if isVisualActive(cachedMines, m.Id) then
			local ux, uy, vis = toScreen(m.X, m.Z)
			if vis then
				hIdx += 1
				local d = hazardDots[hIdx]
				d.BackgroundColor3 = Color3.fromRGB(255, 42, 62)
				d.Size = UDim2.fromOffset(9, 9)
				d.Position = UDim2.fromScale(ux, uy)
				d.Visible = true
			end
		end
	end
	if cachedMonsters then
		for _, mon in ipairs(cachedMonsters:GetChildren()) do
			if hIdx >= #hazardDots then break end
			local p = if mon:IsA("BasePart") then mon elseif mon:IsA("Model") then (mon.PrimaryPart or mon:FindFirstChildWhichIsA("BasePart")) else nil
			if p then
				local ux, uy, vis = toScreen(p.Position.X, p.Position.Z)
				if vis then
					hIdx += 1
					local d = hazardDots[hIdx]
					d.BackgroundColor3 = Color3.fromRGB(196, 86, 255)
					d.Size = UDim2.fromOffset(12, 12)
					d.Position = UDim2.fromScale(ux, uy)
					d.Visible = true
				end
			end
		end
	end
	for i = hIdx + 1, #hazardDots do
		hazardDots[i].Visible = false
	end

	local lIdx = 0
	for _, c in ipairs(RouteCourse.SalvageCrates) do
		if lIdx >= #lootDots then break end
		if isVisualActive(cachedSalvage, c.Id) then
			local ux, uy, vis = toScreen(c.X, c.Z)
			if vis then
				lIdx += 1
				local d = lootDots[lIdx]
				d.BackgroundColor3 = UITheme.Layout.Minimap.LootDotColor
				d.Position = UDim2.fromScale(ux, uy)
				d.Visible = true
			end
		end
	end
	for _, b in ipairs(RouteCourse.SupplyBarrels) do
		if lIdx >= #lootDots then break end
		if isVisualActive(cachedBarrels, b.Id) then
			local ux, uy, vis = toScreen(b.X, b.Z)
			if vis then
				lIdx += 1
				local d = lootDots[lIdx]
				d.BackgroundColor3 = Color3.fromRGB(78, 236, 148)
				d.Position = UDim2.fromScale(ux, uy)
				d.Visible = true
			end
		end
	end
	for i = lIdx + 1, #lootDots do
		lootDots[i].Visible = false
	end
end)
