--!strict
-- VS02HelmClient (VS-08 Feel Nahkoda): Split Ergonomic Ship Cockpit binding to physical
-- StarterGui.VS02_HelmHUD, Continuous Draggable Engine Telegraph Lever + Boiler Heat Gauge,
-- 3-View Ship-Local Captain Cam (TacticalChase / BowCam / BridgeCockpit + Free-Look Peek),
-- 60 Hz 3D Wheel & Telegraph animation, Captain Ship-Status Diagnostic Pill, Reef Sonar Ping & Horn.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CameraFOVController = require(Shared:WaitForChild("CameraFOVController"))
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local FlareSpotter = require(Shared:WaitForChild("FlareSpotter"))
local ShipFrame = require(Shared:WaitForChild("Fishing"):WaitForChild("ShipFrame"))
local Localization = require(Shared:WaitForChild("Localization"))
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local helmInput = remotes:WaitForChild("VS02_HelmInput") :: RemoteEvent
local leaveRemote = remotes:WaitForChild("VS08_LeaveHelm") :: RemoteEvent
local hornRemote = remotes:WaitForChild("VS08_ShipHorn") :: RemoteEvent
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
local bowCannonRemote = remotes:WaitForChild("VS08_FireBowCannon") :: RemoteEvent
local bridgeFlareRemote = remotes:WaitForChild("VS08_FireBridgeFlare") :: RemoteEvent
local fishingFxRemote = remotes:FindFirstChild("STS_FishingFX") :: RemoteEvent?

-- Bind directly to rebuilt physical StarterGui.VS02_HelmHUD
local screenGuiInst = playerGui:WaitForChild("VS02_HelmHUD", 15)
if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
	warn("[VS02HelmClient] Missing VS02_HelmHUD; aborting UI bind.")
	return
end
local screenGui = screenGuiInst
screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
local helmRoot = screenGui:WaitForChild("HUD_Helm") :: Frame
local headPill = helmRoot:WaitForChild("HeadingPill") :: Frame
local headLbl = headPill:WaitForChild("HeadingText") :: TextLabel
local diagPill = helmRoot:WaitForChild("CaptainDiagBanner") :: Frame
local diagLbl = diagPill:WaitForChild("DiagText") :: TextLabel

local steerDeck = helmRoot:WaitForChild("SteerDeck") :: Frame
local rudderStatus = steerDeck:FindFirstChild("RudderStatus", true) :: TextLabel?
local wheelBtn = steerDeck:FindFirstChild("WheelButton", true) :: ImageButton?
local wheelGraphic = steerDeck:FindFirstChild("WheelGraphic", true) :: ImageLabel?

local strip = helmRoot:WaitForChild("CaptainStrip") :: Frame
local viewBtn = strip:WaitForChild("Btn_View") :: TextButton
local hornBtn = strip:WaitForChild("Btn_Horn") :: TextButton
local exitBtn = strip:WaitForChild("Btn_Close") :: TextButton

-- Clean non-overlapping center-bottom stack: CaptainStrip (-10), HeadingPill (-62), TrawlNetBar (-92), TacticalHelmBar (-116), CaptainDiagBanner (-154)
strip.Position = UDim2.new(0.5, 0, 1, -10)
headPill.Position = UDim2.new(0.5, 0, 1, -62)
diagPill.Position = UDim2.new(0.5, 0, 1, -154)

local tacticalBar = Instance.new("Frame")
tacticalBar.Name = "TacticalHelmBar"
tacticalBar.AnchorPoint = Vector2.new(0.5, 1)
tacticalBar.Position = UDim2.new(0.5, 0, 1, -116)
tacticalBar.Size = UDim2.fromOffset(224, 32)
tacticalBar.BackgroundTransparency = 1
tacticalBar.Parent = helmRoot

local function makeTacticalBtn(name: string, xScale: number, xOff: number, text: string, bg: Color3): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(xScale, 0.5)
	b.Position = UDim2.new(xScale, xOff, 0.5, 0)
	b.Size = UDim2.fromOffset(108, 30)
	b.BackgroundColor3 = bg
	b.Text = ""
	b.Parent = tacticalBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", b)
	st.Color = UITheme.Colors.OutlineBlack
	st.Thickness = 2
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = UITheme.Fonts.Display
	lbl.TextSize = 12
	lbl.TextColor3 = UITheme.Colors.White
	lbl.Text = text
	lbl.Parent = b
	return b, lbl
end

local bowCannonBtn, bowCannonLbl = makeTacticalBtn("Btn_BowCannon", 0, 0, "CANNON [SPC]", UITheme.Colors.GlossRedBot)
local bridgeFlareBtn, bridgeFlareLbl = makeTacticalBtn("Btn_BridgeFlare", 1, 0, "FLARE [Q]", UITheme.Colors.GlossOrangeBot)

local function fireBowCannon()
	if localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then return end
	bowCannonRemote:FireServer()
end

local function fireBridgeFlare()
	if localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then return end
	bridgeFlareRemote:FireServer()
end

bowCannonBtn.Activated:Connect(fireBowCannon)
bridgeFlareBtn.Activated:Connect(fireBridgeFlare)

-- Captain's Stern Trawl Net Progress Bar (224x20px cleanly above HeadingPill, 667x375 safe)
local trawlBarFrame = Instance.new("Frame")
trawlBarFrame.Name = "TrawlNetBar"
trawlBarFrame.AnchorPoint = Vector2.new(0.5, 1)
trawlBarFrame.Position = UDim2.new(0.5, 0, 1, -92)
trawlBarFrame.Size = UDim2.fromOffset(224, 20)
trawlBarFrame.BackgroundColor3 = UITheme.Colors.PanelBody
trawlBarFrame.BackgroundTransparency = 0.1
trawlBarFrame.Parent = helmRoot
Instance.new("UICorner", trawlBarFrame).CornerRadius = UDim.new(0, 8)
local trawlStroke = Instance.new("UIStroke", trawlBarFrame)
trawlStroke.Color = UITheme.Colors.OutlineBlack
trawlStroke.Thickness = 2

local trawlFill = Instance.new("Frame")
trawlFill.Name = "Fill"
trawlFill.Size = UDim2.fromScale(0, 1)
trawlFill.BackgroundColor3 = UITheme.Colors.GlossGreenBot
trawlFill.BorderSizePixel = 0
trawlFill.Parent = trawlBarFrame
Instance.new("UICorner", trawlFill).CornerRadius = UDim.new(0, 8)

local trawlLbl = Instance.new("TextLabel")
trawlLbl.Name = "Label"
trawlLbl.BackgroundTransparency = 1
trawlLbl.Size = UDim2.fromScale(1, 1)
trawlLbl.Font = UITheme.Fonts.Body
trawlLbl.TextSize = 11
trawlLbl.TextColor3 = UITheme.Colors.White
trawlLbl.Text = "TRAWL NET 0%"
trawlLbl.ZIndex = 2
trawlLbl.Parent = trawlBarFrame

local function isHelmsman(): boolean
	return localPlayer:GetAttribute("VS02_IsHelmsman") == true
end

local trawlFlashUntil = 0
local trawlFlashText = ""
local trawlFlashColor = UITheme.Colors.GoldTrim
local fxConnTarget = fishingFxRemote or remotes:FindFirstChild("STS_FishingFX")
if fxConnTarget and fxConnTarget:IsA("RemoteEvent") then
	fxConnTarget.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or payload.Action ~= "TrawlCatch" then
			return
		end
		local rarity = tostring(payload.Rarity or "Common")
		local meta = (FishCatalog.RarityMeta :: any)[rarity]
		trawlFlashColor = if meta then meta.Color else UITheme.Colors.GoldTrim
		trawlFlashText = string.format("CAUGHT: %s (%.1fkg)!", tostring(payload.DisplayName or "Fish"), tonumber(payload.WeightKg) or 0)
		trawlFlashUntil = os.clock() + 2.8
		if isHelmsman() then
			Sfx.play("ui_click", nil, 0.06)
		end
	end)
end

