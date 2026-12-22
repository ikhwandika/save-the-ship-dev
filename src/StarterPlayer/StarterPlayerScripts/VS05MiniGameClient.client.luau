--!strict
-- VS05MiniGameClient: 4 Distinct Tactile Repair Mini-Games + Free-Look Camera Awareness
--   1. Engine     -> Violence District-style Circular Skill Check + Passive Progress
--   2. Patch      -> 5-Nail Multi-Spot Wood Plank (Click/Tap Nail or [SPACE])
--   3. Electrical -> Doors-style 4-Breaker Whack-a-Switch (Click/Tap or [1-4] / [SPACE])
--   4. Pump       -> Pressure Valve Hold & Release (Hold to Crank, Release before Red)
-- All numeric tuning comes from ReplicatedStorage.Shared.MiniGameConfig (zero desync!).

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

-- Game-Feel state (no Scriptable camera lock — Free-Look 360 stays enabled!)
local trauma = 0
local shakeClock = 0
local flashOverlayAlpha = 0
local flashOverlayColor = Color3.fromRGB(255, 255, 255)
local baseWidgetPos = UDim2.fromScale(0.5, 0.72)

-- Engine (Circular Skill Check) state
local engState: "Wait" | "Warn" | "Active" = "Wait"
local engTimer = 1.6
local engPassiveAcc = 0.0
local engNeedleDeg = 0.0
local engZoneCenterDeg = 200.0
local engDialDots: { { Frame: Frame, Deg: number } } = {}
local engNeedlePivot: Frame? = nil
local engStatusLbl: TextLabel? = nil
local engRingStroke: UIStroke? = nil

-- Patch (5-Nail Board) state
local nailActiveIdx = 1
local nailRingScale = 1.0
local nailSpeed = 0.88
local nailButtons: { { Btn: TextButton, Ring: Frame, Stroke: UIStroke, Head: Frame, Done: boolean } } = {}

-- Electrical (4-Breaker Whack-a-Switch) state
local elecActiveIdx = 1
local elecTimeLeft = 1.6
local elecWindowMax = 1.6
local elecSpawnedAt = 0.0
local elecBreakers: { { Btn: TextButton, Handle: Frame, Lbl: TextLabel, TimerFill: Frame } } = {}

-- Pump (Pressure Valve Hold & Release) state
local pumpHold = false
local pumpPressure = 0.16
local pumpWheelAngle = 0.0
local pumpTickAcc = 0.0
local pumpSweetStreak = 0
local pumpJamUntil = 0.0
local uiPumpWheel: Frame? = nil
local uiPumpNeedle: Frame? = nil
local uiPumpLbl: TextLabel? = nil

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
local floatScale = floatShell:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", floatShell)
local floatBody = floatShell:WaitForChild("InnerBody") :: Frame
local hdrStrip = floatBody:WaitForChild("HeaderStrip") :: Frame
local titleLabel = hdrStrip:WaitForChild("HeaderTitle") :: TextLabel
local barBg = floatBody:WaitForChild("ProgressBarBg") :: Frame
local barFill = barBg:WaitForChild("ProgressBarFill") :: Frame
local workArea = floatBody:WaitForChild("WorkArea") :: Frame

local closeBtn = (floatShell:FindFirstChild("Btn_CancelRepair", true) or screenGui:FindFirstChild("Btn_CancelRepair", true)) :: TextButton
local actionHintPill = floatBody:FindFirstChild("ActionHintPill") :: Frame?
local actionHintLbl = if actionHintPill then actionHintPill:FindFirstChild("Label") :: TextLabel? else nil
local legacyZone = screenGui:FindFirstChild("ThumbActionZone")
if legacyZone and legacyZone:IsA("GuiObject") then
	legacyZone.Visible = false
end

local function isMobileTouch(): boolean
	return UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Dedicated Chunky Stud Mobile Action Button (bottom-right thumb slot)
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
if mobileBtnCorner then mobileBtnCorner.CornerRadius = UDim.new(0.5, 0) end
if mobileBtnFace then
	local fc = mobileBtnFace:FindFirstChildOfClass("UICorner")
	if fc then fc.CornerRadius = UDim.new(0.5, 0) end
end

local MOBILE_PALETTE_RAMPS: { [string]: { Top: Color3, Bot: Color3, Bevel: Color3 } } = {
	Green = { Top = UITheme.Colors.GlossGreen, Bot = UITheme.Colors.GlossGreenBot, Bevel = UITheme.Colors.GlossGreenDark },
	Orange = { Top = UITheme.Colors.GlossOrange, Bot = UITheme.Colors.GlossOrangeBot, Bevel = UITheme.Colors.GlossOrangeDark },
	Blue = { Top = UITheme.Colors.GlossBlue, Bot = UITheme.Colors.GlossBlueBot, Bevel = UITheme.Colors.GlossBlueDark },
	Gold = { Top = UITheme.Colors.GlossGold, Bot = UITheme.Colors.GlossGoldBot, Bevel = UITheme.Colors.GlossGoldDark },
}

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
if closeBtn then bindStudPress(closeBtn) end

