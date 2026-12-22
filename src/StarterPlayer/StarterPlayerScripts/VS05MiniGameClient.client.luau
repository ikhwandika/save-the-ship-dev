--!strict
-- VS05MiniGameClient (CR-08): Flow-Channel Tactile Mini-Games + Game-Feel (Combo Pitch Escalation,
-- Widget Squash-Stretch, Moving Target Bands, Escalating Speed) + StarterGui Binding +
-- PreSimulation Station Physics Lock + Dual-Side Wall-Occlusion Raycast Side-Camera.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))
local MiniGameConfig = require(Shared:WaitForChild("MiniGameConfig"))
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
local comboStreak = 0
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

-- Per-mode dynamic challenge state
local nailRingScale = 1.0
local nailCount = 0
local nailSpeed = 0.92

local engineHold = false
local engineHeat = 0.12
local engineTargetCenter = 0.52
local engineTargetDir = 1
local engineTargetWidth = 0.24
local engineTickAcc = 0.0
local engineSweetStreak = 0
local engineCooldownUntil = 0.0

local elecIdx = 1
local elecVolt = 0.20
local elecDir = 1
local elecSpeed = 1.65
local elecZoneCenter = 0.50
local elecZoneWidth = 0.28

local pumpRpm = 0.22
local pumpZoneCenter = 0.55
local pumpZoneDir = 1
local pumpZoneWidth = 0.26
local pumpTickAcc = 0.0
local pumpSweetStreak = 0
local pumpWheelAngle = 0.0
local pumpJamUntil = 0.0

-- UI refs
local uiNailRing: Frame? = nil
local uiNailStroke: UIStroke? = nil
local uiNailCountLbl: TextLabel? = nil
local uiEngineHeatFill: Frame? = nil
local uiEngineSweetBand: Frame? = nil
local uiEngineHeatLbl: TextLabel? = nil
local uiElecNeedle: Frame? = nil
local uiElecSafeZone: Frame? = nil
local uiPumpWheel: Frame? = nil
local uiPumpRpmFill: Frame? = nil
local uiPumpSweetBand: Frame? = nil
local uiPumpRpmLbl: TextLabel? = nil

-- Bind directly to StarterGui-authored ScreenGuis
local screenGuiInst = playerGui:WaitForChild("VS05_MiniGameHUD", 15)
if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
	warn("[VS05MiniGameClient] Missing VS05_MiniGameHUD; aborting UI bind.")
	return
end
local screenGui = screenGuiInst
UIManager.RegisterScreenGui(screenGui)

local flashFrame = screenGui:WaitForChild("HazardFlash") :: Frame
local floatShell = screenGui:WaitForChild("DiegeticRepairWidget") :: Frame
local existingFloatScale = floatShell:FindFirstChildOfClass("UIScale")
local floatScale: UIScale
if existingFloatScale then
	floatScale = existingFloatScale
else
	local sc = Instance.new("UIScale")
	sc.Parent = floatShell
	floatScale = sc
end
local floatBody = floatShell:WaitForChild("InnerBody") :: Frame
local hdrStrip = floatBody:WaitForChild("HeaderStrip") :: Frame
local titleLabel = hdrStrip:WaitForChild("HeaderTitle") :: TextLabel
local barBg = floatBody:WaitForChild("ProgressBarBg") :: Frame
local barFill = barBg:WaitForChild("ProgressBarFill") :: Frame
local workArea = floatBody:WaitForChild("WorkArea") :: Frame

local closeBtn = (floatShell:FindFirstChild("Btn_CancelRepair", true) or screenGui:FindFirstChild("Btn_CancelRepair", true)) :: TextButton
local actionHintPill = floatBody:FindFirstChild("ActionHintPill") :: Frame?
local actionHintLbl = if actionHintPill then actionHintPill:FindFirstChild("Label") :: TextLabel? else nil
-- Hide legacy ThumbActionZone if still present
local legacyZone = screenGui:FindFirstChild("ThumbActionZone")
if legacyZone and legacyZone:IsA("GuiObject") then
	legacyZone.Visible = false
end

local function isMobileTouch(): boolean
	return UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Dedicated Chunky Stud Mobile Action Button inside VS05_MiniGameHUD (zero conflict with VS06WeaponClient!)
local mobileActionBtn, mobileActionLbl = UITheme.MakeGlossyButton(
	"Btn_MobileMiniGameAction",
	"ACTION!",
	"Orange",
	UDim2.fromOffset(144, 144),
	26
)
mobileActionBtn.AnchorPoint = Vector2.new(1, 1)
mobileActionBtn.Position = UDim2.new(1, -28, 1, -28)
mobileActionBtn.ZIndex = 20
mobileActionBtn.Visible = false
mobileActionBtn.Parent = screenGui
local mobileBtnFace = mobileActionBtn:FindFirstChild("Face") :: Frame?
local mobileBtnGrad = if mobileBtnFace then mobileBtnFace:FindFirstChildOfClass("UIGradient") else nil
local mobileBtnCorner = mobileActionBtn:FindFirstChildOfClass("UICorner")
if mobileBtnCorner then
	mobileBtnCorner.CornerRadius = UDim.new(0.5, 0)
end
if mobileBtnFace then
	local fc = mobileBtnFace:FindFirstChildOfClass("UICorner")
	if fc then
		fc.CornerRadius = UDim.new(0.5, 0)
	end
end

