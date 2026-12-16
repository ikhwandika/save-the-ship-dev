--!strict
-- VS05MiniGameClient (CR-07): Diegetic Floating Chunky Stud Mini-Games + Big Right-Thumb Action Button +
-- PreSimulation Station Physics Lock (immune to flood current) + Dual-Side Wall-Occlusion Raycast Camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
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
local repairLocalCF: CFrame? = nil
local progress = 0
local lastPulseAt = 0
local lastStepAt = 0

-- Camera & Game-Feel state
local camActive = false
local camBound = false
local camBlend = 0
local trauma = 0
local shakeClock = 0
local prevAutoRotate = true
local flashOverlayAlpha = 0
local flashOverlayColor = Color3.fromRGB(255, 255, 255)

-- Per-mode state
local nailRingScale = 1.0
local nailCount = 0

local engineHold = false
local engineHeat = 0.08
local engineTickAcc = 0.0
local engineCooldownUntil = 0.0

local elecIdx = 1
local elecVolt = 0.25
local elecDir = 1

local pumpRpm = 0.2
local pumpTickAcc = 0.0
local pumpWheelAngle = 0.0
local pumpJamUntil = 0.0

-- UI refs
local uiNailRing: Frame? = nil
local uiNailStroke: UIStroke? = nil
local uiNailCountLbl: TextLabel? = nil
local uiEngineHeatFill: Frame? = nil
local uiEngineHeatLbl: TextLabel? = nil
local uiElecNeedle: Frame? = nil
local uiPumpWheel: Frame? = nil
local uiPumpRpmFill: Frame? = nil
local uiPumpRpmLbl: TextLabel? = nil

-- Bind directly to StarterGui-authored ScreenGuis (no Instance.new("ScreenGui") in script!)
local screenGui = playerGui:WaitForChild("VS05_MiniGameHUD") :: ScreenGui
UIManager.RegisterScreenGui(screenGui)

local flashFrame = screenGui:WaitForChild("HazardFlash") :: Frame
local floatShell = screenGui:WaitForChild("DiegeticRepairWidget") :: Frame
local floatBody = floatShell:WaitForChild("InnerBody") :: Frame
local hdrStrip = floatBody:WaitForChild("HeaderStrip") :: Frame
local titleLabel = hdrStrip:WaitForChild("HeaderTitle") :: TextLabel
local barBg = floatBody:WaitForChild("ProgressBarBg") :: Frame
local barFill = barBg:WaitForChild("ProgressBarFill") :: Frame
local workArea = floatBody:WaitForChild("WorkArea") :: Frame

local actionContainer = screenGui:WaitForChild("ThumbActionZone") :: Frame
local closeBtn = actionContainer:WaitForChild("Btn_CancelRepair") :: TextButton
local bigActionBtn = actionContainer:WaitForChild("Btn_BigAction") :: TextButton
local bigActionFace = bigActionBtn:WaitForChild("Face") :: Frame
local bigActionLbl = bigActionFace:WaitForChild("Label") :: TextLabel

-- Wire chunky 3D lip press animation on StarterGui buttons
local function bindStudPress(btn: TextButton)
	local face = btn:FindFirstChild("Face")
	if not (face and face:IsA("Frame")) then
		return
	end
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
bindStudPress(closeBtn)
bindStudPress(bigActionBtn)

local function setBigButtonStyle(text: string, palette: UITheme.GlossyColor)
	bigActionLbl.Text = text
	local face = bigActionBtn:FindFirstChild("Face")
	if face and face:IsA("Frame") then
		local grad = face:FindFirstChildOfClass("UIGradient")
		if palette == "Green" then
			bigActionBtn.BackgroundColor3 = UITheme.Colors.GlossGreenDark
			if grad then grad.Color = ColorSequence.new(UITheme.Colors.GlossGreen, UITheme.Colors.GlossGreenBot) end
		elseif palette == "Orange" then
			bigActionBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeDark
			if grad then grad.Color = ColorSequence.new(UITheme.Colors.GlossOrange, UITheme.Colors.GlossOrangeBot) end
		elseif palette == "Blue" then
			bigActionBtn.BackgroundColor3 = UITheme.Colors.GlossBlueDark
			if grad then grad.Color = ColorSequence.new(UITheme.Colors.GlossBlue, UITheme.Colors.GlossBlueBot) end
		elseif palette == "Gold" then
			bigActionBtn.BackgroundColor3 = UITheme.Colors.GlossGoldDark
			if grad then grad.Color = ColorSequence.new(UITheme.Colors.GlossGold, UITheme.Colors.GlossGoldBot) end
		end
	end