local function popWidgetScale(peak: number)
	floatScale.Scale = peak
	TweenService:Create(floatScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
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
	if actionHintLbl then
		actionHintLbl.Text = if activeKind == "Pump" and isTouch then Localization.TranslateText("HOLD BUTTON!") else locText
	end
	if actionHintPill then
		local ramp = MOBILE_PALETTE_RAMPS[palette]
		if ramp then actionHintPill.BackgroundColor3 = ramp.Bot end
	end
	mobileActionLbl.Text = if activeKind == "Pump" then Localization.T("MG_HOLD_BTN") else shortVerb
	local ramp = MOBILE_PALETTE_RAMPS[palette]
	if ramp then
		mobileActionBtn.BackgroundColor3 = ramp.Bevel
		if mobileBtnGrad then mobileBtnGrad.Color = ColorSequence.new(ramp.Top, ramp.Bot) end
	end
end

local function spawnPopText(text: string, color: Color3, textSize: number?)
	local pop = UITheme.MakeOutlinedText(screenGui, Localization.TranslateText(text), textSize or 23, color, 3.5)
	pop.Size = UDim2.fromOffset(300, 42)
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = floatShell.Position + UDim2.fromOffset(math.random(-28, 28), -96)
	pop.ZIndex = 15
	local sc = Instance.new("UIScale")
	sc.Scale = 0.45
	sc.Parent = pop
	TweenService:Create(sc, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	TweenService:Create(pop, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pop.Position + UDim2.fromOffset(0, -52),
		TextTransparency = 1,
	}):Play()
	task.delay(0.78, function()
		if pop.Parent then pop:Destroy() end
	end)
end

local needToastGuiInst = playerGui:WaitForChild("VS05_NeedToolToastHUD", 15)
local needToastGui = if needToastGuiInst and needToastGuiInst:IsA("ScreenGui") then needToastGuiInst else nil
local needToastInst = if needToastGui then needToastGui:FindFirstChild("NeedToolToast") else nil
local needToast: TextLabel? = if needToastInst and needToastInst:IsA("TextLabel") then needToastInst else nil
local needToastToken = 0

local function showToast(text: string, color: Color3?, duration: number?)
	if not needToast then return end
	needToastToken += 1
	local myToken = needToastToken
	needToast.Text = Localization.TranslateText(text)
	needToast.BackgroundColor3 = color or UITheme.Colors.GlossRedBot
	needToast.Visible = true
	task.delay(duration or 2.2, function()
		if needToastToken == myToken and needToast then needToast.Visible = false end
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
	flashOverlayAlpha = math.clamp(alpha, 0, 0.48)
end

local MODE_TIPS: { [string]: string } = {
	Engine = "WATCH FOR SKILL CHECK!",
	Patch = "TAP GLOWING NAIL",
	Electrical = "PRESS [1-4] OR CLICK",
	Pump = "HOLD & RELEASE BEFORE RED",
}

local function refreshHeader()
	barFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	local comboTxt = if comboStreak >= 2 then string.format(" x%d!", comboStreak) else ""
	local tip = Localization.TranslateText(MODE_TIPS[activeKind] or "PRESS [SPACE / CLICK]")
	local kindLabel = if Localization.GetLang() == "id" then "PERBAIKI" else string.upper(activeKind)
	titleLabel.Text = string.format("%s %d%%%s • %s", kindLabel, math.floor(progress + 0.5), comboTxt, tip)
end

local function fireStep(q: string, silent: boolean?)
	local now = os.clock()
	if not silent then
		if now - lastStepAt < 0.06 then return end
		lastStepAt = now
		if now - lastPulseAt >= 0.12 then
			lastPulseAt = now
			localPlayer:SetAttribute("VS05_ToolPulse", activeKind .. "|" .. tostring(now))
		end
	end

	local gain = MiniGameConfig.ComputeGain(activeKind, q)
	if q == "PassiveTick" then
		progress = math.min(99, progress + gain)
		refreshHeader()
		stepRemote:FireServer("Hit", q)
		return
	end

	comboStreak += 1
	progress = math.min(99, progress + gain)
	refreshHeader()

	if q == "Great" then
		addTrauma(0.40)
		popWidgetScale(1.14)
		triggerFlash(UITheme.Colors.GlossGold, 0.22)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.55, 1.15 + (comboStreak - 1) * 0.07) end
		spawnPopText(Localization.T("MG_POP_GREAT", gain), UITheme.Colors.GlossGold, 26)
	elseif q == "FastFlip" then
		addTrauma(0.28)
		popWidgetScale(1.12)
		local s = Sfx.play("breaker_flip", nil, 0.02)
		if s then s.PlaybackSpeed = 1.25 end
		spawnPopText(Localization.T("MG_POP_FAST", gain), UITheme.Colors.GlossGold, 24)
	elseif q == "Perfect" then
		addTrauma(0.32)
		popWidgetScale(1.12)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.5, 1.0 + (comboStreak - 1) * 0.09) end
		spawnPopText(Localization.T("MG_POP_BULLSEYE", comboStreak, gain), UITheme.Colors.GlossGold, 24)
	elseif q == "Good" then
		addTrauma(0.20)
		popWidgetScale(1.07)
		local s = Sfx.play(if activeKind == "Electrical" then "breaker_flip" else "ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.35, 0.96 + (comboStreak - 1) * 0.06) end
		spawnPopText(Localization.T("MG_POP_GOOD", gain), UITheme.Colors.GlossGreen, 22)
	elseif q == "TurboTick" then
		addTrauma(0.18)
		popWidgetScale(1.08)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.45, 1.0 + comboStreak * 0.05) end
		spawnPopText(Localization.T("MG_POP_TURBO", comboStreak, gain), UITheme.Colors.GlossGold, 22)
	else
		addTrauma(0.10)
		popWidgetScale(1.04)
		spawnPopText(Localization.T("MG_POP_LOCKED", gain), UITheme.Colors.GlossGreen, 20)
	end

	stepRemote:FireServer("Hit", q)