local MOBILE_PALETTE_RAMPS: { [string]: { Top: Color3, Bot: Color3, Bevel: Color3 } } = {
	Green = { Top = UITheme.Colors.GlossGreen, Bot = UITheme.Colors.GlossGreenBot, Bevel = UITheme.Colors.GlossGreenDark },
	Orange = { Top = UITheme.Colors.GlossOrange, Bot = UITheme.Colors.GlossOrangeBot, Bevel = UITheme.Colors.GlossOrangeDark },
	Blue = { Top = UITheme.Colors.GlossBlue, Bot = UITheme.Colors.GlossBlueBot, Bevel = UITheme.Colors.GlossBlueDark },
	Gold = { Top = UITheme.Colors.GlossGold, Bot = UITheme.Colors.GlossGoldBot, Bevel = UITheme.Colors.GlossGoldDark },
}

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
if closeBtn then
	bindStudPress(closeBtn)
end

local function popWidgetScale(peak: number)
	floatScale.Scale = peak
	TweenService:Create(floatScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
end

local function setBigButtonStyle(text: string, palette: UITheme.GlossyColor)
	local isTouch = isMobileTouch()
	local locText = Localization.TranslateText(text)
	local shortVerb = locText
		:gsub("%s*%[SPACE / CLICK%]", "")
		:gsub("%s*%[SPASI / KLIK%]", "")
		:gsub("%s*%[SPACE%]", "")
		:gsub("%s*%[SPASI%]", "")
		:gsub("^%s+", "")
		:gsub("%s+$", "")
	local cleanText = if isTouch then ((if Localization.GetLang() == "id" then "KETUK " else "TAP ") .. shortVerb) else locText
	if activeKind == "Engine" and isTouch then
		cleanText = Localization.TranslateText("HOLD BUTTON!")
	end
	if actionHintLbl then
		actionHintLbl.Text = cleanText
	end
	if actionHintPill then
		local ramp = MOBILE_PALETTE_RAMPS[palette]
		if ramp then
			actionHintPill.BackgroundColor3 = ramp.Bot
		end
	end
	mobileActionLbl.Text = if activeKind == "Engine" then Localization.T("MG_HOLD_BTN") else shortVerb
	local ramp = MOBILE_PALETTE_RAMPS[palette]
	if ramp then
		mobileActionBtn.BackgroundColor3 = ramp.Bevel
		if mobileBtnGrad then
			mobileBtnGrad.Color = ColorSequence.new(ramp.Top, ramp.Bot)
		end
	end
end

local function spawnPopText(text: string, color: Color3, textSize: number?)
	local pop = UITheme.MakeOutlinedText(screenGui, Localization.TranslateText(text), textSize or 23, color, 3.5)
	pop.Size = UDim2.fromOffset(280, 42)
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = floatShell.Position + UDim2.fromOffset(math.random(-26, 26), -86)
	pop.ZIndex = 12
	local sc = Instance.new("UIScale")
	sc.Scale = 0.45
	sc.Parent = pop
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	TweenService:Create(pop, TweenInfo.new(0.78, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pop.Position + UDim2.fromOffset(0, -52),
		TextTransparency = 1,
	}):Play()
	task.delay(0.80, function()
		if pop.Parent then
			pop:Destroy()
		end
	end)
end

local needToastGuiInst = playerGui:WaitForChild("VS05_NeedToolToastHUD", 15)
local needToastGui = if needToastGuiInst and needToastGuiInst:IsA("ScreenGui") then needToastGuiInst else nil
local needToastInst = if needToastGui then needToastGui:FindFirstChild("NeedToolToast") else nil
local needToast: TextLabel? = if needToastInst and needToastInst:IsA("TextLabel") then needToastInst else nil
local needToastToken = 0

local function showToast(text: string, color: Color3?, duration: number?)
	if not needToast then
		return
	end
	needToastToken += 1
	local myToken = needToastToken
	needToast.Text = Localization.TranslateText(text)
	needToast.BackgroundColor3 = color or UITheme.Colors.GlossRedBot
	needToast.Visible = true
	task.delay(duration or 2.2, function()
		if needToastToken == myToken and needToast then
			needToast.Visible = false
		end
	end)
end

local function addTrauma(amount: number)
	local scale = tonumber(localPlayer:GetAttribute("VS08_ShakeScale"))
	if scale == nil then scale = 1 end
	trauma = math.min(1.0, trauma + amount * math.clamp(scale, 0, 1))
end

local function triggerFlash(color: Color3, alpha: number)
	if localPlayer:GetAttribute("VS08_ReduceFlashing") == true then return end
	flashOverlayColor = color
	flashOverlayAlpha = math.clamp(alpha, 0, 0.50)
end

local MODE_TIPS: { [string]: string } = {
	Patch = "HIT [SPACE / CLICK] IN RING",
	Engine = "HOLD [SPACE / CLICK] IN GREEN",
	Electrical = "HIT [SPACE / CLICK] IN GREEN",
	Pump = "TAP [SPACE / CLICK] IN GREEN",
}

local MODE_TIPS_TOUCH: { [string]: string } = {
	Patch = "TAP SLAM IN RING",
	Engine = "HOLD BUTTON IN GREEN",
	Electrical = "TAP FLIP IN GREEN",
	Pump = "TAP CRANK IN GREEN",
}

local activeSyncProgress: ((number) -> ())? = nil

local function refreshHeader()
	barFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	if activeSyncProgress then
		activeSyncProgress(progress)
	end
	local comboTxt = if comboStreak >= 2 then string.format(" x%d!", comboStreak) else ""
	local rawTip = if isMobileTouch()
		then (MODE_TIPS_TOUCH[activeKind] or "TAP ACTION")
		else (MODE_TIPS[activeKind] or "TAP [SPACE / CLICK]")
	local tip = Localization.TranslateText(rawTip)
	local kindLabel = if Localization.GetLang() == "id" then "PERBAIKI" else string.upper(activeKind)
	titleLabel.Text = string.format("%s %d%%%s • %s", kindLabel, math.floor(progress + 0.5), comboTxt, tip)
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

	comboStreak += 1
	local gain = MiniGameConfig.ComputeGain(activeKind, q)
	progress = math.min(99, progress + gain)
	refreshHeader()

	if q == "Perfect" then
		addTrauma(0.38)
		popWidgetScale(1.13)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then
			s.PlaybackSpeed = math.min(1.5, 1.0 + (comboStreak - 1) * 0.09)
		end
		spawnPopText(Localization.T("MG_POP_BULLSEYE", comboStreak, gain), UITheme.Colors.GlossGold, 25)
	elseif q == "Good" then
		addTrauma(0.24)
		popWidgetScale(1.08)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then
			s.PlaybackSpeed = math.min(1.35, 0.95 + (comboStreak - 1) * 0.07)
		end
		spawnPopText(Localization.T("MG_POP_GOOD", gain), UITheme.Colors.GlossGreen, 22)
	elseif q == "TurboTick" then
		addTrauma(0.20)
		popWidgetScale(1.09)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then
			s.PlaybackSpeed = math.min(1.45, 1.0 + comboStreak * 0.06)
		end
		spawnPopText(Localization.T("MG_POP_TURBO", comboStreak, gain), UITheme.Colors.GlossGold, 23)
	else
		addTrauma(0.12)
		popWidgetScale(1.05)
		spawnPopText(Localization.T("MG_POP_LOCKED", gain), UITheme.Colors.GlossGreen, 20)
	end

	stepRemote:FireServer("Hit", q)
end

local function fireMiss(reason: string, isSevere: boolean?)
	local now = os.clock()
	if now - lastStepAt < 0.12 then
		return
	end
	lastStepAt = now
	comboStreak = 0
	popWidgetScale(0.90)
	addTrauma(if isSevere then 0.78 else 0.48)
	if activeKind == "Patch" then
		triggerFlash(Color3.fromRGB(80, 195, 255), 0.34)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.55 end
		spawnPopText("SPLASH! MISS!", UITheme.Colors.GlossBlue, 24)
	elseif activeKind == "Engine" then
		triggerFlash(Color3.fromRGB(255, 235, 220), 0.46)
		Sfx.play("engine_explode", nil, 0.05)
		spawnPopText("STEAM OVERHEAT!", UITheme.Colors.GlossRed, 25)
	elseif activeKind == "Electrical" then
		triggerFlash(Color3.fromRGB(96, 226, 255), 0.40)
		local s = Sfx.play("breaker_flip", nil, 0.04)
		if s then s.PlaybackSpeed = 0.65 end
		spawnPopText("ZAP! RELOCATING!", UITheme.Colors.GlossBlue, 24)
	else
		triggerFlash(Color3.fromRGB(255, 196, 86), 0.28)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.50 end
		spawnPopText("VALVE JAMMED!", UITheme.Colors.GlossOrange, 24)
	end
	localPlayer:SetAttribute("VS05_ToolPulse", "Miss|" .. activeKind .. "|" .. tostring(now))
	local penalty = if isSevere then MiniGameConfig.MissPenalty.Overheat else MiniGameConfig.MissPenalty.Normal
	progress = math.max(0, progress - penalty)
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
	uiEngineSweetBand = nil
	uiEngineHeatLbl = nil
	uiElecNeedle = nil
	uiElecSafeZone = nil
	uiPumpWheel = nil
	uiPumpRpmFill = nil
	uiPumpSweetBand = nil
	uiPumpRpmLbl = nil
end

local activePrimaryAction: (() -> ())? = nil
local activeHoldChanged: ((boolean) -> ())? = nil

local function buildModeUI(kind: string)
	clearWorkArea()
	activePrimaryAction = nil
	activeHoldChanged = nil
	activeSyncProgress = nil
	comboStreak = 0

	if kind == "Patch" then
		local tPatch = MiniGameConfig.Tuning.Patch
		nailRingScale = 1.0
		nailCount = math.min(tPatch.TargetSteps, math.floor(progress / (100 / tPatch.TargetSteps)))
		nailSpeed = tPatch.StartSpeed
		setBigButtonStyle("SLAM! [SPACE / CLICK]", "Orange")

		local targetPad = Instance.new("Frame")
		targetPad.Size = UDim2.fromOffset(98, 98)
		targetPad.AnchorPoint = Vector2.new(0.5, 0.5)
		targetPad.Position = UDim2.new(0.28, 0, 0.5, 0)
		targetPad.BackgroundColor3 = UITheme.Colors.TrackNavy
		targetPad.BorderSizePixel = 0
		targetPad.ZIndex = 4
		targetPad.Parent = workArea
		Instance.new("UICorner", targetPad).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(targetPad, UITheme.Colors.OutlineBlack, 3)

		-- Outer Good ring (0.36..0.66)
		local goodRing = Instance.new("Frame")
		goodRing.Size = UDim2.fromOffset(60, 60)
		goodRing.AnchorPoint = Vector2.new(0.5, 0.5)
		goodRing.Position = UDim2.fromScale(0.5, 0.5)
		goodRing.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		goodRing.BackgroundTransparency = 0.68
		goodRing.BorderSizePixel = 0
		goodRing.ZIndex = 5
		goodRing.Parent = targetPad
		Instance.new("UICorner", goodRing).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(goodRing, UITheme.Colors.GlossGreen, 2.5)

		-- Tight Gold Bullseye ring (0.44..0.58)
		local bullRing = Instance.new("Frame")
		bullRing.Size = UDim2.fromOffset(46, 46)
		bullRing.AnchorPoint = Vector2.new(0.5, 0.5)
		bullRing.Position = UDim2.fromScale(0.5, 0.5)
		bullRing.BackgroundColor3 = UITheme.Colors.GlossGold
		bullRing.BackgroundTransparency = 0.50
		bullRing.BorderSizePixel = 0
		bullRing.ZIndex = 6
		bullRing.Parent = targetPad
		Instance.new("UICorner", bullRing).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(bullRing, UITheme.Colors.GlossGold, 2.5)

		local nailHead = Instance.new("Frame")
		nailHead.Size = UDim2.fromOffset(18, 18)
		nailHead.AnchorPoint = Vector2.new(0.5, 0.5)
		nailHead.Position = UDim2.fromScale(0.5, 0.5)
		nailHead.BackgroundColor3 = Color3.fromRGB(220, 230, 242)
		nailHead.BorderSizePixel = 0
		nailHead.ZIndex = 7
		nailHead.Parent = targetPad
		Instance.new("UICorner", nailHead).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(nailHead, UITheme.Colors.OutlineBlack, 2)

		local shrink = Instance.new("Frame")
		shrink.Size = UDim2.fromScale(1, 1)
		shrink.AnchorPoint = Vector2.new(0.5, 0.5)
		shrink.Position = UDim2.fromScale(0.5, 0.5)
		shrink.BackgroundTransparency = 1
		shrink.ZIndex = 8
		shrink.Parent = targetPad
		Instance.new("UICorner", shrink).CornerRadius = UDim.new(1, 0)
		local st = UITheme.AddStroke(shrink, UITheme.Colors.White, 4)
		uiNailRing = shrink
		uiNailStroke = st

		local tPatch = MiniGameConfig.Tuning.Patch
		local infoLbl = UITheme.MakeOutlinedText(workArea, Localization.T("MG_NAILS", nailCount), 20, UITheme.Colors.GlossGold, 3)
		infoLbl.Size = UDim2.new(0.46, 0, 0, 76)
		infoLbl.Position = UDim2.new(0.52, 0, 0.5, -38)
		infoLbl.ZIndex = 5
		uiNailCountLbl = infoLbl

		activeSyncProgress = function(pct: number)
			nailCount = math.min(tPatch.TargetSteps, math.floor(pct / (100 / tPatch.TargetSteps)))
			if uiNailCountLbl then
				uiNailCountLbl.Text = Localization.T("MG_NAILS", nailCount)
			end
		end

		activePrimaryAction = function()
			if nailRingScale >= tPatch.BullseyeMin and nailRingScale <= tPatch.BullseyeMax then
				nailSpeed = math.min(tPatch.MaxSpeed, nailSpeed + tPatch.PerfectSpeedStep)
				nailRingScale = 1.0
				fireStep("Perfect")
			elseif nailRingScale >= tPatch.GoodMin and nailRingScale <= tPatch.GoodMax then
				nailSpeed = math.min(tPatch.MaxSpeed, nailSpeed + tPatch.GoodSpeedStep)
				nailRingScale = 1.0
				fireStep("Good")
			else
				nailSpeed = math.max(tPatch.StartSpeed, nailSpeed - tPatch.MissSpeedDrop)
				nailRingScale = 1.0
				fireMiss("Slip", false)
			end
		end

	elseif kind == "Engine" then
		-- 2. MOVING SWEET-BAND PRESSURE HOLD (Feather Hold/Release inside a drifting green band!)
		local tEng = MiniGameConfig.Tuning.Engine
		engineHold = false
		engineHeat = 0.16
		engineTargetCenter = 0.50
		engineTargetDir = 1
		engineTargetWidth = tEng.BandWidth
		engineTickAcc = 0
		engineSweetStreak = 0
		engineCooldownUntil = 0
		setBigButtonStyle("HOLD [SPACE / CLICK]!", "Blue")

		local gaugeLbl = UITheme.MakeOutlinedText(workArea, Localization.T("MG_ENG_KEEP"), 14, UITheme.Colors.GlossGreen, 2.5)
		gaugeLbl.Size = UDim2.new(1, 0, 0, 24)
		gaugeLbl.Position = UDim2.fromOffset(0, 6)
		gaugeLbl.ZIndex = 5
		uiEngineHeatLbl = gaugeLbl

		local gaugeBg = Instance.new("Frame")
		gaugeBg.Size = UDim2.new(1, 0, 0, 36)
		gaugeBg.Position = UDim2.fromOffset(0, 36)
		gaugeBg.BackgroundColor3 = UITheme.Colors.TrackNavy
		gaugeBg.BorderSizePixel = 0
		gaugeBg.ZIndex = 4
		gaugeBg.Parent = workArea
		Instance.new("UICorner", gaugeBg).CornerRadius = UDim.new(0, 10)
		UITheme.AddStroke(gaugeBg, UITheme.Colors.OutlineBlack, 3)

		-- Red overheat zone at right 14%
		local dangerZone = Instance.new("Frame")
		dangerZone.Size = UDim2.fromScale(0.14, 1)
		dangerZone.Position = UDim2.fromScale(0.86, 0)
		dangerZone.BackgroundColor3 = UITheme.Colors.GlossRedBot
		dangerZone.BackgroundTransparency = 0.35
		dangerZone.BorderSizePixel = 0
		dangerZone.ZIndex = 5
		dangerZone.Parent = gaugeBg
		Instance.new("UICorner", dangerZone).CornerRadius = UDim.new(0, 8)

		-- Moving Green Sweet-Spot Band
		local sweetBand = Instance.new("Frame")
		sweetBand.Size = UDim2.fromScale(engineTargetWidth, 1)
		sweetBand.Position = UDim2.fromScale(engineTargetCenter - engineTargetWidth / 2, 0)
		sweetBand.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		sweetBand.BackgroundTransparency = 0.42
		sweetBand.BorderSizePixel = 0
		sweetBand.ZIndex = 6
		sweetBand.Parent = gaugeBg
		UITheme.AddStroke(sweetBand, UITheme.Colors.GlossGreen, 2.5)
		uiEngineSweetBand = sweetBand

		-- Pressure needle / bar tip
		local heatFill = Instance.new("Frame")
		heatFill.Size = UDim2.new(0, 10, 1, 6)
		heatFill.Position = UDim2.new(0.16, -5, 0, -3)
		heatFill.BackgroundColor3 = UITheme.Colors.GlossGold
		heatFill.BorderSizePixel = 0
		heatFill.ZIndex = 8
		heatFill.Parent = gaugeBg
		Instance.new("UICorner", heatFill).CornerRadius = UDim.new(0, 4)
		UITheme.AddStroke(heatFill, UITheme.Colors.OutlineBlack, 2.2)
		uiEngineHeatFill = heatFill

		local tipKey = if isMobileTouch() then "MG_ENG_TIP_TOUCH" else "MG_ENG_TIP_PC"
		local tip = UITheme.MakeOutlinedText(workArea, Localization.T(tipKey), 13, UITheme.Colors.MutedSlate, 2)
		tip.Size = UDim2.new(1, 0, 0, 20)
		tip.Position = UDim2.fromOffset(0, 80)
		tip.ZIndex = 5

		activeHoldChanged = function(v: boolean)
			engineHold = v
		end

	elseif kind == "Electrical" then
		-- 3. 5-BREAKER DYNAMIC VOLTAGE FLIP (Green zone relocates + shrinks + needle speeds up & reverses!)
		local tElec = MiniGameConfig.Tuning.Electrical
		elecIdx = math.min(tElec.TargetSteps, math.floor(progress / (100 / tElec.TargetSteps)) + 1)
		elecVolt = 0.15
		elecDir = 1
		elecSpeed = tElec.StartSpeed
		elecZoneCenter = 0.50
		elecZoneWidth = tElec.StartZoneWidth
		setBigButtonStyle("FLIP! [SPACE / CLICK]", "Gold")

		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, 0, 0, 26)
		track.Position = UDim2.fromOffset(0, 4)
		track.BackgroundColor3 = UITheme.Colors.TrackNavy
		track.BorderSizePixel = 0
		track.ZIndex = 4
		track.Parent = workArea
		Instance.new("UICorner", track).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(track, UITheme.Colors.OutlineBlack, 2.8)

		local safeZone = Instance.new("Frame")
		safeZone.Size = UDim2.fromScale(elecZoneWidth, 1)
		safeZone.Position = UDim2.fromScale(elecZoneCenter - elecZoneWidth / 2, 0)
		safeZone.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		safeZone.BorderSizePixel = 0
		safeZone.ZIndex = 5
		safeZone.Parent = track
		uiElecSafeZone = safeZone

		local needle = Instance.new("Frame")
		needle.Size = UDim2.new(0, 10, 1, 6)
		needle.Position = UDim2.new(0.15, -5, 0, -3)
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
				sw.Handle.Position = if done then UDim2.new(0.5, -12, 0, 5) else UDim2.new(0.5, -12, 1, -21)
				sw.Lbl.Text = if done then Localization.T("MG_SW_ON") elseif isCur then tostring(i) else "-"
			end
		end

		local function relocateZone()
			elecZoneWidth = math.max(0.24, 0.36 - (elecIdx - 1) * 0.025)
			elecZoneCenter = math.random(24, 76) / 100
			elecSpeed = math.min(1.75, 1.05 + (elecIdx - 1) * 0.16)
			elecDir = -elecDir
			if uiElecSafeZone then
				uiElecSafeZone.Size = UDim2.fromScale(elecZoneWidth, 1)
				uiElecSafeZone.Position = UDim2.fromScale(elecZoneCenter - elecZoneWidth / 2, 0)
			end
		end

		for i = 1, 5 do
			local box = Instance.new("Frame")
			box.Size = UDim2.fromOffset(42, 66)
			box.Position = UDim2.fromOffset(4 + (i - 1) * 47, 38)
			box.BackgroundColor3 = Color3.fromRGB(48, 56, 78)
			box.BorderSizePixel = 0
			box.ZIndex = 4
			box.Parent = workArea
			Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
			UITheme.AddStroke(box, UITheme.Colors.OutlineBlack, 2.8)

			local handle = Instance.new("Frame")
			handle.Size = UDim2.fromOffset(24, 16)
			handle.Position = UDim2.new(0.5, -12, 1, -21)
			handle.BackgroundColor3 = UITheme.Colors.White
			handle.BorderSizePixel = 0
			handle.ZIndex = 5
			handle.Parent = box
			Instance.new("UICorner", handle).CornerRadius = UDim.new(0, 5)
			UITheme.AddStroke(handle, UITheme.Colors.OutlineBlack, 2)

			local lbl = UITheme.MakeOutlinedText(box, "-", 13, UITheme.Colors.White, 2.2)
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.ZIndex = 6

			table.insert(switches, { Box = box, Handle = handle, Lbl = lbl })
		end
		refreshSwitches()
		activeSyncProgress = function(pct: number)
			elecIdx = math.min(tElec.TargetSteps, math.floor(pct / (100 / tElec.TargetSteps)) + 1)
			refreshSwitches()
		end

		activePrimaryAction = function()
			local dist = math.abs(elecVolt - elecZoneCenter)
			if dist <= elecZoneWidth * 0.25 then
				relocateZone()
				fireStep("Perfect")
			elseif dist <= elecZoneWidth * 0.54 then
				relocateZone()
				fireStep("Good")
			else
				relocateZone()
				fireMiss("Zap", false)
			end
		end

	elseif kind == "Pump" then
		-- 4. SHIFTING RPM SWEET-ZONE CRANK (Green RPM band surges up & down; pace taps to ride it!)
		local tPump = MiniGameConfig.Tuning.Pump
		pumpRpm = 0.25
		pumpZoneCenter = 0.55
		pumpZoneDir = 1
		pumpZoneWidth = tPump.ZoneWidth
		pumpTickAcc = 0
		pumpSweetStreak = 0
		pumpWheelAngle = 0
		pumpJamUntil = 0
		setBigButtonStyle("CRANK! [SPACE / CLICK]", "Green")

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

		local rpmLbl = UITheme.MakeOutlinedText(workArea, Localization.T("MG_PUMP_RIDE"), 14, UITheme.Colors.GlossGold, 2.5)
		rpmLbl.Size = UDim2.new(0.56, 0, 0, 22)
		rpmLbl.Position = UDim2.new(0.42, 0, 0, 12)
		rpmLbl.TextXAlignment = Enum.TextXAlignment.Left
		rpmLbl.ZIndex = 5
		uiPumpRpmLbl = rpmLbl

		local rpmBg = Instance.new("Frame")
		rpmBg.Size = UDim2.new(0.56, 0, 0, 30)
		rpmBg.Position = UDim2.new(0.42, 0, 0, 42)
		rpmBg.BackgroundColor3 = UITheme.Colors.TrackNavy
		rpmBg.BorderSizePixel = 0
		rpmBg.ZIndex = 4
		rpmBg.Parent = workArea
		Instance.new("UICorner", rpmBg).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(rpmBg, UITheme.Colors.OutlineBlack, 2.8)

		local sweet = Instance.new("Frame")
		sweet.Size = UDim2.fromScale(pumpZoneWidth, 1)
		sweet.Position = UDim2.fromScale(pumpZoneCenter - pumpZoneWidth / 2, 0)
		sweet.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		sweet.BackgroundTransparency = 0.42
		sweet.BorderSizePixel = 0
		sweet.ZIndex = 5
		sweet.Parent = rpmBg
		UITheme.AddStroke(sweet, UITheme.Colors.GlossGreen, 2.2)
		uiPumpSweetBand = sweet

		local rpmFill = Instance.new("Frame")
		rpmFill.Size = UDim2.new(0, 10, 1, 6)
		rpmFill.Position = UDim2.new(0.25, -5, 0, -3)
		rpmFill.BackgroundColor3 = UITheme.Colors.GlossGold
		rpmFill.BorderSizePixel = 0
		rpmFill.ZIndex = 7
		rpmFill.Parent = rpmBg
		Instance.new("UICorner", rpmFill).CornerRadius = UDim.new(0, 4)
		UITheme.AddStroke(rpmFill, UITheme.Colors.OutlineBlack, 2)
		uiPumpRpmFill = rpmFill

		activePrimaryAction = function()
			local now = os.clock()
			if now < pumpJamUntil then
				return
			end
			pumpRpm += 0.21
			addTrauma(0.10)
			localPlayer:SetAttribute("VS05_ToolPulse", "Pump|" .. tostring(now))
			if pumpRpm >= 0.98 then
				pumpRpm = 0.28
				pumpSweetStreak = 0
				pumpJamUntil = now + 0.65
				fireMiss("Jam", false)
			end
		end
	end