end

-- Floating Juicy Feedback Popup ("PERFECT! +34%", "OVERHEAT!", "ZAP!")
local function spawnPopText(text: string, color: Color3)
	local pop = UITheme.MakeOutlinedText(screenGui, text, 24, color, 3.5)
	pop.Size = UDim2.fromOffset(260, 40)
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = floatShell.Position + UDim2.fromOffset(math.random(-24, 24), -82)
	pop.ZIndex = 12
	local sc = Instance.new("UIScale")
	sc.Scale = 0.5
	sc.Parent = pop
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.12 }):Play()
	TweenService:Create(pop, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pop.Position + UDim2.fromOffset(0, -48),
		TextTransparency = 1,
	}):Play()
	task.delay(0.78, function()
		if pop.Parent then
			pop:Destroy()
		end
	end)
end

-- Bind to StarterGui Toast GUI
local needToastGui = playerGui:WaitForChild("VS05_NeedToolToastHUD") :: ScreenGui
local needToast = needToastGui:WaitForChild("NeedToolToast") :: TextLabel
local needToastToken = 0

local function showToast(text: string, color: Color3?, duration: number?)
	needToastToken += 1
	local myToken = needToastToken
	needToast.Text = text
	needToast.BackgroundColor3 = color or UITheme.Colors.GlossRedBot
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
	flashOverlayAlpha = math.clamp(alpha, 0, 0.50)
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
	titleLabel.Text = string.format("%s  %d%%", string.upper(activeKind), math.floor(progress + 0.5))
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
	addTrauma(if q == "Good" then 0.30 else 0.14)
	local gain = estimateGain(activeKind, q)
	progress = math.min(99, progress + gain)
	refreshHeader()
	if q == "Good" then
		Sfx.play("ui_perfect", nil, 0.06)
		spawnPopText(string.format("PERFECT! +%d%%", gain), UITheme.Colors.GlossGreen)
	elseif q == "Tick" then
		spawnPopText(string.format("+%d%%", gain), UITheme.Colors.GlossGold)
	end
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
		spawnPopText("SPLASH! MISS!", UITheme.Colors.GlossBlue)
	elseif activeKind == "Engine" then
		triggerFlash(Color3.fromRGB(255, 235, 220), 0.44)
		Sfx.play("engine_explode", nil, 0.05)
		spawnPopText("STEAM OVERHEAT!", UITheme.Colors.GlossRed)
	elseif activeKind == "Electrical" then
		triggerFlash(Color3.fromRGB(96, 226, 255), 0.38)
		spawnPopText("ZAP! WAIT GREEN!", UITheme.Colors.GlossBlue)
	else
		triggerFlash(Color3.fromRGB(255, 196, 86), 0.25)
		spawnPopText("JAMMED!", UITheme.Colors.GlossOrange)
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
		nailRingScale = 1.0
		nailCount = 0
		setBigButtonStyle("SLAM! [SPACE]", "Orange")

		local targetPad = Instance.new("Frame")
		targetPad.Size = UDim2.fromOffset(96, 96)
		targetPad.AnchorPoint = Vector2.new(0.5, 0.5)
		targetPad.Position = UDim2.new(0.28, 0, 0.5, 0)
		targetPad.BackgroundColor3 = UITheme.Colors.TrackNavy
		targetPad.BorderSizePixel = 0
		targetPad.ZIndex = 4
		targetPad.Parent = workArea
		Instance.new("UICorner", targetPad).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(targetPad, UITheme.Colors.OutlineBlack, 3)

		local sweetRing = Instance.new("Frame")
		sweetRing.Size = UDim2.fromOffset(54, 54)
		sweetRing.AnchorPoint = Vector2.new(0.5, 0.5)
		sweetRing.Position = UDim2.fromScale(0.5, 0.5)
		sweetRing.BackgroundColor3 = UITheme.Colors.GlossGold
		sweetRing.BackgroundTransparency = 0.58
		sweetRing.BorderSizePixel = 0
		sweetRing.ZIndex = 5
		sweetRing.Parent = targetPad
		Instance.new("UICorner", sweetRing).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(sweetRing, UITheme.Colors.GlossGold, 3)

		local nailHead = Instance.new("Frame")
		nailHead.Size = UDim2.fromOffset(18, 18)
		nailHead.AnchorPoint = Vector2.new(0.5, 0.5)
		nailHead.Position = UDim2.fromScale(0.5, 0.5)
		nailHead.BackgroundColor3 = Color3.fromRGB(220, 230, 242)
		nailHead.BorderSizePixel = 0
		nailHead.ZIndex = 6
		nailHead.Parent = targetPad
		Instance.new("UICorner", nailHead).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(nailHead, UITheme.Colors.OutlineBlack, 2)

		local shrink = Instance.new("Frame")
		shrink.Size = UDim2.fromScale(1, 1)
		shrink.AnchorPoint = Vector2.new(0.5, 0.5)
		shrink.Position = UDim2.fromScale(0.5, 0.5)
		shrink.BackgroundTransparency = 1
		shrink.ZIndex = 7
		shrink.Parent = targetPad
		Instance.new("UICorner", shrink).CornerRadius = UDim.new(1, 0)
		local st = UITheme.AddStroke(shrink, UITheme.Colors.White, 4)
		uiNailRing = shrink
		uiNailStroke = st

		local infoLbl = UITheme.MakeOutlinedText(workArea, "NAILS\n0 / 3", 20, UITheme.Colors.GlossGold, 3)
		infoLbl.Size = UDim2.new(0.46, 0, 0, 76)
		infoLbl.Position = UDim2.new(0.52, 0, 0.5, -38)
		infoLbl.ZIndex = 5
		uiNailCountLbl = infoLbl

		local function doNailSlam()
			if nailRingScale >= 0.34 and nailRingScale <= 0.74 then
				nailCount += 1
				if uiNailCountLbl then
					uiNailCountLbl.Text = string.format("NAILS\n%d / 3", math.min(3, nailCount))
				end
				nailRingScale = 1.0
				fireStep("Good")
			else
				nailRingScale = 1.0
				fireMiss("Slip", false)
			end
		end
		activePrimaryAction = doNailSlam

	elseif kind == "Engine" then
		engineHold = false
		engineHeat = 0.1
		engineTickAcc = 0
		engineCooldownUntil = 0
		setBigButtonStyle("HOLD WRENCH!", "Blue")

		local gaugeLbl = UITheme.MakeOutlinedText(workArea, "PRESSURE: SAFE", 15, UITheme.Colors.GlossGreen, 2.5)
		gaugeLbl.Size = UDim2.new(1, 0, 0, 24)
		gaugeLbl.Position = UDim2.fromOffset(0, 8)
		gaugeLbl.ZIndex = 5
		uiEngineHeatLbl = gaugeLbl

		local gaugeBg = Instance.new("Frame")
		gaugeBg.Size = UDim2.new(1, 0, 0, 34)
		gaugeBg.Position = UDim2.fromOffset(0, 38)
		gaugeBg.BackgroundColor3 = UITheme.Colors.TrackNavy
		gaugeBg.BorderSizePixel = 0
		gaugeBg.ZIndex = 4
		gaugeBg.Parent = workArea
		Instance.new("UICorner", gaugeBg).CornerRadius = UDim.new(0, 10)
		UITheme.AddStroke(gaugeBg, UITheme.Colors.OutlineBlack, 3)

		local dangerZone = Instance.new("Frame")
		dangerZone.Size = UDim2.fromScale(0.24, 1)
		dangerZone.Position = UDim2.fromScale(0.76, 0)
		dangerZone.BackgroundColor3 = UITheme.Colors.GlossRedBot
		dangerZone.BackgroundTransparency = 0.4
		dangerZone.BorderSizePixel = 0
		dangerZone.ZIndex = 5
		dangerZone.Parent = gaugeBg
		Instance.new("UICorner", dangerZone).CornerRadius = UDim.new(0, 8)

		local heatFill = Instance.new("Frame")
		heatFill.Size = UDim2.fromScale(0.1, 1)
		heatFill.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		heatFill.BorderSizePixel = 0
		heatFill.ZIndex = 6
		heatFill.Parent = gaugeBg
		Instance.new("UICorner", heatFill).CornerRadius = UDim.new(0, 8)
		uiEngineHeatFill = heatFill

		local tip = UITheme.MakeOutlinedText(workArea, "Release before RED zone!", 13, UITheme.Colors.MutedSlate, 2)
		tip.Size = UDim2.new(1, 0, 0, 20)
		tip.Position = UDim2.fromOffset(0, 78)
		tip.ZIndex = 5

		activeHoldChanged = function(v: boolean)
			engineHold = v
		end

	elseif kind == "Electrical" then
		elecIdx = 1
		elecVolt = 0.2
		elecDir = 1
		setBigButtonStyle("FLIP! [SPACE]", "Gold")

		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, 0, 0, 24)
		track.Position = UDim2.fromOffset(0, 4)
		track.BackgroundColor3 = UITheme.Colors.TrackNavy
		track.BorderSizePixel = 0
		track.ZIndex = 4
		track.Parent = workArea
		Instance.new("UICorner", track).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(track, UITheme.Colors.OutlineBlack, 2.8)

		local safeZone = Instance.new("Frame")
		safeZone.Size = UDim2.fromScale(0.34, 1)
		safeZone.Position = UDim2.fromScale(0.33, 0)
		safeZone.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		safeZone.BorderSizePixel = 0
		safeZone.ZIndex = 5
		safeZone.Parent = track

		local needle = Instance.new("Frame")
		needle.Size = UDim2.new(0, 10, 1, 6)
		needle.Position = UDim2.new(0.2, -5, 0, -3)
		needle.BackgroundColor3 = UITheme.Colors.GlossGold
		needle.BorderSizePixel = 0
		needle.ZIndex = 6
		needle.Parent = track
		Instance.new("UICorner", needle).CornerRadius = UDim.new(0, 4)
		UITheme.AddStroke(needle, UITheme.Colors.OutlineBlack, 2)
		uiElecNeedle = needle

		local switches: { { Box: Frame, Handle: Frame, Lbl: TextLabel } } = {}
		local function refreshSwitches()
			for i, sw in ipairs(switches) do
				local done = i < elecIdx
				local isCur = i == elecIdx
				sw.Box.BackgroundColor3 = if done
					then UITheme.Colors.GlossGreenBot
					elseif isCur then UITheme.Colors.GlossOrangeBot
					else Color3.fromRGB(48, 56, 78)
				sw.Handle.Position = if done then UDim2.new(0.5, -18, 0, 6) else UDim2.new(0.5, -18, 1, -24)
				sw.Lbl.Text = if done then "ON" elseif isCur then "FLIP" else "OFF"
			end
		end

		for i = 1, 3 do
			local box = Instance.new("Frame")
			box.Size = UDim2.fromOffset(68, 66)
			box.Position = UDim2.fromOffset(8 + (i - 1) * 76, 36)
			box.BackgroundColor3 = Color3.fromRGB(48, 56, 78)
			box.BorderSizePixel = 0
			box.ZIndex = 4
			box.Parent = workArea
			Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
			UITheme.AddStroke(box, UITheme.Colors.OutlineBlack, 3)

			local handle = Instance.new("Frame")
			handle.Size = UDim2.fromOffset(36, 18)
			handle.Position = UDim2.new(0.5, -18, 1, -24)
			handle.BackgroundColor3 = UITheme.Colors.White
			handle.BorderSizePixel = 0
			handle.ZIndex = 5
			handle.Parent = box
			Instance.new("UICorner", handle).CornerRadius = UDim.new(0, 6)
			UITheme.AddStroke(handle, UITheme.Colors.OutlineBlack, 2)

			local lbl = UITheme.MakeOutlinedText(box, "OFF", 13, UITheme.Colors.White, 2.4)
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.ZIndex = 6

			table.insert(switches, { Box = box, Handle = handle, Lbl = lbl })
		end
		refreshSwitches()

		activePrimaryAction = function()
			if elecVolt >= 0.31 and elecVolt <= 0.69 then
				elecIdx += 1
				refreshSwitches()
				fireStep("Good")
			else
				fireMiss("Zap", false)
			end
		end

	elseif kind == "Pump" then
		pumpRpm = 0.25
		pumpTickAcc = 0
		pumpWheelAngle = 0
		pumpJamUntil = 0
		setBigButtonStyle("CRANK! [SPACE]", "Green")

		local wheel = Instance.new("Frame")
		wheel.Size = UDim2.fromOffset(78, 78)
		wheel.AnchorPoint = Vector2.new(0.5, 0.5)
		wheel.Position = UDim2.fromOffset(46, 54)
		wheel.BackgroundColor3 = UITheme.Colors.GlossRedBot
		wheel.BorderSizePixel = 0
		wheel.ZIndex = 4
		wheel.Parent = workArea
		Instance.new("UICorner", wheel).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(wheel, UITheme.Colors.OutlineBlack, 3.5)

		local spokeH = Instance.new("Frame")
		spokeH.Size = UDim2.new(0.82, 0, 0, 10)
		spokeH.AnchorPoint = Vector2.new(0.5, 0.5)
		spokeH.Position = UDim2.fromScale(0.5, 0.5)
		spokeH.BackgroundColor3 = UITheme.Colors.White
		spokeH.BorderSizePixel = 0
		spokeH.ZIndex = 5
		spokeH.Parent = wheel

		local spokeV = Instance.new("Frame")
		spokeV.Size = UDim2.new(0, 10, 0.82, 0)
		spokeV.AnchorPoint = Vector2.new(0.5, 0.5)
		spokeV.Position = UDim2.fromScale(0.5, 0.5)
		spokeV.BackgroundColor3 = UITheme.Colors.White
		spokeV.BorderSizePixel = 0
		spokeV.ZIndex = 5
		spokeV.Parent = wheel
		uiPumpWheel = wheel

		local rpmLbl = UITheme.MakeOutlinedText(workArea, "RPM: TAP!", 15, UITheme.Colors.GlossGold, 2.5)
		rpmLbl.Size = UDim2.new(0.56, 0, 0, 22)
		rpmLbl.Position = UDim2.new(0.42, 0, 0, 14)
		rpmLbl.TextXAlignment = Enum.TextXAlignment.Left
		rpmLbl.ZIndex = 5
		uiPumpRpmLbl = rpmLbl

		local rpmBg = Instance.new("Frame")
		rpmBg.Size = UDim2.new(0.56, 0, 0, 28)
		rpmBg.Position = UDim2.new(0.42, 0, 0, 44)
		rpmBg.BackgroundColor3 = UITheme.Colors.TrackNavy
		rpmBg.BorderSizePixel = 0
		rpmBg.ZIndex = 4
		rpmBg.Parent = workArea
		Instance.new("UICorner", rpmBg).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(rpmBg, UITheme.Colors.OutlineBlack, 2.8)

		local sweet = Instance.new("Frame")
		sweet.Size = UDim2.fromScale(0.44, 1)
		sweet.Position = UDim2.fromScale(0.44, 0)
		sweet.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		sweet.BackgroundTransparency = 0.5
		sweet.BorderSizePixel = 0
		sweet.ZIndex = 5
		sweet.Parent = rpmBg

		local rpmFill = Instance.new("Frame")
		rpmFill.Size = UDim2.fromScale(0.25, 1)
		rpmFill.BackgroundColor3 = UITheme.Colors.GlossBlueBot
		rpmFill.BorderSizePixel = 0
		rpmFill.ZIndex = 6
		rpmFill.Parent = rpmBg
		Instance.new("UICorner", rpmFill).CornerRadius = UDim.new(0, 8)
		uiPumpRpmFill = rpmFill

		activePrimaryAction = function()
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
	end
