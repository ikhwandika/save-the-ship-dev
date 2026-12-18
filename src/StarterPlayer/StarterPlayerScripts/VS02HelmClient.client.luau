--!strict
-- VS02HelmClient (VS-08 Feel Nahkoda): Split Ergonomic Ship Cockpit binding to physical
-- StarterGui.VS02_HelmHUD, Continuous Draggable Engine Telegraph Lever + Boiler Heat Gauge,
-- 3-View Ship-Local Captain Cam (TacticalChase / BowCam / BridgeCockpit + Free-Look Peek),
-- 60 Hz 3D Wheel & Telegraph animation, Captain Ship-Status Diagnostic Pill, Reef Sonar Ping & Horn.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local Sfx = require(Shared:WaitForChild("Sfx"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local helmInput = remotes:WaitForChild("VS02_HelmInput") :: RemoteEvent
local autopilotRemote = remotes:WaitForChild("VS02_ToggleAutopilot") :: RemoteEvent
local leaveRemote = remotes:WaitForChild("VS08_LeaveHelm") :: RemoteEvent
local hornRemote = remotes:WaitForChild("VS08_ShipHorn") :: RemoteEvent
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

-- Bind directly to rebuilt physical StarterGui.VS02_HelmHUD
local screenGui = playerGui:WaitForChild("VS02_HelmHUD", 15) :: ScreenGui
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
local autoBtn = strip:FindFirstChild("AutopilotButton") :: TextButton?
local viewBtn = strip:WaitForChild("Btn_View") :: TextButton
local hornBtn = strip:WaitForChild("Btn_Horn") :: TextButton
local exitBtn = strip:WaitForChild("Btn_Close") :: TextButton

local telDeck = helmRoot:WaitForChild("TelegraphDeck") :: Frame
local telFace = telDeck:WaitForChild("DeckFace") :: Frame
local throttleBadge = telFace:WaitForChild("ThrottleBadge") :: TextLabel
local heatFill = telFace:WaitForChild("BoilerHeatTrack"):WaitForChild("HeatFill") :: Frame
local sliderTrack = telFace:FindFirstChild("ThrottleSlider", true) :: TextButton
local throttleKnob = sliderTrack:WaitForChild("ThrottleKnob") :: Frame
local leverArm = sliderTrack:FindFirstChild("LeverArm") :: Frame?
local knobGrad = throttleKnob:FindFirstChild("KnobGrad", true) :: UIGradient?
local radarFrame = helmRoot:FindFirstChild("NauticalRadar") :: Frame?
local radarScope: Frame? = if radarFrame then radarFrame:FindFirstChild("ScopeClip") :: Frame? else nil
local radarSweepPivot: Frame? = if radarScope then radarScope:FindFirstChild("SweepPivot") :: Frame? else nil
local radarInnerRim: UIStroke? = if radarScope then radarScope:FindFirstChild("InnerRim") :: UIStroke? else nil
local radarPortRail: { Frame } = {}
local radarStbdRail: { Frame } = {}
local radarRouteDots: { Frame } = {}
local radarPredDots: { Frame } = {}
local radarHazardDots: { Frame } = {}
local radarLootDots: { Frame } = {}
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
	for i = 1, 7 do
		radarPortRail[i] = makeDot("PortRail_" .. i, 5, Color3.fromRGB(64, 186, 255), 2)
		radarStbdRail[i] = makeDot("StbdRail_" .. i, 5, Color3.fromRGB(64, 186, 255), 2)
	end
	for i = 1, 6 do
		radarRouteDots[i] = makeDot("RouteDot_" .. i, 4, Color3.fromRGB(92, 236, 178), 2)
	end
	for i = 1, 5 do
		radarPredDots[i] = makeDot("PredDot_" .. i, 5, Color3.fromRGB(224, 252, 255), 5)
	end
	for i = 1, 18 do
		local d = makeDot("HazardDot_" .. i, 10, Color3.fromRGB(255, 86, 72), 4)
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(18, 18, 18)
		st.Thickness = 1.5
		st.Parent = d
		radarHazardDots[i] = d
	end
	for i = 1, 6 do
		local d = makeDot("LootDot_" .. i, 6, Color3.fromRGB(255, 224, 72), 4, UDim.new(0, 2))
		d.Rotation = 45
		radarLootDots[i] = d
	end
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
local CAM_LABELS: { [CamViewMode]: string } = {
	TacticalChase = "CHASE [C]",
	BowCam = "BOW [C]",
	BridgeCockpit = "BRIDGE [C]",
}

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
local animsFolder = ReplicatedStorage:WaitForChild("Animations")
local helmTrack: AnimationTrack? = nil

-- Cache base C0 for 60 Hz 3D Bridge Wheel & Telegraph animation
local baseWheelC0: CFrame? = nil
local baseLeverC0: CFrame? = nil
local visualWheelAngle = 0
local visualLeverAngle = 0

local function isHelmsman(): boolean
	return localPlayer:GetAttribute("VS02_IsHelmsman") == true
end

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

for _, b in ipairs({ leftBtn, rightBtn, autoBtn, viewBtn, hornBtn, exitBtn }) do
	bindStudPress(b)
end

local function getThrottleZone(f: number): (string, Color3)
	if f > 1.02 then
		return "OVERDRIVE!", Color3.fromRGB(255, 86, 62)
	elseif f > 0.65 then
		return "CRUISE", Color3.fromRGB(82, 234, 128)
	elseif f > 0.06 then
		return "SLOW", Color3.fromRGB(82, 192, 255)
	elseif f >= -0.06 then
		return "STOP", Color3.fromRGB(195, 202, 218)
	else
		return "REVERSE", Color3.fromRGB(246, 92, 82)
	end
end

local function sendHelmInput()
	if not isHelmsman() then return end
	local steer = math.clamp(keySteer + buttonSteer, -1, 1)
	helmInput:FireServer(steer, throttleFrac)
end

local function setThrottleFrac(newVal: number)
	throttleFrac = math.clamp(newVal, -1.0, 1.3)
	-- Soft snap near STOP (0) so finding neutral is effortless
	if math.abs(throttleFrac) < 0.035 then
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
	setThrottleFrac(1.3 - yFrac * 2.3)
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
		wheelDragAccum = math.clamp(wheelDragAccum + delta / math.rad(110), -1, 1)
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
		lbl.Text = CAM_LABELS[camViewMode] or "VIEW [C]"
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
	if workspace:GetAttribute("VS07_PONRActive") == true then return true end
	if workspace:GetAttribute("VS07_WinActive") == true then return true end
	if latestSnap and latestSnap.Phase == "Arrived" then return true end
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
		TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FieldOfView = 70 }):Play()
	end