end

-- Unified Space (PC) + Gamepad ButtonA + Dedicated Mobile Action Button (bottom-right) with Jump Lock
local jumpSinkBound = false
local activeMobileInput: InputObject? = nil
local savedJumpPower: number? = nil
local savedJumpHeight: number? = nil
local savedUseJumpPower: boolean? = nil

local function fireMinigameInput(isBegin: boolean)
	if not screenGui.Enabled then
		return
	end
	if isBegin then
		if activeHoldChanged then
			activeHoldChanged(true)
		elseif activePrimaryAction then
			activePrimaryAction()
		end
	else
		if activeHoldChanged then
			activeHoldChanged(false)
		end
	end
end

-- Permanent bindings for dedicated mobileActionBtn (tracks InputObject globally so Engine HOLD never sticks!)
mobileActionBtn.InputBegan:Connect(function(inp: InputObject)
	if not screenGui.Enabled then
		return
	end
	if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
		if activeMobileInput == nil then
			activeMobileInput = inp
			fireMinigameInput(true)
		end
	end
end)

UserInputService.InputEnded:Connect(function(inp: InputObject)
	if activeMobileInput ~= nil and inp == activeMobileInput then
		activeMobileInput = nil
		fireMinigameInput(false)
	end
end)

local function setJumpLocked(locked: boolean)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		-- Zero JumpPower/JumpHeight so Space/Jump causes zero jump or camera jitter (native TouchGui JumpButton hides cleanly while our dedicated MobileActionBtn takes its bottom-right slot).
		if locked then
			if savedJumpPower == nil then
				savedUseJumpPower = hum.UseJumpPower
				savedJumpPower = hum.JumpPower
				savedJumpHeight = hum.JumpHeight
			end
			hum.JumpPower = 0
			hum.JumpHeight = 0
			hum.Jump = false
		else
			if savedJumpPower ~= nil then
				if savedUseJumpPower ~= nil then
					hum.UseJumpPower = savedUseJumpPower
				end
				hum.JumpPower = savedJumpPower
				hum.JumpHeight = savedJumpHeight or 7.2
				savedJumpPower = nil
				savedJumpHeight = nil
				savedUseJumpPower = nil
			end
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
	end

	-- Always sync dedicated mobile button visibility (even on re-entry without prior Close)
	mobileActionBtn.Visible = locked and isMobileTouch()
	if not locked then
		activeMobileInput = nil
	end

	if locked and not jumpSinkBound then
		jumpSinkBound = true
		ContextActionService:BindActionAtPriority(
			"VS05_MinigameJumpSink",
			function(_name: string, state: Enum.UserInputState, _input: InputObject)
				if state == Enum.UserInputState.Begin then
					fireMinigameInput(true)
				elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					fireMinigameInput(false)
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			Enum.ContextActionPriority.High.Value + 50,
			Enum.KeyCode.Space,
			Enum.KeyCode.ButtonA
		)
	elseif not locked and jumpSinkBound then
		jumpSinkBound = false
		ContextActionService:UnbindAction("VS05_MinigameJumpSink")
	end
