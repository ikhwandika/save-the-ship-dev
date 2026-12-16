--!strict
-- VS05MiniGameClient (CR-06): Hybrid 3D-First Tactile Repair System.
-- Features: Side-Angle Repair Camera tween framing avatar hands + tool + 3D crisis object,
-- trauma^2 camera shake, 5 non-generic tactile mini-games (Shrinking-Ring Nail Slam,
-- Pressure Gauge Hold & Release, Live Voltage Breaker Flip, Valve Crank Momentum,
-- Over-the-Shoulder 3D Foam Sweep), and light slapstick miss hazards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS05_MiniGameState") :: RemoteEvent
local stepRemote = remotes:WaitForChild("VS05_MiniGameStep") :: RemoteEvent

-- Active session state
local activeKind = ""
local activeStationPart: BasePart? = nil
local progress = 0
local lastPulseAt = 0
local lastStepAt = 0

-- Camera & Game-Feel state
local camActive = false
local camBlend = 0
local trauma = 0
local shakeClock = 0
local prevAutoRotate = true
local flashOverlayAlpha = 0
local flashOverlayColor = Color3.fromRGB(255, 255, 255)

-- Per-mode runtime state
local nailRingScale = 1.0 -- shrinks 1.0 -> 0.15
local nailCount = 0

local engineHold = false
local engineHeat = 0.0
local engineTickAcc = 0.0
local engineCooldownUntil = 0.0
local engineOverheats = 0

local elecIdx = 1
local elecVolt = 0.5
local elecDir = 1

local pumpRpm = 0.0
local pumpTickAcc = 0.0
local pumpWheelAngle = 0.0
local pumpJamUntil = 0.0

-- UI References for RenderStepped updates
local uiNailRing: Frame? = nil
local uiNailStroke: UIStroke? = nil
local uiNailCountLbl: TextLabel? = nil
local uiEngineHeatFill: Frame? = nil
local uiEngineHeatLbl: TextLabel? = nil
local uiEngineBtn: TextButton? = nil
local uiElecNeedle: Frame? = nil
local uiPumpWheel: Frame? = nil
local uiPumpRpmFill: Frame? = nil
local uiPumpRpmLbl: TextLabel? = nil

-- Root ScreenGui (positioned cleanly on lower-right so center-left showcases avatar + 3D object)
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS05_MiniGameHUD"
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 10
screenGui.Enabled = false
screenGui.Parent = playerGui
UIManager.RegisterScreenGui(screenGui)

-- Subtle full-screen slapstick flash (splash blue / steam white / zap cyan)
local flashFrame = Instance.new("Frame")
flashFrame.Name = "HazardFlash"
flashFrame.Size = UDim2.fromScale(1, 1)
flashFrame.BackgroundColor3 = Color3.new(1, 1, 1)
flashFrame.BackgroundTransparency = 1
flashFrame.BorderSizePixel = 0
flashFrame.ZIndex = 0
flashFrame.Parent = screenGui

local mgModal = UITheme.CreateLightGlassModal("HUD_MiniGame", "REPAIR", 330, 210, UITheme.Colors.GlossOrange, UITheme.Colors.GlossOrangeBot)
local panel = mgModal.Root
panel.AnchorPoint = Vector2.new(1, 1)
panel.Position = UDim2.new(1, -24, 1, -82)
panel.Parent = screenGui

local titleLabel = mgModal.HeaderTitle
local closeBtn = mgModal.CloseButton

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -24, 0, 14)
barBg.Position = UDim2.fromOffset(12, 22)
barBg.BackgroundColor3 = UITheme.Colors.TrackNavy
barBg.BorderSizePixel = 0
barBg.Parent = mgModal.Body
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 7)
UITheme.AddStroke(barBg, UITheme.Colors.White, 2)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = UITheme.Colors.White
barFill.BorderSizePixel = 0
barFill.Parent = barBg
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 7)
UITheme.AddGradient(barFill, UITheme.Colors.GlossGreen, UITheme.Colors.GlossGreenBot, 90)

local hintLabel = Instance.new("TextLabel")
hintLabel.Size = UDim2.new(1, -24, 0, 18)
hintLabel.Position = UDim2.fromOffset(12, 40)
hintLabel.BackgroundTransparency = 1
hintLabel.TextColor3 = UITheme.Colors.InkNavy
hintLabel.Font = UITheme.Fonts.Data
hintLabel.TextSize = 12
hintLabel.TextXAlignment = Enum.TextXAlignment.Left
hintLabel.Text = ""
hintLabel.Parent = mgModal.Body