end

localPlayer.CharacterAdded:Connect(function()
	avatarGhosted = false
	if not isHelmsman() then
		restoreDefaultCamera()
	end
end)

-- Captain Action Strip (Anchor + Exit unified: leaving helm automatically drops anchor!)
if autoBtn then
	autoBtn.Visible = false
end
viewBtn.Activated:Connect(function()
	if not isHelmsman() then return end
	cycleCamView()
end)
hornBtn.Activated:Connect(function() if isHelmsman() then hornRemote:FireServer() end end)
exitBtn.Activated:Connect(function() if isHelmsman() then leaveRemote:FireServer() end end)

-- Keyboard & Free-Look Peek Controls (A/D steer, W/S throttle, F anchor, C cycle 3 cams, H horn, X leave, RMB/Touch peek)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not isHelmsman() then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 or (input.UserInputType == Enum.UserInputType.Touch and not draggingSlider and not draggingWheel) then
		peeking = true
		lastPeekPos = Vector2.new(input.Position.X, input.Position.Y)
		lastPeekAt = os.clock()
		return
	end
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		keySteer = -1; sendHelmInput()
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		keySteer = 1; sendHelmInput()
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		keyThrottleDir = 1
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		keyThrottleDir = -1
	elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.X then
		leaveRemote:FireServer()
	elseif input.KeyCode == Enum.KeyCode.C then
		Sfx.play("ui_click", nil, 0.08)
		cycleCamView()
	elseif input.KeyCode == Enum.KeyCode.H then
		hornRemote:FireServer()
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
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		if keySteer < 0 then keySteer = 0; sendHelmInput() end
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		if keySteer > 0 then keySteer = 0; sendHelmInput() end
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		if keyThrottleDir > 0 then keyThrottleDir = 0 end
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		if keyThrottleDir < 0 then keyThrottleDir = 0 end
	end
end)