end

local function fireMiss(reason: string, isSevere: boolean?, customPop: string?)
	local now = os.clock()
	if now - lastStepAt < 0.10 then return end
	lastStepAt = now
	comboStreak = 0
	popWidgetScale(0.90)
	addTrauma(if isSevere then 0.72 else 0.44)

	if activeKind == "Engine" then
		triggerFlash(Color3.fromRGB(255, 228, 200), 0.44)
		Sfx.play("engine_explode", nil, 0.05)
		spawnPopText(customPop or "STEAM BLAST!", UITheme.Colors.GlossRed, 25)
	elseif activeKind == "Patch" then
		triggerFlash(Color3.fromRGB(80, 195, 255), 0.30)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.55 end
		spawnPopText(customPop or "SPLASH! MISS!", UITheme.Colors.GlossBlue, 23)
	elseif activeKind == "Electrical" then
		triggerFlash(Color3.fromRGB(96, 226, 255), 0.38)
		local s = Sfx.play("breaker_flip", nil, 0.04)
		if s then s.PlaybackSpeed = 0.62 end
		spawnPopText(customPop or "ZAP! RELOCATING!", UITheme.Colors.GlossBlue, 23)
	else
		triggerFlash(Color3.fromRGB(255, 196, 86), 0.28)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.50 end
		spawnPopText(customPop or "VALVE JAMMED!", UITheme.Colors.GlossOrange, 23)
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
	table.clear(engDialDots)
	table.clear(nailButtons)
	table.clear(elecBreakers)
	engNeedlePivot = nil
	engStatusLbl = nil
	engRingStroke = nil
	uiPumpWheel = nil
	uiPumpNeedle = nil
	uiPumpLbl = nil
end

local activePrimaryAction: (() -> ())? = nil
local activeHoldChanged: ((boolean) -> ())? = nil
local activeNumberKey: ((number) -> ())? = nil

-- Helper: shortest angular distance on 0..360 circle
local function angleDiff(a: number, b: number): number
	local d = math.abs((a - b) % 360)
	return if d > 180 then 360 - d else d
end

local function updateEngineDialColors()
	local cfg = MiniGameConfig.Tuning.Engine
	for _, item in ipairs(engDialDots) do
		local diff = angleDiff(item.Deg, engZoneCenterDeg)
		if diff <= cfg.GreatArcDeg * 0.5 then
			item.Frame.BackgroundColor3 = UITheme.Colors.GlossGold
			item.Frame.BackgroundTransparency = 0.05
			item.Frame.Size = UDim2.fromOffset(10, 10)
		elseif diff <= cfg.GoodArcDeg * 0.5 then
			item.Frame.BackgroundColor3 = UITheme.Colors.GlossGreen
			item.Frame.BackgroundTransparency = 0.12
			item.Frame.Size = UDim2.fromOffset(8, 8)
		else
			item.Frame.BackgroundColor3 = Color3.fromRGB(72, 84, 112)
			item.Frame.BackgroundTransparency = 0.45
			item.Frame.Size = UDim2.fromOffset(5, 5)
		end
	end
end

