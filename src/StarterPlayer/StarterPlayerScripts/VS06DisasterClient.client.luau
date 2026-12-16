--!strict
-- VS06DisasterClient (VS-06 Overhaul): Binds to physical StarterGui.VS06_DisasterHUD
-- (Compact Top Alert Pill, Abyssal Boss HP Bar, HOLD BRACE button), drives Dynamic
-- Dark Abyssal Storm Weather + 3D Rain, 3D Forked Lightning + Scorch Marks,
-- Sculpted Blender Curling Rogue Wave + Glowing Brace Railings, Ink Cloud & Camera Shake.

local Lighting = game:GetService("Lighting")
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
local alertRemote = remotes:WaitForChild("VS06_DisasterAlert") :: RemoteEvent
local braceRemote = remotes:WaitForChild("VS06_SetBracing") :: RemoteEvent

-- Bind to rebuilt physical StarterGui.VS06_DisasterHUD
local disGui = playerGui:WaitForChild("VS06_DisasterHUD", 15) :: ScreenGui
local topPill = disGui:WaitForChild("TopAlertPill") :: Frame
local pillAccent = topPill:WaitForChild("AccentBar") :: Frame
local pillText = topPill:WaitForChild("AlertText") :: TextLabel
local pillTimerFill = topPill:WaitForChild("TimerTrack"):WaitForChild("TimerFill") :: Frame

local bossFrame = disGui:WaitForChild("BossHPFrame") :: Frame
local bossTitle = bossFrame:WaitForChild("BossTitle") :: TextLabel
local bossHPText = bossFrame:WaitForChild("BossHPText") :: TextLabel
local bossHPFill = bossFrame:WaitForChild("HPTrack"):WaitForChild("HPFill") :: Frame

local braceBtn = disGui:WaitForChild("Btn_HoldBrace") :: TextButton
local braceLabel = braceBtn:WaitForChild("Label") :: TextLabel
local inkOverlay = disGui:WaitForChild("AbyssalInkOverlay") :: Frame

local pillToken = 0
local waveActive = false
local waveStartAt = 0
local waveDuration = 4.5
local waveSide = 1
local waveModel: Model? = nil
local isBracing = false
local sirenSound: Sound? = nil
local shakeEndAt = 0
local shakeAmp = 0

local animsFolder = ReplicatedStorage:WaitForChild("Animations")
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

-- Ship Emergency Deck Floodlights (auto-activated during Storm & Abyssal Boss so deck & Kraken pop!)
local function setShipFloodlights(enabled: boolean)
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	if not (vessel and vessel:IsA("Model")) then return end
	local old = vessel:FindFirstChild("VS06_ShipFloodlights")
	if old then old:Destroy() end
	if not enabled then return end
	local root = vessel.PrimaryPart
	if not root then return end

	local folder = Instance.new("Folder")
	folder.Name = "VS06_ShipFloodlights"
	folder.Parent = vessel

	local mounts = {
		{ Pos = Vector3.new(0, 26, -24), Color = Color3.fromRGB(255, 226, 170), Range = 78, Bright = 3.2 },
		{ Pos = Vector3.new(-24, 16, -28), Color = Color3.fromRGB(175, 224, 255), Range = 68, Bright = 2.8 },
		{ Pos = Vector3.new(24, 16, -28), Color = Color3.fromRGB(175, 224, 255), Range = 68, Bright = 2.8 },
		{ Pos = Vector3.new(0, 24, 28), Color = Color3.fromRGB(255, 218, 160), Range = 72, Bright = 2.6 },
	}
	for i, m in ipairs(mounts) do
		local lamp = Instance.new("Part")
		lamp.Name = "FloodLamp_" .. tostring(i)
		lamp.Size = Vector3.new(1.2, 1.2, 1.2)
		lamp.Transparency = 1
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CanQuery = false
		lamp.CFrame = root.CFrame * CFrame.new(m.Pos)
		lamp:SetAttribute("LocalOffset", m.Pos)
		lamp.Parent = folder

		local pl = Instance.new("PointLight")
		pl.Color = m.Color
		pl.Range = m.Range
		pl.Brightness = m.Bright
		pl.Shadows = false
		pl.Parent = lamp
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

