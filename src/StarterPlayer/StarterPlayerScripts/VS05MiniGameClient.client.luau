--!strict
-- VS05MiniGameClient: Frameless Repair Mini-Games per Owner /grill-me spec:
--   • NO close button (walk away > 0.28s to cancel & flee Crabs/Waves instantly)
--   • Engine     -> 220x220 Violence District Skill Check (15-18s), Miss = 1.2s shock stun + exit prompt
--   • Electrical -> Asymmetric Monitor (3-step code) + 4 Neutral Breakers (1-4), Miss = 1.2s stun + exit prompt
--   • Patch      -> 6 random nails on wood plank, click/tap each 2x (NO Space shortcut!)
--   • Pump       -> Hybrid Circular Crank (touch/mouse drag + Scroll Wheel + alternating Q/E)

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

-- Stun state (Engine & Electrical Miss = 1.2s shock stun!)
local stunnedUntil = 0
local savedStunWalk: number? = nil
local savedStunJumpP: number? = nil
local savedStunJumpH: number? = nil

-- Game-Feel state (Free-Look 360 stays enabled!)
local trauma = 0
local shakeClock = 0
local flashOverlayAlpha = 0
local flashOverlayColor = Color3.fromRGB(255, 255, 255)

-- Engine (220x220 Circular Skill Check) state
local engState: "Wait" | "Warn" | "Active" = "Wait"
local engTimer = 1.6
local engPassiveAcc = 0.0
local engNeedleDeg = 0.0
local engZoneCenterDeg = 200.0
local engGreatCenterDeg = 200.0
local engDialWrap: Frame? = nil
local engDialScale: UIScale? = nil
local engArcSegments: { { Frame: Frame, Deg: number } } = {}
local engNeedlePivot: Frame? = nil
local engRingStroke: UIStroke? = nil

-- Patch (6 Random Nails, 2x click/tap with 2nd-hit timing ring) state
local nailButtons: { { Btn: TextButton, Head: Frame, Glow: UIStroke, Ring: Frame, RingStroke: UIStroke, Hits: number } } = {}
local nailActiveIdx = 1
local nailRingScale = 1.0
local nailRingSpeed = 1.05

-- Electrical (Asymmetric Monitor + 4 Neutral Breakers) state
local elecSeq: { number } = {}
local elecSeqStep = 1
local elecStepTimeLeft = 2.2
local elecStepSpawnAt = 0.0
local elecSlotLbls: { TextLabel } = {}
local elecSlotFrames: { Frame } = {}
local elecTimerFill: Frame? = nil

-- Pump (Hybrid Circular Crank) state
local pumpRpm = 0.14
local pumpWheelAngle = 0.0
local pumpTickAcc = 0.0
local pumpSweetStreak = 0
local pumpJamUntil = 0.0
local pumpDragging = false
local pumpLastAng = 0.0
local pumpScrollBound = false
local savedCamMinZoom: number? = nil
local savedCamMaxZoom: number? = nil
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

-- === CLEAN FRAMELESS HUD (NO CLOSE BUTTON — Walk Away to Cancel!) ===
local oldClean = screenGui:FindFirstChild("FramelessRepairRoot")
if oldClean then oldClean:Destroy() end

local rootGui = Instance.new("Frame")
rootGui.Name = "FramelessRepairRoot"
rootGui.Size = UDim2.fromScale(1, 1)
rootGui.BackgroundTransparency = 1
rootGui.BorderSizePixel = 0
rootGui.Parent = screenGui

-- 1. Slim Progress Bar at Bottom-Center
local progWrap = Instance.new("Frame")
progWrap.Name = "SlimProgressWrap"
progWrap.Size = UDim2.fromOffset(320, 48)
progWrap.AnchorPoint = Vector2.new(0.5, 1)
progWrap.Position = UDim2.new(0.5, 0, 1, -86)
progWrap.BackgroundTransparency = 1
progWrap.ZIndex = 10
progWrap.Parent = rootGui

local titleLabel = UITheme.MakeOutlinedText(progWrap, "REPAIR 0%", 14, UITheme.Colors.White, 2.5)
titleLabel.Size = UDim2.new(1, 0, 0, 20)
titleLabel.Position = UDim2.fromOffset(0, 0)
titleLabel.TextXAlignment = Enum.TextXAlignment.Center
titleLabel.ZIndex = 11

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, 0, 0, 12)
barBg.Position = UDim2.fromOffset(0, 23)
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

local cancelHint = UITheme.MakeOutlinedText(progWrap, Localization.T("MG_WALK_CANCEL"), 10, Color3.fromRGB(190, 206, 228), 1.8)
cancelHint.Size = UDim2.new(1, 0, 0, 12)
cancelHint.Position = UDim2.fromOffset(0, 37)
cancelHint.ZIndex = 11

-- 2. Frameless Floating Stage (wide enough for 220x220 dial & asymmetric monitor)
local stageWrap = Instance.new("Frame")
stageWrap.Name = "FramelessStage"
stageWrap.Size = UDim2.fromOffset(390, 240)
stageWrap.AnchorPoint = Vector2.new(0.5, 0.5)
stageWrap.Position = UDim2.new(0.5, 0, 0.52, 0)
stageWrap.BackgroundTransparency = 1
stageWrap.BorderSizePixel = 0
stageWrap.ZIndex = 10
stageWrap.Parent = rootGui
local stageScale = Instance.new("UIScale")
stageScale.Parent = stageWrap
local baseStagePos = UDim2.new(0.5, 0, 0.52, 0)

local mgLayout = UITheme.Layout.MiniGame
local mobileActionBtn, mobileActionLbl = UITheme.MakeStudCircleButton(
	"Btn_MobileMiniGameAction",
	"HIT!",
	"Blue",
	mgLayout.MobileActionSize,
	24
)
mobileActionBtn.AnchorPoint = Vector2.new(1, 1)
mobileActionBtn.Position = mgLayout.MobileActionPos
mobileActionBtn.ZIndex = 20
mobileActionBtn.Visible = false
mobileActionBtn.Parent = screenGui

