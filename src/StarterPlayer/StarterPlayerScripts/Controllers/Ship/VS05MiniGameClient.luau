--!strict
-- VS05MiniGameClient: Frameless Repair Mini-Games per Owner /grill-me spec:
--   • NO close button (walk away > 0.28s to cancel & flee Crabs/Waves instantly)
--   • Engine     -> 220x220 Violence District Skill Check (15-18s), Miss = 1.2s shock stun + exit prompt
--   • Electrical -> Asymmetric Monitor (3-step code) + 4 Neutral Breakers (1-4), Miss = 1.2s stun + exit prompt
--   • Patch      -> 6 random nails on wood plank, click/tap each 2x (NO Space shortcut!)
--   • Pump       -> Hybrid Circular Crank (touch/mouse drag + Scroll Wheel + alternating Q/E)

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local ContextActionService = game:GetService("ContextActionService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local AssetRegistry = require(Core:WaitForChild("AssetRegistry"))
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local CharacterStateController = require(Core:WaitForChild("CharacterStateController"))
	local ClientState = require(Core:WaitForChild("ClientState"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local MiniGameConfig = require(Shared:WaitForChild("Config"):WaitForChild("MiniGameConfig"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIButtonFX = require(Shared:WaitForChild("UI"):WaitForChild("UIButtonFX"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	CharacterStateController.Init()

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local stateRemote = remotes:WaitForChild("VS05_MiniGameState") :: RemoteEvent
	local stepRemote = remotes:WaitForChild("VS05_MiniGameStep") :: RemoteEvent
	local slotRemote = remotes:WaitForChild("VS06_SetSlot") :: RemoteEvent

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
	local pumpDragInput: InputObject? = nil
	local pumpStickLastAng: number? = nil
	local pumpLastAng = 0.0
	local pumpScrollBound = false
	local pumpCamLocked = false
	local pumpCamOffset: Vector3? = nil
	local pumpCamRot: CFrame? = nil
	local savedCamMinZoom: number? = nil
	local savedCamMaxZoom: number? = nil
	local uiPumpWheel: GuiObject? = nil

	local function setPumpCamLocked(locked: boolean)
		local cam = Workspace.CurrentCamera
		if locked and not pumpCamLocked then
			if not cam then return end
			if localPlayer:GetAttribute("VS07_CutsceneActive") == true or localPlayer:GetAttribute("VS02_IsHelmsman") == true then
				return
			end
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			pumpCamLocked = true
			pumpCamRot = cam.CFrame.Rotation
			pumpCamOffset = if hrp then (cam.CFrame.Position - hrp.Position) else nil
			CameraInputController.SetCameraTypeLayer("PumpMinigame", CameraInputController.Priority.PumpMinigame, Enum.CameraType.Scriptable)
		elseif not locked and pumpCamLocked then
			pumpCamLocked = false
			CameraInputController.ClearCameraTypeLayer("PumpMinigame")
			pumpCamOffset = nil
			pumpCamRot = nil
		end
	end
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

	local function isMobileTouch(): boolean
		return CameraInputController.IsTouchInput()
	end

	-- === CLEAN FRAMELESS HUD (Bound from StarterGui.VS05_MiniGameHUD — Walk Away to Cancel!) ===
	local rootGui = screenGui:WaitForChild("FramelessRepairRoot") :: Frame
	rootGui.Visible = true

	local progWrap = rootGui:WaitForChild("SlimProgressWrap") :: Frame
	progWrap.Visible = true
	local titleLabel = progWrap:WaitForChild("TitleLabel") :: TextLabel
	local barBg = progWrap:WaitForChild("BarBg") :: Frame
	local barFill = barBg:WaitForChild("BarFill") :: Frame
	local cancelHint = progWrap:WaitForChild("CancelHint") :: TextLabel
	cancelHint.Text = Localization.T("MG_WALK_CANCEL")

	local stageWrap = rootGui:WaitForChild("FramelessStage") :: Frame
	stageWrap.Visible = true
	local stageScale = stageWrap:WaitForChild("StageScale") :: UIScale
	local baseStagePos = stageWrap.Position

	-- Bind all 4 customizable Studio Edit stage templates (zero procedural stage creation!)
	local engStage = stageWrap:WaitForChild("EngineStage") :: Frame
	local elecStage = stageWrap:WaitForChild("ElectricalStage") :: Frame
	local patchStage = stageWrap:WaitForChild("PatchStage") :: Frame
	local pumpStage = (rootGui:FindFirstChild("PumpStage") or stageWrap:WaitForChild("PumpStage")) :: Frame
	engStage.Visible = false
	elecStage.Visible = false
	patchStage.Visible = false
	pumpStage.Visible = false

	-- 1. Engine Stage bindings
	local engDialRef = engStage:WaitForChild("SkillCheckRing") :: Frame
	local engDialScaleRef = engDialRef:WaitForChild("DialScale") :: UIScale
	local engRingRef = engDialRef:WaitForChild("Ring") :: Frame
	local engRingStrokeRef = engRingRef:FindFirstChildOfClass("UIStroke")
	local engKeyCapRef = engDialRef:WaitForChild("KeyCapLabel") :: TextLabel
	local engNeedlePivotRef = engDialRef:WaitForChild("NeedlePivot") :: Frame
	local engArcContainer = engDialRef:WaitForChild("ArcSegments") :: Frame
	for i = 0, 71 do
		local deg = i * 5
		local seg = engArcContainer:FindFirstChild(string.format("Arc_%03d", deg))
		if seg and seg:IsA("Frame") then
			table.insert(engArcSegments, { Frame = seg, Deg = deg })
		end
	end

	-- 2. Electrical Stage bindings
	local elecMonitorRef = elecStage:WaitForChild("Monitor") :: Frame
	local elecMonTagRef = elecMonitorRef:WaitForChild("MonTag") :: TextLabel
	for i = 1, MiniGameConfig.Tuning.Electrical.SequenceLength do
		local slot = elecMonitorRef:WaitForChild("Slot_" .. tostring(i)) :: Frame
		local lbl = slot:WaitForChild("Label") :: TextLabel
		table.insert(elecSlotFrames, slot)
		table.insert(elecSlotLbls, lbl)
	end
	local elecTimerBgRef = elecMonitorRef:WaitForChild("TimerBg") :: Frame
	local elecTimerFillRef = elecTimerBgRef:WaitForChild("TimerFill") :: Frame
	local elecBreakerRowRef = elecStage:WaitForChild("BreakerRow") :: Frame
	local elecBreakerBtns: { TextButton } = {}
	local activeNumberKey: ((number) -> ())? = nil
	for i = 1, MiniGameConfig.Tuning.Electrical.BreakerCount do
		local btn = elecBreakerRowRef:WaitForChild("Breaker_" .. tostring(i)) :: TextButton
		table.insert(elecBreakerBtns, btn)
		btn.Activated:Connect(function()
			if screenGui.Enabled and activeKind == "Electrical" and activeNumberKey then
				activeNumberKey(i)
			end
		end)
	end

	-- 3. Patch Stage bindings
	local patchPlankRef = patchStage:WaitForChild("Plank") :: Frame
	local patchPlankFaceRef = patchPlankRef:WaitForChild("PlankFace") :: Frame
	local activeNailTap: ((number) -> ())? = nil
	for i = 1, MiniGameConfig.Tuning.Patch.NailCount do
		local btn = patchPlankFaceRef:WaitForChild("Nail_" .. tostring(i)) :: TextButton
		local nRing = btn:WaitForChild("Ring") :: Frame
		local ringSt = nRing:FindFirstChildOfClass("UIStroke") :: UIStroke
		local head = btn:WaitForChild("Head") :: Frame
		local headSt = head:FindFirstChildOfClass("UIStroke") :: UIStroke
		btn.Activated:Connect(function()
			if screenGui.Enabled and activeKind == "Patch" and activeNailTap then
				activeNailTap(i)
			end
		end)
		table.insert(nailButtons, { Btn = btn, Head = head, Glow = headSt, Ring = nRing, RingStroke = ringSt, Hits = 0 })
	end

	-- 4. Pump Stage bindings
	local pumpWrapRef = pumpStage:WaitForChild("Wrap") :: Frame
	local pumpWheelRef = (pumpStage:FindFirstChild("Wheel") or pumpWrapRef:WaitForChild("Wheel")) :: GuiObject
	local pumpStatusLblRef = pumpWrapRef:WaitForChild("StatusLabel") :: TextLabel
	local pumpTipLblRef = pumpWrapRef:WaitForChild("TipLabel") :: TextLabel
	local pumpGaugeBgRef = pumpWrapRef:WaitForChild("GaugeBg") :: Frame
	local pumpNeedleRef = pumpGaugeBgRef:WaitForChild("Needle") :: Frame
	pumpWheelRef.InputBegan:Connect(function(inp: InputObject)
		if not screenGui.Enabled or activeKind ~= "Pump" then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			pumpDragging = true
			pumpDragInput = inp
			setPumpCamLocked(true)
			local c = pumpWheelRef.AbsolutePosition + pumpWheelRef.AbsoluteSize * 0.5
			pumpLastAng = math.atan2(inp.Position.Y - c.Y, inp.Position.X - c.X)
		end
	end)

	local mgLayout = UITheme.Layout.MiniGame
	local mobileActionBtn = screenGui:WaitForChild("Btn_MobileMiniGameAction") :: TextButton
	local mobileActionLbl = mobileActionBtn:FindFirstChild("Label", true) :: TextLabel
	mobileActionBtn.Visible = false

	local function popStageScale(peak: number)
		stageScale.Scale = peak
		TweenService:Create(stageScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end

	local popTemplate = screenGui:WaitForChild("PopTextTemplate") :: TextLabel
	popTemplate.Visible = false

	local function spawnPopText(text: string, color: Color3, textSize: number?)
		local pop = popTemplate:Clone()
		pop.Name = "PopText"
		pop.Text = Localization.TranslateText(text)
		pop.TextSize = textSize or 24
		pop.TextColor3 = color
		pop.Position = UDim2.new(0.5, math.random(-22, 22), mgLayout.PopTextYScale, 0)
		pop.Visible = true
		pop.Parent = screenGui
		local sc = pop:WaitForChild("PopScale") :: UIScale
		sc.Scale = 0.45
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

		stunnedUntil = os.clock() + duration
		ClientState.Set("StunnedUntil", stunnedUntil)
		CharacterStateController.SetLayer("ShockStun", CharacterStateController.Priority.ShockStun, {
			WalkSpeed = 0,
			JumpPower = 0,
			JumpHeight = 0,
		})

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
		local flinch = AssetRegistry.GetAnimation("Anim_Brace_Hold", "Character")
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
			if os.clock() >= stunnedUntil - 0.05 then
				CharacterStateController.ClearLayer("ShockStun")
			end
		end)
	end

	local needToastGuiInst = playerGui:WaitForChild("VS05_NeedToolToastHUD", 15)
	local needToastGui = if needToastGuiInst and needToastGuiInst:IsA("ScreenGui") then needToastGuiInst else nil
	if needToastGui then
		UIManager.RegisterScreenGui(needToastGui)
	end
	local needToastInst = if needToastGui then needToastGui:FindFirstChild("NeedToolToast") else nil
	local needToast: TextLabel? = if needToastInst and needToastInst:IsA("TextLabel") then needToastInst else nil
	local function showToast(text: string, color: Color3?, duration: number?)
		if not needToast then return end
		UIButtonFX.ShowToast(needToast, Localization.TranslateText(text), color or UITheme.Colors.GlossRedBot, duration or 2.2)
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
						if d:GetAttribute("VS05_OrigRate") == nil then
							d:SetAttribute("VS05_OrigRate", d.Rate)
						end
						local origRate = d:GetAttribute("VS05_OrigRate")
						local baseRate = if type(origRate) == "number" then origRate else 45
						d.Rate = math.max(6, math.floor(baseRate * scaleMult))
					end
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
			local s = Sfx.play("ui_perfect", nil, 0.08)
			if s then s.PlaybackSpeed = math.min(1.55, 1.2 + (comboStreak - 1) * 0.06) end
			spawnPopText(Localization.T("MG_POP_GREAT", gain), UITheme.Colors.GlossGold, 26)
		elseif q == "SeqFast" then
			addTrauma(0.24)
			popStageScale(1.09)
			local s = Sfx.play("breaker_flip", nil, 0.08)
			if s then s.PlaybackSpeed = 1.28 end
			spawnPopText(Localization.T("MG_POP_FAST", gain), UITheme.Colors.GlossGold, 24)
		elseif q == "NailHalf" then
			addTrauma(0.14)
			popStageScale(1.05)
			local s = Sfx.play("hammer_hit", nil, 0.08)
			if s then s.PlaybackSpeed = 0.95 end
			spawnPopText(Localization.T("MG_POP_HALF"), UITheme.Colors.GlossOrange, 20)
		elseif q == "NailFull" then
			addTrauma(0.26)
			popStageScale(1.10)
			local s = Sfx.play("hammer_hit", nil, 0.08)
			if s then s.PlaybackSpeed = math.min(1.45, 1.15 + (comboStreak - 1) * 0.05) end
			spawnPopText(Localization.T("MG_POP_NAILED", gain), UITheme.Colors.GlossGreen, 23)
		elseif q == "Good" or q == "SeqStep" then
			addTrauma(0.18)
			popStageScale(1.06)
			local s = Sfx.play(if activeKind == "Electrical" then "breaker_flip" else "ui_perfect", nil, 0.08)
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
		engStage.Visible = false
		elecStage.Visible = false
		patchStage.Visible = false
		pumpStage.Visible = false
		engDialWrap = nil
		engDialScale = nil
		engNeedlePivot = nil
		engRingStroke = nil
		elecTimerFill = nil
		uiPumpWheel = nil
		uiPumpNeedle = nil
		uiPumpLbl = nil
		activeNailTap = nil
		pumpDragging = false
		pumpDragInput = nil
		pumpStickLastAng = nil
		setPumpCamLocked(false)
	end

	local activePrimaryAction: (() -> ())? = nil
	local jumpSinkBound = false

	local function setJumpLocked(locked: boolean)
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if locked then
			if activeKind == "Pump" and CameraInputController.IsGamepadInput() then
				CharacterStateController.SetLayer("MinigameJumpLock", CharacterStateController.Priority.MinigameJumpLock, {
					WalkSpeed = 0,
					JumpPower = 0,
					JumpHeight = 0,
				})
			else
				CharacterStateController.SetLayer("MinigameJumpLock", CharacterStateController.Priority.MinigameJumpLock, {
					JumpPower = 0,
					JumpHeight = 0,
				})
			end
			if hum then
				hum.Jump = false
			end
		else
			CharacterStateController.ClearLayer("MinigameJumpLock")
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

	CameraInputController.OnInputModeChanged:Connect(function()
		if screenGui.Enabled and activeKind == "Pump" then
			setJumpLocked(true)
		end
	end)

	local function setRepairCameraFocus(active: boolean)
		if localPlayer:GetAttribute("VS07_CutsceneActive") == true or localPlayer:GetAttribute("VS02_IsHelmsman") == true then
			CameraInputController.ClearFOVLayer("MiniGame")
			return
		end
		if active then
			CameraInputController.SetFOVLayer("MiniGame", 35, 64)
		else
			CameraInputController.ClearFOVLayer("MiniGame")
		end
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

	local savedToolBtnVis: boolean? = nil
	local savedWeaponZoneVis: boolean? = nil

	local function setMiniGameHudActive(active: boolean)
		localPlayer:SetAttribute("VS05_MiniGameActive", active)
		local toolHud = playerGui:FindFirstChild("VS05_ToolHUD")
		if not toolHud then return end
		local mobileToolBtn = toolHud:FindFirstChild("Btn_MobileToolAction")
		local weaponZone = toolHud:FindFirstChild("WeaponActionZone")
		if active then
			if mobileToolBtn and mobileToolBtn:IsA("GuiObject") then
				if savedToolBtnVis == nil then
					savedToolBtnVis = mobileToolBtn.Visible
				end
				mobileToolBtn.Visible = false
			end
			if weaponZone and weaponZone:IsA("GuiObject") then
				if savedWeaponZoneVis == nil then
					savedWeaponZoneVis = weaponZone.Visible
				end
				weaponZone.Visible = false
			end
		else
			local inBlockedCtx = (localPlayer:GetAttribute("VS02_IsHelmsman") == true)
				or (localPlayer:GetAttribute("VS07_InLifeboat") == true)
				or (localPlayer:GetAttribute("VS07_CutsceneActive") == true)
			if mobileToolBtn and mobileToolBtn:IsA("GuiObject") and savedToolBtnVis ~= nil then
				mobileToolBtn.Visible = (not inBlockedCtx) and savedToolBtnVis
				savedToolBtnVis = nil
			end
			if weaponZone and weaponZone:IsA("GuiObject") and savedWeaponZoneVis ~= nil then
				local showWep = (not inBlockedCtx)
					and (localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon")
					and CameraInputController.IsTouchInput()
				weaponZone.Visible = showWep
				savedWeaponZoneVis = nil
			end
		end
	end

	local function closeOverlay(notifyServer: boolean, completed: boolean?)
		local wasOpen = screenGui.Enabled
		local closingKind = activeKind
		local closingPart = activeStationPart
		if not completed and closingKind == "Patch" and closingPart and closingPart.Parent then
			for _, d in ipairs(closingPart:GetDescendants()) do
				if d:IsA("ParticleEmitter") then
					local origRate = d:GetAttribute("VS05_OrigRate")
					if type(origRate) == "number" then
						d.Rate = origRate
					end
				end
			end
		end
		screenGui.Enabled = false
		setMiniGameHudActive(false)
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
			UIManager.ClearModalFocus()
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
		if kind ~= "Pump" then
			setPumpScrollLocked(false)
		end
		rootGui.Visible = true
		progWrap.Visible = true
		stageWrap.Visible = true
		activePrimaryAction = nil
		activeNumberKey = nil
		activeNailTap = nil
		comboStreak = 0

		if kind == "Engine" then
			-- 1. VIOLENCE DISTRICT CIRCULAR SKILL CHECK (Bound from Studio Edit EngineStage)
			local cfg = MiniGameConfig.Tuning.Engine
			engState = "Wait"
			engTimer = math.random(math.floor(cfg.CheckIntervalMin * 10), math.floor(cfg.CheckIntervalMax * 10)) / 10
			engPassiveAcc = 0
			engNeedleDeg = 0
			mobileActionLbl.Text = Localization.TranslateText("HIT!")

			engStage.Visible = true
			engDialWrap = engDialRef
			engDialScale = engDialScaleRef
			engRingStroke = engRingStrokeRef
			engNeedlePivot = engNeedlePivotRef
			engDialRef.Visible = false
			engNeedlePivotRef.Visible = false
			engKeyCapRef.Text = if isMobileTouch() then "TAP!" else "SPACE"
			randomizeEngineZone()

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
			-- 2. ASYMMETRIC MONITOR + 4 NEUTRAL BREAKERS (Bound from Studio Edit ElectricalStage)
			local cfg = MiniGameConfig.Tuning.Electrical
			elecStage.Visible = true
			elecMonTagRef.Text = Localization.T("MG_ELEC_MON")
			elecTimerFill = elecTimerFillRef
			elecTimerFillRef.Size = UDim2.fromScale(1, 1)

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

			generateSequence()
			activeNumberKey = pressBreaker
			UIManager.FocusModal(elecBreakerBtns[1])

		elseif kind == "Patch" then
			-- 3. 6 RANDOM NAILS ON WOOD PLANK (Bound from Studio Edit PatchStage)
			local cfg = MiniGameConfig.Tuning.Patch
			patchStage.Visible = true
			nailActiveIdx = 1
			nailRingScale = 1.0
			nailRingSpeed = cfg.RingStartSpeed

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
			for i, n in ipairs(nailButtons) do
				local base = cells[((i - 1) % #cells) + 1]
				local jx = (math.random(-5, 5) / 100)
				local jy = (math.random(-6, 6) / 100)
				n.Btn.Position = UDim2.fromScale(math.clamp(base.X + jx, 0.12, 0.88), math.clamp(base.Y + jy, 0.22, 0.78))
				n.Hits = 0
				n.Ring.Size = UDim2.fromScale(1, 1)
				n.Ring.Visible = false
			end

			local function refreshNails()
				for i, n in ipairs(nailButtons) do
					local showRing = (i == nailActiveIdx and n.Hits == 1)
					n.Ring.Visible = showRing
					n.Btn.ZIndex = if i == nailActiveIdx then 16 else 12
					n.Head.ZIndex = if i == nailActiveIdx then 17 else 13
					n.Ring.ZIndex = if i == nailActiveIdx then 16 else 12
					if n.Hits >= cfg.HitsPerNail then
						n.Head.Size = UDim2.fromOffset(20, 20)
						n.Head.BackgroundColor3 = UITheme.Colors.SlateTop
						n.Glow.Color = UITheme.Colors.OutlineBlack
						n.Glow.Thickness = 2.5
					elseif n.Hits == 1 then
						n.Head.Size = UDim2.fromOffset(28, 28)
						n.Head.BackgroundColor3 = UITheme.Colors.GlossOrange
						n.Glow.Color = UITheme.Colors.White
						n.Glow.Thickness = 3.5
					elseif i == nailActiveIdx then
						n.Head.Size = UDim2.fromOffset(30, 30)
						n.Head.BackgroundColor3 = UITheme.Colors.GlossGold
						n.Glow.Color = UITheme.Colors.White
						n.Glow.Thickness = 4
					else
						n.Head.Size = UDim2.fromOffset(18, 18)
						n.Head.BackgroundColor3 = UITheme.Colors.WoodDark
						n.Glow.Color = UITheme.Colors.OutlineBlack
						n.Glow.Thickness = 2.2
					end
				end
				if screenGui.Enabled and activeKind == "Patch" and nailButtons[nailActiveIdx] then
					UIManager.FocusModal(nailButtons[nailActiveIdx].Btn)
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
						n.Hits = 0
						nailRingScale = 1.0
						refreshNails()
						fireSoftMiss("Slip", "BENT NAIL! SLIP!")
					end
				end
			end

			activeNailTap = tapNail
			refreshNails()
			if nailButtons[nailActiveIdx] then
				UIManager.FocusModal(nailButtons[nailActiveIdx].Btn)
			end

		elseif kind == "Pump" then
			-- 4. HYBRID CIRCULAR CRANK (Bound from Studio Edit PumpStage)
			pumpStage.Visible = true
			pumpRpm = 0.14
			pumpWheelAngle = 0
			pumpTickAcc = 0
			pumpSweetStreak = 0
			pumpJamUntil = 0
			pumpDragging = false
			setPumpScrollLocked(true)

			uiPumpWheel = pumpWheelRef
			uiPumpWheel.Rotation = 0
			uiPumpLbl = pumpStatusLblRef
			uiPumpLbl.Text = Localization.T("MG_PUMP_KEEP")
			uiPumpNeedle = pumpNeedleRef
			uiPumpNeedle.Position = UDim2.new(0.14, -4, 0, -4)
			pumpTipLblRef.Text = Localization.T(if isMobileTouch() then "MG_PUMP_TIP_TOUCH" else "MG_PUMP_TIP_PC")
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

		if inp.KeyCode == Enum.KeyCode.Thumbstick1 then
			local stick = Vector2.new(inp.Position.X, inp.Position.Y)
			if stick.Magnitude > 0.35 then
				local ang = math.atan2(-stick.Y, stick.X)
				if pumpStickLastAng ~= nil then
					local delta = ang - pumpStickLastAng
					if delta > math.pi then delta -= 2 * math.pi elseif delta < -math.pi then delta += 2 * math.pi end
					if math.abs(delta) > 0.02 then
						pumpWheelAngle = (pumpWheelAngle + math.deg(delta)) % 360
						pumpRpm = math.min(1.0, pumpRpm + (math.abs(delta) / (math.pi * 0.5)) * cfg.DragRpmGain)
					end
				end
				pumpStickLastAng = ang
			else
				pumpStickLastAng = nil
			end
			return
		end

		if pumpDragging and uiPumpWheel and (inp.UserInputType == Enum.UserInputType.MouseMovement or (inp.UserInputType == Enum.UserInputType.Touch and inp == pumpDragInput)) then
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
		if inp == pumpDragInput or inp.UserInputType == Enum.UserInputType.MouseButton1 then
			pumpDragging = false
			pumpDragInput = nil
			setPumpCamLocked(false)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not screenGui.Enabled then return end
		if input.KeyCode == Enum.KeyCode.Escape then
			closeOverlay(true)
			return
		end
		if not processed and UserInputService:GetFocusedTextBox() == nil and activeNumberKey then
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
		if not processed and input.KeyCode == Enum.KeyCode.ButtonA then
			if activeKind == "Engine" and activePrimaryAction then
				activePrimaryAction()
				return
			elseif activeKind == "Pump" and os.clock() >= pumpJamUntil then
				local cfg = MiniGameConfig.Tuning.Pump
				pumpWheelAngle = (pumpWheelAngle + 45) % 360
				pumpRpm = math.min(1.0, pumpRpm + cfg.DragRpmGain * 0.55)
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

	Workspace:GetAttributeChangedSignal("VS07_PONRActive"):Connect(function()
		if Workspace:GetAttribute("VS07_PONRActive") == true and screenGui.Enabled then
			closeOverlay(false)
		end
	end)
	localPlayer:GetAttributeChangedSignal("VS07_CutsceneActive"):Connect(function()
		if localPlayer:GetAttribute("VS07_CutsceneActive") == true and screenGui.Enabled then
			closeOverlay(false)
		end
	end)

	stateRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "NeedTool" then
			showToast(Localization.T("MG_NEED_TOOL", Localization.T("TOOL_" .. string.upper(tostring(payload.RequiredTool or "Tool")))), UITheme.Colors.GlossRedBot, 2.4)
		elseif payload.Action == "Open" then
			if os.clock() < stunnedUntil then
				stepRemote:FireServer("Cancel")
				return
			end
			local kind = tostring(payload.Kind or "Patch")
			if kind == "Fire" then
				if localPlayer:GetAttribute("VS05_ActiveTool") == "Extinguisher" then
					slotRemote:FireServer("Tool")
					showToast("HOLD [LMB / F / SPRAY] ON FIRE!", UITheme.Colors.GlossGreenBot, 1.8)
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
			setMiniGameHudActive(true)
			UIManager.NotifyModalOpened("MiniGame")

			localPlayer:SetAttribute("VS05_RepairLoop", activeKind)
			setJumpLocked(true)
			setRepairCameraFocus(true)
		elseif payload.Action == "Update" then
			progress = payload.Progress or progress
			refreshHeader()
		elseif payload.Action == "Complete" then
			addTrauma(0.36)
			local s = Sfx.play("repair_done", nil, 0.08)
			if s then s.PlaybackSpeed = 1.35 end
			localPlayer:SetAttribute("VS05_ToolPulse", "Complete|" .. activeKind .. "|" .. tostring(os.clock()))
			closeOverlay(false, true)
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
			if (hrp.Position - activeStationPart.Position).Magnitude > 18 then
				closeOverlay(true)
				return
			end
		end
		if not (activeKind == "Pump" and CameraInputController.IsGamepadInput()) and hum.MoveDirection.Magnitude > 0.25 then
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
			if pumpDragging and pumpCamLocked and hrp and pumpCamOffset and pumpCamRot then
				local cam = Workspace.CurrentCamera
				if cam then
					cam.CFrame = CFrame.new(hrp.Position + pumpCamOffset) * pumpCamRot
				end
			end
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

end

return Controller