local function setWeatherMode(mode: string)
	if currentWeather == mode then return end
	currentWeather = mode
	local ti = TweenInfo.new(2.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local rain = ensureRain()

	if mode == "Storm" then
		setShipFloodlights(true)
		TweenService:Create(Lighting, ti, {
			Brightness = 1.65,
			ClockTime = 16.95,
			Ambient = Color3.fromRGB(76, 96, 114),
			OutdoorAmbient = Color3.fromRGB(98, 122, 142),
		}):Play()
		TweenService:Create(atmosphere, ti, {
			Density = 0.28,
			Haze = 1.8,
			Color = Color3.fromRGB(76, 98, 116),
			Decay = Color3.fromRGB(36, 52, 66),
		}):Play()
		if colorCorr then
			TweenService:Create(colorCorr, ti, {
				Saturation = -0.18,
				Contrast = 0.08,
				Brightness = 0.0,
				TintColor = Color3.fromRGB(220, 236, 248),
			}):Play()
		end
		rain.Rate = 220
	elseif mode == "AbyssalBoss" then
		setShipFloodlights(true)
		TweenService:Create(Lighting, ti, {
			Brightness = 1.50,
			ClockTime = 17.05,
			Ambient = Color3.fromRGB(70, 90, 108),
			OutdoorAmbient = Color3.fromRGB(92, 114, 136),
		}):Play()
		TweenService:Create(atmosphere, ti, {
			Density = 0.30,
			Haze = 2.0,
			Color = Color3.fromRGB(64, 86, 106),
			Decay = Color3.fromRGB(28, 42, 56),
		}):Play()
		if colorCorr then
			TweenService:Create(colorCorr, ti, {
				Saturation = -0.22,
				Contrast = 0.12,
				Brightness = -0.02,
				TintColor = Color3.fromRGB(208, 230, 246),
			}):Play()
		end
		rain.Rate = 260
	elseif mode == "AbyssalEnrage" then
		setShipFloodlights(true)
		TweenService:Create(Lighting, ti, {
			Brightness = 1.38,
			ClockTime = 17.15,
			Ambient = Color3.fromRGB(82, 62, 70),
			OutdoorAmbient = Color3.fromRGB(102, 78, 86),
		}):Play()
		TweenService:Create(atmosphere, ti, {
			Density = 0.34,
			Haze = 2.4,
			Color = Color3.fromRGB(78, 54, 64),
			Decay = Color3.fromRGB(38, 22, 28),
		}):Play()
		if colorCorr then
			TweenService:Create(colorCorr, ti, {
				Saturation = -0.18,
				Contrast = 0.15,
				Brightness = -0.02,
				TintColor = Color3.fromRGB(242, 206, 212),
			}):Play()
		end
		rain.Rate = 320
	else
		setShipFloodlights(false)
		TweenService:Create(Lighting, ti, origLighting):Play()
		TweenService:Create(atmosphere, ti, origAtmos):Play()
		if colorCorr then
			TweenService:Create(colorCorr, ti, {
				Saturation = 0,
				Contrast = 0,
				Brightness = 0,
				TintColor = Color3.fromRGB(255, 255, 255),
			}):Play()
		end
		rain.Rate = 0
	end
end

-- =====================================================================
-- 2. COMPACT TOP ALERT PILL & CAMERA SHAKE
-- =====================================================================
local function triggerShake(duration: number, amp: number)
	shakeEndAt = math.max(shakeEndAt, os.clock() + duration)
	shakeAmp = math.max(shakeAmp, amp)
end

local function showTopPill(text: string, duration: number, accentColor: Color3)
	pillToken += 1
	local tok = pillToken
	pillText.Text = text
	pillAccent.BackgroundColor3 = accentColor
	pillTimerFill.BackgroundColor3 = accentColor
	pillTimerFill.Size = UDim2.fromScale(1, 1)
	topPill.Visible = true
	TweenService:Create(pillTimerFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = UDim2.fromScale(0, 1),
	}):Play()
	task.delay(duration, function()
		if pillToken == tok and not waveActive then
			topPill.Visible = false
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
	local obj = animsFolder:FindFirstChild("Anim_Brace_Hold")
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

local function setBracing(val: boolean)
	if isBracing == val then return end
	isBracing = val
	braceRemote:FireServer(val)
	if val then
		local tr = getBraceTrack()
		if tr and not tr.IsPlaying then tr:Play(0.1) end
	else
		if braceTrack and braceTrack.IsPlaying then braceTrack:Stop(0.12) end
	end
	braceLabel.Text = if val then "BRACING! SAFE!" else "HOLD BRACE [E]"
	braceBtn.BackgroundColor3 = if val then Color3.fromRGB(64, 214, 108) else Color3.fromRGB(250, 188, 32)
end

braceBtn.MouseButton1Down:Connect(function()
	if waveActive then setBracing(true) end
end)
braceBtn.MouseButton1Up:Connect(function() setBracing(false) end)
braceBtn.MouseLeave:Connect(function() setBracing(false) end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and waveActive and input.KeyCode == Enum.KeyCode.E then
		setBracing(true)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.E and isBracing then
		setBracing(false)
	end
end)

-- =====================================================================
-- 4. DIEGETIC VFX: TELEGRAPH RINGS, FORKED 3D LIGHTNING, SCORCH, WAVE
-- =====================================================================
local function spawnTelegraphRing(pos: Vector3, radius: number, color: Color3, duration: number)
	local outer = Instance.new("Part")
	outer.Name = "VS06_TelegraphRing"
	outer.Shape = Enum.PartType.Cylinder
	outer.Size = Vector3.new(0.28, radius * 2, radius * 2)
	outer.CFrame = CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
	outer.Color = color
	outer.Material = Enum.Material.Neon
	outer.Transparency = 0.68
	outer.Anchored = true
	outer.CanCollide = false
	outer.CanQuery = false
	outer.Parent = Workspace

	local inner = Instance.new("Part")
	inner.Name = "VS06_TelegraphCore"
	inner.Shape = Enum.PartType.Cylinder
	inner.Size = Vector3.new(0.32, 2, 2)
	inner.CFrame = CFrame.new(pos + Vector3.new(0, 0.28, 0)) * CFrame.Angles(0, 0, math.rad(90))
	inner.Color = color
	inner.Material = Enum.Material.Neon
	inner.Transparency = 0.25
	inner.Anchored = true
	inner.CanCollide = false
	inner.CanQuery = false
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
end

local function spawnForkedLightning(pos: Vector3)
	-- Multi-segment jagged 3D lightning bolt + 3 side forks + sky flash + scorch mark!
	local segments = 9
	local topPos = pos + Vector3.new(math.random(-14, 14), 115, math.random(-14, 14))
	local pts: { Vector3 } = { topPos }
	for i = 1, segments - 1 do
		local t = i / segments
		local base = topPos:Lerp(pos, t)
		local jitter = (1 - t) * 7.5
		table.insert(pts, base + Vector3.new(math.random(-100, 100) / 100 * jitter, 0, math.random(-100, 100) / 100 * jitter))
	end
	table.insert(pts, pos)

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

	if colorCorr then
		local prevB = colorCorr.Brightness
		colorCorr.Brightness = 0.55
		TweenService:Create(colorCorr, TweenInfo.new(0.28, Enum.EasingStyle.Quad), { Brightness = prevB }):Play()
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
	scorch.CFrame = CFrame.new(pos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
	scorch.Color = Color3.fromRGB(18, 18, 22)
	scorch.Material = Enum.Material.Slate
	scorch.Transparency = 0.15
	scorch.Anchored = true
	scorch.CanCollide = false
	scorch.CanQuery = false
	scorch.Parent = Workspace

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(160, 235, 255))
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.25, 0.55)
	sparks.Speed = NumberRange.new(10, 24)
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.Rate = 45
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
end