local function popStageScale(peak: number)
	stageScale.Scale = peak
	TweenService:Create(stageScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
end

local function spawnPopText(text: string, color: Color3, textSize: number?)
	local pop = UITheme.MakeOutlinedText(screenGui, Localization.TranslateText(text), textSize or 24, color, 3.2)
	pop.Size = UDim2.fromOffset(320, 42)
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.new(0.5, math.random(-22, 22), mgLayout.PopTextYScale, 0)
	pop.ZIndex = 18
	local sc = Instance.new("UIScale")
	sc.Scale = 0.45
	sc.Parent = pop
	TweenService:Create(sc, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	TweenService:Create(pop, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pop.Position + UDim2.fromOffset(0, -48),
		TextTransparency = 1,
	}):Play()
	task.delay(0.78, function()
		if pop.Parent then pop:Destroy() end
	end)
end

-- === REAL 3D STATION VFX & 1.2s SHOCK STUN ===
local function spawnStationBurst(part: BasePart?, colorA: Color3, colorB: Color3, count: number, speedMin: number, speedMax: number, sizeStart: number)
	if not (part and part.Parent) then return end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 1.6, 0)
	att.Parent = part
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(colorA, colorB)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, sizeStart), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.4, 0.85)
	pe.Speed = NumberRange.new(speedMin, speedMax)
	pe.SpreadAngle = Vector2.new(70, 70)
	pe.Acceleration = Vector3.new(0, -18, 0)
	pe.Parent = att
	pe:Emit(count)
	task.delay(1.0, function()
		if att.Parent then att:Destroy() end
	end)
end

local function applyShockStun(duration: number, stationPart: BasePart?, isElectric: boolean)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not (char and hum and hrp) then return end

	if os.clock() >= stunnedUntil then
		savedStunWalk = hum.WalkSpeed
		savedStunJumpP = hum.JumpPower
		savedStunJumpH = hum.JumpHeight
	end
	stunnedUntil = os.clock() + duration
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0

	-- Visual shock recoil: pushback on Engine blast, mini-jolt jump on Electrical zap!
	if isElectric then
		hrp.AssemblyLinearVelocity += Vector3.new(0, 16, 0)
	elseif stationPart then
		local away = hrp.Position - stationPart.Position
		local flat = Vector3.new(away.X, 0, away.Z)
		local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
		hrp.AssemblyLinearVelocity += dir * 20 + Vector3.new(0, 9, 0)
	end

	-- Play brief flinch/brace pose while stunned
	local anims = ReplicatedStorage:FindFirstChild("Animations")
	local flinch = anims and anims:FindFirstChild("Anim_Brace_Hold")
	local animator = hum:FindFirstChildOfClass("Animator")
	local track: AnimationTrack? = nil
	if animator and flinch and flinch:IsA("Animation") then
		local ok, tr = pcall(function() return animator:LoadAnimation(flinch) end)
		if ok and tr then
			tr.Priority = Enum.AnimationPriority.Action3
			tr:Play(0.05)
			track = tr
		end
	end

	task.delay(duration, function()
		if track and track.IsPlaying then
			track:Stop(0.15)
		end
		if os.clock() >= stunnedUntil - 0.05 and hum.Parent then
			hum.WalkSpeed = savedStunWalk or 16
			hum.JumpPower = savedStunJumpP or 50
			hum.JumpHeight = savedStunJumpH or 7.2
			savedStunWalk = nil
			savedStunJumpP = nil
			savedStunJumpH = nil
		end
	end)
end

local needToastGuiInst = playerGui:WaitForChild("VS05_NeedToolToastHUD", 15)
local needToastGui = if needToastGuiInst and needToastGuiInst:IsA("ScreenGui") then needToastGuiInst else nil
local needToastInst = if needToastGui then needToastGui:FindFirstChild("NeedToolToast") else nil
local needToast: TextLabel? = if needToastInst and needToastInst:IsA("TextLabel") then needToastInst else nil
if needToast then
	UITheme.ApplyLayout(needToast, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UITheme.Layout.Toast.NeedToolPos,
	})
	UITheme.EnsureSizeConstraint(needToast, 200, UITheme.Layout.Toast.NeedToolMaxW)
	UITheme.ApplyStudSurface(needToast, "Pill")
end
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
	Patch = "HAMMER EACH NAIL 2X",
	Electrical = "FOLLOW MONITOR [1-4]",
	Pump = "SPIN WHEEL / SCROLL",
}

local function refreshHeader()
	barFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	local comboTxt = if comboStreak >= 2 then string.format(" x%d!", comboStreak) else ""
	local tip = Localization.TranslateText(MODE_TIPS[activeKind] or "")
	local kindLabel = if Localization.GetLang() == "id" then "PERBAIKI" else string.upper(activeKind)
	titleLabel.Text = string.format("%s %d%%%s • %s", kindLabel, math.floor(progress + 0.5), comboTxt, tip)
	cancelHint.Text = Localization.T("MG_WALK_CANCEL")
end