local telDeck = helmRoot:WaitForChild("TelegraphDeck") :: Frame
local telFace = telDeck:WaitForChild("DeckFace") :: Frame
local throttleBadge = telFace:WaitForChild("ThrottleBadge") :: TextLabel
local heatFill = telFace:WaitForChild("BoilerHeatTrack"):WaitForChild("HeatFill") :: Frame
local sliderTrack = telFace:FindFirstChild("ThrottleSlider", true) :: TextButton
local throttleKnob = sliderTrack:WaitForChild("ThrottleKnob") :: Frame
local leverArm = sliderTrack:FindFirstChild("LeverArm") :: Frame?
local knobGrad = throttleKnob:FindFirstChild("KnobGrad", true) :: UIGradient?
local routeHudGuiInst = playerGui:WaitForChild("VS02_RouteHUD", 15)
local routeHudGui = if routeHudGuiInst and routeHudGuiInst:IsA("ScreenGui") then routeHudGuiInst else nil
local voyageCompassInst = if routeHudGui then routeHudGui:FindFirstChild("HUD_VoyageCompass") else nil
local voyageCompass: Frame? = if voyageCompassInst and voyageCompassInst:IsA("Frame") then voyageCompassInst else nil
local radarFrame = if voyageCompass then voyageCompass:FindFirstChild("NauticalRadar") :: Frame? else nil
local radarScope: Frame? = if radarFrame then radarFrame:FindFirstChild("ScopeClip") :: Frame? else nil
local minimapVp: ViewportFrame? = if radarScope then radarScope:FindFirstChild("MinimapViewport") :: ViewportFrame? else nil
local minimapWorld: WorldModel? = if minimapVp then minimapVp:FindFirstChild("WorldModel") :: WorldModel? else nil
local minimapCam: Camera? = nil
local minimapBuilt = false
local radarShipDot: Frame? = if radarScope then radarScope:FindFirstChild("ShipDot") :: Frame? else nil
local radarRouteDots: { Frame } = {}
local radarHazardDots: { Frame } = {}
local radarLootDots: { Frame } = {}
local radarNorthLbl: TextLabel? = nil
local radarHarborLbl: TextLabel? = nil
if radarScope then
	local function makeDot(name: string, sizePx: number, col: Color3, zIdx: number, corner: UDim?): Frame
		local d = Instance.new("Frame")
		d.Name = name
		d.Size = UDim2.fromOffset(sizePx, sizePx)
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.BackgroundColor3 = col
		d.BorderSizePixel = 0
		d.ZIndex = zIdx
		d.Visible = false
		Instance.new("UICorner", d).CornerRadius = corner or UDim.new(1, 0)
		d.Parent = radarScope
		return d
	end
	-- Clear upward Bow Arrow chevron on ShipDot so ship heading is unmistakable!
	if radarShipDot then
		local arrow = radarShipDot:FindFirstChild("BowArrow") :: TextLabel?
		if not arrow then
			local a = Instance.new("TextLabel")
			a.Name = "BowArrow"
			a.Size = UDim2.fromOffset(18, 18)
			a.AnchorPoint = Vector2.new(0.5, 0.5)
			a.Position = UDim2.fromScale(0.5, 0.45)
			a.BackgroundTransparency = 1
			a.Font = UITheme.Fonts.Display
			a.Text = "▲"
			a.TextSize = 15
			a.TextColor3 = Color3.fromRGB(255, 250, 210)
			a.TextStrokeTransparency = 0.1
			a.ZIndex = 7
			a.Parent = radarShipDot
		end
	end
	-- Rotating North ("N") and Harbor ("⚓") compass rim markers
	local nLbl = Instance.new("TextLabel")
	nLbl.Name = "NorthMarker"
	nLbl.Size = UDim2.fromOffset(16, 16)
	nLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	nLbl.BackgroundTransparency = 1
	nLbl.Font = UITheme.Fonts.Display
	nLbl.Text = "N"
	nLbl.TextSize = 11
	nLbl.TextColor3 = Color3.fromRGB(255, 110, 110)
	nLbl.TextStrokeTransparency = 0.2
	nLbl.ZIndex = 6
	nLbl.Parent = radarScope
	radarNorthLbl = nLbl

	local hLbl = Instance.new("TextLabel")
	hLbl.Name = "HarborMarker"
	hLbl.Size = UDim2.fromOffset(18, 18)
	hLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	hLbl.BackgroundTransparency = 1
	hLbl.Font = UITheme.Fonts.Display
	hLbl.Text = "⚓"
	hLbl.TextSize = 13
	hLbl.TextColor3 = Color3.fromRGB(92, 248, 162)
	hLbl.TextStrokeTransparency = 0.1
	hLbl.ZIndex = 6
	hLbl.Parent = radarScope
	radarHarborLbl = hLbl

	for i = 1, 16 do
		radarRouteDots[i] = makeDot("RouteDot_" .. i, 5, Color3.fromRGB(92, 242, 178), 3)
	end
	for i = 1, 24 do
		local d = makeDot("HazardDot_" .. i, 8, Color3.fromRGB(255, 52, 68), 4)
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(18, 18, 18)
		st.Thickness = 1.5
		st.Parent = d
		radarHazardDots[i] = d
	end
	for i = 1, 10 do
		local d = makeDot("LootDot_" .. i, 7, Color3.fromRGB(255, 224, 72), 4, UDim.new(0, 2))
		d.Rotation = 45
		radarLootDots[i] = d
	end
end

if minimapVp and minimapWorld then
	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.Parent = minimapVp
	minimapVp.CurrentCamera = cam
	minimapCam = cam

	task.spawn(function()
		if minimapBuilt then return end
		minimapBuilt = true
		-- Wait briefly for Server-replicated MaritimeWorld obstacles (unaffected by StreamingEnabled!)
		local deadline = os.clock() + 4.0
		while not ReplicatedStorage:GetAttribute("VS08_WorldObstaclesJson") and os.clock() < deadline do
			task.wait(0.1)
		end
		-- Use ViewportFrame background for uniform ocean color from UITheme.Layout.Minimap
		minimapVp.BackgroundColor3 = UITheme.Layout.Minimap.OceanColor
		minimapVp.BackgroundTransparency = 0

		local hasMW = RouteCourse.HasMaritimeWorld()
		local worldCircles, worldBoxes = RouteCourse.GetWorldObstacles(true)
		for _, r in ipairs(RouteCourse.Reefs) do
			if hasMW and r.Kind == "Island" then
				continue
			end
			local p = Instance.new("Part")
			p.Anchored = true
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(18, r.Radius * 2, r.Radius * 2)
			p.CFrame = CFrame.new(r.X, 6, r.Z) * CFrame.Angles(0, 0, math.rad(90))
			p.Color = if r.Kind == "Island" then Color3.fromRGB(84, 174, 88) else Color3.fromRGB(168, 122, 84)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = minimapWorld
		end
		for _, obs in ipairs(worldCircles) do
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
			p.Parent = minimapWorld
		end
		for _, box in ipairs(worldBoxes) do
			local p = Instance.new("Part")
			p.Anchored = true
			p.Size = Vector3.new(box.MaxX - box.MinX, 16, box.MaxZ - box.MinZ)
			p.Position = Vector3.new((box.MinX + box.MaxX) * 0.5, 6, (box.MinZ + box.MaxZ) * 0.5)
			p.Color = if string.find(box.Id, "Wharf") then Color3.fromRGB(172, 118, 64) else Color3.fromRGB(124, 134, 148)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = minimapWorld
		end

		local count = 0
		for _, folderName in ipairs({ "OceanReference" }) do
			local folder = Workspace:FindFirstChild(folderName)
			if folder then
				for _, desc in ipairs(folder:GetDescendants()) do
					if desc:IsA("BasePart") and desc.Transparency < 0.92 and desc.Name ~= "WaterPlane" and desc.Name ~= "OceanPlane" then
						local ok, clone = pcall(function()
							return desc:Clone()
						end)
						if ok and clone and clone:IsA("BasePart") then
							clone:ClearAllChildren()
							clone.Anchored = true
							clone.CanCollide = false
							clone.CanQuery = false
							clone.CanTouch = false
							clone.CastShadow = false
							clone.Parent = minimapWorld
							count += 1
							if count % 45 == 0 then
								task.wait()
							end
						end
					end
				end
			end
		end
	end)
end

local toolGui = playerGui:FindFirstChild("VS05_ToolHUD") :: ScreenGui?

-- State
local throttleFrac = 0.75 -- -1.0 (REV) .. 0 (STOP) .. 1.0 (CRUISE) .. 1.3 (OVERDRIVE)
local keySteer = 0
local buttonSteer = 0
local keyThrottleDir = 0 -- +1 W, -1 S
local draggingSlider = false
local sendClock = 0
local lastZoneName = "CRUISE"
local lastSonarPingAt = 0

type CamViewMode = "TacticalChase" | "BowCam" | "BridgeCockpit"
local CAM_ORDER: { CamViewMode } = { "TacticalChase", "BowCam", "BridgeCockpit" }
local function getCamLabel(mode: CamViewMode): string
	if mode == "TacticalChase" then
		return Localization.T("HELM_CAM_CHASE")
	elseif mode == "BowCam" then
		return Localization.T("HELM_CAM_BOW")
	end
	return Localization.T("HELM_CAM_BRIDGE")
