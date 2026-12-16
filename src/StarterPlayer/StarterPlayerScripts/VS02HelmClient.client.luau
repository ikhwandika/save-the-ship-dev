--!strict
-- VS02HelmClient (VS-08 Feel Nahkoda): Split Ergonomic Ship Cockpit binding to physical
-- StarterGui.VS02_HelmHUD, Continuous Draggable Engine Telegraph Lever + Boiler Heat Gauge,
-- Dual-View Captain Cam (Wide Bow Chase + [C] Bridge Cockpit), 60 Hz 3D Wheel & Telegraph
-- animation, Captain Ship-Status Diagnostic Pill, Reef Sonar Ping & Ship Horn [H] Steam Puff.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
local rudNeedle = steerDeck:WaitForChild("RudderTrack"):WaitForChild("RudderNeedle") :: Frame
local leftBtn = steerDeck:WaitForChild("Btn_Left") :: TextButton
local rightBtn = steerDeck:WaitForChild("Btn_Right") :: TextButton

local strip = helmRoot:WaitForChild("CaptainStrip") :: Frame
local autoBtn = strip:WaitForChild("AutopilotButton") :: TextButton
local viewBtn = strip:WaitForChild("Btn_View") :: TextButton
local hornBtn = strip:WaitForChild("Btn_Horn") :: TextButton
local exitBtn = strip:WaitForChild("Btn_Close") :: TextButton

local telDeck = helmRoot:WaitForChild("TelegraphDeck") :: Frame
local throttleBadge = telDeck:WaitForChild("ThrottleBadge") :: TextLabel
local heatFill = telDeck:WaitForChild("BoilerHeatTrack"):WaitForChild("HeatFill") :: Frame
local sliderTrack = telDeck:WaitForChild("ThrottleSlider") :: TextButton
local throttleKnob = sliderTrack:WaitForChild("ThrottleKnob") :: Frame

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

local camViewMode: "BowChase" | "BridgeCockpit" = "BowChase"
local wasHelmsman = false
local camCurrentCF = CFrame.identity
local savedCamType: Enum.CameraType = Enum.CameraType.Custom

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

-- Steering buttons
leftBtn.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then buttonSteer = -1; sendHelmInput() end
end)
rightBtn.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then buttonSteer = 1; sendHelmInput() end
end)
local function releaseSteer(i: InputObject)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then buttonSteer = 0; sendHelmInput() end
end
leftBtn.InputEnded:Connect(releaseSteer)
rightBtn.InputEnded:Connect(releaseSteer)

-- Captain Action Strip
autoBtn.Activated:Connect(function() if isHelmsman() then autopilotRemote:FireServer() end end)
viewBtn.Activated:Connect(function()
	camViewMode = if camViewMode == "BowChase" then "BridgeCockpit" else "BowChase"
	local lbl = viewBtn:FindFirstChild("Label", true)
	if lbl and lbl:IsA("TextLabel") then
		lbl.Text = if camViewMode == "BowChase" then "VIEW [C]" else "COCKPIT"
	end
end)
hornBtn.Activated:Connect(function() if isHelmsman() then hornRemote:FireServer() end end)
exitBtn.Activated:Connect(function() if isHelmsman() then leaveRemote:FireServer() end end)