end

-- Big Chunky Action Button wiring (tap + hold modes)
bigActionBtn.MouseButton1Down:Connect(function()
	if not screenGui.Enabled then
		return
	end
	if activeHoldChanged then
		activeHoldChanged(true)
	elseif activePrimaryAction then
		activePrimaryAction()
	end
end)
bigActionBtn.MouseButton1Up:Connect(function()
	if activeHoldChanged then
		activeHoldChanged(false)
	end
end)
bigActionBtn.MouseLeave:Connect(function()
	if activeHoldChanged then
		activeHoldChanged(false)
	end
end)

-- Dual-Side Wall-Occlusion Raycast Camera (bound at Camera + 1 per /roblox-camera)
local camRayParams = RaycastParams.new()
camRayParams.FilterType = Enum.RaycastFilterType.Exclude
camRayParams.IgnoreWater = true

local function updateRepairCamera(dt: number)
	if not (camActive and activeStationPart and activeStationPart.Parent) then
		return
	end
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local cam = Workspace.CurrentCamera
	if not (char and hrp and cam) then
		return
	end

	-- Focus on avatar's hands/tool right in front of them (guaranteed open air, never inside big colliders!)
	local headOrigin = hrp.Position + Vector3.new(0, 1.3, 0)
	local lookFwd = hrp.CFrame.LookVector
	local rightSide = hrp.CFrame.RightVector
	local focusPoint = hrp.Position + lookFwd * 1.35 + Vector3.new(0, 0.9, 0)

	-- Exclude character + flood water volumes from camera wall occlusion
	local exclude: { Instance } = { char }
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local waterFolder = vessel and vessel:FindFirstChild("FloodWaterVolumes")
	if waterFolder then
		table.insert(exclude, waterFolder)
	end
	camRayParams.FilterDescendantsInstances = exclude

	-- Keep camera below ship deck ceiling (+0.7 above headOrigin) and close enough to show hands + tool + object
	local function measureSide(sign: number): (Vector3, number)
		local desired = headOrigin + rightSide * (4.8 * sign) - lookFwd * 2.2 + Vector3.new(0, 0.7, 0)
		local delta = desired - headOrigin
		local hit = Workspace:Raycast(headOrigin, delta, camRayParams)
		if hit then
			local safeDist = math.max(2.2, hit.Distance - 0.65)
			return headOrigin + delta.Unit * safeDist, safeDist
		end
		return desired, delta.Magnitude
	end

	local posR, distR = measureSide(1)
	local posL, distL = measureSide(-1)
	local camPos = if distR >= distL then posR else posL
	local goalCF = CFrame.lookAt(camPos, focusPoint)

	if trauma > 0 then
		local s = trauma * trauma
		goalCF *= CFrame.new(math.sin(shakeClock * 1.7) * 0.30 * s, math.cos(shakeClock * 2.3) * 0.24 * s, 0)
			* CFrame.Angles(0, 0, math.sin(shakeClock * 1.3) * 0.035 * s)
	end

	cam.CameraType = Enum.CameraType.Scriptable
	if camBlend < 1 then
		camBlend = math.min(1, camBlend + dt * 4.5)
		cam.CFrame = cam.CFrame:Lerp(goalCF, camBlend)
	else
		-- 1:1 ship-space tracking after entry blend (zero world-space lag on moving ship!)
		cam.CFrame = goalCF
	end

	-- Project avatar's work point to screen for Diegetic Floating Widget (clamped cleanly away from avatar)
	local vp, onScreen = cam:WorldToViewportPoint(focusPoint + Vector3.new(0, 0.6, 0))
	local vpSize = cam.ViewportSize
	if vpSize.X > 0 and vpSize.Y > 0 then
		local sx = if onScreen then math.clamp(vp.X / vpSize.X + 0.20, 0.56, 0.78) else 0.68
		local sy = if onScreen then math.clamp(vp.Y / vpSize.Y - 0.06, 0.24, 0.50) else 0.38
		floatShell.Position = floatShell.Position:Lerp(UDim2.fromScale(sx, sy), math.min(1, dt * 12))
	end