end

local function refreshHelmStaticLabels()
	local hornLbl = hornBtn:FindFirstChild("Label", true)
	if hornLbl and hornLbl:IsA("TextLabel") then hornLbl.Text = Localization.T("HELM_HORN") end
	local exitLbl = exitBtn:FindFirstChild("Label", true)
	if exitLbl and exitLbl:IsA("TextLabel") then exitLbl.Text = Localization.T("HELM_ANCHOR") end
	local viewLbl = viewBtn:FindFirstChild("Label", true)
	if viewLbl and viewLbl:IsA("TextLabel") then viewLbl.Text = getCamLabel(CAM_ORDER[1]) end
	local wheelHint = steerDeck:FindFirstChild("HintLabel", true)
	if wheelHint and wheelHint:IsA("TextLabel") then wheelHint.Text = Localization.T("HELM_HINT_WHEEL") end
	local telHint = telFace:FindFirstChild("HintLabel", true)
	if telHint and telHint:IsA("TextLabel") then telHint.Text = Localization.T("HELM_HINT_LEVER") end
	local heatLbl = telFace:FindFirstChild("HeatLabel", true)
	if heatLbl and heatLbl:IsA("TextLabel") then heatLbl.Text = Localization.T("HELM_HEAT") end
	for tagName, locKey in pairs({
		Tag_OD = "HELM_TAG_OD",
		Tag_CRUISE = "HELM_TAG_CRUISE",
		Tag_STOP = "HELM_TAG_STOP",
		Tag_REV = "HELM_TAG_REV",
	}) do
		local tLbl = telFace:FindFirstChild(tagName, true)
		if tLbl and tLbl:IsA("TextLabel") then
			tLbl.Text = Localization.T(locKey)
		end
	end
end
refreshHelmStaticLabels()
Localization.OnChanged(refreshHelmStaticLabels)

local camViewIdx = 1
local camViewMode: CamViewMode = CAM_ORDER[camViewIdx]
local wasHelmsman = false
local curLocalPos = Vector3.new(0, 62, 40)
local curLocalLook = Vector3.new(0, 14, -95)
local camLocalInit = false
local camSteer = 0
local avatarGhosted = false

-- Free-Look Peek state (Right-Click / Touch drag to glance port/starboard, auto-recenter after 1.5s)
local peeking = false
local peekYaw = 0
local peekPitch = 0
local lastPeekAt = 0
local lastPeekPos: Vector2? = nil

local latestSnap: any = nil
local animsFolder = ReplicatedStorage:WaitForChild("Animations", 10)
local helmTrack: AnimationTrack? = nil

local function resetHelmMotors(char: Model?)
	if not char then return end
	for _, motorName in ipairs({ "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "Waist" }) do
		local m = char:FindFirstChild(motorName, true)
		if m and m:IsA("Motor6D") then
			m.Transform = CFrame.identity
		end
	end
end

local function applyDynamicHelmPose(char: Model?, steerVal: number)
	if not char then return end
	local ls = char:FindFirstChild("LeftShoulder", true)
	local rs = char:FindFirstChild("RightShoulder", true)
	local le = char:FindFirstChild("LeftElbow", true)
	local re = char:FindFirstChild("RightElbow", true)
	local waist = char:FindFirstChild("Waist", true)
	local turn = math.clamp(steerVal, -1, 1)
	if ls and ls:IsA("Motor6D") then
		ls.Transform = CFrame.Angles(math.rad(56 - turn * 18), math.rad(-10), math.rad(14 + turn * 10))
	end
	if rs and rs:IsA("Motor6D") then
		rs.Transform = CFrame.Angles(math.rad(56 + turn * 18), math.rad(10), math.rad(-14 + turn * 10))
	end
	if le and le:IsA("Motor6D") then
		le.Transform = CFrame.Angles(math.rad(34 - turn * 10), 0, 0)
	end
	if re and re:IsA("Motor6D") then
		re.Transform = CFrame.Angles(math.rad(34 + turn * 10), 0, 0)
	end
	if waist and waist:IsA("Motor6D") then
		waist.Transform = CFrame.Angles(math.rad(6), math.rad(-turn * 8), math.rad(-turn * 4))
	end
end

-- Cache base C0 for 60 Hz 3D Bridge Wheel & Telegraph animation
local baseWheelC0: CFrame? = nil
local baseLeverC0: CFrame? = nil
local visualWheelAngle = 0
local uiWheelRot = 0
local visualLeverAngle = 0

local function bindStudPress(btn: TextButton)
	local face = btn:FindFirstChild("Face")
	if not (face and face:IsA("Frame")) then return end
	btn.MouseButton1Down:Connect(function()
		Sfx.play("ui_click", nil, 0.08)
		TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, 5) }):Play()
	end)
	local function rel()
		TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	btn.MouseButton1Up:Connect(rel)
	btn.MouseLeave:Connect(rel)
end

for _, b in ipairs({ viewBtn, hornBtn, exitBtn }) do
	bindStudPress(b)
end

local function getThrottleZone(f: number): (string, Color3)
	if f > 1.02 then
		return Localization.T("THR_OVERDRIVE"), Color3.fromRGB(255, 86, 62)
	elseif f > 0.65 then
		return Localization.T("THR_CRUISE"), Color3.fromRGB(82, 234, 128)
	elseif f > 0.06 then
		return Localization.T("THR_SLOW"), Color3.fromRGB(82, 192, 255)
	elseif f >= -0.06 then
		return Localization.T("THR_STOP"), Color3.fromRGB(195, 202, 218)
	else
		return Localization.T("THR_REV"), Color3.fromRGB(246, 92, 82)
	end
end

local function sendHelmInput()
	if not isHelmsman() then return end
	sendClock = 0
	local steer = math.clamp(keySteer + buttonSteer, -1, 1)
	helmInput:FireServer(steer, throttleFrac)
end

local function setThrottleFrac(newVal: number, snapNeutral: boolean?)
	throttleFrac = math.clamp(newVal, -1.0, 1.3)
	-- Soft snap near STOP (0) ONLY when dragging slider (never on keyboard W/S ramp at 60+ FPS!)
	if snapNeutral and math.abs(throttleFrac) < 0.035 then
		throttleFrac = 0
	end
	local zName = getThrottleZone(throttleFrac)
	if zName ~= lastZoneName then
		lastZoneName = zName
		Sfx.play("ui_click", nil, 0.04) -- Crisp metallic telegraph detent click!
	end
end

local function updateSliderFromY(absY: number)
	local topY = sliderTrack.AbsolutePosition.Y
	local h = math.max(1, sliderTrack.AbsoluteSize.Y)
	local yFrac = math.clamp((absY - topY) / h, 0, 1)
	-- yFrac = 0 (top) -> +1.3 OVERDRIVE; yFrac = 1 (bottom) -> -1.0 REV
	setThrottleFrac(1.3 - yFrac * 2.3, true)
	sendHelmInput()
end

-- Draggable Engine Telegraph Lever (Mouse & Touch)
sliderTrack.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingSlider = true
		updateSliderFromY(input.Position.Y)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		updateSliderFromY(input.Position.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		draggingSlider = false
	end
end)

-- Rotatable Ship's Wheel UI (drag circularly around wheel center, or hold A/D)
local draggingWheel = false
local wheelDragAccum = 0
local lastWheelAng = 0

local function getWheelPointerAngle(pos: Vector3): number
	if not wheelBtn then return 0 end
	local center = wheelBtn.AbsolutePosition + wheelBtn.AbsoluteSize * 0.5
	return math.atan2(pos.Y - center.Y, pos.X - center.X)
end

if wheelBtn then
	wheelBtn.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			draggingWheel = true
			lastWheelAng = getWheelPointerAngle(i.Position)
			wheelDragAccum = buttonSteer
		end
	end)
end

UserInputService.InputChanged:Connect(function(i: InputObject)
	if not draggingWheel or not wheelBtn then return end
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		local ang = getWheelPointerAngle(i.Position)
		local delta = ang - lastWheelAng
		if delta > math.pi then delta -= 2 * math.pi elseif delta < -math.pi then delta += 2 * math.pi end
		lastWheelAng = ang
		wheelDragAccum = math.clamp(wheelDragAccum + delta / math.rad(270), -1, 1)
		buttonSteer = wheelDragAccum
		sendHelmInput()
	end
end)

UserInputService.InputEnded:Connect(function(i: InputObject)
	if draggingWheel and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
		draggingWheel = false
		wheelDragAccum = 0
		buttonSteer = 0
		sendHelmInput()
	end
end)