local function buildModeUI(kind: string)
	clearWorkArea()
	activePrimaryAction = nil
	activeHoldChanged = nil
	activeNumberKey = nil
	comboStreak = 0

	if kind == "Engine" then
		-- 1. VIOLENCE DISTRICT CIRCULAR SKILL CHECK + PASSIVE PROGRESS
		local cfg = MiniGameConfig.Tuning.Engine
		engState = "Wait"
		engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
		engPassiveAcc = 0
		engNeedleDeg = 0
		engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
		setBigButtonStyle("HIT! [SPACE / CLICK]", "Blue")

		local dial = Instance.new("Frame")
		dial.Size = UDim2.fromOffset(96, 96)
		dial.AnchorPoint = Vector2.new(0.5, 0.5)
		dial.Position = UDim2.fromScale(0.24, 0.5)
		dial.BackgroundColor3 = UITheme.Colors.TrackNavy
		dial.BorderSizePixel = 0
		dial.ZIndex = 4
		dial.Parent = workArea
		Instance.new("UICorner", dial).CornerRadius = UDim.new(1, 0)
		engRingStroke = UITheme.AddStroke(dial, UITheme.Colors.OutlineBlack, 3)

		-- 48 circular segment dots forming the Skill Check arc (Gold Great + Green Good)
		local radius = 37
		for i = 0, 47 do
			local deg = i * (360 / 48)
			local rad = math.rad(deg - 90)
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.new(0.5, math.cos(rad) * radius, 0.5, math.sin(rad) * radius)
			dot.Size = UDim2.fromOffset(6, 6)
			dot.BorderSizePixel = 0
			dot.ZIndex = 5
			dot.Parent = dial
			Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
			table.insert(engDialDots, { Frame = dot, Deg = deg })
		end
		updateEngineDialColors()

		local pivot = Instance.new("Frame")
		pivot.Size = UDim2.fromScale(1, 1)
		pivot.BackgroundTransparency = 1
		pivot.ZIndex = 7
		pivot.Visible = false
		pivot.Parent = dial
		local needle = Instance.new("Frame")
		needle.Size = UDim2.fromOffset(4, 38)
		needle.AnchorPoint = Vector2.new(0.5, 1)
		needle.Position = UDim2.fromScale(0.5, 0.5)
		needle.BackgroundColor3 = Color3.fromRGB(255, 62, 62)
		needle.BorderSizePixel = 0
		needle.ZIndex = 8
		needle.Parent = pivot
		Instance.new("UICorner", needle).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(needle, UITheme.Colors.White, 1)
		engNeedlePivot = pivot

		local statusLbl = UITheme.MakeOutlinedText(workArea, Localization.T("MG_ENG_WAIT"), 15, UITheme.Colors.GlossGreen, 2.5)
		statusLbl.Size = UDim2.new(0.54, 0, 0, 68)
		statusLbl.Position = UDim2.new(0.45, 0, 0.5, -34)
		statusLbl.TextWrapped = true
		statusLbl.ZIndex = 5
		engStatusLbl = statusLbl

		activePrimaryAction = function()
			if engState ~= "Active" then
				return
			end
			local diff = angleDiff(engNeedleDeg, engZoneCenterDeg)
			engState = "Wait"
			engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
			if engNeedlePivot then engNeedlePivot.Visible = false end
			if engRingStroke then engRingStroke.Color = UITheme.Colors.OutlineBlack end

			if diff <= cfg.GreatArcDeg * 0.5 then
				fireStep("Great")
			elseif diff <= cfg.GoodArcDeg * 0.5 then
				fireStep("Good")
			else
				fireMiss("Overheat", true, "STEAM BLAST!")
			end
			engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
			updateEngineDialColors()
		end

	elseif kind == "Patch" then
		-- 2. 5-NAIL MULTI-SPOT WOOD PLANK (Click/Tap Glowing Nail or press [SPACE]!)
		local cfg = MiniGameConfig.Tuning.Patch
		nailActiveIdx = 1
		nailRingScale = 1.0
		nailSpeed = cfg.StartSpeed
		setBigButtonStyle("SLAM! [SPACE / CLICK]", "Orange")

		local plank = Instance.new("Frame")
		plank.Size = UDim2.new(1, 0, 0, 96)
		plank.Position = UDim2.fromOffset(0, 6)
		plank.BackgroundColor3 = Color3.fromRGB(132, 86, 48)
		plank.BorderSizePixel = 0
		plank.ZIndex = 4
		plank.Parent = workArea
		Instance.new("UICorner", plank).CornerRadius = UDim.new(0, 12)
		UITheme.AddStroke(plank, UITheme.Colors.OutlineBlack, 3)

		-- Subtle wood grain line
		local grain = Instance.new("Frame")
		grain.Size = UDim2.new(0.94, 0, 0, 3)
		grain.Position = UDim2.fromScale(0.03, 0.5)
		grain.BackgroundColor3 = Color3.fromRGB(96, 60, 32)
		grain.BackgroundTransparency = 0.45
		grain.BorderSizePixel = 0
		grain.ZIndex = 4
		grain.Parent = plank

		local function refreshNails()
			for i, n in ipairs(nailButtons) do
				local isCur = (not n.Done) and (i == nailActiveIdx)
				n.Ring.Visible = isCur
				if n.Done then
					n.Head.BackgroundColor3 = Color3.fromRGB(84, 96, 114)
					n.Head.Size = UDim2.fromOffset(18, 18)
				elseif isCur then
					n.Head.BackgroundColor3 = UITheme.Colors.GlossGold
					n.Head.Size = UDim2.fromOffset(24, 24)
				else
					n.Head.BackgroundColor3 = Color3.fromRGB(48, 34, 24)
					n.Head.Size = UDim2.fromOffset(16, 16)
				end
			end
		end

		local function hitNail(idx: number)
			local n = nailButtons[idx]
			if not n or n.Done then return end
			if idx ~= nailActiveIdx then
				fireMiss("Slip", false, "SPLASH! MISS!")
				return
			end
			if nailRingScale >= cfg.BullseyeMin and nailRingScale <= cfg.BullseyeMax then
				n.Done = true
				nailSpeed = math.min(cfg.MaxSpeed, nailSpeed + cfg.PerfectSpeedStep)
				nailActiveIdx += 1
				nailRingScale = 1.0
				refreshNails()
				fireStep("Perfect")
			elseif nailRingScale >= cfg.GoodMin and nailRingScale <= cfg.GoodMax then
				n.Done = true
				nailSpeed = math.min(cfg.MaxSpeed, nailSpeed + cfg.GoodSpeedStep)
				nailActiveIdx += 1
				nailRingScale = 1.0
				refreshNails()
				fireStep("Good")
			else
				nailSpeed = math.max(cfg.StartSpeed, nailSpeed - cfg.MissSpeedDrop)
				nailRingScale = 1.0
				fireMiss("Slip", false, "SPLASH! MISS!")
			end
		end

		for i, pos in ipairs(cfg.NailPositions) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(56, 56)
			btn.AnchorPoint = Vector2.new(0.5, 0.5)
			btn.Position = UDim2.fromScale(pos.X, pos.Y)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 7
			btn.Parent = plank

			local ring = Instance.new("Frame")
			ring.Size = UDim2.fromScale(1, 1)
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.BackgroundTransparency = 1
			ring.ZIndex = 8
			ring.Parent = btn
			Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
			local st = UITheme.AddStroke(ring, UITheme.Colors.White, 3.5)

			local head = Instance.new("Frame")
			head.Size = UDim2.fromOffset(20, 20)
			head.AnchorPoint = Vector2.new(0.5, 0.5)
			head.Position = UDim2.fromScale(0.5, 0.5)
			head.BackgroundColor3 = UITheme.Colors.GlossGold
			head.BorderSizePixel = 0
			head.ZIndex = 9
			head.Parent = btn
			Instance.new("UICorner", head).CornerRadius = UDim.new(1, 0)
			UITheme.AddStroke(head, UITheme.Colors.OutlineBlack, 2.5)

			btn.Activated:Connect(function()
				hitNail(i)
			end)
			table.insert(nailButtons, { Btn = btn, Ring = ring, Stroke = st, Head = head, Done = false })
		end
		refreshNails()

		activePrimaryAction = function()
			hitNail(nailActiveIdx)
		end

	elseif kind == "Electrical" then
		-- 3. DOORS 4-BREAKER WHACK-A-SWITCH (Click/Tap Green Breaker OR press 1-4 / [SPACE]!)
		local cfg = MiniGameConfig.Tuning.Electrical
		setBigButtonStyle("FLIP! [SPACE / CLICK]", "Gold")

		local function pickNextBreaker()
			local nextIdx = math.random(1, cfg.BreakerCount)
			if cfg.BreakerCount > 1 and nextIdx == elecActiveIdx then
				nextIdx = (nextIdx % cfg.BreakerCount) + 1
			end
			elecActiveIdx = nextIdx
			local pctFrac = math.clamp(progress / 100, 0, 1)
			elecWindowMax = cfg.StartWindowSec - (cfg.StartWindowSec - cfg.MinWindowSec) * pctFrac
			elecTimeLeft = elecWindowMax
			elecSpawnedAt = os.clock()
			for i, b in ipairs(elecBreakers) do
				local isLit = (i == elecActiveIdx)
				b.Btn.BackgroundColor3 = if isLit then UITheme.Colors.GlossGreenBot else Color3.fromRGB(44, 52, 72)
				b.Handle.Position = if isLit then UDim2.new(0.5, -14, 0, 8) else UDim2.new(0.5, -14, 1, -26)
				b.TimerFill.Visible = isLit
				b.TimerFill.Size = UDim2.fromScale(1, 1)
			end
		end

		local function pressBreaker(idx: number)
			if idx ~= elecActiveIdx then
				pickNextBreaker()
				fireMiss("Zap", false, "WRONG BREAKER!")
				return
			end
			local elapsed = os.clock() - elecSpawnedAt
			pickNextBreaker()
			if elapsed <= cfg.FastFlipThresholdSec then
				fireStep("FastFlip")
			else
				fireStep("Good")
			end
		end

		local gap = 8
		local totalW = 248
		local bw = math.floor((totalW - gap * (cfg.BreakerCount - 1)) / cfg.BreakerCount)
		for i = 1, cfg.BreakerCount do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(bw, 88)
			btn.Position = UDim2.fromOffset((i - 1) * (bw + gap), 10)
			btn.BackgroundColor3 = Color3.fromRGB(44, 52, 72)
			btn.BorderSizePixel = 0
			btn.Text = ""
			btn.AutoButtonColor = false
			btn.ZIndex = 5
			btn.Parent = workArea
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
			UITheme.AddStroke(btn, UITheme.Colors.OutlineBlack, 3)

			local handle = Instance.new("Frame")
			handle.Size = UDim2.fromOffset(28, 18)
			handle.Position = UDim2.new(0.5, -14, 1, -26)
			handle.BackgroundColor3 = UITheme.Colors.White
			handle.BorderSizePixel = 0
			handle.ZIndex = 6
			handle.Parent = btn
			Instance.new("UICorner", handle).CornerRadius = UDim.new(0, 5)
			UITheme.AddStroke(handle, UITheme.Colors.OutlineBlack, 2)

			local lbl = UITheme.MakeOutlinedText(btn, tostring(i), 20, UITheme.Colors.White, 2.5)
			lbl.Size = UDim2.new(1, 0, 0, 26)
			lbl.Position = UDim2.new(0, 0, 0.5, -13)
			lbl.ZIndex = 7

			local tBg = Instance.new("Frame")
			tBg.Size = UDim2.new(0.84, 0, 0, 6)
			tBg.Position = UDim2.new(0.08, 0, 1, -10)
			tBg.BackgroundColor3 = UITheme.Colors.TrackNavy
			tBg.BorderSizePixel = 0
			tBg.ZIndex = 6
			tBg.Parent = btn
			local tFill = Instance.new("Frame")
			tFill.Size = UDim2.fromScale(1, 1)
			tFill.BackgroundColor3 = UITheme.Colors.GlossGold
			tFill.BorderSizePixel = 0
			tFill.ZIndex = 7
			tFill.Parent = tBg

			btn.Activated:Connect(function()
				pressBreaker(i)
			end)
			table.insert(elecBreakers, { Btn = btn, Handle = handle, Lbl = lbl, TimerFill = tFill })
		end
		pickNextBreaker()

		activeNumberKey = pressBreaker
		activePrimaryAction = function()
			pressBreaker(elecActiveIdx)
		end

	elseif kind == "Pump" then
		-- 4. PRESSURE VALVE HOLD & RELEASE (Spin Wheel, Ride Green Zone, Release before Red!)
		local cfg = MiniGameConfig.Tuning.Pump
		pumpHold = false
		pumpPressure = 0.16
		pumpWheelAngle = 0
		pumpTickAcc = 0
		pumpSweetStreak = 0
		pumpJamUntil = 0
		setBigButtonStyle("HOLD [SPACE / CLICK]!", "Green")

		local wheel = Instance.new("Frame")
		wheel.Size = UDim2.fromOffset(80, 80)
		wheel.AnchorPoint = Vector2.new(0.5, 0.5)
		wheel.Position = UDim2.fromOffset(44, 54)
		wheel.BackgroundColor3 = UITheme.Colors.GlossRedBot
		wheel.BorderSizePixel = 0
		wheel.ZIndex = 4
		wheel.Parent = workArea
		Instance.new("UICorner", wheel).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(wheel, UITheme.Colors.OutlineBlack, 3.5)

		for _, sz in ipairs({ UDim2.new(0.84, 0, 0, 10), UDim2.new(0, 10, 0.84, 0) }) do
			local sp = Instance.new("Frame")
			sp.Size = sz
			sp.AnchorPoint = Vector2.new(0.5, 0.5)
			sp.Position = UDim2.fromScale(0.5, 0.5)
			sp.BackgroundColor3 = UITheme.Colors.White
			sp.BorderSizePixel = 0
			sp.ZIndex = 5
			sp.Parent = wheel
		end
		uiPumpWheel = wheel

		local lbl = UITheme.MakeOutlinedText(workArea, Localization.T("MG_PUMP_KEEP"), 13, UITheme.Colors.GlossGold, 2.2)
		lbl.Size = UDim2.new(0.60, 0, 0, 22)
		lbl.Position = UDim2.new(0.38, 0, 0, 18)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.ZIndex = 5
		uiPumpLbl = lbl

		local bg = Instance.new("Frame")
		bg.Size = UDim2.new(0.60, 0, 0, 32)
		bg.Position = UDim2.new(0.38, 0, 0, 46)
		bg.BackgroundColor3 = UITheme.Colors.TrackNavy
		bg.BorderSizePixel = 0
		bg.ZIndex = 4
		bg.Parent = workArea
		Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(bg, UITheme.Colors.OutlineBlack, 2.8)

		local sweet = Instance.new("Frame")
		sweet.Size = UDim2.fromScale(cfg.SweetZoneMax - cfg.SweetZoneMin, 1)
		sweet.Position = UDim2.fromScale(cfg.SweetZoneMin, 0)
		sweet.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		sweet.BackgroundTransparency = 0.38
		sweet.BorderSizePixel = 0
		sweet.ZIndex = 5
		sweet.Parent = bg
		UITheme.AddStroke(sweet, UITheme.Colors.GlossGreen, 2)

		local redZone = Instance.new("Frame")
		redZone.Size = UDim2.fromScale(1 - cfg.OverpressureThreshold, 1)
		redZone.Position = UDim2.fromScale(cfg.OverpressureThreshold, 0)
		redZone.BackgroundColor3 = UITheme.Colors.GlossRedBot
		redZone.BackgroundTransparency = 0.25
		redZone.BorderSizePixel = 0
		redZone.ZIndex = 5
		redZone.Parent = bg
		Instance.new("UICorner", redZone).CornerRadius = UDim.new(0, 6)

		local needle = Instance.new("Frame")
		needle.Size = UDim2.new(0, 10, 1, 8)
		needle.Position = UDim2.new(0.16, -5, 0, -4)
		needle.BackgroundColor3 = UITheme.Colors.GlossGold
		needle.BorderSizePixel = 0
		needle.ZIndex = 8
		needle.Parent = bg
		Instance.new("UICorner", needle).CornerRadius = UDim.new(0, 4)
		UITheme.AddStroke(needle, UITheme.Colors.OutlineBlack, 2)
		uiPumpNeedle = needle

		activeHoldChanged = function(v: boolean)
			pumpHold = v
		end
	end