end

local camRayParams = RaycastParams.new()
camRayParams.FilterType = Enum.RaycastFilterType.Exclude
camRayParams.IgnoreWater = true

local function updateRepairCamera(dt: number)
	if not camActive then
		return
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local cam = Workspace.CurrentCamera
	if not (activeStationPart and activeStationPart.Parent and char and hrp and hum and hum.Health > 0 and cam) then
		-- Safety release: never leave camera stuck in Scriptable if station/character vanishes!
		if camBound then
			camBound = false
			RunService:UnbindFromRenderStep("VS05_RepairCamera")
		end
		camActive = false
		camBlend = 0
		if cam and localPlayer:GetAttribute("VS07_CutsceneActive") ~= true and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then
			cam.CameraType = Enum.CameraType.Custom
		end
		return
	end

	local headOrigin = hrp.Position + Vector3.new(0, 1.3, 0)
	local lookFwd = hrp.CFrame.LookVector
	local rightSide = hrp.CFrame.RightVector
	local focusPoint = hrp.Position + lookFwd * 1.35 + Vector3.new(0, 0.9, 0)

	local exclude: { Instance } = { char }
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local waterFolder = vessel and vessel:FindFirstChild("FloodWaterVolumes")
	if waterFolder then
		table.insert(exclude, waterFolder)
	end
	camRayParams.FilterDescendantsInstances = exclude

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
		cam.CFrame = goalCF
	end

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
	if cam and localPlayer:GetAttribute("VS07_CutsceneActive") ~= true and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then
		cam.CameraType = Enum.CameraType.Custom
		local charNow = localPlayer.Character
		local humNow = if charNow then charNow:FindFirstChildOfClass("Humanoid") else nil
		if humNow then
			cam.CameraSubject = humNow
		end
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
	setJumpLocked(false)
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