local function setAvatarGhosted(ghosted: boolean)
	if avatarGhosted == ghosted then return end
	avatarGhosted = ghosted
	local char = localPlayer.Character
	if not char then return end
	local mod = if ghosted then 1 else 0
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") or desc:IsA("Decal") then
			(desc :: any).LocalTransparencyModifier = mod
		end
	end
end

local function updateViewButtonLabel()
	local lbl = viewBtn:FindFirstChild("Label", true)
	if lbl and lbl:IsA("TextLabel") then
		lbl.Text = getCamLabel(camViewMode)
	end
end

local function cycleCamView()
	camViewIdx = (camViewIdx % #CAM_ORDER) + 1
	camViewMode = CAM_ORDER[camViewIdx]
	peekYaw = 0
	peekPitch = 0
	updateViewButtonLabel()
	setAvatarGhosted(isHelmsman() and camViewMode == "BridgeCockpit")
end

local function isCutsceneActive(): boolean
	if localPlayer:GetAttribute("VS07_CutsceneActive") == true then return true end
	if workspace:GetAttribute("VS07_PONRActive") == true then return true end
	if latestSnap and (latestSnap.Phase == "ARRIVED" or latestSnap.Phase == "Arrived") then return true end
	return false
end

local function restoreDefaultCamera()
	setAvatarGhosted(false)
	peeking = false
	peekYaw = 0
	peekPitch = 0
	lastPeekPos = nil
	camLocalInit = false
	local cam = Workspace.CurrentCamera
	if cam and not isCutsceneActive() then
		cam.CameraType = Enum.CameraType.Custom
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			cam.CameraSubject = hum
		end
		CameraFOVController.ClearLayer("Helm")
	end
end

localPlayer.CharacterAdded:Connect(function()
	avatarGhosted = false
	if not isHelmsman() then
		restoreDefaultCamera()
	end
end)

-- Captain Action Strip (Anchor + Exit unified: leaving helm automatically drops anchor!)
viewBtn.Activated:Connect(function()
	if not isHelmsman() then return end
	cycleCamView()
end)
hornBtn.Activated:Connect(function() if isHelmsman() then hornRemote:FireServer() end end)
exitBtn.Activated:Connect(function() if isHelmsman() then leaveRemote:FireServer() end end)

-- ContextActionService + InputBegan + Live Poll Helm Key Bindings (guaranteed [F]/[X]/[C]/[H] on PC!)
local helmKeysBound = false
local lastAnchorKeyAt = 0
local lastCamKeyAt = 0
local lastHornKeyAt = 0
local prevFDown = false

local function triggerAnchorKey()
	local now = os.clock()
	if (now - lastAnchorKeyAt) < 0.35 then return end
	lastAnchorKeyAt = now
	leaveRemote:FireServer()
end

local function triggerCamKey()
	local now = os.clock()
	if (now - lastCamKeyAt) < 0.25 then return end
	lastCamKeyAt = now
	Sfx.play("ui_click", nil, 0.08)
	cycleCamView()
end

local function triggerHornKey()
	local now = os.clock()
	if (now - lastHornKeyAt) < 0.25 then return end
	lastHornKeyAt = now
	hornRemote:FireServer()
end

local function bindHelmActions(bind: boolean)
	if bind and not helmKeysBound then
		helmKeysBound = true
		ContextActionService:BindActionAtPriority(
			"VS02_HelmKeys",
			function(_name: string, state: Enum.UserInputState, input: InputObject)
				if not isHelmsman() or UserInputService:GetFocusedTextBox() ~= nil then
					return Enum.ContextActionResult.Pass
				end
				if state == Enum.UserInputState.Begin then
					if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.X then
						triggerAnchorKey()
						return Enum.ContextActionResult.Sink
					elseif input.KeyCode == Enum.KeyCode.C then
						triggerCamKey()
						return Enum.ContextActionResult.Sink
					elseif input.KeyCode == Enum.KeyCode.H then
						triggerHornKey()
						return Enum.ContextActionResult.Sink
					elseif input.KeyCode == Enum.KeyCode.Space then
						fireBowCannon()
						return Enum.ContextActionResult.Sink
					elseif input.KeyCode == Enum.KeyCode.Q then
						fireBridgeFlare()
						return Enum.ContextActionResult.Sink
					end
				end
				-- Sink WASD/Arrow keys so PlayerModule doesn't fight Helm polling
				return Enum.ContextActionResult.Sink
			end,
			false,
			Enum.ContextActionPriority.High.Value + 500,
			Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
			Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
			Enum.KeyCode.F, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.H, Enum.KeyCode.Space, Enum.KeyCode.Q
		)
	elseif not bind and helmKeysBound then
		helmKeysBound = false
		ContextActionService:UnbindAction("VS02_HelmKeys")
	end
end

-- Free-Look Peek + Keyboard Fallback Controls (RMB/Touch peek + [F]/[X]/[C]/[H] fallback)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not isHelmsman() or UserInputService:GetFocusedTextBox() ~= nil then return end
	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.X then
		triggerAnchorKey()
		return
	elseif input.KeyCode == Enum.KeyCode.C then
		triggerCamKey()
		return
	elseif input.KeyCode == Enum.KeyCode.H then
		triggerHornKey()
		return
	elseif input.KeyCode == Enum.KeyCode.Space then
		if not processed then
			fireBowCannon()
		end
		return
	elseif input.KeyCode == Enum.KeyCode.Q then
		if not processed then
			fireBridgeFlare()
		end
		return
	end
	if processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 or (input.UserInputType == Enum.UserInputType.Touch and not draggingSlider and not draggingWheel) then
		peeking = true
		lastPeekPos = Vector2.new(input.Position.X, input.Position.Y)
		lastPeekAt = os.clock()
	end
end)
UserInputService.InputChanged:Connect(function(input: InputObject)
	if not peeking or not isHelmsman() or draggingSlider then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if lastPeekPos then
			local delta = pos - lastPeekPos
			peekYaw = math.clamp(peekYaw - delta.X * 0.0045, -math.rad(55), math.rad(55))
			peekPitch = math.clamp(peekPitch - delta.Y * 0.0035, -math.rad(18), math.rad(22))
			lastPeekAt = os.clock()
		end
		lastPeekPos = pos
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
		peeking = false
		lastPeekPos = nil
	end
end)