-- Ship Horn SFX + Billowing White Steam Puff from Smokestack!
hornRemote.OnClientEvent:Connect(function()
	Sfx.play("ship_horn", nil, 0.04)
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
		-- Play R15 helm grip pose
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
		local obj = animsFolder:FindFirstChild("Anim_Brace_Hold")
		if anim and obj and obj:IsA("Animation") then
			local ok, tr = pcall(function() return anim:LoadAnimation(obj) end)
			if ok and tr then tr.Looped = true; tr.Priority = Enum.AnimationPriority.Action; tr:Play(0.15); helmTrack = tr end
		end
	elseif not holding and wasHelmsman then
		wasHelmsman = false
		keySteer = 0; buttonSteer = 0; keyThrottleDir = 0; draggingSlider = false
		if helmTrack and helmTrack.IsPlaying then helmTrack:Stop(0.15) end
		restoreDefaultCamera()
	end

	-- 2. Smooth W/S Keyboard Throttle Glide & Periodic Send
	if holding then
		if keyThrottleDir ~= 0 and not draggingSlider then
			setThrottleFrac(throttleFrac + keyThrottleDir * 1.15 * dt)
		end
		sendClock += dt
		if sendClock >= 0.08 then
			sendClock = 0
			sendHelmInput()
		end
	end

	-- 3. Animate 3D Blender BridgeShipWheel & EngineTelegraph at 60 Hz for ALL players!
	local props = vessel and vessel:FindFirstChild("VS08_BridgeProps")
	if props then
		local smoothSteer = tonumber(workspace:GetAttribute("VS08_SmoothSteer")) or 0
		local srvThr = tonumber(workspace:GetAttribute("VS08_ThrottleFrac")) or 0.75
		visualWheelAngle += (smoothSteer * math.rad(220) - visualWheelAngle) * math.min(1, dt * 8)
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

	if not holding then return end

	-- Scale each bottom cluster individually so they stay anchored flush to Left / Center / Right edges!
	if cam then
		local vp = cam.ViewportSize
		local s = math.clamp(math.min(vp.X / 740, vp.Y / 440), 0.72, 1.0)
		for _, panel in ipairs({ steerDeck, strip, telDeck, radarFrame }) do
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
		wheelGraphic.Rotation = smoothSteer * 125
	end
	if rudderStatus then
		local pctSteer = math.floor(math.abs(smoothSteer) * 100 + 0.5)
		if pctSteer < 5 then
			rudderStatus.Text = "CENTER"
			rudderStatus.TextColor3 = Color3.fromRGB(255, 236, 120)
		elseif smoothSteer < 0 then
			rudderStatus.Text = string.format("◀ PORT %d%%", pctSteer)
			rudderStatus.TextColor3 = Color3.fromRGB(110, 218, 255)
		else
			rudderStatus.Text = string.format("STBD %d%% ▶", pctSteer)
			rudderStatus.TextColor3 = Color3.fromRGB(255, 178, 72)
		end
	end

	local speed = tonumber(workspace:GetAttribute("VS08_ShipSpeed")) or 0
	local hdgDeg = if latestSnap then math.floor((tonumber(latestSnap.HeadingDeg) or 0) + 0.5) else 0
	local autoLeft = if latestSnap then (tonumber(latestSnap.AutopilotLeft) or 0) else 0
	headLbl.Text = string.format("HDG %+d°  •  %.0f KN  •  %s", hdgDeg, math.abs(speed), zName)
	headLbl.TextColor3 = if autoLeft > 0.1 then Color3.fromRGB(76, 232, 255) else zCol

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
		diagLbl.Text = string.format("FLOODING CRITICAL (%d%%)! PRESS [F] DROP ANCHOR & PATCH!", math.floor(waterPct))
	elseif engFailed then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(204, 44, 38)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = "ENGINE BROKEN! SPEED -85% - REPAIR BOILER!"
	elseif krakenFactor < 0.99 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(168, 28, 48)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = "KRAKEN GRIPPING HULL! SPEED REDUCED - SHOOT IT!"
	elseif reefWarn ~= 0 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(218, 124, 24)
		diagLbl.TextColor3 = Color3.fromRGB(255, 186, 56)
		diagLbl.Text = if reefWarn < 0 then "REEF AHEAD (LEFT)! STEER RIGHT [D]" else "REEF AHEAD (RIGHT)! STEER LEFT [A]"
		if (now - lastSonarPingAt) >= 1.2 then
			lastSonarPingAt = now
			Sfx.play("ui_click", nil, 0.02)
		end
	elseif heat >= 80 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(224, 62, 28)
		diagLbl.TextColor3 = Color3.fromRGB(255, 76, 72)
		diagLbl.Text = string.format("BOILER OVERHEATING (%d%%)! PULL LEVER DOWN [S]!", math.floor(heat))
	elseif activeBreaches > 0 and waterPct >= 15 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(36, 112, 198)
		diagLbl.TextColor3 = Color3.fromRGB(255, 196, 68)
		diagLbl.Text = string.format("HULL LEAK BELOW (%d%% WATER)! PRESS [F] DROP ANCHOR!", math.floor(waterPct))
	elseif math.abs(throttleFrac) < 0.05 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(186, 134, 24)
		diagLbl.TextColor3 = Color3.fromRGB(255, 224, 102)
		diagLbl.Text = "THROTTLE AT STOP - DRAG LEVER UP [W] TO SAIL!"
	elseif autoLeft > 0.1 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(30, 144, 178)
		diagLbl.TextColor3 = Color3.fromRGB(118, 224, 255)
		diagLbl.Text = "ANCHOR DROPPED - SAFE TO REPAIR!"
	else
		diagPill.Visible = false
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
		-- High Tactical Chase: balanced distance & gentle turn look-ahead (zero whip!)
		goalLocalPos = Vector3.new(camSteer * 2.2, 55.0, 34.0)
		goalLocalLook = Vector3.new(camSteer * 6.5, 14.0, -95.0)
		targetFov = 68 + speedFrac * 6
	elseif camViewMode == "BowCam" then
		-- Clean Forward Bow-Cam: 5.4 studs ahead of wheelhouse roof (Z=-18.6)
		goalLocalPos = Vector3.new(camSteer * 1.8, 39.0, -24.0)
		goalLocalLook = Vector3.new(camSteer * 6.0, 14.0, -120.0)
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

	local worldPos = root.CFrame:PointToWorldSpace(curLocalPos)
	local worldLook = root.CFrame:PointToWorldSpace(curLocalLook)
	local baseCF = CFrame.lookAt(worldPos, worldLook)
	cam.CFrame = baseCF * CFrame.Angles(0, peekYaw, 0) * CFrame.Angles(peekPitch, 0, 0)
	cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, dt * 6)

	-- Update Cockpit Tactical Sonar Scope (corridor rails, predictive bow arc, true-scale hazards & loot)
	if radarFrame and radarFrame.Visible and radarScope then
		local nowClock = os.clock()
		if radarSweepPivot then
			radarSweepPivot.Rotation = if localPlayer:GetAttribute("VS08_ReduceFlashing") == true then 0 else ((nowClock * 115) % 360)
		end

		local sx, sz = root.Position.X, root.Position.Z
		local fwd = root.CFrame.LookVector
		local shipYaw = math.atan2(-fwd.X, -fwd.Z)
		local cosY = math.cos(-shipYaw)
		local sinY = math.sin(-shipYaw)
		local range = 400
		local pxPerStud = 148 / (range * 1.45)

		local function toRadar(wx: number, wz: number): (number, number, boolean)
			local dx = wx - sx
			local dz = wz - sz
			local lx = dx * cosY - dz * sinY
			local lz = dx * sinY + dz * cosY
			local ux = 0.5 + (lx / range) * 0.44
			local uy = 0.72 + (lz / range) * 0.62
			local radSq = (ux - 0.5) * (ux - 0.5) + (uy - 0.5) * (uy - 0.5)
			return ux, uy, radSq <= 0.21
		end

		-- 1) Channel Corridor Rails + Fairway Centerline
		for i = 1, 7 do
			local sampleZ = sz - (i - 1) * 62
			local cX, minX, maxX = RouteCourse.GetBounds(sampleZ, sx)
			local uxP, uyP, inP = toRadar(minX, sampleZ)
			radarPortRail[i].Visible = inP
			if inP then radarPortRail[i].Position = UDim2.fromScale(uxP, uyP) end
			local uxS, uyS, inS = toRadar(maxX, sampleZ)
			radarStbdRail[i].Visible = inS
			if inS then radarStbdRail[i].Position = UDim2.fromScale(uxS, uyS) end
			if i <= #radarRouteDots then
				local uxC, uyC, inC = toRadar(cX, sampleZ)
				radarRouteDots[i].Visible = inC
				if inC then radarRouteDots[i].Position = UDim2.fromScale(uxC, uyC) end
			end
		end

		-- 2) Predictive Rudder Trajectory Arc
		local pxX, pxZ, pxYaw = sx, sz, shipYaw
		local simSpd = math.max(8, math.abs(speed))
		local turnRate = -smoothSteer * 0.42
		for i = 1, #radarPredDots do
			local stepDt = 0.9
			pxYaw += turnRate * stepDt
			pxX += -math.sin(pxYaw) * simSpd * stepDt
			pxZ += -math.cos(pxYaw) * simSpd * stepDt
			local ux, uy, inScope = toRadar(pxX, pxZ)
			radarPredDots[i].Visible = inScope
			if inScope then
				radarPredDots[i].Position = UDim2.fromScale(ux, uy)
				radarPredDots[i].BackgroundTransparency = 0.1 + i * 0.12
			end
		end

		-- 3) True-Scale Hazards (Reefs, Large Structures, Sea Mines) + Proximity Danger Ring
		local hIdx = 0
		local minHazardDist = 999
		local function pushHazard(wx: number, wz: number, rad: number, col: Color3)
			local dWorld = math.sqrt((wx - sx) * (wx - sx) + (wz - sz) * (wz - sz))
			if dWorld < minHazardDist then minHazardDist = dWorld end
			if dWorld > range + rad or hIdx >= #radarHazardDots then return end
			local ux, uy, inScope = toRadar(wx, wz)
			if inScope then
				hIdx += 1
				local d = radarHazardDots[hIdx]
				local szPx = math.clamp(math.floor(rad * 2 * pxPerStud + 0.5), 7, 26)
				d.Size = UDim2.fromOffset(szPx, szPx)
				d.BackgroundColor3 = col
				d.Position = UDim2.fromScale(ux, uy)
				d.Visible = true
			end
		end

		for _, r in ipairs(RouteCourse.Reefs) do
			if math.abs(r.Z - sz) < range + 40 then
				pushHazard(r.X, r.Z, r.Radius, if r.Kind == "Island" then Color3.fromRGB(246, 198, 92) else Color3.fromRGB(255, 118, 52))
			end
		end
		if RouteCourse.WorldCircleObstacles then
			for _, obs in ipairs(RouteCourse.WorldCircleObstacles) do
				if math.abs(obs.Z - sz) < range + obs.Radius then
					pushHazard(obs.X, obs.Z, obs.Radius, Color3.fromRGB(132, 168, 214))
				end
			end
		end
		for _, m in ipairs(RouteCourse.SeaMines) do
			if math.abs(m.Z - sz) < range then
				pushHazard(m.X, m.Z, 12, Color3.fromRGB(255, 48, 68))
			end
		end
		for i = hIdx + 1, #radarHazardDots do
			radarHazardDots[i].Visible = false
		end

		-- 4) Salvage & Supply Barrels
		local lIdx = 0
		for _, c in ipairs(RouteCourse.SalvageCrates) do
			if math.abs(c.Z - sz) < range and lIdx < #radarLootDots then
				local ux, uy, inScope = toRadar(c.X, c.Z)
				if inScope then
					lIdx += 1
					radarLootDots[lIdx].BackgroundColor3 = Color3.fromRGB(255, 224, 72)
					radarLootDots[lIdx].Position = UDim2.fromScale(ux, uy)
					radarLootDots[lIdx].Visible = true
				end
			end
		end
		for _, b in ipairs(RouteCourse.SupplyBarrels) do
			if math.abs(b.Z - sz) < range and lIdx < #radarLootDots then
				local ux, uy, inScope = toRadar(b.X, b.Z)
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

		if radarInnerRim then
			if minHazardDist < 95 then
				radarInnerRim.Color = Color3.fromRGB(255, 64, 58)
				radarInnerRim.Transparency = 0.15
			elseif minHazardDist < 165 then
				radarInnerRim.Color = Color3.fromRGB(255, 186, 52)
				radarInnerRim.Transparency = 0.30
			else
				radarInnerRim.Color = Color3.fromRGB(82, 208, 255)
				radarInnerRim.Transparency = 0.55
			end
		end
	end
end)