local workArea = Instance.new("Frame")
workArea.Name = "WorkArea"
workArea.Size = UDim2.new(1, -24, 0, 128)
workArea.Position = UDim2.fromOffset(12, 62)
workArea.BackgroundTransparency = 1
workArea.Parent = mgModal.Body

-- Toast GUI (Need Tool + Slapstick Miss Feedback)
local needToastGui = Instance.new("ScreenGui")
needToastGui.Name = "VS05_NeedToolToastHUD"
needToastGui.ResetOnSpawn = false
needToastGui.DisplayOrder = 15
needToastGui.Parent = playerGui

local needToast = Instance.new("TextLabel")
needToast.Name = "NeedToolToast"
needToast.Size = UDim2.fromOffset(360, 36)
needToast.AnchorPoint = Vector2.new(0.5, 1)
needToast.Position = UDim2.new(0.5, 0, 1, -82)
needToast.BackgroundColor3 = Color3.fromRGB(168, 52, 46)
needToast.BackgroundTransparency = 0.08
needToast.TextColor3 = Color3.new(1, 1, 1)
needToast.Font = Enum.Font.GothamBold
needToast.TextSize = 14
needToast.Visible = false
needToast.Parent = needToastGui
Instance.new("UICorner", needToast).CornerRadius = UDim.new(0, 10)
local needToastToken = 0

local function showToast(text: string, color: Color3?, duration: number?)
	needToastToken += 1
	local myToken = needToastToken
	needToast.Text = text
	needToast.BackgroundColor3 = color or Color3.fromRGB(168, 52, 46)
	needToast.Visible = true
	task.delay(duration or 2.2, function()
		if needToastToken == myToken then
			needToast.Visible = false
		end
	end)
end

local function addTrauma(amount: number)
	trauma = math.min(1.0, trauma + amount)
end

local function triggerFlash(color: Color3, alpha: number)
	flashOverlayColor = color
	flashOverlayAlpha = math.clamp(alpha, 0, 0.55)
end

local function estimateGain(kind: string, q: string): number
	if q == "Tick" then
		return 18
	end
	if kind == "Patch" then
		return if q == "Good" then 34 else 18
	elseif kind == "Engine" then
		return if q == "Good" then 24 else 14
	elseif kind == "Pump" then
		return if q == "Good" then 22 else 12
	end
	return 34
end

local function refreshHeader()
	barFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	titleLabel.Text = string.format("%s  (%d%%)", string.upper(activeKind), math.floor(progress + 0.5))
	hintLabel.Text = if activeKind == "Patch"
		then "Tap / SPACE when ring enters GOLD zone!"
		elseif activeKind == "Engine" then "HOLD to crank — release before RED overheat!"
		elseif activeKind == "Electrical" then "Flip breaker when voltage is in GREEN!"
		elseif activeKind == "Pump" then "Tap rhythmically to hold RPM in GREEN!"
		else ""
end

local function fireStep(q: string)
	local now = os.clock()
	if now - lastStepAt < 0.07 then
		return
	end
	lastStepAt = now
	if now - lastPulseAt >= 0.12 then
		lastPulseAt = now
		localPlayer:SetAttribute("VS05_ToolPulse", activeKind .. "|" .. tostring(now))
	end
	addTrauma(if q == "Good" then 0.28 else 0.14)
	progress = math.min(99, progress + estimateGain(activeKind, q))
	refreshHeader()
	stepRemote:FireServer("Hit", q)
end

local function fireMiss(reason: string, isSevere: boolean?)
	local now = os.clock()
	if now - lastStepAt < 0.12 then
		return
	end
	lastStepAt = now
	addTrauma(if isSevere then 0.72 else 0.45)
	if activeKind == "Patch" then
		triggerFlash(Color3.fromRGB(80, 195, 255), 0.32)
		showToast("SPLASH! Missed the nail!", Color3.fromRGB(36, 126, 206), 1.0)
	elseif activeKind == "Engine" then
		triggerFlash(Color3.fromRGB(255, 235, 220), 0.42)
		showToast("STEAM OVERHEAT! Release sooner!", Color3.fromRGB(214, 72, 42), 1.3)
	elseif activeKind == "Electrical" then
		triggerFlash(Color3.fromRGB(96, 226, 255), 0.38)
		showToast("ZAP! Wait for GREEN voltage!", Color3.fromRGB(48, 138, 226), 1.0)
	else
		triggerFlash(Color3.fromRGB(255, 196, 86), 0.25)
		showToast("VALVE JAMMED! Keep steady rhythm!", Color3.fromRGB(198, 124, 34), 1.0)
	end
	localPlayer:SetAttribute("VS05_ToolPulse", "Miss|" .. activeKind .. "|" .. tostring(now))
	progress = math.max(0, progress - (if isSevere then 14 else 8))
	refreshHeader()
	stepRemote:FireServer("Miss", reason)