local function spawnBowCannonVfx(origin: Vector3, targetPos: Vector3, hitKind: string)
	local dist = (targetPos - origin).Magnitude
	if dist < 1 then return end
	local travelTime = math.clamp(dist / 360, 0.12, 0.55)

	local ball = Instance.new("Part")
	ball.Name = "VS08_BowCannonball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(2.2, 2.2, 2.2)
	ball.Color = Color3.fromRGB(255, 165, 58)
	ball.Material = Enum.Material.Neon
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CastShadow = false
	ball.Position = origin
	ball.Parent = Workspace

	local tracer = Instance.new("Part")
	tracer.Name = "VS08_BowTracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 118, 38)
	tracer.Size = Vector3.new(0.45, 0.45, dist)
	tracer.CFrame = CFrame.lookAt(origin:Lerp(targetPos, 0.5), targetPos)
	tracer.Parent = Workspace

	TweenService:Create(tracer, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.08, 0.08, dist),
	}):Play()
	TweenService:Create(ball, TweenInfo.new(travelTime, Enum.EasingStyle.Linear), {
		Position = targetPos,
	}):Play()

	local snd = Sfx.play("pistol_fire", nil, 0.04)
	if snd then
		snd.PlaybackSpeed = 0.55
		snd.Volume = 0.85
	end

	local muzzle = Instance.new("Part")
	muzzle.Name = "VS08_BowMuzzle"
	muzzle.Size = Vector3.one * 0.5
	muzzle.Transparency = 1
	muzzle.Anchored = true
	muzzle.CanCollide = false
	muzzle.CanQuery = false
	muzzle.Position = origin
	muzzle.Parent = Workspace
	local muzzlePe = Instance.new("ParticleEmitter")
	muzzlePe.Rate = 0
	muzzlePe.Speed = NumberRange.new(14, 28)
	muzzlePe.SpreadAngle = Vector2.new(45, 45)
	muzzlePe.Lifetime = NumberRange.new(0.35, 0.7)
	muzzlePe.Color = ColorSequence.new(Color3.fromRGB(255, 185, 72), Color3.fromRGB(175, 175, 175))
	muzzlePe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) })
	muzzlePe.Parent = muzzle
	muzzlePe:Emit(14)
	task.delay(0.8, function() if muzzle.Parent then muzzle:Destroy() end end)

	task.delay(travelTime, function()
		if ball.Parent then ball:Destroy() end
		if hitKind ~= "Miss" then
			local burst = Instance.new("Part")
			burst.Name = "VS08_BowImpact"
			burst.Shape = Enum.PartType.Ball
			burst.Size = Vector3.new(6, 6, 6)
			burst.Material = Enum.Material.Neon
			burst.Color = Color3.fromRGB(255, 142, 42)
			burst.Anchored = true
			burst.CanCollide = false
			burst.CanQuery = false
			burst.Position = targetPos
			burst.Parent = Workspace
			local hitPe = Instance.new("ParticleEmitter")
			hitPe.Rate = 0
			hitPe.Speed = NumberRange.new(16, 34)
			hitPe.SpreadAngle = Vector2.new(80, 80)
			hitPe.Lifetime = NumberRange.new(0.45, 0.85)
			hitPe.Color = ColorSequence.new(Color3.fromRGB(255, 170, 56), Color3.fromRGB(90, 80, 75))
			hitPe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0) })
			hitPe.Parent = burst
			hitPe:Emit(20)
			TweenService:Create(burst, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(18, 18, 18),
				Transparency = 1,
			}):Play()
			task.delay(0.95, function() if burst.Parent then burst:Destroy() end end)
		else
			local splash = Instance.new("Part")
			splash.Name = "VS08_BowSplash"
			splash.Size = Vector3.one
			splash.Transparency = 1
			splash.Anchored = true
			splash.CanCollide = false
			splash.CanQuery = false
			splash.Position = targetPos
			splash.Parent = Workspace
			local splashPe = Instance.new("ParticleEmitter")
			splashPe.Rate = 0
			splashPe.EmissionDirection = Enum.NormalId.Top
			splashPe.Speed = NumberRange.new(18, 30)
			splashPe.Acceleration = Vector3.new(0, -35, 0)
			splashPe.SpreadAngle = Vector2.new(30, 30)
			splashPe.Lifetime = NumberRange.new(0.55, 1.0)
			splashPe.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255), Color3.fromRGB(110, 200, 248))
			splashPe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.3) })
			splashPe.Parent = splash
			splashPe:Emit(16)
			task.delay(1.15, function() if splash.Parent then splash:Destroy() end end)
		end
	end)
	task.delay(0.32, function() if tracer.Parent then tracer:Destroy() end end)
end

bowCannonRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then return end
	if typeof(payload.Origin) == "Vector3" and typeof(payload.TargetPos) == "Vector3" then
		spawnBowCannonVfx(payload.Origin, payload.TargetPos, tostring(payload.HitKind or "Miss"))
	end
end)

bridgeFlareRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" or typeof(payload.Origin) ~= "Vector3" then return end
	Sfx.play("pistol_fire", nil, 0.06)
	FlareSpotter.Trigger({
		Origin = payload.Origin,
		FwdX = tonumber(payload.FwdX) or 0,
		FwdZ = tonumber(payload.FwdZ) or -1,
		ConeDeg = tonumber(payload.ConeDeg) or 20,
		Range = tonumber(payload.Range) or 160,
		Duration = tonumber(payload.Duration) or 6,
		MaxHighlights = tonumber(payload.MaxHighlights) or 4,
		RevealHotspots = payload.RevealHotspots == true,
	})
end)

-- Ship Horn SFX + Billowing White Steam Puff from Smokestack!
hornRemote.OnClientEvent:Connect(function(payload)
	local role = if type(payload) == "table" and type(payload.HornRole) == "string" then payload.HornRole else "ship_horn"
	local snd = Sfx.play(role, nil, 0.04)
	if snd and role == "meme_foghorn" then
		snd.PlaybackSpeed = 0.72
	end
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	if not root then return end
	local puff = Instance.new("Part")
	puff.Name = "VS08_HornSteamPuff"
	puff.Size = Vector3.new(3, 1, 3)
	puff.Transparency = 1
	puff.Anchored = true
	puff.CanCollide = false
	puff.CanQuery = false
	puff.CFrame = root.CFrame * CFrame.new(0, 32, 4)
	puff.Parent = Workspace
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.5), NumberSequenceKeypoint.new(1, 11) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1.2, 2.0)
	pe.Speed = NumberRange.new(16, 28)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.Parent = puff
	pe:Emit(45)
	task.delay(2.2, function() if puff.Parent then puff:Destroy() end end)
end)

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) == "table" then
		latestSnap = snap
	end
end)

local lastMinimapAt = 0
local cachedMmOcRef: Instance? = nil
local cachedMmMinesFolder: Instance? = nil
local cachedMmSalvageFolder: Instance? = nil
local cachedMmBarrelsFolder: Instance? = nil
local cachedMmMonstersFolder: Instance? = nil