end

-- Unified Input Handling (PC [SPACE] / [LMB] / [1-4], Gamepad ButtonA, Mobile Action Button)
local jumpSinkBound = false
local activeMobileInput: InputObject? = nil
local savedJumpPower: number? = nil
local savedJumpHeight: number? = nil
local savedUseJumpPower: boolean? = nil

local function fireMinigameInput(isBegin: boolean)
	if not screenGui.Enabled then return end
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

mobileActionBtn.InputBegan:Connect(function(inp: InputObject)
	if not screenGui.Enabled then return end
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
				if savedUseJumpPower ~= nil then hum.UseJumpPower = savedUseJumpPower end
				hum.JumpPower = savedJumpPower
				hum.JumpHeight = savedJumpHeight or 7.2
				savedJumpPower = nil
				savedJumpHeight = nil
				savedUseJumpPower = nil
			end
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
	end

	-- Hide dedicated bottom-right mobile button only for modes where you directly tap targets on screen (Patch/Electrical)
	local needsHoldOrTapBtn = (activeKind == "Engine" or activeKind == "Pump" or activeKind == "Patch")
	mobileActionBtn.Visible = locked and isMobileTouch() and needsHoldOrTapBtn
	if not locked then activeMobileInput = nil end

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

-- Free-Look Camera Focus (gentle FOV zoom ONLY — camera stays Custom so players can look 360° for waves/crabs!)
local function setRepairCameraFocus(active: boolean)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if localPlayer:GetAttribute("VS07_CutsceneActive") == true or localPlayer:GetAttribute("VS02_IsHelmsman") == true then
		return
	end
	TweenService:Create(cam, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = if active then 64 else 70,
	}):Play()