end

local function stopSideCamera()
	if camBound then
		camBound = false
		RunService:UnbindFromRenderStep("VS05_RepairCamera")
	end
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
	repairLocalCF = nil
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
		showToast(string.format("Need %s! Grab at Tool Rack (Lower Bow)", tostring(payload.RequiredTool or "Tool")), UITheme.Colors.GlossRedBot, 2.4)
	elseif payload.Action == "Open" then
		local kind = tostring(payload.Kind or "Patch")
		if kind == "Fire" then
			showToast("AIM & HOLD [LMB / F / SPRAY] ON FIRE!", UITheme.Colors.GlossOrangeBot, 2.2)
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

		-- Compute ship-relative repair anchor (prevents flood drift & keeps avatar facing station)
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			prevAutoRotate = hum.AutoRotate
			hum.AutoRotate = false
		end
		if hrp and activeStationPart then
			-- Keep player's EXACT current standing position (never teleport inside big colliders!),
			-- only rotate them cleanly to face the station and lock relative to the moving ship.
			local stPos = activeStationPart.Position
			local lookTarget = Vector3.new(stPos.X, hrp.Position.Y, stPos.Z)
			local facingCF = if (lookTarget - hrp.Position).Magnitude > 0.2
				then CFrame.lookAt(hrp.Position, lookTarget)
				else hrp.CFrame
			repairLocalCF = activeStationPart.CFrame:ToObjectSpace(facingCF)
		else
			repairLocalCF = nil
		end

		localPlayer:SetAttribute("VS05_RepairLoop", activeKind)
		camActive = (activeStationPart ~= nil)
		camBlend = 0
		if camActive and not camBound then
			camBound = true
			RunService:BindToRenderStep("VS05_RepairCamera", Enum.RenderPriority.Camera.Value + 1, updateRepairCamera)
		end
	elseif payload.Action == "Update" then
		progress = payload.Progress or progress
		refreshHeader()
	elseif payload.Action == "Complete" then
		addTrauma(0.35)
		Sfx.play("ui_perfect", nil, 0.04)
		localPlayer:SetAttribute("VS05_ToolPulse", "Complete|" .. activeKind .. "|" .. tostring(os.clock()))
		closeOverlay(false)
	elseif payload.Action == "Close" then
		closeOverlay(false)
	end