end

local function clearWorkArea()
	for _, child in ipairs(workArea:GetChildren()) do
		child:Destroy()
	end
	uiNailRing = nil
	uiNailStroke = nil
	uiNailCountLbl = nil
	uiEngineHeatFill = nil
	uiEngineHeatLbl = nil
	uiEngineBtn = nil
	uiElecNeedle = nil
	uiPumpWheel = nil
	uiPumpRpmFill = nil
	uiPumpRpmLbl = nil
end

local activePrimaryAction: (() -> ())? = nil
local activeHoldChanged: ((boolean) -> ())? = nil

local function buildModeUI(kind: string)
	clearWorkArea()
	activePrimaryAction = nil
	activeHoldChanged = nil

	if kind == "Patch" then
		-- 1. SHRINKING-RING NAIL SLAM
		nailRingScale = 1.0
		nailCount = 0

		local targetBtn = Instance.new("TextButton")
		targetBtn.Name = "NailTargetBtn"
		targetBtn.Size = UDim2.fromOffset(120, 120)
		targetBtn.AnchorPoint = Vector2.new(0.5, 0.5)
		targetBtn.Position = UDim2.new(0.32, 0, 0.5, 0)
		targetBtn.BackgroundColor3 = UITheme.Colors.TrackNavy
		targetBtn.Text = ""
		targetBtn.AutoButtonColor = false
		targetBtn.Parent = workArea
		Instance.new("UICorner", targetBtn).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(targetBtn, UITheme.Colors.InkNavy, 3)

		-- Gold sweet-spot ring (0.40..0.68 of 120px => ~64px)
		local sweetRing = Instance.new("Frame")
		sweetRing.Size = UDim2.fromOffset(66, 66)
		sweetRing.AnchorPoint = Vector2.new(0.5, 0.5)
		sweetRing.Position = UDim2.fromScale(0.5, 0.5)
		sweetRing.BackgroundColor3 = Color3.fromRGB(255, 204, 48)
		sweetRing.BackgroundTransparency = 0.65
		sweetRing.BorderSizePixel = 0
		sweetRing.Parent = targetBtn
		Instance.new("UICorner", sweetRing).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(sweetRing, Color3.fromRGB(255, 214, 72), 3)

		-- Center nail head
		local nailHead = Instance.new("Frame")
		nailHead.Size = UDim2.fromOffset(22, 22)
		nailHead.AnchorPoint = Vector2.new(0.5, 0.5)
		nailHead.Position = UDim2.fromScale(0.5, 0.5)
		nailHead.BackgroundColor3 = Color3.fromRGB(215, 224, 236)
		nailHead.BorderSizePixel = 0
		nailHead.Parent = targetBtn
		Instance.new("UICorner", nailHead).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(nailHead, UITheme.Colors.InkNavy, 2)

		-- Shrinking rhythm ring
		local shrink = Instance.new("Frame")
		shrink.Name = "ShrinkRing"
		shrink.Size = UDim2.fromScale(1, 1)
		shrink.AnchorPoint = Vector2.new(0.5, 0.5)
		shrink.Position = UDim2.fromScale(0.5, 0.5)
		shrink.BackgroundTransparency = 1
		shrink.BorderSizePixel = 0
		shrink.Parent = targetBtn
		Instance.new("UICorner", shrink).CornerRadius = UDim.new(1, 0)
		local st = UITheme.AddStroke(shrink, Color3.fromRGB(255, 255, 255), 4)
		uiNailRing = shrink
		uiNailStroke = st

		local infoLbl = Instance.new("TextLabel")
		infoLbl.Size = UDim2.new(0.48, 0, 0, 44)
		infoLbl.Position = UDim2.new(0.52, 0, 0, 14)
		infoLbl.BackgroundTransparency = 1
		infoLbl.Font = UITheme.Fonts.Display
		infoLbl.TextSize = 15
		infoLbl.TextColor3 = UITheme.Colors.InkNavy
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.Text = "NAILS: 0 / 3"
		infoLbl.Parent = workArea
		uiNailCountLbl = infoLbl

		local slamBtn = UITheme.MakeGlossyButton("SlamBtn", "SLAM! [SPACE]", "Orange", UDim2.new(0.46, 0, 0, 48), 13)
		slamBtn.Position = UDim2.new(0.52, 0, 0, 66)
		slamBtn.Parent = workArea

		local function doNailSlam()
			if nailRingScale >= 0.34 and nailRingScale <= 0.72 then
				nailCount += 1
				if uiNailCountLbl then
					uiNailCountLbl.Text = string.format("NAILS: %d / 3", math.min(3, nailCount))
				end
				nailRingScale = 1.0
				fireStep("Good")
			else
				nailRingScale = 1.0
				fireMiss("Slip", false)
			end
		end
		targetBtn.Activated:Connect(doNailSlam)
		slamBtn.Activated:Connect(doNailSlam)
		activePrimaryAction = doNailSlam

	elseif kind == "Engine" then
		-- 2. PRESSURE GAUGE HOLD & RELEASE
		engineHold = false
		engineHeat = 0.1
		engineTickAcc = 0
		engineCooldownUntil = 0
		engineOverheats = 0

		local gaugeLbl = Instance.new("TextLabel")
		gaugeLbl.Size = UDim2.new(1, 0, 0, 18)
		gaugeLbl.Position = UDim2.fromOffset(0, 2)
		gaugeLbl.BackgroundTransparency = 1
		gaugeLbl.Font = UITheme.Fonts.Display
		gaugeLbl.TextSize = 12
		gaugeLbl.TextColor3 = UITheme.Colors.InkNavy
		gaugeLbl.TextXAlignment = Enum.TextXAlignment.Left
		gaugeLbl.Text = "BOILER PRESSURE: SAFE"
		gaugeLbl.Parent = workArea
		uiEngineHeatLbl = gaugeLbl

		local gaugeBg = Instance.new("Frame")
		gaugeBg.Size = UDim2.new(1, 0, 0, 28)
		gaugeBg.Position = UDim2.fromOffset(0, 24)
		gaugeBg.BackgroundColor3 = UITheme.Colors.TrackNavy
		gaugeBg.BorderSizePixel = 0
		gaugeBg.Parent = workArea
		Instance.new("UICorner", gaugeBg).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(gaugeBg, UITheme.Colors.InkNavy, 2)

		-- Red danger zone at right 24%
		local dangerZone = Instance.new("Frame")
		dangerZone.Size = UDim2.fromScale(0.24, 1)
		dangerZone.Position = UDim2.fromScale(0.76, 0)
		dangerZone.BackgroundColor3 = Color3.fromRGB(232, 62, 54)
		dangerZone.BackgroundTransparency = 0.45
		dangerZone.BorderSizePixel = 0
		dangerZone.Parent = gaugeBg
		Instance.new("UICorner", dangerZone).CornerRadius = UDim.new(0, 8)

		local heatFill = Instance.new("Frame")
		heatFill.Size = UDim2.fromScale(0.1, 1)
		heatFill.BackgroundColor3 = Color3.fromRGB(58, 206, 118)
		heatFill.BorderSizePixel = 0
		heatFill.Parent = gaugeBg
		Instance.new("UICorner", heatFill).CornerRadius = UDim.new(0, 8)
		uiEngineHeatFill = heatFill

		local holdBtn = UITheme.MakeGlossyButton("HoldWrenchBtn", "HOLD TO WRENCH [SPACE]", "Blue", UDim2.new(1, 0, 0, 56), 14)
		holdBtn.Position = UDim2.fromOffset(0, 64)
		holdBtn.Parent = workArea
		uiEngineBtn = holdBtn

		local function setHold(v: boolean)
			engineHold = v
		end
		holdBtn.MouseButton1Down:Connect(function() setHold(true) end)
		holdBtn.MouseButton1Up:Connect(function() setHold(false) end)
		holdBtn.MouseLeave:Connect(function() setHold(false) end)
		activeHoldChanged = setHold

	elseif kind == "Electrical" then
		-- 3. LIVE VOLTAGE BREAKER FLIP
		elecIdx = 1
		elecVolt = 0.2
		elecDir = 1

		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, 0, 0, 24)
		track.Position = UDim2.fromOffset(0, 4)
		track.BackgroundColor3 = UITheme.Colors.TrackNavy
		track.BorderSizePixel = 0
		track.Parent = workArea
		Instance.new("UICorner", track).CornerRadius = UDim.new(0, 7)
		UITheme.AddStroke(track, UITheme.Colors.InkNavy, 2)

		local safeZone = Instance.new("Frame")
		safeZone.Size = UDim2.fromScale(0.32, 1)
		safeZone.Position = UDim2.fromScale(0.34, 0)
		safeZone.BackgroundColor3 = Color3.fromRGB(52, 206, 118)
		safeZone.BorderSizePixel = 0
		safeZone.Parent = track

		local needle = Instance.new("Frame")
		needle.Size = UDim2.new(0, 8, 1, 6)
		needle.Position = UDim2.new(0.2, -4, 0, -3)
		needle.BackgroundColor3 = Color3.fromRGB(255, 232, 72)
		needle.BorderSizePixel = 0
		needle.Parent = track
		Instance.new("UICorner", needle).CornerRadius = UDim.new(0, 3)
		uiElecNeedle = needle

		local switches: { { Btn: TextButton, Handle: Frame } } = {}
		local function refreshSwitches()
			for i, sw in ipairs(switches) do
				local done = i < elecIdx
				local isCur = i == elecIdx
				sw.Btn.BackgroundColor3 = if done
					then Color3.fromRGB(46, 178, 102)
					elseif isCur then Color3.fromRGB(246, 174, 38)
					else Color3.fromRGB(48, 62, 86)
				sw.Handle.Position = if done then UDim2.new(0.5, -24, 0, 8) else UDim2.new(0.5, -24, 1, -30)
				sw.Btn.Text = if done then "ON" elseif isCur then "FLIP!" else "OFF"
			end
		end

		local function flipCurrent()
			if elecVolt >= 0.32 and elecVolt <= 0.68 then
				elecIdx += 1
				refreshSwitches()
				fireStep("Good")
			else
				fireMiss("Zap", false)
			end
		end

		for i = 1, 3 do
			local swBtn = Instance.new("TextButton")
			swBtn.Name = "Breaker_" .. tostring(i)
			swBtn.Size = UDim2.fromOffset(92, 82)
			swBtn.Position = UDim2.fromOffset((i - 1) * 106, 38)
			swBtn.BackgroundColor3 = Color3.fromRGB(48, 62, 86)
			swBtn.TextColor3 = Color3.new(1, 1, 1)
			swBtn.Font = UITheme.Fonts.Display
			swBtn.TextSize = 14
			swBtn.Text = "OFF"
			swBtn.Parent = workArea
			Instance.new("UICorner", swBtn).CornerRadius = UDim.new(0, 12)
			UITheme.AddStroke(swBtn, UITheme.Colors.InkNavy, 2)

			local handle = Instance.new("Frame")
			handle.Size = UDim2.fromOffset(48, 22)
			handle.Position = UDim2.new(0.5, -24, 1, -30)
			handle.BackgroundColor3 = Color3.fromRGB(242, 248, 255)
			handle.BorderSizePixel = 0
			handle.Parent = swBtn
			Instance.new("UICorner", handle).CornerRadius = UDim.new(0, 6)

			swBtn.Activated:Connect(function()
				if i == elecIdx then
					flipCurrent()
				end
			end)
			table.insert(switches, { Btn = swBtn, Handle = handle })
		end
		refreshSwitches()
		activePrimaryAction = flipCurrent

	elseif kind == "Pump" then
		-- 4. VALVE CRANK MOMENTUM
		pumpRpm = 0.25
		pumpTickAcc = 0
		pumpWheelAngle = 0
		pumpJamUntil = 0

		local wheel = Instance.new("Frame")
		wheel.Name = "ValveWheel"
		wheel.Size = UDim2.fromOffset(92, 92)
		wheel.AnchorPoint = Vector2.new(0.5, 0.5)
		wheel.Position = UDim2.fromOffset(56, 64)
		wheel.BackgroundColor3 = Color3.fromRGB(224, 62, 54)
		wheel.BorderSizePixel = 0
		wheel.Parent = workArea
		Instance.new("UICorner", wheel).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(wheel, UITheme.Colors.InkNavy, 3)

		local spokeH = Instance.new("Frame")
		spokeH.Size = UDim2.new(0.82, 0, 0, 12)
		spokeH.AnchorPoint = Vector2.new(0.5, 0.5)
		spokeH.Position = UDim2.fromScale(0.5, 0.5)
		spokeH.BackgroundColor3 = Color3.fromRGB(255, 226, 220)
		spokeH.BorderSizePixel = 0
		spokeH.Parent = wheel

		local spokeV = Instance.new("Frame")
		spokeV.Size = UDim2.new(0, 12, 0.82, 0)
		spokeV.AnchorPoint = Vector2.new(0.5, 0.5)
		spokeV.Position = UDim2.fromScale(0.5, 0.5)
		spokeV.BackgroundColor3 = Color3.fromRGB(255, 226, 220)
		spokeV.BorderSizePixel = 0
		spokeV.Parent = wheel
		uiPumpWheel = wheel

		local rpmLbl = Instance.new("TextLabel")
		rpmLbl.Size = UDim2.new(0.58, 0, 0, 18)
		rpmLbl.Position = UDim2.new(0.40, 0, 0, 6)
		rpmLbl.BackgroundTransparency = 1
		rpmLbl.Font = UITheme.Fonts.Display
		rpmLbl.TextSize = 12
		rpmLbl.TextColor3 = UITheme.Colors.InkNavy
		rpmLbl.TextXAlignment = Enum.TextXAlignment.Left
		rpmLbl.Text = "RPM: LOW"
		rpmLbl.Parent = workArea
		uiPumpRpmLbl = rpmLbl

		local rpmBg = Instance.new("Frame")
		rpmBg.Size = UDim2.new(0.58, 0, 0, 24)
		rpmBg.Position = UDim2.new(0.40, 0, 0, 28)
		rpmBg.BackgroundColor3 = UITheme.Colors.TrackNavy
		rpmBg.BorderSizePixel = 0
		rpmBg.Parent = workArea
		Instance.new("UICorner", rpmBg).CornerRadius = UDim.new(0, 7)
		UITheme.AddStroke(rpmBg, UITheme.Colors.InkNavy, 2)

		local sweet = Instance.new("Frame")
		sweet.Size = UDim2.fromScale(0.44, 1)
		sweet.Position = UDim2.fromScale(0.44, 0)
		sweet.BackgroundColor3 = Color3.fromRGB(52, 206, 118)
		sweet.BackgroundTransparency = 0.55
		sweet.BorderSizePixel = 0
		sweet.Parent = rpmBg

		local rpmFill = Instance.new("Frame")
		rpmFill.Size = UDim2.fromScale(0.25, 1)
		rpmFill.BackgroundColor3 = Color3.fromRGB(59, 164, 232)
		rpmFill.BorderSizePixel = 0
		rpmFill.Parent = rpmBg
		Instance.new("UICorner", rpmFill).CornerRadius = UDim.new(0, 7)
		uiPumpRpmFill = rpmFill

		local crankBtn = UITheme.MakeGlossyButton("CrankBtn", "CRANK! [SPACE]", "Blue", UDim2.new(0.58, 0, 0, 52), 13)
		crankBtn.Position = UDim2.new(0.40, 0, 0, 64)
		crankBtn.Parent = workArea

		local function doCrank()
			local now = os.clock()
			if now < pumpJamUntil then
				return
			end
			pumpRpm += 0.24
			addTrauma(0.10)
			localPlayer:SetAttribute("VS05_ToolPulse", "Pump|" .. tostring(now))
			if pumpRpm >= 0.98 then
				pumpRpm = 0.30
				pumpJamUntil = now + 0.55
				fireMiss("Jam", false)
			end
		end
		crankBtn.Activated:Connect(doCrank)
		activePrimaryAction = doCrank
	end