local function fireStep(q: string, silent: boolean?)
	local now = os.clock()
	if not silent then
		if now - lastStepAt < 0.05 then return end
		lastStepAt = now
		if now - lastPulseAt >= 0.10 then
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

	if activeKind == "Engine" then
		spawnStationBurst(activeStationPart, Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 110, 30), 22, 10, 22, 0.45)
	elseif activeKind == "Patch" then
		spawnStationBurst(activeStationPart, Color3.fromRGB(185, 130, 72), Color3.fromRGB(115, 76, 40), if q == "NailFull" then 20 else 10, 8, 18, 0.5)
		if activeStationPart then
			local scaleMult = math.clamp(1 - (progress / 100) * 0.80, 0.20, 1)
			for _, d in ipairs(activeStationPart:GetDescendants()) do
				if d:IsA("ParticleEmitter") then
					d.Rate = math.max(6, math.floor(45 * scaleMult))
				end
			end
		end
	elseif activeKind == "Patch" then
		local cfg = MiniGameConfig.Tuning.Patch
		local cur = nailButtons[nailActiveIdx]
		if cur and cur.Hits == 1 then
			nailRingScale -= dt * nailRingSpeed
			if nailRingScale <= 0.16 then
				-- Water pressure pushes half-set nail back out!
				cur.Hits = 0
				cur.Ring.Visible = false
				cur.Head.Size = UDim2.fromOffset(30, 30)
				cur.Head.BackgroundColor3 = UITheme.Colors.GlossGold
				cur.Glow.Color = UITheme.Colors.White
				cur.Glow.Thickness = 4
				nailRingScale = 1.0
				fireSoftMiss("Slip", "WATER PUSHED IT OUT!")
			else
				cur.Ring.Size = UDim2.fromScale(nailRingScale, nailRingScale)
				local inGreat = nailRingScale >= cfg.GreatMin and nailRingScale <= cfg.GreatMax
				local inGood = nailRingScale >= cfg.GoodMin and nailRingScale <= cfg.GoodMax
				cur.RingStroke.Color = if inGreat
					then UITheme.Colors.GlossGold
					elseif inGood then UITheme.Colors.GlossGreen
					else UITheme.Colors.White
			end
		end

	elseif activeKind == "Electrical" then
		spawnStationBurst(activeStationPart, Color3.fromRGB(140, 255, 180), Color3.fromRGB(60, 220, 120), 12, 8, 16, 0.35)
	elseif activeKind == "Pump" then
		spawnStationBurst(activeStationPart, Color3.fromRGB(160, 230, 255), Color3.fromRGB(230, 248, 255), 14, 10, 18, 0.70)
	end

	if q == "Great" then
		addTrauma(0.36)
		popStageScale(1.12)
		triggerFlash(UITheme.Colors.GlossGold, 0.20)
		local s = Sfx.play("ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.55, 1.2 + (comboStreak - 1) * 0.06) end
		spawnPopText(Localization.T("MG_POP_GREAT", gain), UITheme.Colors.GlossGold, 26)
	elseif q == "SeqFast" then
		addTrauma(0.24)
		popStageScale(1.09)
		local s = Sfx.play("breaker_flip", nil, 0.02)
		if s then s.PlaybackSpeed = 1.28 end
		spawnPopText(Localization.T("MG_POP_FAST", gain), UITheme.Colors.GlossGold, 24)
	elseif q == "NailHalf" then
		addTrauma(0.14)
		popStageScale(1.05)
		local s = Sfx.play("hammer_hit", nil, 0.02)
		if s then s.PlaybackSpeed = 0.95 end
		spawnPopText(Localization.T("MG_POP_HALF"), UITheme.Colors.GlossOrange, 20)
	elseif q == "NailFull" then
		addTrauma(0.26)
		popStageScale(1.10)
		local s = Sfx.play("hammer_hit", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.45, 1.15 + (comboStreak - 1) * 0.05) end
		spawnPopText(Localization.T("MG_POP_NAILED", gain), UITheme.Colors.GlossGreen, 23)
	elseif q == "Good" or q == "SeqStep" then
		addTrauma(0.18)
		popStageScale(1.06)
		local s = Sfx.play(if activeKind == "Electrical" then "breaker_flip" else "ui_perfect", nil, 0.02)
		if s then s.PlaybackSpeed = math.min(1.35, 0.98 + (comboStreak - 1) * 0.05) end
		spawnPopText(Localization.T("MG_POP_GOOD", gain), UITheme.Colors.GlossGreen, 22)
	elseif q == "TurboTick" then
		addTrauma(0.15)
		popStageScale(1.06)
		spawnPopText(Localization.T("MG_POP_TURBO", comboStreak, gain), UITheme.Colors.GlossGold, 21)
	else
		addTrauma(0.10)
		popStageScale(1.04)
		spawnPopText(Localization.T("MG_POP_LOCKED", gain), UITheme.Colors.GlossGreen, 19)
	end

	stepRemote:FireServer("Hit", q)
end

local function clearStage()
	for _, child in ipairs(stageWrap:GetChildren()) do
		if not child:IsA("UIScale") then
			child:Destroy()
		end
	end
	table.clear(engArcSegments)
	table.clear(nailButtons)
	table.clear(elecSlotLbls)
	table.clear(elecSlotFrames)
	engDialWrap = nil
	engDialScale = nil
	engNeedlePivot = nil
	engRingStroke = nil
	elecTimerFill = nil
	uiPumpWheel = nil
	uiPumpNeedle = nil
	uiPumpLbl = nil
	pumpDragging = false
end

local activePrimaryAction: (() -> ())? = nil
local activeNumberKey: ((number) -> ())? = nil
local jumpSinkBound = false

local function setJumpLocked(locked: boolean)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and os.clock() >= stunnedUntil then
		if locked then
			hum.JumpPower = 0
			hum.JumpHeight = 0
			hum.Jump = false
		else
			hum.JumpPower = 50
			hum.JumpHeight = 7.2
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
	end

	-- Only show bottom-right mobile button for Engine Skill Check!
	mobileActionBtn.Visible = locked and isMobileTouch() and (activeKind == "Engine")

	if locked and activeKind == "Engine" and not jumpSinkBound then
		jumpSinkBound = true
		ContextActionService:BindActionAtPriority(
			"VS05_MinigameJumpSink",
			function(_name: string, state: Enum.UserInputState, _input: InputObject)
				if state == Enum.UserInputState.Begin and activePrimaryAction then
					activePrimaryAction()
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			Enum.ContextActionPriority.High.Value + 50,
			Enum.KeyCode.Space,
			Enum.KeyCode.ButtonA
		)
	elseif (not locked or activeKind ~= "Engine") and jumpSinkBound then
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

local function setPumpScrollLocked(locked: boolean)
	if locked and not pumpScrollBound then
		pumpScrollBound = true
		savedCamMinZoom = localPlayer.CameraMinZoomDistance
		savedCamMaxZoom = localPlayer.CameraMaxZoomDistance
		local cam = Workspace.CurrentCamera
		local char = localPlayer.Character
		local head = if char then char:FindFirstChild("Head") :: BasePart? else nil
		if cam and head then
			local dist = math.clamp((cam.CFrame.Position - head.Position).Magnitude, 5, 24)
			localPlayer.CameraMinZoomDistance = dist
			localPlayer.CameraMaxZoomDistance = dist
		end
		ContextActionService:BindActionAtPriority(
			"VS05_PumpScrollSink",
			function(_name: string, _state: Enum.UserInputState, input: InputObject)
				if screenGui.Enabled and activeKind == "Pump" and os.clock() >= pumpJamUntil then
					local z = input.Position.Z
					if math.abs(z) > 0 then
						pumpWheelAngle = (pumpWheelAngle + 28) % 360
						pumpRpm = math.min(1.0, pumpRpm + MiniGameConfig.Tuning.Pump.ScrollRpmGain)
					end
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			Enum.ContextActionPriority.High.Value + 100,
			Enum.UserInputType.MouseWheel
		)
	elseif not locked and pumpScrollBound then
		pumpScrollBound = false
		ContextActionService:UnbindAction("VS05_PumpScrollSink")
		if savedCamMinZoom ~= nil then
			localPlayer.CameraMinZoomDistance = savedCamMinZoom
			savedCamMinZoom = nil
		end
		if savedCamMaxZoom ~= nil then
			localPlayer.CameraMaxZoomDistance = savedCamMaxZoom
			savedCamMaxZoom = nil
		end
	end
end

local function closeOverlay(notifyServer: boolean)
	local wasOpen = screenGui.Enabled
	screenGui.Enabled = false
	pumpDragging = false
	setPumpScrollLocked(false)
	walkAwayAccum = 0
	activeKind = ""
	activeStationPart = nil
	activePrimaryAction = nil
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

local function triggerStunClose(kind: string, customPop: string)
	local stPart = activeStationPart
	local isElec = (kind == "Electrical")
	comboStreak = 0
	addTrauma(0.85)
	if isElec then
		triggerFlash(Color3.fromRGB(110, 232, 255), 0.44)
		spawnStationBurst(stPart, Color3.fromRGB(120, 235, 255), Color3.fromRGB(40, 140, 255), 40, 16, 30, 0.7)
		local s = Sfx.play("breaker_flip", nil, 0.04)
		if s then s.PlaybackSpeed = 0.55 end
	else
		triggerFlash(Color3.fromRGB(255, 230, 200), 0.44)
		spawnStationBurst(stPart, Color3.fromRGB(245, 250, 255), Color3.fromRGB(190, 205, 220), 48, 18, 34, 2.4)
		Sfx.play("engine_explode", nil, 0.05)
	end
	localPlayer:SetAttribute("VS05_ToolPulse", "Miss|" .. kind .. "|" .. tostring(os.clock()))
	spawnPopText(customPop, UITheme.Colors.GlossRed, 26)
	showToast(Localization.T("MG_ENG_STUN"), UITheme.Colors.GlossRedBot, 1.5)
	stepRemote:FireServer("Miss", "StunClose")
	closeOverlay(false)
	applyShockStun(MiniGameConfig.StunDurationSec, stPart, isElec)
end

local function fireSoftMiss(reason: string, customPop: string)
	local now = os.clock()
	if now - lastStepAt < 0.10 then return end
	lastStepAt = now
	comboStreak = 0
	popStageScale(0.90)
	addTrauma(0.38)
	if activeKind == "Patch" then
		spawnStationBurst(activeStationPart, Color3.fromRGB(160, 225, 255), Color3.fromRGB(70, 160, 230), 22, 12, 22, 0.85)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.55 end
	elseif activeKind == "Pump" then
		spawnStationBurst(activeStationPart, Color3.fromRGB(255, 180, 120), Color3.fromRGB(200, 210, 220), 28, 12, 24, 1.3)
		local s = Sfx.play("ui_click", nil, 0.04)
		if s then s.PlaybackSpeed = 0.50 end
	end
	spawnPopText(customPop, UITheme.Colors.GlossOrange, 23)
	progress = math.max(0, progress - MiniGameConfig.MissPenalty.Normal)
	refreshHeader()
	stepRemote:FireServer("Miss", reason)
end

local function angleDiff(a: number, b: number): number
	local d = math.abs((a - b) % 360)
	return if d > 180 then 360 - d else d
end

local function updateEngineArcs()
	local cfg = MiniGameConfig.Tuning.Engine
	for _, seg in ipairs(engArcSegments) do
		local diffGreat = angleDiff(seg.Deg, engGreatCenterDeg)
		local diffGood = angleDiff(seg.Deg, engZoneCenterDeg)
		if diffGreat <= cfg.GreatArcDeg * 0.5 then
			seg.Frame.Visible = true
			seg.Frame.BackgroundColor3 = UITheme.Colors.White
			seg.Frame.Size = UDim2.fromOffset(7, 15)
			seg.Frame.ZIndex = 14
		elseif diffGood <= cfg.GoodArcDeg * 0.5 then
			seg.Frame.Visible = true
			seg.Frame.BackgroundColor3 = UITheme.Colors.GlossGreen
			seg.Frame.Size = UDim2.fromOffset(8, 11)
			seg.Frame.ZIndex = 13
		else
			seg.Frame.Visible = false
		end
	end
end

local function randomizeEngineZone()
	local cfg = MiniGameConfig.Tuning.Engine
	engZoneCenterDeg = math.random(cfg.ZoneMinDeg, cfg.ZoneMaxDeg)
	local margin = math.max(2, math.floor((cfg.GoodArcDeg * 0.5) - (cfg.GreatArcDeg * 0.5) - 2))
	engGreatCenterDeg = engZoneCenterDeg + math.random(-margin, margin)
	updateEngineArcs()
end

local function setEngineDialVisible(show: boolean)
	if not (engDialWrap and engDialScale) then return end
	if show then
		engDialWrap.Visible = true
		engDialScale.Scale = 0.70
		TweenService:Create(engDialScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	else
		engDialWrap.Visible = false
	end
end

local function buildModeUI(kind: string)
	clearStage()
	activePrimaryAction = nil
	activeNumberKey = nil
	comboStreak = 0

	if kind == "Engine" then
		-- 1. VIOLENCE DISTRICT 220x220 CIRCULAR SKILL CHECK (Hidden until "DING!"!)
		local cfg = MiniGameConfig.Tuning.Engine
		engState = "Wait"
		engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
		engPassiveAcc = 0
		engNeedleDeg = 0
		mobileActionLbl.Text = Localization.TranslateText("HIT!")

		local dial = Instance.new("Frame")
		dial.Name = "SkillCheckRing"
		dial.Size = UDim2.fromOffset(cfg.DialSizePx, cfg.DialSizePx)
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
		ring.Size = UDim2.fromOffset(cfg.DialRadiusPx * 2, cfg.DialRadiusPx * 2)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
		ring.BackgroundTransparency = 0.72
		ring.BorderSizePixel = 0
		ring.ZIndex = 11
		ring.Parent = dial
		Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
		engRingStroke = UITheme.AddStroke(ring, Color3.fromRGB(228, 238, 250), 4, 0.12)

		-- 72 rotated solid-arc segments for crisp curved Green & White Great zones
		for i = 0, 71 do
			local deg = i * 5
			local rad = math.rad(deg - 90)
			local seg = Instance.new("Frame")
			seg.AnchorPoint = Vector2.new(0.5, 0.5)
			seg.Position = UDim2.new(0.5, math.cos(rad) * cfg.DialRadiusPx, 0.5, math.sin(rad) * cfg.DialRadiusPx)
			seg.Rotation = deg
			seg.Size = UDim2.fromOffset(8, 11)
			seg.BorderSizePixel = 0
			seg.Visible = false
			seg.ZIndex = 13
			seg.Parent = dial
			table.insert(engArcSegments, { Frame = seg, Deg = deg })
		end
		randomizeEngineZone()

		local keyCap = UITheme.MakeOutlinedText(dial, if isMobileTouch() then "TAP!" else "SPACE", 22, UITheme.Colors.White, 3)
		keyCap.Size = UDim2.fromOffset(100, 32)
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
		needle.Size = UDim2.fromOffset(5, 28)
		needle.AnchorPoint = Vector2.new(0.5, 0.5)
		needle.Position = UDim2.new(0.5, 0, 0.5, -cfg.DialRadiusPx)
		needle.BackgroundColor3 = Color3.fromRGB(255, 52, 52)
		needle.BorderSizePixel = 0
		needle.ZIndex = 16
		needle.Parent = pivot
		Instance.new("UICorner", needle).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(needle, UITheme.Colors.White, 1.5)
		engNeedlePivot = pivot

		activePrimaryAction = function()
			if engState ~= "Active" then return end
			local diffGreat = angleDiff(engNeedleDeg, engGreatCenterDeg)
			local diffGood = angleDiff(engNeedleDeg, engZoneCenterDeg)
			engState = "Wait"
			engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
			if engNeedlePivot then engNeedlePivot.Visible = false end
			setEngineDialVisible(false)

			if diffGreat <= cfg.GreatArcDeg * 0.5 then
				fireStep("Great")
				randomizeEngineZone()
			elseif diffGood <= cfg.GoodArcDeg * 0.5 then
				fireStep("Good")
				randomizeEngineZone()
			else
				triggerStunClose("Engine", "STEAM BLAST! STUNNED!")
			end
		end

	elseif kind == "Electrical" then
		-- 2. ASYMMETRIC MONITOR (3-step code) + 4 NEUTRAL BREAKERS (1-4)
		local cfg = MiniGameConfig.Tuning.Electrical

		-- Asymmetric tilted diagnostic monitor offset slightly to the LEFT
		local monitor = Instance.new("Frame")
		monitor.Size = UDim2.fromOffset(286, 86)
		monitor.AnchorPoint = Vector2.new(0.5, 0.5)
		monitor.Position = UDim2.new(0.43, 0, 0.24, 0)
		monitor.Rotation = -2.0
		monitor.BackgroundColor3 = Color3.fromRGB(14, 24, 28)
		monitor.BorderSizePixel = 0
		monitor.ZIndex = 11
		monitor.Parent = stageWrap
		Instance.new("UICorner", monitor).CornerRadius = UDim.new(0, 10)
		UITheme.AddStroke(monitor, Color3.fromRGB(82, 168, 148), 2.5)

		local monTag = UITheme.MakeOutlinedText(monitor, Localization.T("MG_ELEC_MON"), 11, Color3.fromRGB(130, 232, 198), 1.5)
		monTag.Size = UDim2.fromOffset(56, 16)
		monTag.Position = UDim2.fromOffset(8, 4)
		monTag.TextXAlignment = Enum.TextXAlignment.Left
		monTag.ZIndex = 12

		-- Staggered asymmetric 4-code display slots inside monitor
		local slotSpecs = {
			{ X = 0.14, Y = 0.58, S = 42, R = -4 },
			{ X = 0.38, Y = 0.44, S = 38, R = 3 },
			{ X = 0.62, Y = 0.60, S = 40, R = -3 },
			{ X = 0.86, Y = 0.46, S = 40, R = 2 },
		}
		for i, sp in ipairs(slotSpecs) do
			local f = Instance.new("Frame")
			f.Size = UDim2.fromOffset(sp.S, sp.S)
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(sp.X, sp.Y)
			f.Rotation = sp.R
			f.BackgroundColor3 = Color3.fromRGB(22, 38, 44)
			f.BorderSizePixel = 0
			f.ZIndex = 12
			f.Parent = monitor
			Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
			UITheme.AddStroke(f, Color3.fromRGB(92, 198, 168), 2)
			local lbl = UITheme.MakeOutlinedText(f, "?", 22, Color3.fromRGB(180, 255, 224), 2)
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.ZIndex = 13
			table.insert(elecSlotFrames, f)
			table.insert(elecSlotLbls, lbl)
		end

		local tBg = Instance.new("Frame")
		tBg.Size = UDim2.new(0.92, 0, 0, 5)
		tBg.Position = UDim2.new(0.04, 0, 1, -8)
		tBg.BackgroundColor3 = Color3.fromRGB(26, 36, 44)
		tBg.BorderSizePixel = 0
		tBg.ZIndex = 12
		tBg.Parent = monitor
		local tFill = Instance.new("Frame")
		tFill.Size = UDim2.fromScale(1, 1)
		tFill.BackgroundColor3 = UITheme.Colors.GlossGold
		tFill.BorderSizePixel = 0
		tFill.ZIndex = 13
		tFill.Parent = tBg
		elecTimerFill = tFill

		-- 4 Neutral Breakers (uniform dark-slate — NO bright green highlight!)
		local row = Instance.new("Frame")
		row.Size = UDim2.fromOffset(330, 96)
		row.AnchorPoint = Vector2.new(0.5, 0.5)
		row.Position = UDim2.fromScale(0.5, 0.72)
		row.BackgroundTransparency = 1
		row.ZIndex = 11
		row.Parent = stageWrap
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, 10)
		list.Parent = row

		local function refreshMonitor()
			for i = 1, cfg.SequenceLength do
				local f = elecSlotFrames[i]
				local l = elecSlotLbls[i]
				if f and l then
					l.Text = tostring(elecSeq[i] or "?")
					if i < elecSeqStep then
						f.BackgroundColor3 = Color3.fromRGB(28, 88, 56)
						l.TextColor3 = Color3.fromRGB(130, 255, 170)
					elseif i == elecSeqStep then
						f.BackgroundColor3 = Color3.fromRGB(168, 128, 28)
						l.TextColor3 = UITheme.Colors.White
					else
						f.BackgroundColor3 = Color3.fromRGB(22, 38, 44)
						l.TextColor3 = Color3.fromRGB(140, 195, 180)
					end
				end
			end
		end

		local function generateSequence()
			table.clear(elecSeq)
			for _ = 1, cfg.SequenceLength do
				table.insert(elecSeq, math.random(1, cfg.BreakerCount))
			end
			elecSeqStep = 1
			elecStepTimeLeft = cfg.TimePerStepSec
			elecStepSpawnAt = os.clock()
			refreshMonitor()
		end

		local function pressBreaker(idx: number)
			local expected = elecSeq[elecSeqStep]
			if idx ~= expected then
				triggerStunClose("Electrical", "SHORT CIRCUIT! STUNNED!")
				return
			end
			local elapsed = os.clock() - elecStepSpawnAt
			local fast = (elapsed <= cfg.FastThresholdSec)
			elecSeqStep += 1
			if elecSeqStep > cfg.SequenceLength then
				generateSequence()
			else
				elecStepTimeLeft = cfg.TimePerStepSec
				elecStepSpawnAt = os.clock()
				refreshMonitor()
			end
			fireStep(if fast then "SeqFast" else "SeqStep")
		end

		for i = 1, cfg.BreakerCount do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(72, 86)
			btn.BackgroundColor3 = Color3.fromRGB(46, 54, 70)
			btn.BorderSizePixel = 0
			btn.Text = ""
			btn.AutoButtonColor = true
			btn.ZIndex = 12
			btn.Parent = row
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
			UITheme.AddStroke(btn, UITheme.Colors.OutlineBlack, 3)

			local handle = Instance.new("Frame")
			handle.Size = UDim2.fromOffset(36, 16)
			handle.AnchorPoint = Vector2.new(0.5, 0)
			handle.Position = UDim2.new(0.5, 0, 0, 10)
			handle.BackgroundColor3 = Color3.fromRGB(190, 200, 214)
			handle.BorderSizePixel = 0
			handle.ZIndex = 13
			handle.Parent = btn
			Instance.new("UICorner", handle).CornerRadius = UDim.new(0, 4)
			UITheme.AddStroke(handle, UITheme.Colors.OutlineBlack, 2)

			local lbl = UITheme.MakeOutlinedText(btn, tostring(i), 24, UITheme.Colors.White, 2.5)
			lbl.Size = UDim2.new(1, 0, 0, 32)
			lbl.Position = UDim2.new(0, 0, 0.5, -2)
			lbl.ZIndex = 13

			btn.Activated:Connect(function()
				pressBreaker(i)
			end)
		end

		generateSequence()
		activeNumberKey = pressBreaker

	elseif kind == "Patch" then
		-- 3. 6 RANDOM NAILS ON CHUNKY STUD WOOD PLANK (1st tap sets nail, 2nd tap times shrinking ring!)
		local cfg = MiniGameConfig.Tuning.Patch
		nailActiveIdx = 1
		nailRingScale = 1.0
		nailRingSpeed = cfg.RingStartSpeed

		local plank = Instance.new("Frame")
		plank.Size = mgLayout.PatchPlankSize
		plank.AnchorPoint = Vector2.new(0.5, 0.5)
		plank.Position = UDim2.fromScale(0.5, 0.56)
		plank.BackgroundColor3 = UITheme.Colors.WoodDark
		plank.BorderSizePixel = 0
		plank.Active = true
		plank.ZIndex = 10
		plank.Parent = stageWrap
		Instance.new("UICorner", plank).CornerRadius = UDim.new(0, 14)
		UITheme.AddStroke(plank, UITheme.Colors.OutlineBlack, 3.5)

		local plankFace = Instance.new("Frame")
		plankFace.Size = UDim2.new(1, 0, 1, -mgLayout.PatchLipPx)
		plankFace.Position = UDim2.fromOffset(0, 0)
		plankFace.BorderSizePixel = 0
		plankFace.ClipsDescendants = true
		plankFace.ZIndex = 10
		plankFace.Parent = plank
		UITheme.ApplyStudSurface(plankFace, "WoodPlank")

		for _, yOff in ipairs({ 0.30, 0.66 }) do
			local g = Instance.new("Frame")
			g.Size = UDim2.new(0.94, 0, 0, 2)
			g.Position = UDim2.fromScale(0.03, yOff)
			g.BackgroundColor3 = UITheme.Colors.WoodGrain
			g.BackgroundTransparency = 0.42
			g.BorderSizePixel = 0
			g.ZIndex = 11
			g.Parent = plankFace
		end
		for _, bx in ipairs({ 0.04, 0.96 }) do
			for _, by in ipairs({ 0.12, 0.88 }) do
				local bolt = Instance.new("Frame")
				bolt.Size = UDim2.fromOffset(8, 8)
				bolt.AnchorPoint = Vector2.new(0.5, 0.5)
				bolt.Position = UDim2.fromScale(bx, by)
				bolt.BackgroundColor3 = UITheme.Colors.SlateBot
				bolt.BorderSizePixel = 0
				bolt.ZIndex = 11
				bolt.Parent = plankFace
				Instance.new("UICorner", bolt).CornerRadius = UDim.new(1, 0)
				UITheme.AddStroke(bolt, UITheme.Colors.OutlineBlack, 1.5)
			end
		end

		-- Jittered 3x2 grid (6 guaranteed non-overlapping spots, shuffled randomly!)
		local cells = {
			Vector2.new(0.18, 0.30),
			Vector2.new(0.50, 0.30),
			Vector2.new(0.82, 0.30),
			Vector2.new(0.18, 0.70),
			Vector2.new(0.50, 0.70),
			Vector2.new(0.82, 0.70),
		}
		for i = #cells, 2, -1 do
			local j = math.random(1, i)
			cells[i], cells[j] = cells[j], cells[i]
		end
		local spots: { Vector2 } = {}
		for i = 1, cfg.NailCount do
			local base = cells[((i - 1) % #cells) + 1]
			local jx = (math.random(-5, 5) / 100)
			local jy = (math.random(-6, 6) / 100)
			table.insert(spots, Vector2.new(math.clamp(base.X + jx, 0.12, 0.88), math.clamp(base.Y + jy, 0.22, 0.78)))
		end

		local function refreshNails()
			for i, n in ipairs(nailButtons) do
				local showRing = (i == nailActiveIdx and n.Hits == 1)
				n.Ring.Visible = showRing
				n.Btn.ZIndex = if i == nailActiveIdx then 16 else 12
				n.Head.ZIndex = if i == nailActiveIdx then 17 else 13
				n.Ring.ZIndex = if i == nailActiveIdx then 16 else 12
				if n.Hits >= cfg.HitsPerNail then
					-- Riveted flat iron nail (completed)
					n.Head.Size = UDim2.fromOffset(20, 20)
					n.Head.BackgroundColor3 = UITheme.Colors.SlateTop
					n.Glow.Color = UITheme.Colors.OutlineBlack
					n.Glow.Thickness = 2.5
				elseif n.Hits == 1 then
					-- Raised nail ready for timed hammer strike
					n.Head.Size = UDim2.fromOffset(28, 28)
					n.Head.BackgroundColor3 = UITheme.Colors.GlossOrange
					n.Glow.Color = UITheme.Colors.White
					n.Glow.Thickness = 3.5
				elseif i == nailActiveIdx then
					-- Active empty hole highlighted in bright gold
					n.Head.Size = UDim2.fromOffset(30, 30)
					n.Head.BackgroundColor3 = UITheme.Colors.GlossGold
					n.Glow.Color = UITheme.Colors.White
					n.Glow.Thickness = 4
				else
					-- Recessed dark hole waiting
					n.Head.Size = UDim2.fromOffset(18, 18)
					n.Head.BackgroundColor3 = UITheme.Colors.WoodDark
					n.Glow.Color = UITheme.Colors.OutlineBlack
					n.Glow.Thickness = 2.2
				end
			end
		end

		local function tapNail(idx: number)
			local n = nailButtons[idx]
			if not n or n.Hits >= cfg.HitsPerNail or idx ~= nailActiveIdx then return end
			if n.Hits == 0 then
				n.Hits = 1
				nailRingScale = 1.0
				n.Ring.Size = UDim2.fromScale(1, 1)
				refreshNails()
				fireStep("NailHalf")
			else
				-- 2nd hit: must time inside the shrinking green/gold ring!
				if nailRingScale >= cfg.GoodMin and nailRingScale <= cfg.GoodMax then
					n.Hits = 2
					nailRingSpeed = math.min(cfg.RingMaxSpeed, nailRingSpeed + cfg.RingSpeedStep)
					nailActiveIdx += 1
					if nailActiveIdx > #nailButtons then
						nailActiveIdx = 1
						for _, x in ipairs(nailButtons) do x.Hits = 0 end
					end
					refreshNails()
					fireStep("NailFull")
				else
					-- Mistimed 2nd hit bends nail back out!
					n.Hits = 0
					nailRingScale = 1.0
					refreshNails()
					fireSoftMiss("Slip", "BENT NAIL! SLIP!")
				end
			end
		end

		for i, pos in ipairs(spots) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(64, 64)
			btn.AnchorPoint = Vector2.new(0.5, 0.5)
			btn.Position = UDim2.fromScale(pos.X, pos.Y)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 12
			btn.Parent = plankFace

			local ring = Instance.new("Frame")
			ring.Size = UDim2.fromScale(1, 1)
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.BackgroundTransparency = 1
			ring.Visible = false
			ring.ZIndex = 13
			ring.Parent = btn
			Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
			local ringSt = UITheme.AddStroke(ring, UITheme.Colors.White, 3.5)

			local head = Instance.new("Frame")
			head.Size = UDim2.fromOffset(26, 26)
			head.AnchorPoint = Vector2.new(0.5, 0.5)
			head.Position = UDim2.fromScale(0.5, 0.5)
			head.BackgroundColor3 = UITheme.Colors.GlossGold
			head.BorderSizePixel = 0
			head.ZIndex = 14
			head.Parent = btn
			Instance.new("UICorner", head).CornerRadius = UDim.new(1, 0)
			local st = UITheme.AddStroke(head, UITheme.Colors.OutlineBlack, 2.5)

			btn.Activated:Connect(function()
				tapNail(i)
			end)
			table.insert(nailButtons, { Btn = btn, Head = head, Glow = st, Ring = ring, RingStroke = ringSt, Hits = 0 })
		end
		refreshNails()

	elseif kind == "Pump" then
		-- 4. HYBRID CIRCULAR CRANK (Drag wheel + Scroll Wheel with camera zoom locked!)
		local cfg = MiniGameConfig.Tuning.Pump
		pumpRpm = 0.14
		pumpWheelAngle = 0
		pumpTickAcc = 0
		pumpSweetStreak = 0
		pumpJamUntil = 0
		pumpDragging = false
		setPumpScrollLocked(true)

		local wrap = Instance.new("Frame")
		wrap.Size = UDim2.fromOffset(360, 140)
		wrap.AnchorPoint = Vector2.new(0.5, 0.5)
		wrap.Position = UDim2.fromScale(0.5, 0.56)
		wrap.BackgroundTransparency = 1
		wrap.ZIndex = 10
		wrap.Parent = stageWrap

		local wheel = Instance.new("Frame")
		wheel.Size = UDim2.fromOffset(cfg.WheelSizePx, cfg.WheelSizePx)
		wheel.AnchorPoint = Vector2.new(0.5, 0.5)
		wheel.Position = UDim2.fromOffset(72, 70)
		wheel.BackgroundTransparency = 1
		wheel.Active = true
		wheel.ZIndex = 12
		wheel.Parent = wrap
		Instance.new("UICorner", wheel).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(wheel, UITheme.Colors.GlossRedBot, 11)

		for _, rot in ipairs({ 0, 90 }) do
			local sp = Instance.new("Frame")
			sp.Size = UDim2.new(0.92, 0, 0, 9)
			sp.AnchorPoint = Vector2.new(0.5, 0.5)
			sp.Position = UDim2.fromScale(0.5, 0.5)
			sp.Rotation = rot
			sp.BackgroundColor3 = UITheme.Colors.GlossRedBot
			sp.BorderSizePixel = 0
			sp.ZIndex = 11
			sp.Parent = wheel
		end
		local hub = Instance.new("Frame")
		hub.Size = UDim2.fromOffset(26, 26)
		hub.AnchorPoint = Vector2.new(0.5, 0.5)
		hub.Position = UDim2.fromScale(0.5, 0.5)
		hub.BackgroundColor3 = Color3.fromRGB(220, 230, 242)
		hub.BorderSizePixel = 0
		hub.ZIndex = 13
		hub.Parent = wheel
		Instance.new("UICorner", hub).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(hub, UITheme.Colors.OutlineBlack, 2.5)
		-- Bright knob handle on rim so rotation direction is crystal clear
		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(20, 20)
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		knob.Position = UDim2.new(0.5, 0, 0, 2)
		knob.BackgroundColor3 = UITheme.Colors.GlossGold
		knob.BorderSizePixel = 0
		knob.ZIndex = 14
		knob.Parent = wheel
		Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(knob, UITheme.Colors.OutlineBlack, 2)
		uiPumpWheel = wheel

		wheel.InputBegan:Connect(function(i: InputObject)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				pumpDragging = true
				local c = wheel.AbsolutePosition + wheel.AbsoluteSize * 0.5
				pumpLastAng = math.atan2(i.Position.Y - c.Y, i.Position.X - c.X)
			end
		end)

		local lbl = UITheme.MakeOutlinedText(wrap, Localization.T("MG_PUMP_KEEP"), 14, UITheme.Colors.GlossGold, 2.2)
		lbl.Size = UDim2.new(1, -158, 0, 22)
		lbl.Position = UDim2.fromOffset(152, 28)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.ZIndex = 12
		uiPumpLbl = lbl

		local bg = Instance.new("Frame")
		bg.Size = UDim2.new(1, -158, 0, 30)
		bg.Position = UDim2.fromOffset(152, 56)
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
		needle.Position = UDim2.new(0.14, -4, 0, -4)
		needle.BackgroundColor3 = UITheme.Colors.White
		needle.BorderSizePixel = 0
		needle.ZIndex = 14
		needle.Parent = bg
		Instance.new("UICorner", needle).CornerRadius = UDim.new(1, 0)
		UITheme.AddStroke(needle, UITheme.Colors.OutlineBlack, 2)
		uiPumpNeedle = needle

		local subTip = UITheme.MakeOutlinedText(
			wrap,
			Localization.T(if isMobileTouch() then "MG_PUMP_TIP_TOUCH" else "MG_PUMP_TIP_PC"),
			11,
			Color3.fromRGB(190, 212, 236),
			1.8
		)
		subTip.Size = UDim2.new(1, -158, 0, 18)
		subTip.Position = UDim2.fromOffset(152, 92)
		subTip.TextXAlignment = Enum.TextXAlignment.Left
		subTip.ZIndex = 12
	end
end

-- Mobile Engine Skill Check button
mobileActionBtn.InputBegan:Connect(function(inp: InputObject)
	if not screenGui.Enabled or activeKind ~= "Engine" then return end
	if (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1) and activePrimaryAction then
		activePrimaryAction()
	end
end)

-- Global input handlers (PC [1-4], Q/E alternating pump, Scroll Wheel pump, Circular wheel drag, Engine LMB)
UserInputService.InputChanged:Connect(function(inp: InputObject)
	if not screenGui.Enabled or activeKind ~= "Pump" then return end
	local cfg = MiniGameConfig.Tuning.Pump
	if os.clock() < pumpJamUntil then return end

	if pumpDragging and uiPumpWheel and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		local c = uiPumpWheel.AbsolutePosition + uiPumpWheel.AbsoluteSize * 0.5
		local ang = math.atan2(inp.Position.Y - c.Y, inp.Position.X - c.X)
		local delta = ang - pumpLastAng
		if delta > math.pi then delta -= 2 * math.pi elseif delta < -math.pi then delta += 2 * math.pi end
		pumpLastAng = ang
		if math.abs(delta) > 0.01 then
			pumpWheelAngle = (pumpWheelAngle + math.deg(delta)) % 360
			pumpRpm = math.min(1.0, pumpRpm + (math.abs(delta) / (math.pi * 0.5)) * cfg.DragRpmGain)
		end
	end
end)

UserInputService.InputEnded:Connect(function(inp: InputObject)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		pumpDragging = false
	end
end)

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
	if not processed and not isMobileTouch() and input.UserInputType == Enum.UserInputType.MouseButton1 and activeKind == "Engine" then
		if activePrimaryAction then activePrimaryAction() end
	end
end)

UIManager.RegisterModal("MiniGame", function()
	closeOverlay(true)
end)

stateRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Action == "NeedTool" then
		showToast(Localization.T("MG_NEED_TOOL", Localization.T("TOOL_" .. string.upper(tostring(payload.RequiredTool or "Tool")))), UITheme.Colors.GlossRedBot, 2.4)
	elseif payload.Action == "Open" then
		if os.clock() < stunnedUntil then return end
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

	-- Walk-Away Cancel (no X button needed!)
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
		if walkAwayAccum >= 0.28 then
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
				if engRingStroke then engRingStroke.Color = Color3.fromRGB(228, 238, 250) end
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
				triggerStunClose("Engine", "STEAM BLAST! STUNNED!")
			end
		end

	elseif activeKind == "Patch" then
		local cfg = MiniGameConfig.Tuning.Patch
		local cur = nailButtons[nailActiveIdx]
		if cur and cur.Hits == 1 then
			nailRingScale -= dt * nailRingSpeed
			if nailRingScale <= 0.16 then
				-- Water pressure pushes half-set nail back out!
				cur.Hits = 0
				cur.Ring.Visible = false
				cur.Head.Size = UDim2.fromOffset(30, 30)
				cur.Head.BackgroundColor3 = UITheme.Colors.GlossGold
				cur.Glow.Color = UITheme.Colors.White
				cur.Glow.Thickness = 4
				nailRingScale = 1.0
				fireSoftMiss("Slip", "WATER PUSHED IT OUT!")
			else
				cur.Ring.Size = UDim2.fromScale(nailRingScale, nailRingScale)
				local inGreat = nailRingScale >= cfg.GreatMin and nailRingScale <= cfg.GreatMax
				local inGood = nailRingScale >= cfg.GoodMin and nailRingScale <= cfg.GoodMax
				cur.RingStroke.Color = if inGreat
					then UITheme.Colors.GlossGold
					elseif inGood then UITheme.Colors.GlossGreen
					else UITheme.Colors.White
			end
		end

	elseif activeKind == "Electrical" then
		local cfg = MiniGameConfig.Tuning.Electrical
		elecStepTimeLeft -= dt
		if elecTimerFill then
			elecTimerFill.Size = UDim2.fromScale(math.clamp(elecStepTimeLeft / cfg.TimePerStepSec, 0, 1), 1)
		end
		if elecStepTimeLeft <= 0 then
			triggerStunClose("Electrical", "SHORT CIRCUIT! STUNNED!")
		end

	elseif activeKind == "Pump" and uiPumpNeedle then
		local cfg = MiniGameConfig.Tuning.Pump
		local now = os.clock()
		local jammed = now < pumpJamUntil
		pumpRpm = math.max(0.04, pumpRpm - dt * cfg.DecayRate)
		uiPumpNeedle.Position = UDim2.new(pumpRpm, -4, 0, -4)
		if uiPumpWheel then
			uiPumpWheel.Rotation = pumpWheelAngle
		end

		if pumpRpm >= cfg.OverpressureThreshold and not jammed then
			pumpRpm = 0.16
			pumpTickAcc = 0
			pumpSweetStreak = 0
			pumpJamUntil = now + cfg.JamCooldownSec
			fireSoftMiss("Jam", "VALVE JAMMED!")
		else
			local inSweet = not jammed and pumpRpm >= cfg.SweetZoneMin and pumpRpm <= cfg.SweetZoneMax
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
