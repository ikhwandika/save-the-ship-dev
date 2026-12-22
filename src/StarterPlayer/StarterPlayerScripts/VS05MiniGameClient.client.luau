--!strict
-- VS05MiniGameClient: Frameless Violence-District/Doors/Pressure Repair Mini-Games
--   + Free-Look 360 Camera + Walk-Away Cancel + Real 3D Station VFX & Physical Feedback!
--   1. Engine     -> Frameless Center-Screen Circular Skill Check (appears ONLY on "DING!") + Passive Progress
--   2. Patch      -> 5-Nail Wood Plank (Click/Tap Glowing Nail or [SPACE]; never soft-locks!)
--   3. Electrical -> 4-Breaker Whack-a-Switch (Click/Tap Green Breaker or [1-4]; NO Space auto-cheat!)
--   4. Pump       -> Hollow-Rim Pressure Valve Hold & Release (Hold to Crank, Release before Red)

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
local progress = 0
local comboStreak = 0
local lastPulseAt = 0
local lastStepAt = 0
local walkAwayAccum = 0

-- Game-Feel state (Free-Look 360 stays enabled!)
local trauma = 0
local shakeClock = 0
local flashOverlayAlpha = 0
local flashOverlayColor = Color3.fromRGB(255, 255, 255)

-- Engine (Frameless Circular Skill Check) state
local engState: "Wait" | "Warn" | "Active" = "Wait"
local engTimer = 1.6
local engPassiveAcc = 0.0
local engNeedleDeg = 0.0
local engZoneCenterDeg = 200.0
local engDialWrap: Frame? = nil
local engDialScale: UIScale? = nil
local engArcSegments: { { Frame: Frame, Deg: number } } = {}
local engNeedlePivot: Frame? = nil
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
local elecBreakers: { { Btn: TextButton, Handle: Frame, Led: Frame, TimerFill: Frame } } = {}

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

-- Bind to StarterGui.VS05_MiniGameHUD
local screenGuiInst = playerGui:WaitForChild("VS05_MiniGameHUD", 15)
if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
	warn("[VS05MiniGameClient] Missing VS05_MiniGameHUD; aborting UI bind.")
	return
end
local screenGui = screenGuiInst
UIManager.RegisterScreenGui(screenGui)

local flashFrame = screenGui:WaitForChild("HazardFlash") :: Frame
-- Hide legacy bulky opaque box so 90%+ of screen stays open & frameless!
local legacyWidget = screenGui:FindFirstChild("DiegeticRepairWidget")
if legacyWidget and legacyWidget:IsA("GuiObject") then
	legacyWidget.Visible = false
end
local legacyZone = screenGui:FindFirstChild("ThumbActionZone")
if legacyZone and legacyZone:IsA("GuiObject") then
	legacyZone.Visible = false
end

local function isMobileTouch(): boolean
	return UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- === CLEAN FRAMELESS HUD (Violence District / DBD Style) ===
local oldClean = screenGui:FindFirstChild("FramelessRepairRoot")
if oldClean then oldClean:Destroy() end

local rootGui = Instance.new("Frame")
rootGui.Name = "FramelessRepairRoot"
rootGui.Size = UDim2.fromScale(1, 1)
rootGui.BackgroundTransparency = 1
rootGui.BorderSizePixel = 0
rootGui.Parent = screenGui

-- 1. Sleek Slim Progress Bar at Bottom-Center (no bulky opaque card!)
local progWrap = Instance.new("Frame")
progWrap.Name = "SlimProgressWrap"
progWrap.Size = UDim2.fromOffset(320, 44)
progWrap.AnchorPoint = Vector2.new(0.5, 1)
progWrap.Position = UDim2.new(0.5, 0, 1, -86)
progWrap.BackgroundTransparency = 1
progWrap.ZIndex = 10
progWrap.Parent = rootGui