end

local function stopSideCamera()
	if not camActive then
		return
	end
	camActive = false
	camBlend = 0
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum.AutoRotate = prevAutoRotate
	end
end

local function closeOverlay(notifyServer: boolean)
	local wasOpen = screenGui.Enabled or camActive
	screenGui.Enabled = false
	engineHold = false
	activeKind = ""
	activeStationPart = nil
	activePrimaryAction = nil
	activeHoldChanged = nil
	clearWorkArea()
	localPlayer:SetAttribute("VS05_RepairLoop", "")
	stopSideCamera()
	if wasOpen then
		UIManager.NotifyModalClosed("MiniGame")
		if notifyServer then
			stepRemote:FireServer("Cancel")
		end
	end
end

UIManager.RegisterModal("MiniGame", function()
	closeOverlay(true)
end)

closeBtn.Activated:Connect(function()
	closeOverlay(true)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not screenGui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		closeOverlay(true)
		return
	end
	if input.KeyCode == Enum.KeyCode.Space and not processed then
		if activeHoldChanged then
			activeHoldChanged(true)
		elseif activePrimaryAction then
			activePrimaryAction()
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Space and activeHoldChanged then
		activeHoldChanged(false)
	end
end)

stateRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Action == "NeedTool" then
		showToast(string.format("Need %s! Grab at Tool Rack (Lower Bow)", tostring(payload.RequiredTool or "Tool")), Color3.fromRGB(168, 52, 46), 2.4)
	elseif payload.Action == "Open" then
		local kind = tostring(payload.Kind or "Patch")
		-- 5. Fire uses Over-the-Shoulder 3D Foam Sweep (no 2D modal box!)
		if kind == "Fire" then
			showToast("AIM & HOLD [LMB / F / SPRAY] ON FIRE!", Color3.fromRGB(224, 92, 38), 2.2)
			stepRemote:FireServer("Cancel")
			return
		end

		activeKind = kind
		activeStationPart = if typeof(payload.StationPart) == "Instance" and payload.StationPart:IsA("BasePart")
			then payload.StationPart
			else nil
		progress = payload.Progress or 0
		buildModeUI(activeKind)
		refreshHeader()
		screenGui.Enabled = true
		UIManager.NotifyModalOpened("MiniGame")

		-- Start attached tool/hand repair loop & side-angle camera
		localPlayer:SetAttribute("VS05_RepairLoop", activeKind)
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			prevAutoRotate = hum.AutoRotate
			hum.AutoRotate = false
		end
		camActive = (activeStationPart ~= nil)
		camBlend = 0
	elseif payload.Action == "Update" then
		progress = payload.Progress or progress
		refreshHeader()
	elseif payload.Action == "Complete" then
		addTrauma(0.35)
		localPlayer:SetAttribute("VS05_ToolPulse", "Complete|" .. activeKind .. "|" .. tostring(os.clock()))
		closeOverlay(false)
	elseif payload.Action == "Close" then
		closeOverlay(false)
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	-- Decay screen hazard flash
	if flashOverlayAlpha > 0 then
		flashOverlayAlpha = math.max(0, flashOverlayAlpha - dt * 1.6)
		flashFrame.BackgroundColor3 = flashOverlayColor
		flashFrame.BackgroundTransparency = 1 - flashOverlayAlpha
	elseif flashFrame.BackgroundTransparency < 1 then
		flashFrame.BackgroundTransparency = 1
	end

	-- Decay camera trauma^2 shake
	if trauma > 0 then
		trauma = math.max(0, trauma - dt * 2.2)
		shakeClock += dt * 34
	end

	if not screenGui.Enabled then
		return
	end

	local char = localPlayer.Character
	if char and char:GetAttribute("VS01_Ragdolled") == true then
		closeOverlay(true)
		return
	end

	-- Side-Angle Repair Camera + Avatar facing the 3D crisis object
	if camActive and activeStationPart and activeStationPart.Parent and char then
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = Workspace.CurrentCamera
		if hrp and cam then
			local targetPos = activeStationPart.Position
			local flatDir = Vector3.new(targetPos.X - hrp.Position.X, 0, targetPos.Z - hrp.Position.Z)
			if flatDir.Magnitude > 0.25 then
				local unitDir = flatDir.Unit
				local desiredRoot = CFrame.lookAt(hrp.Position, hrp.Position + unitDir)
				hrp.CFrame = hrp.CFrame:Lerp(desiredRoot, math.min(1, dt * 12))

				local sideDir = unitDir:Cross(Vector3.yAxis)
				if sideDir.Magnitude < 0.01 then
					sideDir = Vector3.xAxis
				else
					sideDir = sideDir.Unit
				end

				local mid = hrp.Position:Lerp(targetPos, 0.42)
				local camPos = mid + sideDir * 7.2 + Vector3.new(0, 2.0, 0) - unitDir * 1.4
				local lookAt = mid + Vector3.new(0, 0.55, 0)
				local goalCF = CFrame.lookAt(camPos, lookAt)

				if trauma > 0 then
					local s = trauma * trauma
					goalCF *= CFrame.new(math.sin(shakeClock * 1.7) * 0.35 * s, math.cos(shakeClock * 2.3) * 0.28 * s, 0)
						* CFrame.Angles(0, 0, math.sin(shakeClock * 1.3) * 0.04 * s)
				end

				cam.CameraType = Enum.CameraType.Scriptable
				camBlend = math.min(1, camBlend + dt * 5.5)
				cam.CFrame = cam.CFrame:Lerp(goalCF, math.min(1, dt * 10 + (1 - camBlend) * 0.15))
			end
		end
	end

	-- Per-mode simulation
	if activeKind == "Patch" and uiNailRing then
		nailRingScale -= dt * 0.72
		if nailRingScale <= 0.16 then
			nailRingScale = 1.0
		end
		uiNailRing.Size = UDim2.fromScale(nailRingScale, nailRingScale)
		if uiNailStroke then
			local inSweet = nailRingScale >= 0.34 and nailRingScale <= 0.72
			uiNailStroke.Color = if inSweet then Color3.fromRGB(255, 220, 62) else Color3.fromRGB(255, 255, 255)
		end

	elseif activeKind == "Engine" and uiEngineHeatFill then
		local now = os.clock()
		local cooling = now < engineCooldownUntil
		if engineHold and not cooling then
			engineHeat = math.min(1.0, engineHeat + dt * 0.56)
			engineTickAcc += dt
			if engineTickAcc >= 0.30 then
				engineTickAcc = 0
				fireStep("Tick")
			end
			if engineHeat >= 0.99 then
				engineHold = false
				engineHeat = 0.25
				engineTickAcc = 0
				engineOverheats += 1
				engineCooldownUntil = now + 0.85
				fireMiss("Overheat", true)
			end
		else
			engineHeat = math.max(0.06, engineHeat - dt * 0.82)
			engineTickAcc = 0
		end
		uiEngineHeatFill.Size = UDim2.fromScale(engineHeat, 1)
		local inDanger = engineHeat >= 0.76
		uiEngineHeatFill.BackgroundColor3 = if cooling
			then Color3.fromRGB(160, 175, 195)
			elseif inDanger then Color3.fromRGB(238, 66, 54)
			elseif engineHeat >= 0.55 then Color3.fromRGB(246, 178, 42)
			else Color3.fromRGB(58, 206, 118)
		if uiEngineHeatLbl then
			uiEngineHeatLbl.Text = if cooling
				then "COOLING STEAM..."
				elseif inDanger then "DANGER! RELEASE NOW!"
				else "BOILER PRESSURE: SAFE"
		end

	elseif activeKind == "Electrical" and uiElecNeedle then
		elecVolt += elecDir * dt * 1.55
		if elecVolt >= 0.96 then
			elecVolt = 0.96
			elecDir = -1
		elseif elecVolt <= 0.04 then
			elecVolt = 0.04
			elecDir = 1
		end
		uiElecNeedle.Position = UDim2.new(elecVolt, -4, 0, -3)

	elseif activeKind == "Pump" and uiPumpRpmFill then
		local now = os.clock()
		local jammed = now < pumpJamUntil
		pumpRpm = math.max(0.05, pumpRpm - dt * 0.36)
		if uiPumpWheel then
			pumpWheelAngle = (pumpWheelAngle + dt * (60 + pumpRpm * 520)) % 360
			uiPumpWheel.Rotation = pumpWheelAngle
		end
		uiPumpRpmFill.Size = UDim2.fromScale(math.clamp(pumpRpm, 0.05, 1), 1)
		local inSweet = not jammed and pumpRpm >= 0.44 and pumpRpm <= 0.88
		uiPumpRpmFill.BackgroundColor3 = if jammed
			then Color3.fromRGB(232, 82, 54)
			elseif inSweet then Color3.fromRGB(58, 206, 118)
			else Color3.fromRGB(59, 164, 232)
		if uiPumpRpmLbl then
			uiPumpRpmLbl.Text = if jammed
				then "VALVE JAMMED!"
				elseif inSweet then "RPM: PUMPING!"
				else "RPM: KEEP TAPPING!"
		end
		if inSweet then
			pumpTickAcc += dt
			if pumpTickAcc >= 0.28 then
				pumpTickAcc = 0
				fireStep("Tick")
			end
		else
			pumpTickAcc = 0
		end
	end
end)