end

local function closeOverlay(notifyServer: boolean)
	local wasOpen = screenGui.Enabled
	screenGui.Enabled = false
	pumpHold = false
	activeKind = ""
	activeStationPart = nil
	repairLocalCF = nil
	activePrimaryAction = nil
	activeHoldChanged = nil
	activeNumberKey = nil
	clearWorkArea()
	setJumpLocked(false)
	localPlayer:SetAttribute("VS05_RepairLoop", "")
	if wasOpen then
		setRepairCameraFocus(false)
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
	if not screenGui.Enabled then return end
	if input.KeyCode == Enum.KeyCode.Escape then
		closeOverlay(true)
		return
	end
	if activeNumberKey then
		local numMap = {
			[Enum.KeyCode.One] = 1,
			[Enum.KeyCode.Two] = 2,
			[Enum.KeyCode.Three] = 3,
			[Enum.KeyCode.Four] = 4,
		}
		local n = numMap[input.KeyCode]
		if n then
			activeNumberKey(n)
			return
		end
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
	if type(payload) ~= "table" then return end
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
		if floatShell:GetAttribute("CustomLayout") ~= true then
			floatShell.AnchorPoint = Vector2.new(0.5, 0.5)
			floatShell.Position = baseWidgetPos
		end
		buildModeUI(activeKind)
		refreshHeader()
		screenGui.Enabled = true
		UIManager.NotifyModalOpened("MiniGame")

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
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
		setRepairCameraFocus(true)
	elseif payload.Action == "Update" then
		progress = payload.Progress or progress
		refreshHeader()
	elseif payload.Action == "Complete" then
		addTrauma(0.38)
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
	if not char or char:GetAttribute("VS01_Ragdolled") == true then return end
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
		if floatShell.Visible and floatShell:GetAttribute("CustomLayout") ~= true then
			local s = trauma * trauma
			floatShell.Position = baseWidgetPos + UDim2.fromOffset(math.sin(shakeClock * 1.7) * 8 * s, math.cos(shakeClock * 2.3) * 6 * s)
		end
	elseif screenGui.Enabled and floatShell:GetAttribute("CustomLayout") ~= true and floatShell.Position ~= baseWidgetPos then
		floatShell.Position = baseWidgetPos
	end

	if not screenGui.Enabled then return end
	local char = localPlayer.Character
	if char and char:GetAttribute("VS01_Ragdolled") == true then
		closeOverlay(true)
		return
	end

	if activeKind == "Engine" then
		local cfg = MiniGameConfig.Tuning.Engine
		-- Steady passive repair progress while working on the boiler
		engPassiveAcc += dt
		if engPassiveAcc >= cfg.PassiveTickInterval then
			engPassiveAcc -= cfg.PassiveTickInterval
			fireStep("PassiveTick", true)
		end

		if engState == "Wait" then
			engTimer -= dt
			if engStatusLbl then
				engStatusLbl.Text = Localization.T("MG_ENG_WAIT")
				engStatusLbl.TextColor3 = UITheme.Colors.GlossGreen
			end
			if engTimer <= 0 then
				engState = "Warn"
				engTimer = cfg.WarnLeadSec
				-- High-pitched "DING!" anticipation sound (Violence District style!)
				local s = Sfx.play("ui_click", nil, 0.02)
				if s then s.PlaybackSpeed = 1.85 end
				if engRingStroke then engRingStroke.Color = UITheme.Colors.GlossGold end
				popWidgetScale(1.06)
			end
		elseif engState == "Warn" then
			engTimer -= dt
			if engStatusLbl then
				engStatusLbl.Text = if isMobileTouch() then Localization.T("MG_ENG_DING_TOUCH") else Localization.T("MG_ENG_DING")
				engStatusLbl.TextColor3 = UITheme.Colors.GlossGold
			end
			if engTimer <= 0 then
				engState = "Active"
				engNeedleDeg = 0
				if engNeedlePivot then
					engNeedlePivot.Rotation = 0
					engNeedlePivot.Visible = true
				end
			end
		elseif engState == "Active" then
			engNeedleDeg += dt * cfg.NeedleDegPerSec
			if engNeedlePivot then
				engNeedlePivot.Rotation = engNeedleDeg
			end
			if engNeedleDeg >= 360 then
				-- Missed entire skill check!
				engState = "Wait"
				engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
				if engNeedlePivot then engNeedlePivot.Visible = false end
				if engRingStroke then engRingStroke.Color = UITheme.Colors.OutlineBlack end
				fireMiss("Overheat", true, "STEAM BLAST!")
				engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
				updateEngineDialColors()
			end
		end

	elseif activeKind == "Patch" then
		local cfg = MiniGameConfig.Tuning.Patch
		local cur = nailButtons[nailActiveIdx]
		if cur and not cur.Done then
			nailRingScale -= dt * nailSpeed
			if nailRingScale <= 0.20 then
				nailRingScale = 1.0
			end
			cur.Ring.Size = UDim2.fromScale(nailRingScale, nailRingScale)
			local inBull = nailRingScale >= cfg.BullseyeMin and nailRingScale <= cfg.BullseyeMax
			local inGood = nailRingScale >= cfg.GoodMin and nailRingScale <= cfg.GoodMax
			cur.Stroke.Color = if inBull
				then UITheme.Colors.GlossGold
				elseif inGood then UITheme.Colors.GlossGreen
				else UITheme.Colors.White
		end

	elseif activeKind == "Electrical" then
		elecTimeLeft -= dt
		local cur = elecBreakers[elecActiveIdx]
		if cur then
			cur.TimerFill.Size = UDim2.fromScale(math.clamp(elecTimeLeft / math.max(0.1, elecWindowMax), 0, 1), 1)
		end
		if elecTimeLeft <= 0 then
			local cfg = MiniGameConfig.Tuning.Electrical
			local nextIdx = (elecActiveIdx % cfg.BreakerCount) + 1
			elecActiveIdx = nextIdx
			local pctFrac = math.clamp(progress / 100, 0, 1)
			elecWindowMax = cfg.StartWindowSec - (cfg.StartWindowSec - cfg.MinWindowSec) * pctFrac
			elecTimeLeft = elecWindowMax
			elecSpawnedAt = os.clock()
			for i, b in ipairs(elecBreakers) do
				local isLit = (i == elecActiveIdx)
				b.Btn.BackgroundColor3 = if isLit then UITheme.Colors.GlossGreenBot else Color3.fromRGB(44, 52, 72)
				b.Handle.Position = if isLit then UDim2.new(0.5, -14, 0, 8) else UDim2.new(0.5, -14, 1, -26)
				b.TimerFill.Visible = isLit
				b.TimerFill.Size = UDim2.fromScale(1, 1)
			end
			fireMiss("Zap", false, "TOO SLOW! ZAP!")
		end

	elseif activeKind == "Pump" and uiPumpNeedle then
		local cfg = MiniGameConfig.Tuning.Pump
		local now = os.clock()
		local jammed = now < pumpJamUntil
		if pumpHold and not jammed then
			pumpPressure = math.min(1.0, pumpPressure + dt * cfg.PressureRiseRate)
		else
			pumpPressure = math.max(0.05, pumpPressure - dt * cfg.PressureFallRate)
		end
		uiPumpNeedle.Position = UDim2.new(pumpPressure, -5, 0, -4)
		if uiPumpWheel then
			local spinRate = if pumpHold and not jammed then (180 + pumpPressure * 520) else (25 + pumpPressure * 90)
			pumpWheelAngle = (pumpWheelAngle + dt * spinRate) % 360
			uiPumpWheel.Rotation = pumpWheelAngle
		end

		if pumpPressure >= cfg.OverpressureThreshold and not jammed then
			pumpHold = false
			pumpPressure = 0.20
			pumpTickAcc = 0
			pumpSweetStreak = 0
			pumpJamUntil = now + cfg.JamCooldownSec
			fireMiss("Jam", true, "VALVE JAMMED!")
		else
			local inSweet = not jammed and pumpPressure >= cfg.SweetZoneMin and pumpPressure <= cfg.SweetZoneMax
			if inSweet then
				pumpTickAcc += dt
				if pumpTickAcc >= cfg.TickIntervalSec then
					pumpTickAcc = 0
					pumpSweetStreak += 1
					fireStep(if pumpSweetStreak >= 3 then "TurboTick" else "Tick")
				end
			else
				pumpTickAcc = math.max(0, pumpTickAcc - dt * 0.5)
				pumpSweetStreak = 0
			end
			if uiPumpLbl then
				uiPumpLbl.Text = if jammed
					then Localization.T("MG_PUMP_JAM")
					elseif inSweet then (if pumpSweetStreak >= 2 then Localization.T("MG_PUMP_TURBO") else Localization.T("MG_PUMP_OK"))
					else Localization.T("MG_PUMP_KEEP")
				uiPumpLbl.TextColor3 = if jammed
					then UITheme.Colors.GlossRed
					elseif inSweet then UITheme.Colors.GlossGreen
					else UITheme.Colors.GlossGold
			end
		end
	end
end)