local titleLabel = UITheme.MakeOutlinedText(progWrap, "REPAIR 0%", 15, UITheme.Colors.White, 2.5)
titleLabel.Size = UDim2.new(1, -34, 0, 22)
titleLabel.Position = UDim2.fromOffset(0, 0)
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.ZIndex = 11

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -34, 0, 12)
barBg.Position = UDim2.fromOffset(0, 26)
barBg.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
barBg.BackgroundTransparency = 0.20
barBg.BorderSizePixel = 0
barBg.ZIndex = 10
barBg.Parent = progWrap
Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)
UITheme.AddStroke(barBg, UITheme.Colors.OutlineBlack, 2.2)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = UITheme.Colors.GlossGold
barFill.BorderSizePixel = 0
barFill.ZIndex = 11
barFill.Parent = barBg
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "Btn_CancelClean"
closeBtn.Size = UDim2.fromOffset(28, 28)
closeBtn.AnchorPoint = Vector2.new(1, 0.5)
closeBtn.Position = UDim2.new(1, 0, 0.5, 4)
closeBtn.BackgroundColor3 = UITheme.Colors.GlossRedBot
closeBtn.BorderSizePixel = 0
closeBtn.Font = UITheme.Fonts.Display
closeBtn.Text = "X"
closeBtn.TextSize = 15
closeBtn.TextColor3 = UITheme.Colors.White
closeBtn.ZIndex = 12
closeBtn.Parent = progWrap
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1, 0)
UITheme.AddStroke(closeBtn, UITheme.Colors.OutlineBlack, 2.2)

-- 2. Frameless Floating Stage (holds active mode visual cleanly with zero opaque background box!)
local stageWrap = Instance.new("Frame")
stageWrap.Name = "FramelessStage"
stageWrap.Size = UDim2.fromOffset(360, 180)
stageWrap.AnchorPoint = Vector2.new(0.5, 0.5)
stageWrap.Position = UDim2.new(0.5, 0, 0.54, 0)
stageWrap.BackgroundTransparency = 1
stageWrap.BorderSizePixel = 0
stageWrap.ZIndex = 10
stageWrap.Parent = rootGui
local stageScale = Instance.new("UIScale")
stageScale.Parent = stageWrap
local baseStagePos = UDim2.new(0.5, 0, 0.54, 0)

-- 3. Dedicated Mobile Action Button (ONLY shown for Engine Skill Check & Pump Hold!)
local mobileActionBtn, mobileActionLbl = UITheme.MakeGlossyButton(
	"Btn_MobileMiniGameAction",
	"HIT!",
	"Orange",
	UDim2.fromOffset(132, 132),
	24
)
mobileActionBtn.AnchorPoint = Vector2.new(1, 1)
mobileActionBtn.Position = UDim2.new(1, -26, 1, -26)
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

local function popStageScale(peak: number)
	stageScale.Scale = peak
	TweenService:Create(stageScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
end

local function setMobileBtnStyle(text: string, palette: UITheme.GlossyColor)
	mobileActionLbl.Text = Localization.TranslateText(text)
	local ramp = MOBILE_PALETTE_RAMPS[palette]
	if ramp then
		mobileActionBtn.BackgroundColor3 = ramp.Bevel
		if mobileBtnGrad then mobileBtnGrad.Color = ColorSequence.new(ramp.Top, ramp.Bot) end
	end
end

local function spawnPopText(text: string, color: Color3, textSize: number?)
	local pop = UITheme.MakeOutlinedText(screenGui, Localization.TranslateText(text), textSize or 24, color, 3.2)
	pop.Size = UDim2.fromOffset(300, 42)
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.new(0.5, math.random(-24, 24), 0.40, 0)
	pop.ZIndex = 18
	local sc = Instance.new("UIScale")
	sc.Scale = 0.45
	sc.Parent = pop
	TweenService:Create(sc, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	TweenService:Create(pop, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pop.Position + UDim2.fromOffset(0, -48),
		TextTransparency = 1,
	}):Play()
	task.delay(0.75, function()
		if pop.Parent then pop:Destroy() end
	end)
end

-- === REAL 3D STATION VFX & PHYSICAL FEEDBACK ===
local function spawnStationBurst(colorA: Color3, colorB: Color3, count: number, speedMin: number, speedMax: number, sizeStart: number)
	local part = activeStationPart
	if not (part and part.Parent) then return end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 1.5, 0)
	att.Parent = part
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(colorA, colorB)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, sizeStart), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.35, 0.75)
	pe.Speed = NumberRange.new(speedMin, speedMax)
	pe.SpreadAngle = Vector2.new(65, 65)
	pe.Acceleration = Vector3.new(0, -18, 0)
	pe.Parent = att
	pe:Emit(count)
	task.delay(0.95, function()
		if att.Parent then att:Destroy() end
	end)
end