local pcLmbHeld = false
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not screenGui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		closeOverlay(true)
		return
	end
	if not processed and not isMobileTouch() and input.UserInputType == Enum.UserInputType.MouseButton1 then
		pcLmbHeld = true
		fireMinigameInput(true)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if pcLmbHeld and input.UserInputType == Enum.UserInputType.MouseButton1 then
		pcLmbHeld = false
		fireMinigameInput(false)
	end
end)

stateRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if actionHintLbl then
		actionHintLbl.Text = Localization.T("MG_HINT_SPACE")
	end
	if payload.Action == "NeedTool" then
		showToast(Localization.T("MG_NEED_TOOL", Localization.T("TOOL_" .. string.upper(tostring(payload.RequiredTool or "Tool")))), UITheme.Colors.GlossRedBot, 2.4)
	elseif payload.Action == "Open" then
		local kind = tostring(payload.Kind or "Patch")
		if kind == "Fire" then
			if localPlayer:GetAttribute("VS05_ActiveTool") == "Extinguisher" then
				localPlayer:SetAttribute("VS06_ActiveSlot", "Tool")
				localPlayer:SetAttribute("VS05_Spraying", true)
				showToast("SPRAYING FOAM! AIM AT THE FIRE!", UITheme.Colors.GlossGreenBot, 1.8)
			else
				showToast("AIM & HOLD [LMB / F / SPRAY] ON FIRE!", UITheme.Colors.GlossOrangeBot, 2.2)
			end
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

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			prevAutoRotate = hum.AutoRotate
			hum.AutoRotate = false
		end
		if hrp and activeStationPart then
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
		setJumpLocked(true)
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
		addTrauma(0.40)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = 1.35 end
		localPlayer:SetAttribute("VS05_ToolPulse", "Complete|" .. activeKind .. "|" .. tostring(os.clock()))
		closeOverlay(false)
	elseif payload.Action == "Close" then
		closeOverlay(false)
	end