end)

-- PreSimulation Station Physics Lock (100% immune to flood current & ship sway while repairing)
RunService.PreSimulation:Connect(function()
	if not (screenGui.Enabled and activeStationPart and activeStationPart.Parent and repairLocalCF) then
		return
	end
	local char = localPlayer.Character
	if not char or char:GetAttribute("VS01_Ragdolled") == true then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.CFrame = activeStationPart.CFrame * repairLocalCF
		hrp.AssemblyLinearVelocity = activeStationPart.AssemblyLinearVelocity
		hrp.AssemblyAngularVelocity = Vector3.zero
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	if flashOverlayAlpha > 0 then
		flashOverlayAlpha = math.max(0, flashOverlayAlpha - dt * 1.6)
		flashFrame.BackgroundColor3 = flashOverlayColor
		flashFrame.BackgroundTransparency = 1 - flashOverlayAlpha
	elseif flashFrame.BackgroundTransparency < 1 then
		flashFrame.BackgroundTransparency = 1
	end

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

	if activeKind == "Patch" and uiNailRing then
		nailRingScale -= dt * 0.72
		if nailRingScale <= 0.16 then
			nailRingScale = 1.0
		end
		uiNailRing.Size = UDim2.fromScale(nailRingScale, nailRingScale)
		if uiNailStroke then
			local inSweet = nailRingScale >= 0.34 and nailRingScale <= 0.74
			uiNailStroke.Color = if inSweet then UITheme.Colors.GlossGold else UITheme.Colors.White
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
			then UITheme.Colors.MutedSlate
			elseif inDanger then UITheme.Colors.GlossRedBot
			elseif engineHeat >= 0.55 then UITheme.Colors.GlossOrangeBot
			else UITheme.Colors.GlossGreenBot
		if uiEngineHeatLbl then
			uiEngineHeatLbl.Text = if cooling
				then "COOLING STEAM..."
				elseif inDanger then "DANGER! RELEASE!"
				else "PRESSURE: SAFE"
			uiEngineHeatLbl.TextColor3 = if inDanger then UITheme.Colors.GlossRed else UITheme.Colors.GlossGreen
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
		uiElecNeedle.Position = UDim2.new(elecVolt, -5, 0, -3)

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
			then UITheme.Colors.GlossRedBot
			elseif inSweet then UITheme.Colors.GlossGreenBot
			else UITheme.Colors.GlossBlueBot
		if uiPumpRpmLbl then
			uiPumpRpmLbl.Text = if jammed
				then "JAMMED!"
				elseif inSweet then "PUMPING!"
				else "RPM: TAP!"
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