local function applyPhysicalFeedback(kind: string, isMiss: boolean)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

	if kind == "Engine" then
		if isMiss then
			spawnStationBurst(Color3.fromRGB(245, 250, 255), Color3.fromRGB(190, 205, 220), 42, 16, 30, 2.2)
			if hrp and activeStationPart then
				local away = hrp.Position - activeStationPart.Position
				local flat = Vector3.new(away.X, 0, away.Z)
				local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
				hrp.AssemblyLinearVelocity += dir * 18 + Vector3.new(0, 8, 0)
			end
		else
			spawnStationBurst(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 110, 30), 22, 10, 22, 0.45)
		end
	elseif kind == "Patch" then
		if isMiss then
			spawnStationBurst(Color3.fromRGB(160, 225, 255), Color3.fromRGB(70, 160, 230), 26, 12, 24, 0.9)
		else
			spawnStationBurst(Color3.fromRGB(185, 130, 72), Color3.fromRGB(115, 76, 40), 16, 8, 18, 0.55)
			if activeStationPart then
				local scaleMult = math.clamp(1 - (progress / 100) * 0.75, 0.25, 1)
				for _, d in ipairs(activeStationPart:GetDescendants()) do
					if d:IsA("ParticleEmitter") then
						d.Rate = math.max(8, math.floor(45 * scaleMult))
					end
				end
			end
		end
	elseif kind == "Electrical" then
		if isMiss then
			spawnStationBurst(Color3.fromRGB(120, 235, 255), Color3.fromRGB(40, 140, 255), 34, 14, 28, 0.65)
			if hrp then
				hrp.AssemblyLinearVelocity += Vector3.new(0, 14, 0)
			end
		else
			spawnStationBurst(Color3.fromRGB(140, 255, 180), Color3.fromRGB(60, 220, 120), 14, 8, 16, 0.4)
		end
	elseif kind == "Pump" then
		if isMiss then
			spawnStationBurst(Color3.fromRGB(255, 180, 120), Color3.fromRGB(200, 210, 220), 30, 12, 24, 1.4)
		else
			spawnStationBurst(Color3.fromRGB(160, 230, 255), Color3.fromRGB(230, 248, 255), 14, 10, 18, 0.75)
		end
	end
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
	flashOverlayAlpha = math.clamp(alpha, 0, 0.45)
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
	applyPhysicalFeedback(activeKind, false)

	if q == "Great" then
		addTrauma(0.38)
		popStageScale(1.12)
		triggerFlash(UITheme.Colors.GlossGold, 0.20)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.55, 1.15 + (comboStreak - 1) * 0.07) end
		spawnPopText(Localization.T("MG_POP_GREAT", gain), UITheme.Colors.GlossGold, 26)
	elseif q == "FastFlip" then
		addTrauma(0.26)
		popStageScale(1.10)
		local s = Sfx.play("breaker_flip", nil, 0.02)
		if s then s.PlaybackSpeed = 1.25 end
		spawnPopText(Localization.T("MG_POP_FAST", gain), UITheme.Colors.GlossGold, 24)
	elseif q == "Perfect" then
		addTrauma(0.30)
		popStageScale(1.10)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.5, 1.0 + (comboStreak - 1) * 0.09) end
		spawnPopText(Localization.T("MG_POP_BULLSEYE", comboStreak, gain), UITheme.Colors.GlossGold, 24)
	elseif q == "Good" then
		addTrauma(0.18)
		popStageScale(1.06)
		local s = Sfx.play(if activeKind == "Electrical" then "breaker_flip" else "ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.35, 0.96 + (comboStreak - 1) * 0.06) end
		spawnPopText(Localization.T("MG_POP_GOOD", gain), UITheme.Colors.GlossGreen, 22)
	elseif q == "TurboTick" then
		addTrauma(0.16)
		popStageScale(1.06)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.45, 1.0 + comboStreak * 0.05) end
		spawnPopText(Localization.T("MG_POP_TURBO", comboStreak, gain), UITheme.Colors.GlossGold, 22)
	else
		addTrauma(0.10)
		popStageScale(1.04)
		spawnPopText(Localization.T("MG_POP_LOCKED", gain), UITheme.Colors.GlossGreen, 20)
	end

	stepRemote:FireServer("Hit", q)
end

local function fireMiss(reason: string, isSevere: boolean?, customPop: string?)
	local now = os.clock()
	if now - lastStepAt < 0.10 then return end
	lastStepAt = now
	comboStreak = 0
	popStageScale(0.90)
	addTrauma(if isSevere then 0.72 else 0.44)
	applyPhysicalFeedback(activeKind, true)

	if activeKind == "Engine" then
		triggerFlash(Color3.fromRGB(255, 228, 200), 0.42)
		Sfx.play("engine_explode", nil, 0.05)
		spawnPopText(customPop or "STEAM BLAST!", UITheme.Colors.GlossRed, 25)
	elseif activeKind == "Patch" then
		triggerFlash(Color3.fromRGB(80, 195, 255), 0.28)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.55 end
		spawnPopText(customPop or "SPLASH! MISS!", UITheme.Colors.GlossBlue, 23)
	elseif activeKind == "Electrical" then
		triggerFlash(Color3.fromRGB(96, 226, 255), 0.36)
		local s = Sfx.play("breaker_flip", nil, 0.04)
		if s then s.PlaybackSpeed = 0.62 end
		spawnPopText(customPop or "WRONG BREAKER!", UITheme.Colors.GlossBlue, 23)
	else
		triggerFlash(Color3.fromRGB(255, 196, 86), 0.26)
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