end)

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
		nailRingScale -= dt * nailSpeed
		if nailRingScale <= 0.16 then
			nailRingScale = 1.0
		end
		uiNailRing.Size = UDim2.fromScale(nailRingScale, nailRingScale)
		if uiNailStroke then
			local inBull = nailRingScale >= 0.43 and nailRingScale <= 0.59
			local inGood = nailRingScale >= 0.34 and nailRingScale <= 0.68
			uiNailStroke.Color = if inBull
				then UITheme.Colors.GlossGold
				elseif inGood then UITheme.Colors.GlossGreen
				else UITheme.Colors.White
		end

	elseif activeKind == "Engine" and uiEngineHeatFill and uiEngineSweetBand then
		local now = os.clock()
		local cooling = now < engineCooldownUntil
		-- Drift the green target band smoothly across 0.28..0.72
		engineTargetCenter += engineTargetDir * dt * 0.28
		if engineTargetCenter >= 0.72 then
			engineTargetCenter = 0.72
			engineTargetDir = -1
		elseif engineTargetCenter <= 0.28 then
			engineTargetCenter = 0.28
			engineTargetDir = 1
		end
		uiEngineSweetBand.Position = UDim2.fromScale(engineTargetCenter - engineTargetWidth / 2, 0)

		if engineHold and not cooling then
			engineHeat = math.min(1.0, engineHeat + dt * 0.64)
		else
			engineHeat = math.max(0.05, engineHeat - dt * 0.58)
		end
		uiEngineHeatFill.Position = UDim2.new(engineHeat, -5, 0, -3)

		if engineHeat >= 0.89 and not cooling then
			engineHold = false
			engineHeat = 0.22
			engineTickAcc = 0
			engineSweetStreak = 0
			engineCooldownUntil = now + 0.90
			fireMiss("Overheat", true)
		else
			local inSweet = not cooling and math.abs(engineHeat - engineTargetCenter) <= (engineTargetWidth * 0.52)
			if inSweet then
				engineTickAcc += dt
				if engineTickAcc >= 0.34 then
					engineTickAcc = 0
					engineSweetStreak += 1
					fireStep(if engineSweetStreak >= 3 then "TurboTick" else "Tick")
				end
			else
				engineTickAcc = math.max(0, engineTickAcc - dt * 0.5)
				engineSweetStreak = 0
			end
			if uiEngineHeatLbl then
				uiEngineHeatLbl.Text = if cooling
					then Localization.T("MG_ENG_COOL")
					elseif engineHeat >= 0.78 then Localization.T("MG_ENG_DANGER")
					elseif inSweet then (if engineSweetStreak >= 2 then Localization.T("MG_ENG_TURBO") else Localization.T("MG_ENG_GREEN"))
					else Localization.T("MG_ENG_KEEP")
				uiEngineHeatLbl.TextColor3 = if cooling or engineHeat >= 0.78
					then UITheme.Colors.GlossRed
					elseif inSweet then UITheme.Colors.GlossGreen
					else UITheme.Colors.GlossGold
			end
		end

	elseif activeKind == "Electrical" and uiElecNeedle then
		elecVolt += elecDir * dt * elecSpeed
		if elecVolt >= 0.96 then
			elecVolt = 0.96
			elecDir = -1
		elseif elecVolt <= 0.04 then
			elecVolt = 0.04
			elecDir = 1
		end
		uiElecNeedle.Position = UDim2.new(elecVolt, -5, 0, -3)

	elseif activeKind == "Pump" and uiPumpRpmFill and uiPumpSweetBand then
		local now = os.clock()
		local jammed = now < pumpJamUntil
		-- Drift the green RPM band slowly so player must adapt tap tempo
		pumpZoneCenter += pumpZoneDir * dt * 0.22
		if pumpZoneCenter >= 0.74 then
			pumpZoneCenter = 0.74
			pumpZoneDir = -1
		elseif pumpZoneCenter <= 0.30 then
			pumpZoneCenter = 0.30
			pumpZoneDir = 1
		end
		uiPumpSweetBand.Position = UDim2.fromScale(pumpZoneCenter - pumpZoneWidth / 2, 0)

		pumpRpm = math.max(0.05, pumpRpm - dt * 0.42)
		if uiPumpWheel then
			pumpWheelAngle = (pumpWheelAngle + dt * (50 + pumpRpm * 620)) % 360
			uiPumpWheel.Rotation = pumpWheelAngle
		end
		uiPumpRpmFill.Position = UDim2.new(math.clamp(pumpRpm, 0.04, 0.96), -5, 0, -3)

		local inSweet = not jammed and math.abs(pumpRpm - pumpZoneCenter) <= (pumpZoneWidth * 0.52)
		if uiPumpRpmLbl then
			uiPumpRpmLbl.Text = if jammed
				then Localization.T("MG_PUMP_JAM")
				elseif inSweet then (if pumpSweetStreak >= 2 then Localization.T("MG_PUMP_TURBO") else Localization.T("MG_PUMP_OK"))
				else Localization.T("MG_PUMP_KEEP")
			uiPumpRpmLbl.TextColor3 = if jammed
				then UITheme.Colors.GlossRed
				elseif inSweet then UITheme.Colors.GlossGreen
				else UITheme.Colors.GlossGold
		end
		if inSweet then
			pumpTickAcc += dt
			if pumpTickAcc >= 0.34 then
				pumpTickAcc = 0
				pumpSweetStreak += 1
				fireStep(if pumpSweetStreak >= 3 then "TurboTick" else "Tick")
			end
		else
			pumpTickAcc = math.max(0, pumpTickAcc - dt * 0.5)
			pumpSweetStreak = 0
		end
	end
end)
