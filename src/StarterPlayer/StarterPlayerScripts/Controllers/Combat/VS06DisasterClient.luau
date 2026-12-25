--!strict
-- VS06DisasterClient (VS-06 Overhaul): Binds to physical StarterGui.VS06_DisasterHUD
-- (Compact Top Alert Pill, Abyssal Boss HP Bar, HOLD BRACE button), drives Dynamic
-- Dark Abyssal Storm Weather + 3D Rain, 3D Forked Lightning + Scorch Marks,
-- Sculpted Blender Curling Rogue Wave + Glowing Brace Railings, Ink Cloud & Camera Shake.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Debris = game:GetService("Debris")
	local GuiService = game:GetService("GuiService")
	local Lighting = game:GetService("Lighting")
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
	local HUDModeController = require(Core:WaitForChild("HUDModeController"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local RouteCourse = require(Shared:WaitForChild("Config"):WaitForChild("RouteCourse"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))
	local emitModule = AssetRegistry.GetVFX("Emit")
	local krakenSlamEffect = AssetRegistry.GetVFX("KrakenDeckSlam", "Combat")
	local Emit = if emitModule and emitModule:IsA("ModuleScript") then require(emitModule) else nil

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local alertRemote = remotes:WaitForChild("VS06_DisasterAlert") :: RemoteEvent
	local braceRemote = remotes:WaitForChild("VS06_SetBracing") :: RemoteEvent

	-- Bind to rebuilt physical StarterGui.VS06_DisasterHUD
	local disGuiInst = playerGui:WaitForChild("VS06_DisasterHUD", 15)
	if not (disGuiInst and disGuiInst:IsA("ScreenGui")) then
		warn("[VS06DisasterClient] Missing VS06_DisasterHUD; aborting UI bind.")
		return
	end
	local disGui = disGuiInst
	UIManager.RegisterScreenGui(disGui)
	HUDModeController.RegisterScreenGui("VS06_DisasterHUD", disGui)
	local routeHudRef = playerGui:FindFirstChild("VS02_RouteHUD") :: ScreenGui?
	local objPillRef = if routeHudRef then routeHudRef:FindFirstChild("ObjectivePill") :: GuiObject? else nil
	local topPill = disGui:WaitForChild("TopAlertPill", 10) :: Frame?
	local pillAccent = if topPill then topPill:WaitForChild("AccentBar", 10) :: Frame? else nil
	local pillText = if topPill then topPill:WaitForChild("AlertText", 10) :: TextLabel? else nil
	local timerTrack = if topPill then topPill:WaitForChild("TimerTrack", 10) else nil
	local pillTimerFill = if timerTrack then timerTrack:WaitForChild("TimerFill", 10) :: Frame? else nil

	local bossFrame = disGui:WaitForChild("BossHPFrame", 10) :: Frame?
	local bossTitle = if bossFrame then bossFrame:WaitForChild("BossTitle", 10) :: TextLabel? else nil
	local bossHPText = if bossFrame then bossFrame:WaitForChild("BossHPText", 10) :: TextLabel? else nil
	local hpTrack = if bossFrame then bossFrame:WaitForChild("HPTrack", 10) else nil
	local bossHPFill = if hpTrack then hpTrack:WaitForChild("HPFill", 10) :: Frame? else nil

	local braceBtn = disGui:WaitForChild("Btn_HoldBrace", 10) :: TextButton?
	local braceLabel = if braceBtn then braceBtn:WaitForChild("Label", 10) :: TextLabel? else nil
	local inkOverlay = disGui:WaitForChild("AbyssalInkOverlay", 10) :: Frame?
	if not (topPill and pillAccent and pillText and pillTimerFill and bossFrame and bossTitle and bossHPText and bossHPFill and braceBtn and braceLabel and inkOverlay) then
		warn("[VS06DisasterClient] Incomplete VS06_DisasterHUD hierarchy; aborting UI bind.")
		return
	end
	topPill.Visible = false
	braceBtn.Visible = false
	braceLabel.Text = Localization.T("DIS_BRACE")
	braceBtn.BackgroundColor3 = Color3.fromRGB(250, 188, 32)
	Localization.OnChanged(function()
		braceLabel.Text = Localization.T(if isBracing then "DIS_BRACE_SAFE" else "DIS_BRACE")
	end)

	local function syncZeroCrisisBadges()
		local mode = HUDModeController.GetMode()
		local quiet = (mode == "FISHING" or mode == "HELM") and not HUDModeController.HasActiveCrisis()
		if quiet then
			if bossFrame.Visible and (tonumber(Workspace:GetAttribute("VS06_ActiveMonsters")) or 0) <= 0 then
				bossFrame.Visible = false
			end
		end
	end
	HUDModeController.OnModeChanged:Connect(syncZeroCrisisBadges)
	HUDModeController.OnCrisisChanged:Connect(syncZeroCrisisBadges)

	local pillScale = topPill:FindFirstChildOfClass("UIScale") :: UIScale?
	if not pillScale then
		local s = Instance.new("UIScale")
		s.Name = "PillScale"
		s.Parent = topPill
		pillScale = s
	end
	local braceScale = braceBtn:FindFirstChildOfClass("UIScale") :: UIScale?
	if not braceScale then
		local s = Instance.new("UIScale")
		s.Name = "BraceScale"
		s.Parent = braceBtn
		braceScale = s
	end

	local pillToken = 0
	local braceToken = 0
	local pillAnimTween: Tween? = nil
	local pillTimerTween: Tween? = nil
	local braceAnimTween: Tween? = nil
	local bracePulseTween: Tween? = nil
	local waveActive = false
	local waveStartAt = 0
	local waveDuration = 4.5
	local waveSide = 1
	local waveModel: Model? = nil
	local krakenSlamBraceUntil = 0
	local activeSlamRings: { BasePart } = {}
	local isBracing = false

	local function isBraceActive(): boolean
		return waveActive or os.clock() < krakenSlamBraceUntil
	end
	local sirenSound: Sound? = nil
	local shakeEndAt = 0
	local shakeAmp = 0

	local animsFolder = ReplicatedStorage:WaitForChild("Animations", 10)
	local braceTrack: AnimationTrack? = nil
	local braceAnimator: Animator? = nil

	-- =====================================================================
	-- 1. DYNAMIC DARK ABYSSAL WEATHER + 3D SLANTED RAIN CONTROLLER
	-- =====================================================================
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
		atmosphere.Haze = 1.0
		atmosphere.Color = Color3.fromRGB(190, 218, 240)
		atmosphere.Parent = Lighting
	end
	local colorCorr = Lighting:FindFirstChild("VS06_AbyssalCC") :: ColorCorrectionEffect?
	if not colorCorr then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "VS06_AbyssalCC"
		cc.Saturation = 0
		cc.Contrast = 0
		cc.Brightness = 0
		cc.TintColor = Color3.fromRGB(255, 255, 255)
		cc.Parent = Lighting
		colorCorr = cc
	end

	local origLighting = {
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ClockTime = Lighting.ClockTime,
	}
	local origAtmos = {
		Density = atmosphere.Density,
		Haze = atmosphere.Haze,
		Color = atmosphere.Color,
		Decay = atmosphere.Decay,
	}

	local rainPart: Part? = nil
	local rainEmitter: ParticleEmitter? = nil
	local currentWeather = "Clear"

	-- Ship Marine Searchlights (bound directly to Studio-authored SS_Mayday.StormLights)
	local _warnedMissingStormLights = false
	local function setShipFloodlights(enabled: boolean)
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		if not (vessel and vessel:IsA("Model")) then return end
		local stormLights = vessel:FindFirstChild("StormLights")
		if not stormLights then
			if not _warnedMissingStormLights then
				_warnedMissingStormLights = true
				warn("[VS06DisasterClient] Missing StormLights folder inside SaveTheShip_Vessel.")
			end
			return
		end
		for _, desc in ipairs(stormLights:GetDescendants()) do
			if desc:IsA("SpotLight") or desc:IsA("PointLight") then
				desc.Enabled = enabled
			end
		end
	end

	local function ensureRain(): ParticleEmitter
		if rainPart and rainPart.Parent and rainEmitter then
			return rainEmitter
		end
		local p = Instance.new("Part")
		p.Name = "VS06_AbyssalRainAnchor"
		p.Size = Vector3.new(90, 1, 90)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Parent = Workspace
		local e = Instance.new("ParticleEmitter")
		e.Name = "AbyssalRain"
		e.Color = ColorSequence.new(Color3.fromRGB(165, 195, 215))
		e.Size = NumberSequence.new(0.14)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		e.Lifetime = NumberRange.new(0.75, 1.1)
		e.Speed = NumberRange.new(55, 72)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Acceleration = Vector3.new(14, -45, 0)
		e.Squash = NumberSequence.new(2.2) -- stretched rain streaks!
		e.Rate = 0
		e.Parent = p
		rainPart = p
		rainEmitter = e
		return e
	end

	-- UNIFIED ATMOSPHERE CONTROLLER (Phase B — Zero Lighting Conflict, Zero Sudden Night Jump!)
	-- Priority Stack: Layer 1 Base Biome (RouteCourse.BiomeProfiles 1..5) -> Layer 2 Weather/Kraken Abyssal Eclipse -> Layer 3 Power Outage.
	-- ClockTime ONLY flows smoothly across zones (wraps forward through midnight from Night -> Dawn!); Kraken/Storm thickens clouds & activates Floodlights.
	local BIOME_PROFILES = RouteCourse.BiomeProfiles
	local STUDIO_ACT1_BASELINE = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Density = atmosphere.Density,
		Haze = atmosphere.Haze,
		AtmosColor = atmosphere.Color,
		AtmosDecay = atmosphere.Decay,
	}

	local function resolveBiomeProfile(actIdx: number)
		local base = BIOME_PROFILES[actIdx] or BIOME_PROFILES[1]
		local merged = table.clone(base)
		if actIdx == 1 then
			merged.ClockTime = STUDIO_ACT1_BASELINE.ClockTime
			merged.Brightness = STUDIO_ACT1_BASELINE.Brightness
			merged.Ambient = STUDIO_ACT1_BASELINE.Ambient
			merged.OutdoorAmbient = STUDIO_ACT1_BASELINE.OutdoorAmbient
			merged.Density = STUDIO_ACT1_BASELINE.Density
			merged.Haze = STUDIO_ACT1_BASELINE.Haze
			merged.AtmosColor = STUDIO_ACT1_BASELINE.AtmosColor
			merged.AtmosDecay = STUDIO_ACT1_BASELINE.AtmosDecay
		end
		local gp = Workspace:FindFirstChild("Gameplay")
		local mw = Workspace:FindFirstChild("MaritimeWorld")
		local presets = (gp and gp:FindFirstChild("LightingPresets")) or (mw and mw:FindFirstChild("LightingPresets"))
		local node = presets and presets:FindFirstChild("Act" .. tostring(actIdx))
		if node then
			for _, key in ipairs({ "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "Density", "Haze", "AtmosColor", "AtmosDecay", "OceanColor", "Floodlights" }) do
				local v = node:GetAttribute(key)
				if v ~= nil then
					(merged :: any)[key] = v
				end
			end
		end
		return merged
	end

	local clockTweenObj: Tween? = nil
	local clockValConn: RBXScriptConnection? = nil
	local clockVal: NumberValue? = nil

	local function tweenClockTimeSmooth(targetClock: number, dur: number)
		if clockTweenObj then
			clockTweenObj:Cancel()
			clockTweenObj = nil
		end
		if not clockVal then
			local nv = Instance.new("NumberValue")
			nv.Value = Lighting.ClockTime
			clockVal = nv
			clockValConn = nv.Changed:Connect(function(v: number)
				Lighting.ClockTime = v % 24
			end)
		end
		local nv = clockVal :: NumberValue
		local cur = Lighting.ClockTime
		local target = targetClock
		-- Wrap forward across midnight (e.g. Night 21.0 -> Dawn 6.3) so sun never rewinds through noon!
		if cur >= 19.0 and target <= 8.0 then
			target = target + 24.0
		end
		nv.Value = cur
		local tw = TweenService:Create(nv, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			Value = target,
		})
		clockTweenObj = tw
		tw:Play()
	end

	local currentAct = 1
	local powerOutageActive = false

	local function clampAmbientFloor(c: Color3): Color3
		return Color3.new(math.max(c.R, 38 / 255), math.max(c.G, 48 / 255), math.max(c.B, 66 / 255))
	end

	local function applyUnifiedAtmosphere(tweenSec: number?)
		local b = resolveBiomeProfile(currentAct)
		local mode = currentWeather
		local ti = TweenInfo.new(tweenSec or 3.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local rain = ensureRain()

		-- Layer 1: Base Biome
		local bright = b.Brightness
		local amb = b.Ambient
		local outAmb = b.OutdoorAmbient
		local dens = b.Density
		local haze = b.Haze
		local aCol = b.AtmosColor
		local aDec = b.AtmosDecay
		local sat = b.Sat
		local cont = b.Contrast
		local tint = b.Tint
		local rainRate = 0
		local floodOn = b.Floodlights == true

		local isLowGfx = localPlayer:GetAttribute("VS08_LowSettings") == true
		-- Layer 2: Weather / Boss Overlay (NO ClockTime jump — thickens clouds & activates Floodlights!)
		if mode == "Storm" then
			floodOn = true
			bright *= 0.86
			dens = math.min(0.46, dens + 0.08)
			haze = math.min(2.4, haze + 0.7)
			aCol = aCol:Lerp(Color3.fromRGB(72, 94, 114), 0.65)
			aDec = aDec:Lerp(Color3.fromRGB(34, 48, 64), 0.65)
			sat -= 0.14; cont += 0.06
			tint = tint:Lerp(Color3.fromRGB(214, 232, 248), 0.55)
			rainRate = if isLowGfx then 40 else 90
		elseif mode == "AbyssalBoss" then
			floodOn = true
			bright *= 0.42
			amb = amb:Lerp(Color3.fromRGB(28, 38, 56), 0.72)
			outAmb = outAmb:Lerp(Color3.fromRGB(36, 48, 70), 0.72)
			dens = math.min(0.62, dens + 0.18)
			haze = math.min(3.2, haze + 1.2)
			aCol = aCol:Lerp(Color3.fromRGB(44, 62, 86), 0.80)
			aDec = aDec:Lerp(Color3.fromRGB(18, 28, 42), 0.80)
			sat -= 0.25; cont += 0.14
			tint = tint:Lerp(Color3.fromRGB(178, 206, 236), 0.65)
			rainRate = if isLowGfx then 40 else 105
		elseif mode == "AbyssalEnrage" then
			floodOn = true
			bright *= 0.36
			amb = amb:Lerp(Color3.fromRGB(34, 24, 38), 0.75)
			outAmb = outAmb:Lerp(Color3.fromRGB(44, 28, 42), 0.75)
			dens = math.min(0.66, dens + 0.22)
			haze = math.min(3.5, haze + 1.4)
			aCol = aCol:Lerp(Color3.fromRGB(68, 40, 52), 0.82)
			aDec = aDec:Lerp(Color3.fromRGB(28, 16, 24), 0.82)
			sat -= 0.22; cont += 0.16
			tint = tint:Lerp(Color3.fromRGB(224, 178, 188), 0.65)
			rainRate = if isLowGfx then 40 else 120
		end

		-- Layer 3: Local Crisis (Power Outage) — dims interior ShipLights & pauses floodlights, restores immediately when fixed!
		if powerOutageActive then
			bright = math.max(0.75, bright - 0.25)
			amb = amb:Lerp(Color3.fromRGB(38, 48, 66), 0.45)
			floodOn = false
		end

		local vesselForLights = Workspace:FindFirstChild("SaveTheShip_Vessel")
		local shipLights = vesselForLights and vesselForLights:FindFirstChild("ShipLights")
		if shipLights then
			for _, desc in ipairs(shipLights:GetDescendants()) do
				if desc:IsA("Light") then
					desc.Enabled = not powerOutageActive
				end
			end
		end

		setShipFloodlights(floodOn)
		tweenClockTimeSmooth(b.ClockTime, tweenSec or 3.2)
		TweenService:Create(Lighting, ti, {
			Brightness = bright,
			Ambient = clampAmbientFloor(amb),
			OutdoorAmbient = clampAmbientFloor(outAmb),
		}):Play()
		TweenService:Create(atmosphere, ti, {
			Density = dens,
			Haze = haze,
			Color = aCol,
			Decay = aDec,
		}):Play()
		if colorCorr then
			TweenService:Create(colorCorr, ti, {
				Saturation = sat,
				Contrast = cont,
				Brightness = 0,
				TintColor = tint,
			}):Play()
		end
		local oceanFolder = Workspace:FindFirstChild("OceanReference")
		local oceanPlane = oceanFolder and oceanFolder:FindFirstChild("OceanPlane")
		if oceanPlane and oceanPlane:IsA("BasePart") then
			TweenService:Create(oceanPlane, ti, { Color = b.OceanColor }):Play()
		end
		local mw = Workspace:FindFirstChild("MaritimeWorld")
		local ocTiles = mw and mw:FindFirstChild("OceanTiles")
		if ocTiles then
			for _, ot in ipairs(ocTiles:GetChildren()) do
				if ot:IsA("BasePart") then
					TweenService:Create(ot, ti, { Color = b.OceanColor }):Play()
				end
			end
		end
		-- Sync interior ship flood water color with active Act's stylized ocean color!
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		local floodFolder = vessel and vessel:FindFirstChild("FloodWaterVolumes")
		if floodFolder then
			local interiorCol = b.OceanColor:Lerp(Color3.fromRGB(14, 48, 72), 0.14)
			for _, ws in ipairs(floodFolder:GetChildren()) do
				if ws:IsA("BasePart") then
					TweenService:Create(ws, ti, { Color = interiorCol }):Play()
				end
			end
		end
		-- Dynamic 3D Clouds per Act & Storm/Kraken!
		local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			local baseCover = if currentAct == 1 then 0.40 elseif currentAct == 2 then 0.56 elseif currentAct == 3 then 0.72 else 0.46
			local baseDens = if currentAct == 1 then 0.44 elseif currentAct == 2 then 0.60 elseif currentAct == 3 then 0.74 else 0.48
			local cloudCol = if currentAct == 4 then Color3.fromRGB(255, 224, 188) elseif currentAct == 3 then Color3.fromRGB(162, 158, 192) else Color3.fromRGB(242, 248, 255)
			if mode ~= "Clear" then
				baseCover = math.min(0.88, baseCover + 0.24)
				baseDens = math.min(0.90, baseDens + 0.22)
				cloudCol = cloudCol:Lerp(Color3.fromRGB(78, 92, 114), 0.65)
			end
			TweenService:Create(clouds, ti, { Cover = baseCover, Density = baseDens, Color = cloudCol }):Play()
		end
		rain.Rate = rainRate
		local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
		if sunRays then
			TweenService:Create(sunRays, ti, { Intensity = if mode == "Clear" then 0.14 else 0.04 }):Play()
		end
		local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
		if bloom then
			-- Keep Bloom subtle so white cabin walls & deck NEVER flashbang during Storm/Kraken!
			bloom.Threshold = 1.85
			TweenService:Create(bloom, ti, { Intensity = if mode == "Clear" then 0.06 else 0.11 }):Play()
		end
	end

	local function setWeatherMode(mode: string)
		if currentWeather == mode then return end
		currentWeather = mode
		applyUnifiedAtmosphere(2.8)
	end

	Workspace:GetAttributeChangedSignal("VS04_PowerOutage"):Connect(function()
		powerOutageActive = Workspace:GetAttribute("VS04_PowerOutage") == true
		applyUnifiedAtmosphere(1.2)
	end)
	applyUnifiedAtmosphere(0.5)

	-- =====================================================================
	-- 2. COMPACT TOP ALERT PILL & CAMERA SHAKE
	-- =====================================================================
	local currentPillPriority = 0
	local pillExpiresAt = 0

	local function triggerShake(duration: number, amp: number)
		local scale = tonumber(localPlayer:GetAttribute("VS08_ShakeScale"))
		if scale == nil then scale = 1 end
		amp *= math.clamp(scale, 0, 1)
		if amp <= 0.01 then return end
		shakeEndAt = math.max(shakeEndAt, os.clock() + duration)
		shakeAmp = math.max(shakeAmp, amp)
	end

	local function hideTopPill(immediate: boolean?)
		pillToken += 1
		local tok = pillToken
		currentPillPriority = 0
		if pillTimerTween then
			pillTimerTween:Cancel()
			pillTimerTween = nil
		end
		if pillAnimTween then
			pillAnimTween:Cancel()
			pillAnimTween = nil
		end
		if not topPill.Visible then
			if pillScale then pillScale.Scale = 1 end
			return
		end
		if immediate or GuiService.ReducedMotionEnabled or not pillScale then
			topPill.Visible = false
			if pillScale then pillScale.Scale = 1 end
			return
		end
		local tw = TweenService:Create(pillScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Scale = 0.84,
		})
		pillAnimTween = tw
		tw.Completed:Connect(function()
			if pillToken == tok then
				topPill.Visible = false
				if pillScale then pillScale.Scale = 1 end
			end
		end)
		tw:Play()
	end

	local function showTopPill(text: string, duration: number, accentColor: Color3, priority: number?)
		text = Localization.TranslateText(text)
		local prio = priority or 1
		local now = os.clock()
		if prio < currentPillPriority and now < pillExpiresAt then
			return
		end
		local dur = if waveActive then math.max(duration, 1.0) else math.min(duration, if prio >= 3 then 4.5 else 2.8)
		currentPillPriority = prio
		pillExpiresAt = now + dur
		pillToken += 1
		local tok = pillToken
		pillText.Text = text
		pillAccent.BackgroundColor3 = accentColor
		pillTimerFill.BackgroundColor3 = accentColor
		pillTimerFill.Size = UDim2.fromScale(1, 1)

		if pillAnimTween then
			pillAnimTween:Cancel()
			pillAnimTween = nil
		end
		if pillTimerTween then
			pillTimerTween:Cancel()
			pillTimerTween = nil
		end

		local wasVisible = topPill.Visible
		topPill.Visible = true
		if pillScale and not GuiService.ReducedMotionEnabled then
			pillScale.Scale = if wasVisible then 1.06 else 0.80
			local enterTw = TweenService:Create(
				pillScale,
				TweenInfo.new(if wasVisible then 0.14 else 0.26, if wasVisible then Enum.EasingStyle.Quad else Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			)
			pillAnimTween = enterTw
			enterTw:Play()
		elseif pillScale then
			pillScale.Scale = 1
		end

		local timerTw = TweenService:Create(pillTimerFill, TweenInfo.new(dur, Enum.EasingStyle.Linear), {
			Size = UDim2.fromScale(0, 1),
		})
		pillTimerTween = timerTw
		timerTw:Play()

		task.delay(dur, function()
			if pillToken == tok and not waveActive then
				hideTopPill(false)
			end
		end)
	end

	-- =====================================================================
	-- 3. BRACE ANIMATION & INPUT
	-- =====================================================================
	local function getBraceTrack(): AnimationTrack?
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
		if not anim then return nil end
		if braceAnimator ~= anim then
			braceAnimator = anim
			braceTrack = nil
		end
		if braceTrack then return braceTrack end
		local obj = AssetRegistry.GetAnimation("Anim_Brace_Hold", "Character")
		if not (obj and obj:IsA("Animation")) then return nil end
		local ok, tr = pcall(function() return anim:LoadAnimation(obj) end)
		if ok and tr then
			tr.Priority = Enum.AnimationPriority.Action2
			tr.Looped = true
			braceTrack = tr
			return tr
		end
		return nil
	end

	local function startBracePulse()
		if bracePulseTween then
			bracePulseTween:Cancel()
			bracePulseTween = nil
		end
		if not braceBtn.Visible or isBracing or GuiService.ReducedMotionEnabled or not braceScale then
			if braceScale then braceScale.Scale = 1 end
			return
		end
		braceScale.Scale = 1
		local tw = TweenService:Create(
			braceScale,
			TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Scale = 1.05 }
		)
		bracePulseTween = tw
		tw:Play()
	end

	local function showBraceButton()
		braceToken += 1
		if braceAnimTween then braceAnimTween:Cancel(); braceAnimTween = nil end
		if bracePulseTween then bracePulseTween:Cancel(); bracePulseTween = nil end
		braceBtn.Visible = true
		if braceScale and not GuiService.ReducedMotionEnabled then
			braceScale.Scale = 0.76
			local tw = TweenService:Create(braceScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1,
			})
			braceAnimTween = tw
			tw.Completed:Connect(function()
				if isBraceActive() and not isBracing then
					startBracePulse()
				end
			end)
			tw:Play()
		elseif braceScale then
			braceScale.Scale = 1
		end
	end

	local function hideBraceButton(immediate: boolean?)
		braceToken += 1
		local tok = braceToken
		if braceAnimTween then braceAnimTween:Cancel(); braceAnimTween = nil end
		if bracePulseTween then bracePulseTween:Cancel(); bracePulseTween = nil end
		if not braceBtn.Visible then
			if braceScale then braceScale.Scale = 1 end
			return
		end
		if immediate or GuiService.ReducedMotionEnabled or not braceScale then
			braceBtn.Visible = false
			if braceScale then braceScale.Scale = 1 end
			return
		end
		local tw = TweenService:Create(braceScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Scale = 0.80,
		})
		braceAnimTween = tw
		tw.Completed:Connect(function()
			if braceToken == tok then
				braceBtn.Visible = false
				if braceScale then braceScale.Scale = 1 end
			end
		end)
		tw:Play()
	end

	local lastBraceStartAt = 0
	local function applyBracingVisual(val: boolean)
		if val then
			local tr = getBraceTrack()
			if tr and not tr.IsPlaying then tr:Play(0.1) end
			if bracePulseTween then bracePulseTween:Cancel(); bracePulseTween = nil end
			if braceScale and not GuiService.ReducedMotionEnabled then
				braceScale.Scale = 0.94
				TweenService:Create(braceScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1.02,
				}):Play()
			end
		else
			if braceTrack and braceTrack.IsPlaying then braceTrack:Stop(0.12) end
			if isBraceActive() then
				startBracePulse()
			end
		end
		braceLabel.Text = if val then Localization.T("DIS_BRACE_SAFE") else Localization.T("DIS_BRACE")
		braceBtn.BackgroundColor3 = if val then Color3.fromRGB(64, 214, 108) else Color3.fromRGB(250, 188, 32)
	end

	local function setBracing(val: boolean)
		if isBracing == val then return end
		if val then
			local now = os.clock()
			if (now - lastBraceStartAt) < 1.2 then
				return
			end
			lastBraceStartAt = now
		end
		isBracing = val
		braceRemote:FireServer(val)
		applyBracingVisual(val)
	end

	localPlayer:GetAttributeChangedSignal("VS06_Bracing"):Connect(function()
		local srvVal = localPlayer:GetAttribute("VS06_Bracing") == true
		if not srvVal and isBracing then
			isBracing = false
			applyBracingVisual(false)
		end
	end)

	braceRemote.OnClientEvent:Connect(function(accepted: any)
		if accepted == false and isBracing then
			isBracing = false
			applyBracingVisual(false)
		end
	end)

	braceBtn.MouseButton1Down:Connect(function()
		if isBraceActive() then setBracing(true) end
	end)
	braceBtn.MouseButton1Up:Connect(function() setBracing(false) end)
	braceBtn.MouseLeave:Connect(function()
		if not CameraInputController.IsTouchInput() then
			setBracing(false)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or UserInputService:GetFocusedTextBox() ~= nil or UIManager.IsAnyModalOpen() then
			return
		end
		if isBraceActive() and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonY or input.KeyCode == Enum.KeyCode.DPadDown) then
			setBracing(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isBracing and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonY or input.KeyCode == Enum.KeyCode.DPadDown) then
			setBracing(false)
		end
	end)

	-- =====================================================================
	-- 4. DIEGETIC VFX: TELEGRAPH RINGS, FORKED 3D LIGHTNING, SCORCH, WAVE
	-- =====================================================================
	local function getVesselRoot(): BasePart?
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		return if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	end

	local function findKrakenModel(): Model?
		local mFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
		if not mFolder then
			return nil
		end
		for _, c in ipairs(mFolder:GetChildren()) do
			if c:IsA("Model") and string.find(c.Name, "Kraken", 1, true) then
				return c
			end
		end
		return nil
	end

	local function spawnTelegraphRing(pos: Vector3, radius: number, color: Color3, duration: number, localPos: Vector3?): (BasePart, BasePart)
		local root = if localPos then getVesselRoot() else nil
		local outer = Instance.new("Part")
		outer.Name = "VS06_TelegraphRing"
		outer.Shape = Enum.PartType.Cylinder
		outer.Size = Vector3.new(0.28, radius * 2, radius * 2)
		outer.CFrame = if root and localPos
			then root.CFrame * CFrame.new(localPos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
			else CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
		outer.Color = color
		outer.Material = Enum.Material.Neon
		outer.Transparency = 0.68
		outer.CanCollide = false
		outer.CanQuery = false
		outer.CanTouch = false
		if root and localPos then
			outer.Anchored = false
			outer.Massless = true
			local wOuter = Instance.new("WeldConstraint")
			wOuter.Part0 = root
			wOuter.Part1 = outer
			wOuter.Parent = outer
		else
			outer.Anchored = true
		end
		outer.Parent = Workspace

		local inner = Instance.new("Part")
		inner.Name = "VS06_TelegraphCore"
		inner.Shape = Enum.PartType.Cylinder
		inner.Size = Vector3.new(0.32, 2, 2)
		inner.CFrame = if root and localPos
			then root.CFrame * CFrame.new(localPos + Vector3.new(0, 0.28, 0)) * CFrame.Angles(0, 0, math.rad(90))
			else CFrame.new(pos + Vector3.new(0, 0.28, 0)) * CFrame.Angles(0, 0, math.rad(90))
		inner.Color = color
		inner.Material = Enum.Material.Neon
		inner.Transparency = 0.25
		inner.CanCollide = false
		inner.CanQuery = false
		inner.CanTouch = false
		if root and localPos then
			inner.Anchored = false
			inner.Massless = true
			local wInner = Instance.new("WeldConstraint")
			wInner.Part0 = root
			wInner.Part1 = inner
			wInner.Parent = inner
		else
			inner.Anchored = true
		end
		inner.Parent = Workspace

		TweenService:Create(inner, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(0.32, radius * 2, radius * 2),
			Transparency = 0.1,
		}):Play()
		TweenService:Create(outer, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 0.22,
		}):Play()
		task.delay(duration, function()
			if outer.Parent then outer:Destroy() end
			if inner.Parent then inner:Destroy() end
		end)
		return outer, inner
	end

	local function spawnForkedLightning(pos: Vector3, localPos: Vector3?)
		-- Multi-segment jagged 3D lightning bolt + 3 side forks + sky flash + scorch mark!
		local root = if localPos then getVesselRoot() else nil
		local strikePos = if root and localPos then root.CFrame:PointToWorldSpace(localPos) else pos
		local segments = 9
		local topPos = strikePos + Vector3.new(math.random(-14, 14), 115, math.random(-14, 14))
		local pts: { Vector3 } = { topPos }
		for i = 1, segments - 1 do
			local t = i / segments
			local base = topPos:Lerp(strikePos, t)
			local jitter = (1 - t) * 7.5
			table.insert(pts, base + Vector3.new(math.random(-100, 100) / 100 * jitter, 0, math.random(-100, 100) / 100 * jitter))
		end
		table.insert(pts, strikePos)

		local parts: { BasePart } = {}
		local function makeSeg(a: Vector3, b: Vector3, thickness: number)
			local diff = b - a
			local p = Instance.new("Part")
			p.Name = "VS06_LightningSeg"
			p.Size = Vector3.new(thickness, thickness, diff.Magnitude + 0.4)
			p.CFrame = CFrame.lookAt((a + b) * 0.5, b)
			p.Color = Color3.fromRGB(205, 245, 255)
			p.Material = Enum.Material.Neon
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.Parent = Workspace
			table.insert(parts, p)
		end

		for i = 1, #pts - 1 do
			makeSeg(pts[i], pts[i + 1], 1.35)
			if i == 3 or i == 5 or i == 7 then
				-- Jagged side branch fork
				local f1 = pts[i] + Vector3.new(math.random(-16, 16), -14, math.random(-16, 16))
				local f2 = f1 + Vector3.new(math.random(-12, 12), -12, math.random(-12, 12))
				makeSeg(pts[i], f1, 0.7)
				makeSeg(f1, f2, 0.4)
			end
		end

		-- Sky flash PointLight + brief camera exposure flash
		local flashLight = Instance.new("PointLight")
		flashLight.Color = Color3.fromRGB(190, 235, 255)
		flashLight.Range = 95
		flashLight.Brightness = 8
		flashLight.Parent = parts[#parts]

		if colorCorr and localPlayer:GetAttribute("VS08_ReduceFlashing") ~= true then
			colorCorr.Brightness = 0.55
			TweenService:Create(colorCorr, TweenInfo.new(0.28, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		end
		triggerShake(0.45, 1.1)

		for _, seg in ipairs(parts) do
			TweenService:Create(seg, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
		end
		task.delay(0.35, function()
			for _, seg in ipairs(parts) do
				if seg.Parent then seg:Destroy() end
			end
		end)

		-- Charred scorch mark + crackling sparks on wooden deck
		local scorch = Instance.new("Part")
		scorch.Name = "VS06_LightningScorch"
		scorch.Shape = Enum.PartType.Cylinder
		scorch.Size = Vector3.new(0.18, 9.5, 9.5)
		scorch.CFrame = if root and localPos
			then root.CFrame * CFrame.new(localPos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
			else CFrame.new(pos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
		scorch.Color = Color3.fromRGB(18, 18, 22)
		scorch.Material = Enum.Material.Slate
		scorch.Transparency = 0.15
		scorch.CanCollide = false
		scorch.CanQuery = false
		scorch.CanTouch = false
		if root and localPos then
			scorch.Anchored = false
			scorch.Massless = true
			local wScorch = Instance.new("WeldConstraint")
			wScorch.Part0 = root
			wScorch.Part1 = scorch
			wScorch.Parent = scorch
		else
			scorch.Anchored = true
		end
		scorch.Parent = Workspace

		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/fire_main.dds"
		sparks.LightEmission = 0.85
		sparks.Drag = 1.5
		sparks.Color = ColorSequence.new(Color3.fromRGB(160, 235, 255))
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(0.25, 0.55)
		sparks.Speed = NumberRange.new(10, 24)
		sparks.SpreadAngle = Vector2.new(65, 65)
		sparks.Rate = 22
		sparks.Parent = scorch

		task.delay(2.5, function()
			if sparks.Parent then sparks.Rate = 0 end
		end)
		task.delay(5.5, function()
			if scorch.Parent then
				TweenService:Create(scorch, TweenInfo.new(1.0), { Transparency = 1 }):Play()
				task.delay(1.05, function() if scorch.Parent then scorch:Destroy() end end)
			end
		end)
		return scorch
	end

	local function setRailGlow(enabled: boolean)
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		if not (vessel and vessel:IsA("Model")) then return end
		local glowFolder = vessel:FindFirstChild("BraceRailGlows")
		if not glowFolder then return end
		for _, child in ipairs(glowFolder:GetChildren()) do
			if child:IsA("BasePart") then
				child.Transparency = if enabled then 0.25 else 1
			end
		end
	end

	local function startSculptedWaveApproach(side: number, duration: number)
		if waveModel and waveModel.Parent then
			waveModel:Destroy()
		end
		local tpl = AssetRegistry.GetAsset("AbyssalRogueWave", "Monsters")
		if not (tpl and tpl:IsA("Model")) then return end
		local clone = tpl:Clone()
		clone.Name = "VS06_ActiveRogueWave"
		for _, desc in ipairs(clone:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
			end
		end
		clone.Parent = Workspace
		-- Add churning ocean spray emitter to crest
		local rp = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
		if rp then
			local spray = Instance.new("ParticleEmitter")
			spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
			spray.Drag = 1.5
			spray.Color = ColorSequence.new(Color3.fromRGB(210, 232, 245))
			spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4.5), NumberSequenceKeypoint.new(1, 9.0) })
			spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
			spray.Lifetime = NumberRange.new(0.6, 1.2)
			spray.Speed = NumberRange.new(14, 28)
			spray.SpreadAngle = Vector2.new(40, 40)
			spray.Rate = 32
			spray.Parent = rp
		end
		waveModel = clone
		waveSide = side
		waveStartAt = os.clock()
		waveDuration = duration
		setRailGlow(true)
	end

	-- =====================================================================
	-- 5. REMOTE EVENT HANDLER
	-- =====================================================================
	local inkFadeToken = 0
	local bossStateToken = 0
	alertRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		local act = payload.Action

		if act == "Weather" then
			setWeatherMode(tostring(payload.Mode or "Clear"))

		elseif act == "BossState" then
			bossStateToken += 1
			local bTok = bossStateToken
			bossFrame.Visible = false -- Moved to diegetic BillboardGui directly above Kraken's head!
			local function updateKrakenHeadHP()
				local monFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
				local krakenAdornee: BasePart? = nil
				if monFolder then
					local highestY = -math.huge
					for _, child in ipairs(monFolder:GetChildren()) do
						if child.Name:lower():find("kraken") then
							if child:IsA("Model") then
								local head: Instance? = nil
								local proxies = child:FindFirstChild("HitboxProxies")
								if proxies then
									head = proxies:FindFirstChild("Hitbox_Head")
									if not head then
										local bestProxyY = -math.huge
										for _, ch in ipairs(proxies:GetChildren()) do
											if ch:IsA("BasePart") and ch.Position.Y > bestProxyY then
												bestProxyY = ch.Position.Y
												head = ch
											end
										end
									end
								end
								if not head then
									head = child:FindFirstChild("Head") or child:FindFirstChild("KrakenHead") or child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart", true)
								end
								if head and head:IsA("BasePart") and head.Position.Y > highestY then
									highestY = head.Position.Y
									krakenAdornee = head
								end
							elseif child:IsA("BasePart") and child.Position.Y > highestY then
								highestY = child.Position.Y
								krakenAdornee = child
							end
						end
					end
				end
				if not krakenAdornee then return false end
				local bb = krakenAdornee:FindFirstChild("VS06_KrakenHeadHP") :: BillboardGui?
				if payload.Active ~= true then
					if bb then bb:Destroy() end
					return true
				end
				if not bb then
					local worldTpl = playerGui:FindFirstChild("STS_WorldTemplates")
					local tpl = if worldTpl then worldTpl:FindFirstChild("KrakenHeadHP") else nil
					if not (tpl and tpl:IsA("BillboardGui")) then return false end
					local cloned = tpl:Clone()
					cloned.Name = "VS06_KrakenHeadHP"
					cloned.StudsOffsetWorldSpace = Vector3.new(0, 12, 0)
					cloned.Enabled = true
					cloned.Parent = krakenAdornee
					bb = cloned
				end
				local hp = tonumber(payload.HP) or 1
				local maxHp = math.max(1, tonumber(payload.MaxHP) or 1)
				local phase = tonumber(payload.Phase) or 1
				local lbl = bb:FindFirstChild("Title") :: TextLabel?
				if lbl then
					lbl.Text = Localization.T("BB_KRAKEN_HP", phase, hp, maxHp)
					lbl.TextColor3 = if phase >= 2 then Color3.fromRGB(255, 76, 76) else Color3.fromRGB(255, 166, 92)
				end
				local tr = bb:FindFirstChild("Track")
				local fl = tr and tr:FindFirstChild("Fill")
				if fl and fl:IsA("Frame") then
					TweenService:Create(fl, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
						Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1),
					}):Play()
				end
				return true
			end
			if not updateKrakenHeadHP() and payload.Active == true then
				for attempt = 1, 3 do
					task.delay(0.35 * attempt, function()
						if bossStateToken ~= bTok or payload.Active ~= true then return end
						updateKrakenHeadHP()
					end)
				end
			end

		elseif act == "Banner" then
			local kind = tostring(payload.Kind or "")
			local dur = tonumber(payload.Duration) or 3.2
			if kind == "Kraken" then
				local kHead = findKrakenModel()
				local kPart = if kHead then (kHead.PrimaryPart or kHead:FindFirstChildWhichIsA("BasePart")) else nil
				Sfx.play("kraken_roar", kPart, 0.06)
				triggerShake(0.6, 0.9)
				showTopPill(tostring(payload.Text), dur, Color3.fromRGB(220, 48, 48))
			elseif kind == "Clear" then
				Sfx.play("ui_perfect", nil, 0.08)
				showTopPill(tostring(payload.Text), dur, Color3.fromRGB(52, 206, 108))
			else
				showTopPill(tostring(payload.Text), dur, Color3.fromRGB(245, 148, 42))
			end

		elseif act == "KrakenSlamTelegraph" and typeof(payload.Pos) == "Vector3" then
			local kHead = findKrakenModel()
			local kPart = if kHead then (kHead.PrimaryPart or kHead:FindFirstChildWhichIsA("BasePart")) else nil
			Sfx.play("kraken_roar", kPart, 0.08)
			local lp = if typeof(payload.LocalPos) == "Vector3" then payload.LocalPos else nil
			local dur = tonumber(payload.Duration) or 2.2
			local outer, inner = spawnTelegraphRing(payload.Pos, tonumber(payload.Radius) or 15, Color3.fromRGB(235, 36, 36), dur, lp)
			table.insert(activeSlamRings, outer)
			table.insert(activeSlamRings, inner)
			krakenSlamBraceUntil = math.max(krakenSlamBraceUntil, os.clock() + dur + 0.35)
			braceLabel.Text = Localization.T(if isBracing then "DIS_BRACE_SAFE" else "DIS_BRACE")
			braceBtn.BackgroundColor3 = if isBracing then Color3.fromRGB(64, 214, 108) else Color3.fromRGB(250, 188, 32)
			showBraceButton()

		elseif act == "KrakenSlamCancel" then
			for _, part in ipairs(activeSlamRings) do
				if part.Parent then
					part:Destroy()
				end
			end
			table.clear(activeSlamRings)
			krakenSlamBraceUntil = 0
			if not waveActive then
				hideBraceButton(true)
				setBracing(false)
			end

		elseif act == "KrakenSlamImpact" and typeof(payload.Pos) == "Vector3" then
			local root = getVesselRoot()
			local impact = if root and typeof(payload.LocalPos) == "Vector3"
				then root.CFrame * CFrame.new(payload.LocalPos)
				else CFrame.new(payload.Pos)
			if Emit and krakenSlamEffect and localPlayer:GetAttribute("VS08_LowSettings") ~= true then
				Emit.play(krakenSlamEffect, impact)
			end
			local soundOrigin = Instance.new("Part")
			soundOrigin.Name = "VS06_KrakenSlamAudio"
			soundOrigin.Size = Vector3.one
			soundOrigin.Transparency = 1
			soundOrigin.CanCollide = false
			soundOrigin.CanTouch = false
			soundOrigin.CanQuery = false
			soundOrigin.CFrame = impact
			if root and typeof(payload.LocalPos) == "Vector3" then
				soundOrigin.Anchored = false
				soundOrigin.Massless = true
				local wAudio = Instance.new("WeldConstraint")
				wAudio.Part0 = root
				wAudio.Part1 = soundOrigin
				wAudio.Parent = soundOrigin
			else
				soundOrigin.Anchored = true
			end
			soundOrigin.Parent = Workspace
			local slamSound = Sfx.play("kraken_slam", soundOrigin, 0.08)
			if slamSound then
				slamSound.RollOffMinDistance = 18
				slamSound.RollOffMaxDistance = 120
				slamSound.Ended:Once(function()
					soundOrigin:Destroy()
				end)
			end
			Debris:AddItem(soundOrigin, 10)
			triggerShake(0.55, 1.45)

		elseif act == "InkCloud" then
			local dur = tonumber(payload.Duration) or 5.0
			inkFadeToken += 1
			local tok = inkFadeToken
			inkOverlay.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
			TweenService:Create(inkOverlay, TweenInfo.new(0.6), { BackgroundTransparency = 0.65 }):Play()
			task.delay(dur, function()
				if inkFadeToken ~= tok then return end
				TweenService:Create(inkOverlay, TweenInfo.new(1.0), { BackgroundTransparency = 1 }):Play()
			end)

		elseif act == "SupplyBarrelBurst" and typeof(payload.Pos) == "Vector3" then
			local p = Instance.new("Part")
			p.Size = Vector3.new(6, 3, 6); p.CFrame = CFrame.new(payload.Pos)
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.Transparency = 1
			p.Parent = Workspace
			Sfx.play("coin_pickup", p, 0.06)
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
			pe.Drag = 1.6
			pe.Color = ColorSequence.new(Color3.fromRGB(118, 255, 168), Color3.fromRGB(255, 224, 96))
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(0.5, 1.1)
			pe.Speed = NumberRange.new(18, 36)
			pe.SpreadAngle = Vector2.new(45, 45)
			pe.Parent = p
			pe:Emit(26)
			task.delay(1.8, function() if p.Parent then p:Destroy() end end)

		elseif act == "BoilerVent" then
			local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
			local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
			if root then
				local vp = Instance.new("Part")
				vp.Size = Vector3.new(4, 2, 4); vp.CFrame = root.CFrame * CFrame.new(0, 32, 4)
				vp.Anchored = false; vp.Massless = true; vp.CanCollide = false; vp.CanTouch = false; vp.CanQuery = false; vp.Transparency = 1
				local wVent = Instance.new("WeldConstraint")
				wVent.Part0 = root
				wVent.Part1 = vp
				wVent.Parent = vp
				vp.Parent = Workspace
				Sfx.play("boiler_steam_vent", vp, 0.08)
				local pe = Instance.new("ParticleEmitter")
				pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
				pe.Drag = 2.0
				pe.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
				pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 10) })
				pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
				pe.Lifetime = NumberRange.new(0.8, 1.5); pe.Speed = NumberRange.new(22, 38)
				pe.SpreadAngle = Vector2.new(25, 25); pe.Parent = vp; pe:Emit(30)
				task.delay(2.0, function() if vp.Parent then vp:Destroy() end end)
			else
				Sfx.play("boiler_steam_vent", nil, 0.08)
			end

		elseif act == "DockingClimax" then
			local isSmooth = payload.Grade == "SMOOTH"
			local bonus = tonumber(payload.Bonus) or 50
			if isSmooth then
				Sfx.play("coin_pickup", nil, 0.06)
				showTopPill(string.format("SMOOTH BERTH! +%d GOLD!", bonus), 4.5, Color3.fromRGB(58, 214, 118))
			else
				Sfx.play("reef_crunch", nil, 0.06)
				triggerShake(0.65, 1.45)
				showTopPill(string.format("CRASH DOCKED! +%d GOLD (STILL WIN!)", bonus), 4.5, Color3.fromRGB(255, 174, 48))
			end
			-- Fire celebratory Victory Flares from Welcome Arch towers!
			local gp = Workspace:FindFirstChild("Gameplay")
			if gp then
				for _, fName in ipairs({ "VictoryFlare_Port", "VictoryFlare_Stbd" }) do
					local fl = gp:FindFirstChild(fName)
					if fl and fl:IsA("BasePart") then
						local pe = Instance.new("ParticleEmitter")
						pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
						pe.Drag = 1.5
						pe.Color = ColorSequence.new(Color3.fromRGB(255, 224, 92), Color3.fromRGB(82, 214, 255))
						pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 11) })
						pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
						pe.Lifetime = NumberRange.new(1.2, 2.2)
						pe.Speed = NumberRange.new(48, 86)
						pe.SpreadAngle = Vector2.new(32, 32)
						pe.Acceleration = Vector3.new(0, -24, 0)
						pe.Parent = fl
						pe:Emit(40)
						task.delay(2.5, function() if pe.Parent then pe:Destroy() end end)
					end
				end
			end

		elseif act == "SeaMineBlast" and typeof(payload.Pos) == "Vector3" then
			triggerShake(0.45, if payload.Safe == true then 0.65 else 1.4)
			local geyser = Instance.new("Part")
			geyser.Size = Vector3.new(10, 4, 10)
			geyser.CFrame = CFrame.new(payload.Pos)
			geyser.Anchored = true; geyser.CanCollide = false; geyser.CanQuery = false; geyser.Transparency = 1
			geyser.Parent = Workspace
			Sfx.play("seamine_explode", geyser, 0.08)
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
			pe.Drag = 1.8
			pe.Color = ColorSequence.new(Color3.fromRGB(225, 245, 255), Color3.fromRGB(255, 165, 62))
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 16) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(0.6, 1.3)
			pe.Speed = NumberRange.new(35, 68)
			pe.SpreadAngle = Vector2.new(28, 28)
			pe.Acceleration = Vector3.new(0, -48, 0)
			pe.Parent = geyser
			pe:Emit(36)
			task.delay(2.2, function()
				if geyser.Parent then geyser:Destroy() end
			end)

		elseif act == "ManOverboard" then
			local dur = tonumber(payload.Duration) or 3.0
			Sfx.play("wave_crash", nil, 0.05)
			triggerShake(0.45, 0.9)
			showTopPill(Localization.T("DIS_OVERBOARD"), dur, Color3.fromRGB(36, 168, 232))
			inkFadeToken += 1
			local tok = inkFadeToken
			inkOverlay.BackgroundColor3 = Color3.fromRGB(18, 126, 196)
			TweenService:Create(inkOverlay, TweenInfo.new(0.25), { BackgroundTransparency = 0.46 }):Play()
			task.delay(dur, function()
				if inkFadeToken ~= tok then return end
				TweenService:Create(inkOverlay, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
			end)

		elseif act == "LightningTelegraph" and typeof(payload.Pos) == "Vector3" then
			local idx = tonumber(payload.StrikeIndex) or 1
			if idx == 1 then
				showTopPill(Localization.T("DIS_LIGHTNING"), 5.5, Color3.fromRGB(72, 204, 255))
			end
			local lp = if typeof(payload.LocalPos) == "Vector3" then payload.LocalPos else nil
			spawnTelegraphRing(payload.Pos, 12, Color3.fromRGB(110, 232, 255), tonumber(payload.Duration) or 2.0, lp)

		elseif act == "LightningStrike" and typeof(payload.Pos) == "Vector3" then
			local lp = if typeof(payload.LocalPos) == "Vector3" then payload.LocalPos else nil
			local scorch = spawnForkedLightning(payload.Pos, lp)
			Sfx.play("thunder_crack", scorch, 0.08)

		elseif act == "RogueWaveStart" then
			local cd = tonumber(payload.Countdown) or 4.5
			local side = tonumber(payload.Side) or 1
			waveActive = true
			waveStartAt = os.clock()
			waveDuration = cd
			showBraceButton()
			braceLabel.Text = Localization.T(if isBracing then "DIS_BRACE_SAFE" else "DIS_BRACE")
			braceBtn.BackgroundColor3 = if isBracing then Color3.fromRGB(64, 214, 108) else Color3.fromRGB(250, 188, 32)
			showTopPill(Localization.T("DIS_WAVE_PILL", cd), cd, Color3.fromRGB(250, 188, 32), 3)
			startSculptedWaveApproach(side, cd)
			if sirenSound then pcall(function() sirenSound:Stop(); sirenSound:Destroy() end) end
			sirenSound = Sfx.play("brace_siren", Workspace, 0.02)

		elseif act == "RogueWaveImpact" then
			waveActive = false
			if not isBraceActive() then
				hideBraceButton(false)
				setBracing(false)
			end
			setRailGlow(false)
			if sirenSound then
				pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
				sirenSound = nil
			end
			Sfx.play("wave_crash", nil, 0.04)
			triggerShake(0.85, 1.85)
			-- Brief cold abyssal water wash over screen
			inkFadeToken += 1
			local tok = inkFadeToken
			inkOverlay.BackgroundColor3 = Color3.fromRGB(14, 48, 68)
			TweenService:Create(inkOverlay, TweenInfo.new(0.15), { BackgroundTransparency = 0.48 }):Play()
			task.delay(0.45, function()
				if inkFadeToken ~= tok then return end
				TweenService:Create(inkOverlay, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
				task.delay(0.95, function()
					if inkFadeToken ~= tok then return end
					inkOverlay.BackgroundColor3 = Color3.fromRGB(6, 10, 16)
				end)
			end)
			showTopPill(Localization.T("DIS_WAVE_HIT"), 1.8, Color3.fromRGB(58, 162, 235), 3)
			-- Let wave wash past briefly then destroy cleanly so it never stays stuck on deck
			local wm = waveModel
			waveModel = nil
			if wm and wm.Parent then
				task.delay(0.85, function()
					if wm.Parent then wm:Destroy() end
				end)
			end

		elseif act == "RogueWaveCancel" then
			waveActive = false
			if not isBraceActive() then
				hideBraceButton(true)
				setBracing(false)
			end
			hideTopPill(true)
			setRailGlow(false)
			if waveModel and waveModel.Parent then
				waveModel:Destroy()
				waveModel = nil
			end
			if sirenSound then
				pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
				sirenSound = nil
			end
		end
	end)

	-- =====================================================================
	-- 6. RENDER LOOP: RAIN TRACKING, ROGUE WAVE APPROACH, BRACE RAIL UPDATE & SHAKE
	-- =====================================================================
	local cachedLhPivot: BasePart? = nil
	local cachedLhCones: { BasePart } = {}
	local cachedJumpBtn: GuiObject? = nil
	local cachedBowPart: BasePart? = nil
	local cachedVesselRef: Model? = nil
	local cachedOceanTex1: Texture? = nil
	local cachedOceanTex2: Texture? = nil
	local cachedFloodFolder: Instance? = nil
	local cachedFloodFirstStrip: BasePart? = nil
	local cachedFloodTexes: { Texture } = {}
	local cachedFloodsFolder: Instance? = nil
	local cachedHarborRadar: BasePart? = nil
	local cachedHarborRadarBar: BasePart? = nil
	local cachedDepStatus: TextLabel? = nil
	local lastDepBoardAt = 0
	local lastBiomeCheckAt = 0

	local function ensureBowWakePart(root: BasePart): BasePart
		if cachedBowPart and cachedBowPart.Parent == root then
			return cachedBowPart
		end
		local existingBow = root:FindFirstChild("VS08_BowWakePart")
		if existingBow and existingBow:IsA("BasePart") then
			cachedBowPart = existingBow
			return existingBow
		end
		local createdBow = Instance.new("Part")
		createdBow.Name = "VS08_BowWakePart"
		createdBow.Size = Vector3.new(6, 1, 6)
		createdBow.Transparency = 1
		createdBow.Anchored = true
		createdBow.CanCollide = false
		createdBow.CanQuery = false
		createdBow.CanTouch = false
		createdBow.Parent = root
		cachedBowPart = createdBow

		local wakeEm = Instance.new("ParticleEmitter")
		wakeEm.Name = "WakeEmitter"
		wakeEm.Texture = "rbxasset://textures/particles/smoke_main.dds"
		wakeEm.Drag = 1.5
		wakeEm.Color = ColorSequence.new(Color3.fromRGB(242, 250, 255), Color3.fromRGB(142, 212, 245))
		wakeEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 7.5) })
		wakeEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		wakeEm.Lifetime = NumberRange.new(0.8, 1.5)
		wakeEm.Speed = NumberRange.new(10, 22)
		wakeEm.SpreadAngle = Vector2.new(45, 35)
		wakeEm.Acceleration = Vector3.new(0, -18, 0)
		wakeEm.Rate = 0
		wakeEm.Parent = createdBow
		return createdBow
	end

	local function applyLowSettingsParticleCap()
		local isLow = localPlayer:GetAttribute("VS08_LowSettings") == true
		local mult = if isLow then 0.4 else 1.0
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		if vessel then
			for _, pe in ipairs(vessel:GetDescendants()) do
				if pe:IsA("ParticleEmitter") and pe.Rate > 0 then
					local base = pe:GetAttribute("VS10_BaseRate")
					if type(base) ~= "number" then
						base = pe.Rate
						pe:SetAttribute("VS10_BaseRate", base)
					end
					pe.Rate = math.max(1, math.floor((base :: number) * mult + 0.5))
				end
			end
		end
		applyUnifiedAtmosphere(0.5)
	end
	localPlayer:GetAttributeChangedSignal("VS08_LowSettings"):Connect(applyLowSettingsParticleCap)
	if localPlayer:GetAttribute("VS08_LowSettings") == true then
		applyLowSettingsParticleCap()
	end

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local cam = Workspace.CurrentCamera

		if topPill.Visible then
			if not (objPillRef and objPillRef.Parent) then
				routeHudRef = playerGui:FindFirstChild("VS02_RouteHUD") :: ScreenGui?
				objPillRef = if routeHudRef then routeHudRef:FindFirstChild("ObjectivePill") :: GuiObject? else nil
			end
			-- Single Top-Center Banner policy: hide ObjectivePill while TopAlertPill is up so they NEVER stack!
			if objPillRef and objPillRef.Visible then
				objPillRef.Visible = false
			end
		end

		-- Keep 3D rain centered above player/camera
		if rainPart and rainPart.Parent and cam then
			rainPart.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 38, 0))
		end

		-- Drive sculpted Blender Rogue Wave approaching beam of ship
		if not cachedVesselRef or not cachedVesselRef.Parent then
			local v = Workspace:FindFirstChild("SaveTheShip_Vessel")
			cachedVesselRef = if v and v:IsA("Model") then v else nil
		end
		local vessel = cachedVesselRef
		local root = if vessel then vessel.PrimaryPart else nil
		if waveActive and root then
			local elapsed = now - waveStartAt
			local left = math.max(0, waveDuration - elapsed)
			pillText.Text = Localization.T("DIS_WAVE_PILL", left)
			if waveModel and waveModel.Parent then
				local t = math.clamp(elapsed / math.max(0.1, waveDuration), 0, 1)
				-- Approach from -waveSide * 175 -> -waveSide * 12 (crashing into beam!)
				local xOff = -waveSide * (175 * (1 - t) + 12 * t)
				-- Wave curls toward +Z in Roblox (Blender -Y). Rotate so curl faces the ship!
				local yaw = if waveSide > 0 then math.rad(90) else math.rad(-90)
				waveModel:PivotTo(root.CFrame * CFrame.new(xOff, -8.5, 0) * CFrame.Angles(0, yaw, 0))
			end
			if elapsed >= waveDuration + 1.0 then
				waveActive = false
				if not isBraceActive() then
					hideBraceButton(false)
					setBracing(false)
				end
				hideTopPill(false)
				setRailGlow(false)
				if waveModel and waveModel.Parent then
					waveModel:Destroy()
					waveModel = nil
				end
				if sirenSound then
					pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
					sirenSound = nil
				end
			end
		end
		if krakenSlamBraceUntil > 0 and now >= krakenSlamBraceUntil then
			krakenSlamBraceUntil = 0
			for _, part in ipairs(activeSlamRings) do
				if part.Parent then
					part:Destroy()
				end
			end
			table.clear(activeSlamRings)
			if not waveActive then
				hideBraceButton(false)
				setBracing(false)
			end
		end

		-- Animate Stylized Cartoon Ocean & Interior Ship Flood Water scrolling wave/foam textures!
		if not cachedOceanTex1 or not cachedOceanTex1.Parent then
			local ocFolder = Workspace:FindFirstChild("OceanReference")
			local ocPlane = ocFolder and ocFolder:FindFirstChild("OceanPlane")
			if ocPlane then
				local t1 = ocPlane:FindFirstChild("OceanWaveTex1")
				local t2 = ocPlane:FindFirstChild("OceanWaveTex2")
				cachedOceanTex1 = if t1 and t1:IsA("Texture") then t1 else nil
				cachedOceanTex2 = if t2 and t2:IsA("Texture") then t2 else nil
			end
		end
		if cachedOceanTex1 then
			cachedOceanTex1.OffsetStudsU = (now * 4.5) % 64
			cachedOceanTex1.OffsetStudsV = (now * 3.2) % 64
		end
		if cachedOceanTex2 then
			cachedOceanTex2.OffsetStudsU = (32 - now * 2.6) % 110
			cachedOceanTex2.OffsetStudsV = (now * 2.1) % 110
		end
		if vessel then
			if not cachedFloodFolder or not cachedFloodFolder.Parent then
				cachedFloodFolder = vessel:FindFirstChild("FloodWaterVolumes")
				cachedFloodFirstStrip = nil
				table.clear(cachedFloodTexes)
				if cachedFloodFolder then
					local fs = cachedFloodFolder:FindFirstChild("WaterStrip_1")
					cachedFloodFirstStrip = if fs and fs:IsA("BasePart") then fs else nil
					for _, strip in ipairs(cachedFloodFolder:GetChildren()) do
						local ft = strip:FindFirstChild("FloodWaveTex1")
						if ft and ft:IsA("Texture") then
							table.insert(cachedFloodTexes, ft)
						end
					end
				end
			end
			if cachedFloodFirstStrip and cachedFloodFirstStrip.Parent and cachedFloodFirstStrip.Transparency < 0.98 then
				local uOff = (now * 2.4) % 22
				local vOff = (now * 1.8) % 22
				for _, ft in ipairs(cachedFloodTexes) do
					if ft.Parent then
						ft.OffsetStudsU = uOff
						ft.OffsetStudsV = vOff
					end
				end
			end
		end

		local z = if root then root.Position.Z else 0

		-- Live Act 1 Harbor Control Radar rotation & 4 Hz Overhead Departure Board status sync!
		if z > -600 then
			if not cachedHarborRadar or not cachedHarborRadar.Parent then
				local gp = Workspace:FindFirstChild("Gameplay")
				local radar = gp and gp:FindFirstChild("HarborRadarPivot")
				cachedHarborRadar = if radar and radar:IsA("BasePart") then radar else nil
				local bar = if cachedHarborRadar then cachedHarborRadar:FindFirstChild("RadarBar") else nil
				cachedHarborRadarBar = if bar and bar:IsA("BasePart") then bar else nil
			end
			if cachedHarborRadar and cachedHarborRadarBar and cachedHarborRadarBar.Parent then
				cachedHarborRadarBar.CFrame = CFrame.new(cachedHarborRadar.Position + Vector3.new(0, 3.0, 0)) * CFrame.Angles(0, now * 1.15, 0)
			end
			if now - lastDepBoardAt >= 0.25 then
				lastDepBoardAt = now
				if not cachedDepStatus or not cachedDepStatus.Parent then
					local gp = Workspace:FindFirstChild("Gameplay")
					local dockFolder = gp and gp:FindFirstChild("DockParts")
					local depBoard = dockFolder and dockFolder:FindFirstChild("DepartureBoardGantry")
					local dGui = depBoard and depBoard:FindFirstChild("DepartureGui")
					local st = dGui and dGui:FindFirstChild("Status")
					cachedDepStatus = if st and st:IsA("TextLabel") then st else nil
				end
				if cachedDepStatus then
					local phaseAttr = tostring(Workspace:GetAttribute("VS08_VoyagePhase") or "DOCKED")
					local isDocked = (phaseAttr == "DOCKED")
					local forecast = Localization.T(tostring(Workspace:GetAttribute("VS08_VoyageForecast") or "CLEAR SEAS"))
					if isDocked then
						cachedDepStatus.TextColor3 = Color3.fromRGB(108, 236, 255)
						cachedDepStatus.Text = if Localization.GetLang() == "id"
							then string.format("CUACA: %s  •  PEGANG KEMUDI [E] & DORONG GAS [W]!", string.upper(forecast))
							else string.format("FORECAST: %s  •  BOARD BRIDGE [E] & PUSH THROTTLE [W]!", string.upper(forecast))
					else
						cachedDepStatus.TextColor3 = Color3.fromRGB(96, 248, 152)
						cachedDepStatus.Text = if Localization.GetLang() == "id"
							then string.format("BERLAYAR!  CUACA: %s  •  HATI-HATI DI LAUT, KAPTEN!", string.upper(forecast))
							else string.format("CAST OFF!  FORECAST: %s  •  FAIR WINDS, CAPTAIN!", string.upper(forecast))
					end
				end
			end
		end

		if bossFrame and bossFrame.Visible then
			local helmCfg = UITheme.Layout.Helm
			local targetPos = if localPlayer:GetAttribute("VS02_IsHelmsman") == true then helmCfg.BossHPPosInHelm else helmCfg.BossHPPosNormal
			if bossFrame.Position ~= targetPos then
				bossFrame.Position = targetPos
			end
		end

		if braceBtn and braceBtn.Visible then
			local isTouch = CameraInputController.IsTouchInput()
			if isTouch then
				if not cachedJumpBtn or not cachedJumpBtn.Parent then
					local tg = playerGui:FindFirstChild("TouchGui")
					local jb = if tg then tg:FindFirstChild("JumpButton", true) else nil
					cachedJumpBtn = if jb and jb:IsA("GuiObject") then jb else nil
				end
				if cachedJumpBtn then
					local p, s = cachedJumpBtn.AbsolutePosition, cachedJumpBtn.AbsoluteSize
					local guiOrigin = disGui.AbsolutePosition
					local disScaleObj = disGui:FindFirstChildOfClass("UIScale")
					local scaleVal = if disScaleObj and disScaleObj.Scale > 0.05 then disScaleObj.Scale else 1
					braceBtn.AnchorPoint = Vector2.new(1, 1)
					braceBtn.Position = UDim2.fromOffset(((p.X - guiOrigin.X) + s.X) / scaleVal, ((p.Y - guiOrigin.Y) - 14) / scaleVal)
				end
			end
		end

		-- Dynamic Bow Foam & Sea Spray Motes (disabled automatically in VS08_LowSettings!)
		local lowGfx = localPlayer:GetAttribute("VS08_LowSettings") == true
		if root then
			local bowPart = ensureBowWakePart(root)
			bowPart.CFrame = root.CFrame * CFrame.new(0, -5.5, -66)
			local wakeEm = bowPart:FindFirstChild("WakeEmitter") :: ParticleEmitter?
			if wakeEm then
				local shipSpd = math.abs(tonumber(Workspace:GetAttribute("VS08_ShipSpeed")) or 0)
				wakeEm.Rate = if (not lowGfx and shipSpd > 2) then math.clamp(shipSpd * 1.0, 6, 22) else 0
			end
		end

		-- Track 4-Act Maritime Biome at 4 Hz & Rotate Grand Lighthouse Beam ONLY when visible (Z < -2600)
		if now - lastBiomeCheckAt >= 0.25 then
			lastBiomeCheckAt = now
			if root then
				local nextAct = RouteCourse.GetActIndex(z)
				if nextAct ~= currentAct then
					currentAct = nextAct
					applyUnifiedAtmosphere(4.5)
				end
			end
		end
		if z < (RouteCourse.Zones.AbyssalEndZ + 1200) then
			if not (cachedLhPivot and cachedLhPivot.Parent) then
				local gp = Workspace:FindFirstChild("Gameplay")
				local p = gp and gp:FindFirstChild("LighthouseBeamPivot")
				if p and p:IsA("BasePart") then
					cachedLhPivot = p
					table.clear(cachedLhCones)
					for _, c in ipairs(p:GetChildren()) do
						if c:IsA("BasePart") then
							table.insert(cachedLhCones, c)
						end
					end
				end
			end
			if cachedLhPivot and cachedLhPivot.Parent then
				local basePos = cachedLhPivot.Position
				local ang = now * 0.48
				cachedLhPivot.CFrame = CFrame.new(basePos) * CFrame.Angles(0, ang, 0)
				for _, cone in ipairs(cachedLhCones) do
					local dir = if cone.Name == "BeamCone_A" then -1 else 1
					cone.CFrame = cachedLhPivot.CFrame * CFrame.new(dir * 145, 0, 0)
				end
			end
		end

		-- Camera shake on Kraken roar/slam, Lightning strike, Rogue Wave impact (translation-only on Custom camera)
		if now < shakeEndAt and cam and cam.CameraType == Enum.CameraType.Custom then
			local decay = math.clamp((shakeEndAt - now) / 0.6, 0, 1)
			local a = shakeAmp * decay
			cam.CFrame = cam.CFrame * CFrame.new(
				(math.random() * 2 - 1) * a,
				(math.random() * 2 - 1) * a,
				0
			)
		else
			shakeAmp = 0
		end
	end)

	Workspace:GetAttributeChangedSignal("VS01_RoundId"):Connect(function()
		for _, part in ipairs(activeSlamRings) do
			if part.Parent then
				part:Destroy()
			end
		end
		table.clear(activeSlamRings)
		krakenSlamBraceUntil = 0
		hideBraceButton(true)
		setBracing(false)
		if waveActive then
			waveActive = false
			hideTopPill(true)
			setRailGlow(false)
			if waveModel and waveModel.Parent then
				waveModel:Destroy()
				waveModel = nil
			end
			if sirenSound then
				pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
				sirenSound = nil
			end
		else
			hideTopPill(true)
		end
	end)

end

return Controller