local function clearStage()
	for _, child in ipairs(stageWrap:GetChildren()) do
		if not child:IsA("UIScale") then
			child:Destroy()
		end
	end
	table.clear(engArcSegments)
	table.clear(nailButtons)
	table.clear(elecBreakers)
	engDialWrap = nil
	engDialScale = nil
	engNeedlePivot = nil
	engRingStroke = nil
	uiPumpWheel = nil
	uiPumpNeedle = nil
	uiPumpLbl = nil
end

local activePrimaryAction: (() -> ())? = nil
local activeHoldChanged: ((boolean) -> ())? = nil
local activeNumberKey: ((number) -> ())? = nil

local function angleDiff(a: number, b: number): number
	local d = math.abs((a - b) % 360)
	return if d > 180 then 360 - d else d
end

local function updateEngineArcs()
	local cfg = MiniGameConfig.Tuning.Engine
	for _, seg in ipairs(engArcSegments) do
		local diff = angleDiff(seg.Deg, engZoneCenterDeg)
		if diff <= cfg.GreatArcDeg * 0.5 then
			seg.Frame.Visible = true
			seg.Frame.BackgroundColor3 = UITheme.Colors.White
			seg.Frame.Size = UDim2.fromOffset(7, 13)
			seg.Frame.ZIndex = 14
		elseif diff <= cfg.GoodArcDeg * 0.5 then
			seg.Frame.Visible = true
			seg.Frame.BackgroundColor3 = UITheme.Colors.GlossGreen
			seg.Frame.Size = UDim2.fromOffset(6, 9)
			seg.Frame.ZIndex = 13
		else
			seg.Frame.Visible = false
		end
	end
end