-- 60 Hz Render Loop: Cockpit UI, Dual-View Captain Cam, 3D Wheel & Telegraph Rotation, Diagnostic Pill!
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local holding = isHelmsman()
	local cam = Workspace.CurrentCamera
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil

	-- 1. Toggle Helm Cockpit & Auto-Hide ToolHUD + ObjectivePill + TouchGui + HelmPrompt
	helmRoot.Visible = holding
	if holding then
		ProximityPromptService.Enabled = false
	elseif wasHelmsman and not isCutsceneActive() then
		ProximityPromptService.Enabled = true
	end
	if not toolGui then toolGui = playerGui:FindFirstChild("VS05_ToolHUD") :: ScreenGui? end
	if toolGui then toolGui.Enabled = not holding end
	local routeGui = playerGui:FindFirstChild("VS02_RouteHUD")
	local objPill = if routeGui then routeGui:FindFirstChild("ObjectivePill") else nil
	if objPill and objPill:IsA("GuiObject") and holding then
		objPill.Visible = false
	end
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if touchGui and touchGui:IsA("ScreenGui") then
		if holding and touchGui.Enabled then
			touchGui.Enabled = false
		elseif not holding and wasHelmsman then
			touchGui.Enabled = true
		end
	end
	-- Hide Ship's Wheel ProximityPrompt locally while already steering!
	local cols = if vessel then vessel:FindFirstChild("Colliders") else nil
	local helmCol = if cols then cols:FindFirstChild("Col_HelmConsole") else nil
	local helmPrompt = if helmCol then helmCol:FindFirstChildOfClass("ProximityPrompt") else nil
	if helmPrompt then
		helmPrompt.Enabled = not holding
	end

	if holding and not wasHelmsman then
		wasHelmsman = true
		bindHelmActions(true)
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		throttleFrac = tonumber(workspace:GetAttribute("VS08_ThrottleFrac")) or 0.75
		updateViewButtonLabel()
		if cam and root then
			curLocalPos = root.CFrame:PointToObjectSpace(cam.CFrame.Position)
			curLocalLook = root.CFrame:PointToObjectSpace(cam.CFrame.Position + cam.CFrame.LookVector * 60)
			camLocalInit = true
		else
			camLocalInit = false
		end
		setAvatarGhosted(camViewMode == "BridgeCockpit")
		-- Play R15 helm grip pose (prefer Anim_Helm_Steer, fallback to Anim_Brace_Hold)
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
		local steerObj = if animsFolder then animsFolder:FindFirstChild("Anim_Helm_Steer") else nil
		local obj = if (steerObj and steerObj:IsA("Animation") and steerObj.AnimationId ~= "" and steerObj.AnimationId ~= "rbxassetid://0")
			then steerObj
			elseif animsFolder then animsFolder:FindFirstChild("Anim_Brace_Hold")
			else nil
		if anim and obj and obj:IsA("Animation") then
			local ok, tr = pcall(function() return anim:LoadAnimation(obj) end)
			if ok and tr then tr.Looped = true; tr.Priority = Enum.AnimationPriority.Action; tr:Play(0.15); helmTrack = tr end
		end
	elseif not holding and wasHelmsman then
		wasHelmsman = false
		bindHelmActions(false)
		keySteer = 0; buttonSteer = 0; keyThrottleDir = 0; draggingSlider = false
		if helmTrack and helmTrack.IsPlaying then helmTrack:Stop(0.15) end
		resetHelmMotors(localPlayer.Character)
		restoreDefaultCamera()
	end

	-- 2. Live Keyboard Poll (prevents stuck/missed key events) + Smooth Throttle Glide & Periodic Send
	if holding then
		if UserInputService:GetFocusedTextBox() == nil then
			local leftDown = UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
			local rightDown = UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)
			local liveSteer = (if rightDown then 1 else 0) - (if leftDown then 1 else 0)
			if liveSteer ~= keySteer then
				keySteer = liveSteer
				sendHelmInput()
			end
			local upDown = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
			local downDown = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
			keyThrottleDir = (if upDown then 1 else 0) - (if downDown then 1 else 0)
			local fDown = UserInputService:IsKeyDown(Enum.KeyCode.F) or UserInputService:IsKeyDown(Enum.KeyCode.X)
			if fDown and not prevFDown then
				triggerAnchorKey()
			end
			prevFDown = fDown
		else
			keySteer = 0
			keyThrottleDir = 0
			prevFDown = false
		end
		if keyThrottleDir ~= 0 and not draggingSlider then
			setThrottleFrac(throttleFrac + keyThrottleDir * 1.15 * dt)
		end
		sendClock += dt
		if sendClock >= 0.08 then
			sendHelmInput()
		end
	end

	-- 3. Animate 3D Blender BridgeShipWheel & EngineTelegraph at 60 Hz for ALL players!
	local smoothSteer = tonumber(workspace:GetAttribute("VS08_SmoothSteer")) or 0
	if holding then
		applyDynamicHelmPose(localPlayer.Character, smoothSteer)
	end
	local props = vessel and vessel:FindFirstChild("VS08_BridgeProps")
	if props then
		local srvThr = tonumber(workspace:GetAttribute("VS08_ThrottleFrac")) or 0.75
		visualWheelAngle += (smoothSteer * math.rad(1080) - visualWheelAngle) * math.min(1, dt * 8)
		visualLeverAngle += (math.clamp(srvThr, -1.0, 1.3) * math.rad(54) - visualLeverAngle) * math.min(1, dt * 10)

		local wheel = props:FindFirstChild("BridgeShipWheel")
		local wRotor = wheel and wheel:FindFirstChild("Wheel_Rotor")
		local wMotor = wRotor and wRotor:FindFirstChild("RotorMotor") :: Motor6D?
		if wMotor then
			if not baseWheelC0 then baseWheelC0 = wMotor.C0 end
			wMotor.C0 = (baseWheelC0 :: CFrame) * CFrame.Angles(0, 0, -visualWheelAngle)
		end

		local tel = props:FindFirstChild("EngineTelegraph")
		local tLever = tel and tel:FindFirstChild("Telegraph_Lever")
		local tMotor = tLever and tLever:FindFirstChild("RotorMotor") :: Motor6D?
		if tMotor then
			if not baseLeverC0 then baseLeverC0 = tMotor.C0 end
			tMotor.C0 = (baseLeverC0 :: CFrame) * CFrame.Angles(visualLeverAngle, 0, 0)
		end
	end

	-- Update Live Top-Down ViewportFrame Minimap at 20 Hz (cuts ViewportFrame & scan cost by ~66%!)
	if root and radarFrame and radarFrame.Visible and radarScope and (now - lastMinimapAt >= 0.05) then
		lastMinimapAt = now
		local sx, sz = root.Position.X, root.Position.Z
		local fwd = root.CFrame.LookVector
		local fwdFlat = Vector3.new(fwd.X, 0, fwd.Z)
		if fwdFlat.Magnitude < 0.01 then fwdFlat = Vector3.new(0, 0, -1) else fwdFlat = fwdFlat.Unit end

		local camHeight = 760
		local lookAhead = 105
		local focusPos = Vector3.new(sx, 0, sz) + fwdFlat * lookAhead
		if minimapCam then
			minimapCam.CFrame = CFrame.lookAt(focusPos + Vector3.new(0, camHeight, 0), focusPos, fwdFlat)
		end

		-- Fixed exact 2D heading-up projection using dot products (matches MinimapViewport 1:1 at every yaw!)
		local halfSpan = camHeight * math.tan(math.rad(21))
		local rightFlat = Vector3.new(-fwdFlat.Z, 0, fwdFlat.X) -- fwdFlat:Cross(Vector3.yAxis)

		local function toMinimap(wx: number, wz: number): (number, number, boolean)
			local dx = wx - focusPos.X
			local dz = wz - focusPos.Z
			local lx = dx * rightFlat.X + dz * rightFlat.Z
			local lz = -(dx * fwdFlat.X + dz * fwdFlat.Z) -- ahead (+fwd) -> top (-uy)
			local ux = 0.5 + (lx / (2 * halfSpan))
			local uy = 0.5 + (lz / (2 * halfSpan))
			local radSq = (ux - 0.5) * (ux - 0.5) + (uy - 0.5) * (uy - 0.5)
			return ux, uy, radSq <= 0.21
		end

		if radarShipDot then
			local sxU, syU = toMinimap(sx, sz)
			radarShipDot.Position = UDim2.fromScale(sxU, syU)
		end

		-- Update rotating North ("N") and Harbor ("⚓") rim markers
		if radarNorthLbl then
			local nx = (0) * rightFlat.X + (-1) * rightFlat.Z
			local nz = -((0) * fwdFlat.X + (-1) * fwdFlat.Z)
			radarNorthLbl.Position = UDim2.fromScale(0.5 + nx * 0.42, 0.5 + nz * 0.42)
		end
		if radarHarborLbl then
			local hx, hz = 0 - sx, -RouteCourse.RouteLength - sz
			local hLen = math.max(1, math.sqrt(hx * hx + hz * hz))
			local hux, huy, hIn = toMinimap(0, -RouteCourse.RouteLength)
			if hIn then
				radarHarborLbl.Position = UDim2.fromScale(hux, huy)
			else
				local rx = (hx / hLen) * rightFlat.X + (hz / hLen) * rightFlat.Z
				local rz = -((hx / hLen) * fwdFlat.X + (hz / hLen) * fwdFlat.Z)
				radarHarborLbl.Position = UDim2.fromScale(0.5 + rx * 0.42, 0.5 + rz * 0.42)
			end
		end

		-- Continuous Path Guide (10 forward centerline nodes + Risky/Safe Fork preview when approaching Fork!)
		local rIdx = 0
		for i = 1, 10 do
			local sampleZ = sz - i * 36
			if sampleZ < -RouteCourse.RouteLength then break end
			local cX = RouteCourse.GetBounds(sampleZ, sx)
			local ux, uy, inScope = toMinimap(cX, sampleZ)
			if inScope and rIdx < #radarRouteDots then
				rIdx += 1
				local d = radarRouteDots[rIdx]
				d.BackgroundColor3 = UITheme.Layout.Minimap.RouteDotColor
				d.Size = UDim2.fromOffset(if i <= 3 then 6 else 5, if i <= 3 then 6 else 5)
				d.Position = UDim2.fromScale(ux, uy)
				d.Visible = true
			end
		end
		-- Show alternate Fork branch in amber so Captain sees the Safe vs Risky split ahead!
		if sz < RouteCourse.Zones.ForkPreviewStartZ and sz > RouteCourse.Zones.ForkEndZ then
			local altBiasX = if sx >= 0 then -120 else 120
			for i = 1, 6 do
				local sampleZ = sz - i * 52
				if RouteCourse.IsInFork(sampleZ) and rIdx < #radarRouteDots then
					local altX = RouteCourse.GetBounds(sampleZ, altBiasX)
					local ux, uy, inScope = toMinimap(altX, sampleZ)
					if inScope then
						rIdx += 1
						local d = radarRouteDots[rIdx]
						d.BackgroundColor3 = UITheme.Layout.Minimap.AltForkDotColor
						d.Size = UDim2.fromOffset(4, 4)
						d.Position = UDim2.fromScale(ux, uy)
						d.Visible = true
					end
				end
			end
		end
		for i = rIdx + 1, #radarRouteDots do
			radarRouteDots[i].Visible = false
		end

		-- Detect ALL Sea Objects: Reefs (orange), World Cliffs/Islands (slate), Active Sea Mines (red), & Monsters (purple)!
		if not cachedMmOcRef or not cachedMmOcRef.Parent then
			cachedMmOcRef = Workspace:FindFirstChild("OceanReference")
		end
		if cachedMmOcRef then
			if not cachedMmMinesFolder or not cachedMmMinesFolder.Parent then
				cachedMmMinesFolder = cachedMmOcRef:FindFirstChild("SeaMines")
			end
			if not cachedMmSalvageFolder or not cachedMmSalvageFolder.Parent then
				cachedMmSalvageFolder = cachedMmOcRef:FindFirstChild("SalvageCrates")
			end
			if not cachedMmBarrelsFolder or not cachedMmBarrelsFolder.Parent then
				cachedMmBarrelsFolder = cachedMmOcRef:FindFirstChild("SupplyBarrels")
			end
		end
		local minesFolder = cachedMmMinesFolder
		local salvageFolder = cachedMmSalvageFolder
		local barrelsFolder = cachedMmBarrelsFolder

		local function isVisualActive(folder: Instance?, id: string): boolean
			if not folder then return true end
			local inst = folder:FindFirstChild(id)
			if not inst then return true end
			local part = if inst:IsA("BasePart") then inst elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")) else nil
			return not (part and part.Transparency >= 0.9)
		end

		local hIdx = 0
		local hasMW = RouteCourse.HasMaritimeWorld()
		local worldCircles = RouteCourse.GetWorldObstacles()
		-- 1. Reefs (orange obstacle circles)
		for _, r in ipairs(RouteCourse.Reefs) do
			if not (hasMW and r.Kind == "Island") and math.abs(r.Z - sz) < halfSpan * 1.45 and hIdx < #radarHazardDots then
				local ux, uy, inScope = toMinimap(r.X, r.Z)
				if inScope then
					hIdx += 1
					local dot = radarHazardDots[hIdx]
					local px = math.clamp(math.floor(r.Radius * 0.45), 7, 15)
					dot.Size = UDim2.fromOffset(px, px)
					dot.BackgroundColor3 = Color3.fromRGB(255, 138, 42)
					dot.Position = UDim2.fromScale(ux, uy)
					dot.Visible = true
				end
			end
		end
		-- 2. Active Sea Mines (bright red dots — hides detonated mines!)
		for _, m in ipairs(RouteCourse.SeaMines) do
			if math.abs(m.Z - sz) < halfSpan * 1.45 and hIdx < #radarHazardDots and isVisualActive(minesFolder, m.Id) then
				local ux, uy, inScope = toMinimap(m.X, m.Z)
				if inScope then
					hIdx += 1
					local dot = radarHazardDots[hIdx]
					dot.Size = UDim2.fromOffset(8, 8)
					dot.BackgroundColor3 = Color3.fromRGB(255, 42, 62)
					dot.Position = UDim2.fromScale(ux, uy)
					dot.Visible = true
				end
			end
		end
		-- 3. World Circle Obstacles / Cliffs (live from MaritimeWorld!)
		for _, o in ipairs(worldCircles) do
			if math.abs(o.Z - sz) < halfSpan * 1.45 and hIdx < #radarHazardDots then
				local ux, uy, inScope = toMinimap(o.X, o.Z)
				if inScope then
					hIdx += 1
					local dot = radarHazardDots[hIdx]
					local isBlockade = (o :: any).Kind == "Blockade" or string.sub(tostring(o.Id or ""), 1, 8) == "Blockade"
					if isBlockade then
						dot.Size = UDim2.fromOffset(10, 10)
						dot.BackgroundColor3 = Color3.fromRGB(255, 204, 48)
					else
						local px = math.clamp(math.floor(o.Radius * 0.35), 7, 16)
						dot.Size = UDim2.fromOffset(px, px)
						dot.BackgroundColor3 = Color3.fromRGB(168, 148, 122)
					end
					dot.Position = UDim2.fromScale(ux, uy)
					dot.Visible = true
				end
			end
		end
		-- 4. Active Kraken / Monsters (neon purple blips!)
		if not cachedMmMonstersFolder or not cachedMmMonstersFolder.Parent then
			cachedMmMonstersFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
		end
		local mFolder = cachedMmMonstersFolder
		if mFolder then
			for _, m in ipairs(mFolder:GetChildren()) do
				if hIdx >= #radarHazardDots then break end
				local p = if m:IsA("BasePart") then m elseif m:IsA("Model") then (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")) else nil
				if p then
					local ux, uy, inScope = toMinimap(p.Position.X, p.Position.Z)
					if inScope then
						hIdx += 1
						local dot = radarHazardDots[hIdx]
						dot.Size = UDim2.fromOffset(10, 10)
						dot.BackgroundColor3 = Color3.fromRGB(196, 86, 255)
						dot.Position = UDim2.fromScale(ux, uy)
						dot.Visible = true
					end
				end
			end
		end
		for i = hIdx + 1, #radarHazardDots do
			radarHazardDots[i].Visible = false
		end

		local lIdx = 0
		for _, c in ipairs(RouteCourse.SalvageCrates) do
			if math.abs(c.Z - sz) < halfSpan * 1.45 and lIdx < #radarLootDots and isVisualActive(salvageFolder, c.Id) then
				local ux, uy, inScope = toMinimap(c.X, c.Z)
				if inScope then
					lIdx += 1
					radarLootDots[lIdx].BackgroundColor3 = Color3.fromRGB(255, 224, 72)
					radarLootDots[lIdx].Position = UDim2.fromScale(ux, uy)
					radarLootDots[lIdx].Visible = true
				end
			end
		end
		for _, b in ipairs(RouteCourse.SupplyBarrels) do
			if math.abs(b.Z - sz) < halfSpan * 1.45 and lIdx < #radarLootDots and isVisualActive(barrelsFolder, b.Id) then
				local ux, uy, inScope = toMinimap(b.X, b.Z)
				if inScope then
					lIdx += 1
					radarLootDots[lIdx].BackgroundColor3 = Color3.fromRGB(78, 236, 148)
					radarLootDots[lIdx].Position = UDim2.fromScale(ux, uy)
					radarLootDots[lIdx].Visible = true
				end
			end
		end
		for i = lIdx + 1, #radarLootDots do
			radarLootDots[i].Visible = false
		end
	end

	if not holding then return end

	-- Scale bottom clusters cleanly!
	if cam then
		local vp = cam.ViewportSize
		local s = math.clamp(math.min(vp.X / 760, vp.Y / 480), 0.62, 1.0)
		for _, panel in ipairs({ steerDeck, strip, telDeck }) do
			if panel then
				local sc = panel:FindFirstChildOfClass("UIScale")
				if sc then sc.Scale = s end
			end
		end
	end

	-- 4. Update Cockpit UI Readouts (Slider Knob, Boiler Heat, Rudder Bar, Heading Pill, Diagnostic Banner!)
	local yFrac = math.clamp((1.3 - throttleFrac) / 2.3, 0, 1)
	local knobY = 0.12 + yFrac * 0.76
	throttleKnob.Position = UDim2.fromScale(0.28, knobY)
	if leverArm then
		local trackH = math.max(1, sliderTrack.AbsoluteSize.Y)
		local pivotY = 0.92
		local armH = math.max(8, (pivotY - knobY) * trackH)
		leverArm.Position = UDim2.fromScale(0.28, pivotY)
		leverArm.Size = UDim2.fromOffset(8, math.floor(armH + 0.5))
	end
	local zName, zCol = getThrottleZone(throttleFrac)
	throttleBadge.Text = string.format("%s • %d%%", zName, math.floor(throttleFrac * 100 + 0.5))
	throttleBadge.TextColor3 = zCol
	if knobGrad then
		local botCol = zCol:Lerp(Color3.new(0, 0, 0), 0.35)
		knobGrad.Color = ColorSequence.new(zCol:Lerp(Color3.new(1, 1, 1), 0.25), botCol)
	end

	local heat = tonumber(workspace:GetAttribute("VS08_BoilerHeat")) or 0
	heatFill.Size = UDim2.fromScale(1, math.clamp(heat / 100, 0, 1))
	heatFill.BackgroundColor3 = if heat >= 75 then Color3.fromRGB(246, 46, 42) elseif heat >= 40 then Color3.fromRGB(255, 146, 36) else Color3.fromRGB(255, 206, 62)

	local smoothSteer = tonumber(workspace:GetAttribute("VS08_SmoothSteer")) or 0
	if wheelGraphic then
		uiWheelRot += (smoothSteer * 1080 - uiWheelRot) * math.min(1, dt * 10)
		wheelGraphic.Rotation = uiWheelRot
	end
	if rudderStatus then
		local pctSteer = math.floor(math.abs(smoothSteer) * 100 + 0.5)
		if pctSteer < 5 then
			rudderStatus.Text = Localization.T("RUD_CENTER")
			rudderStatus.TextColor3 = Color3.fromRGB(255, 236, 120)
		elseif smoothSteer < 0 then
			rudderStatus.Text = Localization.T("RUD_PORT", pctSteer)
			rudderStatus.TextColor3 = Color3.fromRGB(110, 218, 255)
		else
			rudderStatus.Text = Localization.T("RUD_STBD", pctSteer)
			rudderStatus.TextColor3 = Color3.fromRGB(255, 178, 72)
		end
	end

	local speed = tonumber(workspace:GetAttribute("VS08_ShipSpeed")) or 0
	local hdgDeg = if latestSnap then (tonumber(latestSnap.HeadingDeg) or 0) % 360 else 0
	local DIR_KEYS = { "DIR_N", "DIR_NE", "DIR_E", "DIR_SE", "DIR_S", "DIR_SW", "DIR_W", "DIR_NW" }
	local dirIdx = (math.floor((hdgDeg + 22.5) / 45) % 8) + 1
	headLbl.Text = Localization.T("HELM_HDG", Localization.T(DIR_KEYS[dirIdx]), zName, math.floor(math.abs(speed) + 0.5))
	headLbl.TextColor3 = zCol

	-- Crystal-Clear Captain Ship-Status Diagnostic Banner (answers WHY ship is slow/stopped!)
	local engFailed = latestSnap and latestSnap.EngineFailed == true
	local waterPct = if latestSnap then (tonumber(latestSnap.WaterLevel) or 0) else 0
	local activeBreaches = if latestSnap then (tonumber(latestSnap.ActiveBreaches) or 0) else 0
	local krakenFactor = tonumber(workspace:GetAttribute("VS06_KrakenSpeedFactor")) or 1.0
	local reefWarn = tonumber(workspace:GetAttribute("VS08_ReefWarnDir")) or 0

	if waterPct >= 75 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(224, 34, 34)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = Localization.T("DIAG_FLOOD", math.floor(waterPct))
	elseif engFailed then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(204, 44, 38)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = Localization.T("DIAG_ENG")
	elseif krakenFactor < 0.99 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(168, 28, 48)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = Localization.T("DIAG_KRAKEN")
	elseif reefWarn ~= 0 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(218, 124, 24)
		diagLbl.TextColor3 = Color3.fromRGB(255, 186, 56)
		diagLbl.Text = if reefWarn < 0 then Localization.T("DIAG_REEF_L") else Localization.T("DIAG_REEF_R")
		if (now - lastSonarPingAt) >= 1.2 then
			lastSonarPingAt = now
			Sfx.play("ui_click", nil, 0.02)
		end
	elseif heat >= 80 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(224, 62, 28)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = Localization.T("DIAG_HEAT", math.floor(heat))
	elseif activeBreaches > 0 and waterPct >= 15 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(36, 112, 198)
		diagLbl.TextColor3 = Color3.fromRGB(255, 196, 68)
		diagLbl.Text = Localization.T("DIAG_LEAK", math.floor(waterPct))
	elseif math.abs(throttleFrac) < 0.05 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(186, 134, 24)
		diagLbl.TextColor3 = Color3.fromRGB(255, 224, 102)
		diagLbl.Text = Localization.T("DIAG_STOP")
	else
		diagPill.Visible = false
	end

	local nowSrv = Workspace:GetServerTimeNow()
	local cannonRem = math.max(0, (tonumber(workspace:GetAttribute("VS08_BowCannonReadyAt")) or 0) - nowSrv)
	if cannonRem > 0.05 then
		bowCannonLbl.Text = string.format("CANNON %.1fs", cannonRem)
		bowCannonBtn.BackgroundColor3 = UITheme.Colors.PanelBody
	else
		bowCannonLbl.Text = "CANNON [SPC]"
		bowCannonBtn.BackgroundColor3 = UITheme.Colors.GlossRedBot
	end
	local flareRem = math.max(0, (tonumber(workspace:GetAttribute("VS08_BridgeFlareReadyAt")) or 0) - nowSrv)
	if flareRem > 0.05 then
		bridgeFlareLbl.Text = string.format("FLARE %ds", math.ceil(flareRem))
		bridgeFlareBtn.BackgroundColor3 = UITheme.Colors.PanelBody
	else
		bridgeFlareLbl.Text = "FLARE [Q]"
		bridgeFlareBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
	end

	local trawlPct = math.clamp(tonumber(workspace:GetAttribute("STS_TrawlProgressPct")) or 0, 0, 100)
	local trawlBoost = workspace:GetAttribute("STS_TrawlLuckBoost") == true
	if os.clock() < trawlFlashUntil then
		trawlFill.Size = UDim2.fromScale(1, 1)
		trawlFill.BackgroundColor3 = trawlFlashColor
		trawlStroke.Color = UITheme.Colors.GoldTrim
		trawlLbl.Text = trawlFlashText
	else
		trawlFill.Size = UDim2.fromScale(trawlPct / 100, 1)
		if trawlBoost then
			trawlFill.BackgroundColor3 = Color3.fromRGB(0, 235, 255)
			trawlStroke.Color = UITheme.Colors.GoldTrim
			trawlLbl.Text = string.format("TRAWL +50%% LUCK! %d%%", trawlPct)
		else
			trawlFill.BackgroundColor3 = UITheme.Colors.GlossGreenBot
			trawlStroke.Color = UITheme.Colors.OutlineBlack
			trawlLbl.Text = string.format("TRAWL NET %d%%", trawlPct)
		end
	end
end)