local function setRailGlow(enabled: boolean)
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	if not (vessel and vessel:IsA("Model")) then return end
	local old = vessel:FindFirstChild("VS06_BraceRailGlow")
	if old then old:Destroy() end
	if not enabled then return end
	local root = vessel.PrimaryPart
	if not root then return end
	local folder = Instance.new("Folder")
	folder.Name = "VS06_BraceRailGlow"
	folder.Parent = vessel
	-- Golden diegetic glow strips along port & starboard open railings
	for _, sideX in ipairs({ -28.5, 28.5 }) do
		for _, zPos in ipairs({ -38, 38 }) do
			local rail = Instance.new("Part")
			rail.Name = "BraceBeacon"
			rail.Size = Vector3.new(1.0, 1.0, 28)
			rail.Color = Color3.fromRGB(255, 206, 52)
			rail.Material = Enum.Material.Neon
			rail.Transparency = 0.25
			rail.Anchored = true
			rail.CanCollide = false
			rail.CanQuery = false
			rail.CFrame = root.CFrame * CFrame.new(sideX, 16.8, zPos)
			rail.Parent = folder
		end
	end
end

local function startSculptedWaveApproach(side: number, duration: number)
	if waveModel and waveModel.Parent then
		waveModel:Destroy()
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vs06 = assets and assets:FindFirstChild("VS06")
	local tpl = vs06 and vs06:FindFirstChild("AbyssalRogueWave")
	if not (tpl and tpl:IsA("Model")) then return end
	local clone = tpl:Clone()
	clone.Name = "VS06_ActiveRogueWave"
	clone.Parent = Workspace
	-- Add churning ocean spray emitter to crest
	local rp = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
	if rp then
		local spray = Instance.new("ParticleEmitter")
		spray.Color = ColorSequence.new(Color3.fromRGB(210, 232, 245))
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4.5), NumberSequenceKeypoint.new(1, 9.0) })
		spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		spray.Lifetime = NumberRange.new(0.6, 1.2)
		spray.Speed = NumberRange.new(14, 28)
		spray.SpreadAngle = Vector2.new(40, 40)
		spray.Rate = 75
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
alertRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	local act = payload.Action

	if act == "Weather" then
		setWeatherMode(tostring(payload.Mode or "Clear"))

	elseif act == "BossState" then
		if payload.Active == true then
			local hp = tonumber(payload.HP) or 1
			local maxHp = math.max(1, tonumber(payload.MaxHP) or 1)
			local phase = tonumber(payload.Phase) or 1
			bossTitle.Text = string.format("%s • PHASE %d", tostring(payload.Name or "THE ABYSSAL KRAKEN"), phase)
			bossTitle.TextColor3 = if phase >= 2 then Color3.fromRGB(255, 68, 68) else Color3.fromRGB(255, 136, 86)
			bossHPText.Text = string.format("%d / %d", hp, maxHp)
			TweenService:Create(bossHPFill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1),
			}):Play()
			bossFrame.Visible = true
		else
			bossFrame.Visible = false
		end

	elseif act == "Banner" then
		local kind = tostring(payload.Kind or "")
		local dur = tonumber(payload.Duration) or 3.2
		if kind == "Kraken" then
			Sfx.play("kraken_roar", nil, 0.04)
			triggerShake(0.6, 0.9)
			showTopPill(tostring(payload.Text), dur, Color3.fromRGB(220, 48, 48))
		elseif kind == "Clear" then
			Sfx.play("ui_perfect", nil, 0.04)
			showTopPill(tostring(payload.Text), dur, Color3.fromRGB(52, 206, 108))
		else
			showTopPill(tostring(payload.Text), dur, Color3.fromRGB(245, 148, 42))
		end

	elseif act == "KrakenSlamTelegraph" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("kraken_roar", nil, 0.08)
		spawnTelegraphRing(payload.Pos, tonumber(payload.Radius) or 15, Color3.fromRGB(235, 36, 36), tonumber(payload.Duration) or 2.2)

	elseif act == "KrakenSlamImpact" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("wave_crash", nil, 0.08)
		triggerShake(0.55, 1.45)

	elseif act == "InkCloud" then
		local dur = tonumber(payload.Duration) or 5.0
		inkOverlay.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
		TweenService:Create(inkOverlay, TweenInfo.new(0.6), { BackgroundTransparency = 0.42 }):Play()
		task.delay(dur, function()
			TweenService:Create(inkOverlay, TweenInfo.new(1.0), { BackgroundTransparency = 1 }):Play()
		end)

	elseif act == "ManOverboard" then
		local dur = tonumber(payload.Duration) or 3.0
		Sfx.play("wave_crash", nil, 0.05)
		triggerShake(0.45, 0.9)
		showTopPill(tostring(payload.Text or "MAN OVERBOARD! PULLING ABOARD (3s)..."), dur, Color3.fromRGB(36, 168, 232))
		inkOverlay.BackgroundColor3 = Color3.fromRGB(18, 126, 196)
		TweenService:Create(inkOverlay, TweenInfo.new(0.25), { BackgroundTransparency = 0.46 }):Play()
		task.delay(dur, function()
			TweenService:Create(inkOverlay, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		end)

	elseif act == "LightningTelegraph" and typeof(payload.Pos) == "Vector3" then
		local idx = tonumber(payload.StrikeIndex) or 1
		if idx == 1 then
			showTopPill("LIGHTNING SQUALL! DODGE THE RINGS!", 5.5, Color3.fromRGB(72, 204, 255))
		end
		spawnTelegraphRing(payload.Pos, 12, Color3.fromRGB(110, 232, 255), tonumber(payload.Duration) or 2.0)

	elseif act == "LightningStrike" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("thunder_crack", nil, 0.05)
		spawnForkedLightning(payload.Pos)

	elseif act == "RogueWaveStart" then
		local cd = tonumber(payload.Countdown) or 4.5
		local side = tonumber(payload.Side) or 1
		waveActive = true
		braceBtn.Visible = true
		showTopPill(string.format("ROGUE WAVE! HOLD BRACE [E] (%.1fs)", cd), cd, Color3.fromRGB(250, 188, 32))
		startSculptedWaveApproach(side, cd)
		if sirenSound then pcall(function() sirenSound:Stop(); sirenSound:Destroy() end) end
		sirenSound = Sfx.play("brace_siren", Workspace, 0.02)

	elseif act == "RogueWaveImpact" then
		waveActive = false
		braceBtn.Visible = false
		setBracing(false)
		setRailGlow(false)
		if sirenSound then
			pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
			sirenSound = nil
		end
		Sfx.play("wave_crash", nil, 0.04)
		triggerShake(0.85, 1.85)
		-- Brief cold abyssal water wash over screen
		inkOverlay.BackgroundColor3 = Color3.fromRGB(14, 48, 68)
		TweenService:Create(inkOverlay, TweenInfo.new(0.15), { BackgroundTransparency = 0.48 }):Play()
		task.delay(0.45, function()
			TweenService:Create(inkOverlay, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
			task.delay(0.95, function()
				inkOverlay.BackgroundColor3 = Color3.fromRGB(6, 10, 16)
			end)
		end)
		showTopPill("ROGUE WAVE IMPACT!", 1.8, Color3.fromRGB(58, 162, 235))
		-- Let wave wash past the ship then destroy
		local wm = waveModel
		waveModel = nil
		if wm and wm.Parent then
			task.delay(1.1, function()
				if wm.Parent then wm:Destroy() end
			end)
		end
	end
end)

-- =====================================================================
-- 6. RENDER LOOP: RAIN TRACKING, ROGUE WAVE APPROACH, BRACE RAIL UPDATE & SHAKE
-- =====================================================================
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local cam = Workspace.CurrentCamera

	-- Keep 3D rain centered above player/camera
	if rainPart and rainPart.Parent and cam then
		rainPart.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 38, 0))
	end

	-- Drive sculpted Blender Rogue Wave approaching beam of ship
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	if waveActive and root then
		local elapsed = now - waveStartAt
		local left = math.max(0, waveDuration - elapsed)
		pillText.Text = string.format("ROGUE WAVE! HOLD BRACE [E] • %.1fs", left)
		if waveModel and waveModel.Parent then
			local t = math.clamp(elapsed / math.max(0.1, waveDuration), 0, 1)
			-- Approach from -waveSide * 175 -> -waveSide * 12 (crashing into beam!)
			local xOff = -waveSide * (175 * (1 - t) + 12 * t)
			-- Wave curls toward +Z in Roblox (Blender -Y). Rotate so curl faces the ship!
			local yaw = if waveSide > 0 then math.rad(90) else math.rad(-90)
			waveModel:PivotTo(root.CFrame * CFrame.new(xOff, -8.5, 0) * CFrame.Angles(0, yaw, 0))
		end
	end

	-- Keep Ship Emergency Floodlights locked to the moving vessel
	if vessel and root then
		local floods = vessel:FindFirstChild("VS06_ShipFloodlights")
		if floods then
			for _, lamp in ipairs(floods:GetChildren()) do
				if lamp:IsA("BasePart") then
					local off = lamp:GetAttribute("LocalOffset")
					if typeof(off) == "Vector3" then
						lamp.CFrame = root.CFrame * CFrame.new(off)
					end
				end
			end
		end
	end

	-- Update glowing Brace rail beacons to follow ship smoothly
	if waveActive and vessel and root then
		local glow = vessel:FindFirstChild("VS06_BraceRailGlow")
		if glow then
			local i = 0
			for _, sideX in ipairs({ -28.5, 28.5 }) do
				for _, zPos in ipairs({ -38, 38 }) do
					i += 1
					local child = glow:GetChildren()[i]
					if child and child:IsA("BasePart") then
						child.CFrame = root.CFrame * CFrame.new(sideX, 16.8, zPos)
					end
				end
			end
		end
	end

	-- Camera shake on Kraken roar/slam, Lightning strike, Rogue Wave impact
	if now < shakeEndAt and cam then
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