local function setEngineDialVisible(show: boolean)
	if not (engDialWrap and engDialScale) then return end
	if show then
		engDialWrap.Visible = true
		engDialScale.Scale = 0.65
		TweenService:Create(engDialScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	else
		engDialWrap.Visible = false
	end
end

local function buildModeUI(kind: string)
	clearStage()
	activePrimaryAction = nil
	activeHoldChanged = nil
	activeNumberKey = nil
	comboStreak = 0

	if kind == "Engine" then
		-- 1. VIOLENCE DISTRICT / DBD FRAMELESS CIRCULAR SKILL CHECK (Hidden until "DING!"!)
		local cfg = MiniGameConfig.Tuning.Engine
		engState = "Wait"
		engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
		engPassiveAcc = 0
		engNeedleDeg = 0
		engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
		setMobileBtnStyle("HIT!", "Blue")

		local dial = Instance.new("Frame")
		dial.Name = "SkillCheckRing"
		dial.Size = UDim2.fromOffset(156, 156)
		dial.AnchorPoint = Vector2.new(0.5, 0.5)
		dial.Position = UDim2.fromScale(0.5, 0.45)
		dial.BackgroundTransparency = 1
		dial.Visible = false
		dial.ZIndex = 11
		dial.Parent = stageWrap
		local dScale = Instance.new("UIScale")
		dScale.Parent = dial
		engDialWrap = dial
		engDialScale = dScale

		local ring = Instance.new("Frame")
		ring.Size = UDim2.fromOffset(132, 132)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
		ring.BackgroundTransparency = 0.72
		ring.BorderSizePixel = 0
		ring.ZIndex = 11
		ring.Parent = dial
		Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
		engRingStroke = UITheme.AddStroke(ring, Color3.fromRGB(220, 232, 248), 3.5, 0.15)

		-- 72 tangential rotated segments for smooth solid curved Green & White Great arcs
		local radius = 66
		for i = 0, 71 do
			local deg = i * 5
			local rad = math.rad(deg - 90)
			local seg = Instance.new("Frame")
			seg.AnchorPoint = Vector2.new(0.5, 0.5)
			seg.Position = UDim2.new(0.5, math.cos(rad) * radius, 0.5, math.sin(rad) * radius)
			seg.Rotation = deg
			seg.Size = UDim2.fromOffset(6, 9)
			seg.BorderSizePixel = 0
			seg.Visible = false
			seg.ZIndex = 13
			seg.Parent = dial
			table.insert(engArcSegments, { Frame = seg, Deg = deg })
		end
		updateEngineArcs()

		local keyCap = UITheme.MakeOutlinedText(dial, if isMobileTouch() then "TAP!" else "SPACE", 16, UITheme.Colors.White, 2.5)
		keyCap.Size = UDim2.fromOffset(80, 26)
		keyCap.AnchorPoint = Vector2.new(0.5, 0.5)
		keyCap.Position = UDim2.fromScale(0.5, 0.5)
		keyCap.ZIndex = 14

		local pivot = Instance.new("Frame")
		pivot.Size = UDim2.fromScale(1, 1)
		pivot.BackgroundTransparency = 1
		pivot.ZIndex = 15
		pivot.Visible = false
		pivot.Parent = dial
		local needle = Instance.new("Frame")
		needle.Size = UDim2.fromOffset(4, 22)
		needle.AnchorPoint = Vector2.new(0.5, 0.5)
		needle.Position = UDim2.new(0.5, 0, 0.5, -radius)
		needle.BackgroundColor3 = Color3.fromRGB(255, 56, 56)
		needle.BorderSizePixel = 0
		needle.ZIndex = 16
		needle.Parent = pivot
		Instance.new("UICorner", needle).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(needle, UITheme.Colors.White, 1.2)
		engNeedlePivot = pivot

		activePrimaryAction = function()
			if engState ~= "Active" then return end
			local diff = angleDiff(engNeedleDeg, engZoneCenterDeg)
			engState = "Wait"
			engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
			if engNeedlePivot then engNeedlePivot.Visible = false end
			setEngineDialVisible(false)

			if diff <= cfg.GreatArcDeg * 0.5 then
				fireStep("Great")
			elseif diff <= cfg.GoodArcDeg * 0.5 then
				fireStep("Good")
			else
				fireMiss("Overheat", true, "STEAM BLAST!")
			end
			engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
			updateEngineArcs()
		end

	elseif kind == "Patch" then
		-- 2. CLEAN 5-NAIL WOOD PLANK (Direct Click/Tap Nail or [SPACE]; NEVER soft-locks!)
		local cfg = MiniGameConfig.Tuning.Patch
		nailActiveIdx = 1
		nailRingScale = 1.0
		nailSpeed = cfg.StartSpeed

		local plank = Instance.new("Frame")
		plank.Size = UDim2.fromOffset(340, 114)
		plank.AnchorPoint = Vector2.new(0.5, 0.5)
		plank.Position = UDim2.fromScale(0.5, 0.62)
		plank.BackgroundColor3 = Color3.fromRGB(134, 88, 48)
		plank.BorderSizePixel = 0
		plank.Active = true
		plank.ZIndex = 10
		plank.Parent = stageWrap
		Instance.new("UICorner", plank).CornerRadius = UDim.new(0, 12)
		UITheme.AddStroke(plank, UITheme.Colors.OutlineBlack, 3)

		for _, yOff in ipairs({ 0.30, 0.68 }) do
			local g = Instance.new("Frame")
			g.Size = UDim2.new(0.94, 0, 0, 2)
			g.Position = UDim2.fromScale(0.03, yOff)
			g.BackgroundColor3 = Color3.fromRGB(92, 58, 30)
			g.BackgroundTransparency = 0.45
			g.BorderSizePixel = 0
			g.ZIndex = 10
			g.Parent = plank
		end

		local function refreshNails()
			if nailActiveIdx > #nailButtons then
				nailActiveIdx = 1
				for _, n in ipairs(nailButtons) do
					n.Done = false
				end
			end
			for i, n in ipairs(nailButtons) do
				local isCur = (not n.Done) and (i == nailActiveIdx)
				n.Ring.Visible = isCur
				if n.Done then
					n.Head.BackgroundColor3 = Color3.fromRGB(82, 92, 108)
					n.Head.Size = UDim2.fromOffset(18, 18)
				elseif isCur then
					n.Head.BackgroundColor3 = UITheme.Colors.GlossGold
					n.Head.Size = UDim2.fromOffset(26, 26)
				else
					n.Head.BackgroundColor3 = Color3.fromRGB(48, 32, 22)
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
			btn.Size = UDim2.fromOffset(62, 62)
			btn.AnchorPoint = Vector2.new(0.5, 0.5)
			btn.Position = UDim2.fromScale(pos.X, pos.Y)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 12
			btn.Parent = plank

			local ring = Instance.new("Frame")
			ring.Size = UDim2.fromScale(1, 1)
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.BackgroundTransparency = 1
			ring.ZIndex = 13
			ring.Parent = btn
			Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
			local st = UITheme.AddStroke(ring, UITheme.Colors.White, 3.5)

			local head = Instance.new("Frame")
			head.Size = UDim2.fromOffset(22, 22)
			head.AnchorPoint = Vector2.new(0.5, 0.5)
			head.Position = UDim2.fromScale(0.5, 0.5)
			head.BackgroundColor3 = UITheme.Colors.GlossGold
			head.BorderSizePixel = 0
			head.ZIndex = 14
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
		-- 3. DOORS 4-BREAKER WHACK-A-SWITCH (Click/Tap Green Breaker OR press 1-4; NO Space auto-cheat!)
		local cfg = MiniGameConfig.Tuning.Electrical

		local row = Instance.new("Frame")
		row.Size = UDim2.fromOffset(324, 108)
		row.AnchorPoint = Vector2.new(0.5, 0.5)
		row.Position = UDim2.fromScale(0.5, 0.62)
		row.BackgroundTransparency = 1
		row.ZIndex = 10
		row.Parent = stageWrap
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, 10)
		list.Parent = row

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
				b.Btn.BackgroundColor3 = if isLit then Color3.fromRGB(32, 178, 78) else Color3.fromRGB(34, 42, 58)
				b.Led.BackgroundColor3 = if isLit then UITheme.Colors.GlossGreen else Color3.fromRGB(72, 32, 36)
				b.Handle.Position = if isLit then UDim2.new(0.5, -16, 0, 22) else UDim2.new(0.5, -16, 1, -34)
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

		for i = 1, cfg.BreakerCount do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(72, 104)
			btn.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
			btn.BorderSizePixel = 0
			btn.Text = ""
			btn.AutoButtonColor = false
			btn.ZIndex = 11
			btn.Parent = row
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
			UITheme.AddStroke(btn, UITheme.Colors.OutlineBlack, 3)

			local led = Instance.new("Frame")
			led.Size = UDim2.fromOffset(12, 12)
			led.AnchorPoint = Vector2.new(0.5, 0)
			led.Position = UDim2.new(0.5, 0, 0, 6)
			led.BackgroundColor3 = Color3.fromRGB(72, 32, 36)
			led.BorderSizePixel = 0
			led.ZIndex = 12
			led.Parent = btn
			Instance.new("UICorner", led).CornerRadius = UDim.new(1, 0)

			local handle = Instance.new("Frame")
			handle.Size = UDim2.fromOffset(32, 20)
			handle.Position = UDim2.new(0.5, -16, 1, -34)
			handle.BackgroundColor3 = UITheme.Colors.White
			handle.BorderSizePixel = 0
			handle.ZIndex = 12
			handle.Parent = btn
			Instance.new("UICorner", handle).CornerRadius = UDim.new(0, 5)
			UITheme.AddStroke(handle, UITheme.Colors.OutlineBlack, 2)

			local lbl = UITheme.MakeOutlinedText(btn, tostring(i), 20, UITheme.Colors.White, 2.5)
			lbl.Size = UDim2.new(1, 0, 0, 24)
			lbl.Position = UDim2.new(0, 0, 0.5, -6)
			lbl.ZIndex = 13

			local tBg = Instance.new("Frame")
			tBg.Size = UDim2.new(0.84, 0, 0, 6)
			tBg.Position = UDim2.new(0.08, 0, 1, -10)
			tBg.BackgroundColor3 = UITheme.Colors.TrackNavy
			tBg.BorderSizePixel = 0
			tBg.ZIndex = 12
			tBg.Parent = btn
			local tFill = Instance.new("Frame")
			tFill.Size = UDim2.fromScale(1, 1)
			tFill.BackgroundColor3 = UITheme.Colors.GlossGold
			tFill.BorderSizePixel = 0
			tFill.ZIndex = 13
			tFill.Parent = tBg

			btn.Activated:Connect(function()
				pressBreaker(i)
			end)
			table.insert(elecBreakers, { Btn = btn, Handle = handle, Led = led, TimerFill = tFill })
		end
		pickNextBreaker()

		activeNumberKey = pressBreaker

	elseif kind == "Pump" then
		-- 4. PRESSURE VALVE HOLD & RELEASE (Hollow-Rim Valve Wheel + Crisp Pressure Bar!)
		local cfg = MiniGameConfig.Tuning.Pump
		pumpHold = false
		pumpPressure = 0.16
		pumpWheelAngle = 0
		pumpTickAcc = 0
		pumpSweetStreak = 0
		pumpJamUntil = 0
		setMobileBtnStyle("HOLD!", "Green")

		local wrap = Instance.new("Frame")
		wrap.Size = UDim2.fromOffset(320, 96)
		wrap.AnchorPoint = Vector2.new(0.5, 0.5)
		wrap.Position = UDim2.fromScale(0.5, 0.64)
		wrap.BackgroundTransparency = 1
		wrap.ZIndex = 10
		wrap.Parent = stageWrap

		local wheel = Instance.new("Frame")
		wheel.Size = UDim2.fromOffset(82, 82)
		wheel.AnchorPoint = Vector2.new(0.5, 0.5)
		wheel.Position = UDim2.fromOffset(44, 48)
		wheel.BackgroundTransparency = 1
		wheel.ZIndex = 11
		wheel.Parent = wrap
		Instance.new("UICorner", wheel).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(wheel, UITheme.Colors.GlossRedBot, 9)

		for _, rot in ipairs({ 0, 90 }) do
			local sp = Instance.new("Frame")
			sp.Size = UDim2.new(0.92, 0, 0, 7)
			sp.AnchorPoint = Vector2.new(0.5, 0.5)
			sp.Position = UDim2.fromScale(0.5, 0.5)
			sp.Rotation = rot
			sp.BackgroundColor3 = UITheme.Colors.GlossRedBot
			sp.BorderSizePixel = 0
			sp.ZIndex = 11
			sp.Parent = wheel
		end
		local hub = Instance.new("Frame")
		hub.Size = UDim2.fromOffset(22, 22)
		hub.AnchorPoint = Vector2.new(0.5, 0.5)
		hub.Position = UDim2.fromScale(0.5, 0.5)
		hub.BackgroundColor3 = Color3.fromRGB(215, 225, 238)
		hub.BorderSizePixel = 0
		hub.ZIndex = 12
		hub.Parent = wheel
		Instance.new("UICorner", hub).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(hub, UITheme.Colors.OutlineBlack, 2.5)
		uiPumpWheel = wheel

		local lbl = UITheme.MakeOutlinedText(wrap, Localization.T("MG_PUMP_KEEP"), 14, UITheme.Colors.GlossGold, 2.2)
		lbl.Size = UDim2.new(1, -104, 0, 22)
		lbl.Position = UDim2.fromOffset(102, 16)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.ZIndex = 12
		uiPumpLbl = lbl

		local bg = Instance.new("Frame")
		bg.Size = UDim2.new(1, -104, 0, 28)
		bg.Position = UDim2.fromOffset(102, 44)
		bg.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
		bg.BackgroundTransparency = 0.15
		bg.BorderSizePixel = 0
		bg.ZIndex = 11
		bg.Parent = wrap
		Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)
		UITheme.AddStroke(bg, UITheme.Colors.OutlineBlack, 2.6)

		local sweet = Instance.new("Frame")
		sweet.Size = UDim2.fromScale(cfg.SweetZoneMax - cfg.SweetZoneMin, 1)
		sweet.Position = UDim2.fromScale(cfg.SweetZoneMin, 0)
		sweet.BackgroundColor3 = UITheme.Colors.GlossGreenBot
		sweet.BackgroundTransparency = 0.35
		sweet.BorderSizePixel = 0
		sweet.ZIndex = 12
		sweet.Parent = bg
		UITheme.AddStroke(sweet, UITheme.Colors.GlossGreen, 2)

		local redZone = Instance.new("Frame")
		redZone.Size = UDim2.fromScale(1 - cfg.OverpressureThreshold, 1)
		redZone.Position = UDim2.fromScale(cfg.OverpressureThreshold, 0)
		redZone.BackgroundColor3 = UITheme.Colors.GlossRedBot
		redZone.BackgroundTransparency = 0.20
		redZone.BorderSizePixel = 0
		redZone.ZIndex = 12
		redZone.Parent = bg
		Instance.new("UICorner", redZone).CornerRadius = UDim.new(0, 6)

		local needle = Instance.new("Frame")
		needle.Size = UDim2.new(0, 8, 1, 8)
		needle.Position = UDim2.new(0.16, -4, 0, -4)
		needle.BackgroundColor3 = UITheme.Colors.White
		needle.BorderSizePixel = 0
		needle.ZIndex = 14
		needle.Parent = bg
		Instance.new("UICorner", needle).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(needle, UITheme.Colors.OutlineBlack, 2)
		uiPumpNeedle = needle

		activeHoldChanged = function(v: boolean)
			pumpHold = v
		end
	end