-- 5. Dedicated 3-View Ship-Local Captain Camera (Camera + 1 priority: zero speed lag, avatar ghosting, free-look peek!)
RunService:BindToRenderStep("VS08_HelmCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	if not isHelmsman() or isCutsceneActive() then
		setAvatarGhosted(false)
		return
	end
	local cam = Workspace.CurrentCamera
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	if not (cam and root) then return end

	cam.CameraType = Enum.CameraType.Scriptable
	setAvatarGhosted(camViewMode == "BridgeCockpit")

	local smoothSteer = tonumber(workspace:GetAttribute("VS08_SmoothSteer")) or 0
	-- Separate buttery-smooth camera steer filter (prevents jerky camera whip when turning!)
	camSteer += (smoothSteer - camSteer) * (1 - math.exp(-2.8 * dt))
	local speed = tonumber(workspace:GetAttribute("VS08_ShipSpeed")) or 0
	local speedFrac = math.clamp(math.abs(speed) / 22, 0, 1)

	local goalLocalPos: Vector3
	local goalLocalLook: Vector3
	local targetFov: number
	if camViewMode == "TacticalChase" then
		-- High Tactical Chase: elevated well above the smokestack for an unobstructed 200-stud bow sightline
		goalLocalPos = Vector3.new(camSteer * 2.5, 74.0, 42.0)
		goalLocalLook = Vector3.new(camSteer * 9.0, 8.0, -155.0)
		targetFov = 68 + speedFrac * 6
	elseif camViewMode == "BowCam" then
		-- Clean Forward Bow-Cam: ahead of wheelhouse roof (Z=-18.6) with clear 200-stud horizon sightline
		goalLocalPos = Vector3.new(camSteer * 1.8, 39.0, -24.0)
		goalLocalLook = Vector3.new(camSteer * 7.5, 10.0, -185.0)
		targetFov = 66 + speedFrac * 7
	else
		-- Bridge Cockpit Over-Wheel
		goalLocalPos = Vector3.new(0, 32.2, -9.4)
		goalLocalLook = Vector3.new(camSteer * 4.0, 26.8, -75.0)
		targetFov = 68 + speedFrac * 4
	end

	if not camLocalInit then
		curLocalPos = goalLocalPos
		curLocalLook = goalLocalLook
		camLocalInit = true
	else
		-- Interpolate in ship-local space: silky view switches with ZERO backward lag at high speed!
		local smoothT = 1 - math.exp(-7.5 * dt)
		curLocalPos = curLocalPos:Lerp(goalLocalPos, smoothT)
		curLocalLook = curLocalLook:Lerp(goalLocalLook, smoothT)
	end

	-- Auto-recenter Free-Look Peek after 1.5s idle
	if not peeking and (os.clock() - lastPeekAt) > 1.5 then
		local recT = 1 - math.exp(-5.0 * dt)
		peekYaw += (0 - peekYaw) * recT
		peekPitch += (0 - peekPitch) * recT
		if math.abs(peekYaw) < 0.001 then peekYaw = 0 end
		if math.abs(peekPitch) < 0.001 then peekPitch = 0 end
	end

	-- Stabilize TacticalChase & BowCam against 15-25 deg storm roll while keeping gentle sea heave
	local camFrame = root.CFrame
	if camViewMode ~= "BridgeCockpit" then
		local horizCF = ShipFrame.GetShipHorizCF(root)
		camFrame = horizCF:Lerp(root.CFrame, 0.22)
	end
	local worldPos = camFrame:PointToWorldSpace(curLocalPos)
	local worldLook = camFrame:PointToWorldSpace(curLocalLook)
	local baseCF = CFrame.lookAt(worldPos, worldLook)
	cam.CFrame = baseCF * CFrame.Angles(0, peekYaw, 0) * CFrame.Angles(peekPitch, 0, 0)
	CameraFOVController.SetLayer("Helm", 30, targetFov)
end)