-- Keyboard Controls (A/D steer, W/S smooth throttle, F autopilot, C camera view, H horn, X leave)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not isHelmsman() then return end
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		keySteer = -1; sendHelmInput()
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		keySteer = 1; sendHelmInput()
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		keyThrottleDir = 1
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		keyThrottleDir = -1
	elseif input.KeyCode == Enum.KeyCode.F then
		autopilotRemote:FireServer()
	elseif input.KeyCode == Enum.KeyCode.C then
		camViewMode = if camViewMode == "BowChase" then "BridgeCockpit" else "BowChase"
	elseif input.KeyCode == Enum.KeyCode.H then
		hornRemote:FireServer()
	elseif input.KeyCode == Enum.KeyCode.X then
		leaveRemote:FireServer()
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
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

	-- 1. Toggle Helm Cockpit & Auto-Hide ToolHUD + Captain Grip Animation
	helmRoot.Visible = holding
	if not toolGui then toolGui = playerGui:FindFirstChild("VS05_ToolHUD") :: ScreenGui? end
	if toolGui then toolGui.Enabled = not holding end

	if holding and not wasHelmsman then
		wasHelmsman = true
		throttleFrac = tonumber(workspace:GetAttribute("VS08_ThrottleFrac")) or 0.75
		if cam then
			savedCamType = cam.CameraType
			camCurrentCF = cam.CFrame
		end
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
		if cam and cam.CameraType == Enum.CameraType.Scriptable and workspace:GetAttribute("VS07_PONRActive") ~= true then
			cam.CameraType = savedCamType
			TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FieldOfView = 70 }):Play()
		end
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
		for _, panel in ipairs({ steerDeck, strip, telDeck }) do
			local sc = panel:FindFirstChildOfClass("UIScale")
			if sc then sc.Scale = s end
		end
	end

	-- 4. Update Cockpit UI Readouts (Slider Knob, Boiler Heat, Rudder Bar, Heading Pill, Diagnostic Banner!)
	local yFrac = math.clamp((1.3 - throttleFrac) / 2.3, 0, 1)
	throttleKnob.Position = UDim2.fromScale(0.5, 0.08 + yFrac * 0.84)
	local zName, zCol = getThrottleZone(throttleFrac)
	throttleBadge.Text = string.format("%s • %d%%", zName, math.floor(throttleFrac * 100 + 0.5))
	throttleBadge.TextColor3 = zCol

	local heat = tonumber(workspace:GetAttribute("VS08_BoilerHeat")) or 0
	heatFill.Size = UDim2.fromScale(1, math.clamp(heat / 100, 0, 1))
	heatFill.BackgroundColor3 = if heat >= 75 then Color3.fromRGB(246, 46, 42) elseif heat >= 40 then Color3.fromRGB(255, 146, 36) else Color3.fromRGB(255, 206, 62)

	local smoothSteer = tonumber(workspace:GetAttribute("VS08_SmoothSteer")) or 0
	rudNeedle.Position = UDim2.fromScale(0.5 + smoothSteer * 0.44, 0.5)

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
		diagLbl.Text = string.format("🚨 FLOODING CRITICAL (%d%%)! PRESS [F] AUTO & PATCH!", math.floor(waterPct))
	elseif engFailed then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(204, 44, 38)
		diagLbl.Text = "⚠ ENGINE BROKEN! SPEED -85% — CREW REPAIR BOILER!"
	elseif krakenFactor < 0.99 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(168, 28, 48)
		diagLbl.Text = "🐙 KRAKEN GRIPPING HULL! SPEED REDUCED — SHOOT IT!"
	elseif reefWarn ~= 0 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(218, 124, 24)
		diagLbl.Text = if reefWarn < 0 then "⚠ REEF AHEAD (LEFT)! STEER RIGHT [D] ▶" else "⚠ REEF AHEAD (RIGHT)! ◀ STEER LEFT [A]"
		if (now - lastSonarPingAt) >= 1.2 then
			lastSonarPingAt = now
			Sfx.play("ui_click", nil, 0.02)
		end
	elseif heat >= 80 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(224, 62, 28)
		diagLbl.Text = string.format("🔥 BOILER OVERHEATING (%d%%)! PULL LEVER DOWN [S]!", math.floor(heat))
	elseif activeBreaches > 0 and waterPct >= 15 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(36, 112, 198)
		diagLbl.Text = string.format("⚠ HULL LEAK BELOW (%d%% WATER)! PRESS [F] AUTO & PATCH!", math.floor(waterPct))
	elseif math.abs(throttleFrac) < 0.05 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(186, 134, 24)
		diagLbl.Text = "⏸ THROTTLE AT STOP — DRAG LEVER UP [W] TO SAIL!"
	elseif autoLeft > 0.1 then
		diagPill.Visible = true
		diagPill.BackgroundColor3 = Color3.fromRGB(30, 144, 178)
		diagLbl.Text = string.format("🧭 AUTOPILOT HOLDING COURSE (%.0fs)", autoLeft)
	else
		diagPill.Visible = false
	end

	-- 5. Dual-View Captain Cam (1 - exp(-6 * dt) smoothing + Speed FOV 66->74!)
	if cam and root and workspace:GetAttribute("VS07_PONRActive") ~= true then
		cam.CameraType = Enum.CameraType.Scriptable
		local smoothT = 1 - math.exp(-6.5 * dt)
		local goalCF: CFrame
		local targetFov: number
		if camViewMode == "BowChase" then
			-- Cleanly ABOVE Bridge roof beam (Y = 44, Z = -18) for 100% unobstructed bow & open ocean!
			local camPos = root.CFrame:PointToWorldSpace(Vector3.new(smoothSteer * 5, 44, -18))
			local lookAt = root.CFrame:PointToWorldSpace(Vector3.new(smoothSteer * 20, 12, -125))
			goalCF = CFrame.lookAt(camPos, lookAt)
			targetFov = 66 + math.clamp(speed / 22, 0, 1) * 8
		else
			-- Bridge Cockpit Over-Shoulder View looking over spinning 3D wheel & window
			local camPos = root.CFrame:PointToWorldSpace(Vector3.new(0, 30.2, 12.2))
			local lookAt = root.CFrame:PointToWorldSpace(Vector3.new(smoothSteer * 8, 25.5, -55))
			goalCF = CFrame.lookAt(camPos, lookAt)
			targetFov = 64 + math.clamp(speed / 22, 0, 1) * 5
		end
		camCurrentCF = camCurrentCF:Lerp(goalCF, smoothT)
		cam.CFrame = camCurrentCF
		cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, dt * 6)
	end
end)