end

-- Unified Input Handling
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

	local needsMobileBtn = (activeKind == "Engine" or activeKind == "Pump")
	mobileActionBtn.Visible = locked and isMobileTouch() and needsMobileBtn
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
	walkAwayAccum = 0
	activeKind = ""
	activeStationPart = nil
	activePrimaryAction = nil
	activeHoldChanged = nil
	activeNumberKey = nil
	clearStage()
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
		if activeKind == "Engine" or activeKind == "Pump" then
			pcLmbHeld = true
			fireMinigameInput(true)
		end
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
		walkAwayAccum = 0
		buildModeUI(activeKind)
		refreshHeader()
		screenGui.Enabled = true
		UIManager.NotifyModalOpened("MiniGame")

		localPlayer:SetAttribute("VS05_RepairLoop", activeKind)
		setJumpLocked(true)
		setRepairCameraFocus(true)
	elseif payload.Action == "Update" then
		progress = payload.Progress or progress
		refreshHeader()
	elseif payload.Action == "Complete" then
		addTrauma(0.36)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = 1.35 end
		localPlayer:SetAttribute("VS05_ToolPulse", "Complete|" .. activeKind .. "|" .. tostring(os.clock()))
		closeOverlay(false)
	elseif payload.Action == "Close" then
		closeOverlay(false)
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
		if screenGui.Enabled then
			local s = trauma * trauma
			stageWrap.Position = baseStagePos + UDim2.fromOffset(math.sin(shakeClock * 1.7) * 8 * s, math.cos(shakeClock * 2.3) * 6 * s)
		end
	elseif screenGui.Enabled and stageWrap.Position ~= baseStagePos then
		stageWrap.Position = baseStagePos
	end

	if not screenGui.Enabled then return end

	-- Natural Walk-Away Cancel (no body freeze! Players can instantly run from Crabs or Rogue Waves!)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or char:GetAttribute("VS01_Ragdolled") == true or not hum or hum.Health <= 0 then
		closeOverlay(true)
		return
	end
	if hrp and activeStationPart and activeStationPart.Parent then
		if (hrp.Position - activeStationPart.Position).Magnitude > 14 then
			closeOverlay(true)
			return
		end
	end
	if hum.MoveDirection.Magnitude > 0.25 then
		walkAwayAccum += dt
		if walkAwayAccum >= 0.30 then
			closeOverlay(true)
			return
		end
	else
		walkAwayAccum = 0
	end

	if activeKind == "Engine" then
		local cfg = MiniGameConfig.Tuning.Engine
		if engState == "Wait" then
			engPassiveAcc += dt
			if engPassiveAcc >= cfg.PassiveTickInterval then
				engPassiveAcc -= cfg.PassiveTickInterval
				fireStep("PassiveTick", true)
			end
			engTimer -= dt
			if engTimer <= 0 then
				engState = "Warn"
				engTimer = cfg.WarnLeadSec
				local s = Sfx.play("ui_click", nil, 0.02)
				if s then s.PlaybackSpeed = 1.90 end
				setEngineDialVisible(true)
				if engRingStroke then engRingStroke.Color = UITheme.Colors.GlossGold end
			end
		elseif engState == "Warn" then
			engTimer -= dt
			if engTimer <= 0 then
				engState = "Active"
				engNeedleDeg = 0
				if engRingStroke then engRingStroke.Color = Color3.fromRGB(220, 232, 248) end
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
				engState = "Wait"
				engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
				if engNeedlePivot then engNeedlePivot.Visible = false end
				setEngineDialVisible(false)
				fireMiss("Overheat", true, "STEAM BLAST!")
				engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
				updateEngineArcs()
			end
		end

	elseif activeKind == "Patch" then
		local cfg = MiniGameConfig.Tuning.Patch
		local cur = nailButtons[nailActiveIdx]
		if cur and not cur.Done then
			nailRingScale -= dt * nailSpeed
			if nailRingScale <= 0.22 then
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
				b.Btn.BackgroundColor3 = if isLit then Color3.fromRGB(32, 178, 78) else Color3.fromRGB(34, 42, 58)
				b.Led.BackgroundColor3 = if isLit then UITheme.Colors.GlossGreen else Color3.fromRGB(72, 32, 36)
				b.Handle.Position = if isLit then UDim2.new(0.5, -16, 0, 22) else UDim2.new(0.5, -16, 1, -34)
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
		uiPumpNeedle.Position = UDim2.new(pumpPressure, -4, 0, -4)
		if uiPumpWheel then
			local spinRate = if pumpHold and not jammed then (180 + pumpPressure * 540) else (20 + pumpPressure * 80)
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
