--!strict
-- VS07EvacNewspaperClient (VS-07): Drives 3-Stage Blockbuster Sinking VFX (Red Alert strobes,
-- smokestack plume, neon escape chevrons, boiler blasts, rescue flares, Davit Drop splash),
-- 3 Dedicated Cinematic Cameras (1 - exp(-rate*dt) smoothing + Dutch tilt + trauma^2 shake),
-- and the Spinning Maritime Front-Page Newspaper ("THE HARBOR CHRONICLE") with Animated Ink Stamp.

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
local evacRemote = remotes:WaitForChild("VS07_EvacNewspaper") :: RemoteEvent
local shoutRemote = remotes:WaitForChild("VS07_LifeboatShout") :: RemoteEvent
local readyRemote = remotes:WaitForChild("VS07_SailAgainReady") :: RemoteEvent
local devOutcomeRemote = remotes:WaitForChild("VS07_RequestTestOutcome") :: RemoteEvent

-- Bind to physical StarterGui.VS07_NewspaperHUD
local newsGui = playerGui:WaitForChild("VS07_NewspaperHUD", 15) :: ScreenGui
local shoutBtn = newsGui:WaitForChild("Btn_ShoutHurry") :: TextButton
local backdrop = newsGui:WaitForChild("NewspaperBackdrop") :: Frame
local paper = backdrop:WaitForChild("PaperSheet") :: Frame
local paperScale = paper:WaitForChild("PaperScale") :: UIScale
local mastMeta = paper:WaitForChild("Masthead"):WaitForChild("MastMeta") :: TextLabel
local headlineLbl = paper:WaitForChild("Headline") :: TextLabel
local subHeadLbl = paper:WaitForChild("SubHeadline") :: TextLabel
local stampFrame = paper:WaitForChild("GradeStamp") :: Frame
local stampScale = stampFrame:WaitForChild("StampScale") :: UIScale
local stampLbl = stampFrame:WaitForChild("GradeText") :: TextLabel
local crewAvatar = paper:WaitForChild("CrewPhotoBox"):WaitForChild("CrewAvatar") :: ImageLabel
local photoCaption = paper:WaitForChild("CrewPhotoBox"):WaitForChild("PhotoCaption") :: TextLabel
local statsText = paper:WaitForChild("StatsBox"):WaitForChild("StatsText") :: TextLabel
local awardsGrid = paper:WaitForChild("AwardsGrid") :: Frame
local sailBtn = paper:WaitForChild("Btn_SailAgain") :: TextButton
local sailLbl = sailBtn:WaitForChild("Label") :: TextLabel

-- Cinematic Letterbox Bars & Title Card
local letterboxTop = newsGui:FindFirstChild("LetterboxTop") :: Frame?
local letterboxBot = newsGui:FindFirstChild("LetterboxBottom") :: Frame?
local cinTitleWrap = newsGui:FindFirstChild("CinematicTitle") :: Frame?
local cinMainText = if cinTitleWrap then cinTitleWrap:FindFirstChild("MainText") :: TextLabel? else nil
local cinSubText = if cinTitleWrap then cinTitleWrap:FindFirstChild("SubText") :: TextLabel? else nil

-- Optional TopAlertPill from VS06_DisasterHUD for live PONR countdown
local disGui = playerGui:FindFirstChild("VS06_DisasterHUD")
local topPill = if disGui then disGui:FindFirstChild("TopAlertPill") :: Frame? else nil
local pillText = if topPill then topPill:FindFirstChild("AlertText") :: TextLabel? else nil
local pillAccent = if topPill then topPill:FindFirstChild("AccentBar") :: Frame? else nil

-- Bind DEV QA buttons in VS01_DebugHUD
task.spawn(function()
	local dbg = playerGui:WaitForChild("VS01_DebugHUD", 10)
	local drawer = dbg and dbg:FindFirstChild("DrawerPanel")
	if drawer then
		local bPonr = drawer:FindFirstChild("Btn_ForcePONR")
		if bPonr and bPonr:IsA("TextButton") then
			bPonr.Activated:Connect(function()
				Sfx.play("ui_click", nil, 0.08)
				devOutcomeRemote:FireServer("ForcePONR")
			end)
		end
		local bWin = drawer:FindFirstChild("Btn_ForceWin")
		if bWin and bWin:IsA("TextButton") then
			bWin.Activated:Connect(function()
				Sfx.play("ui_click", nil, 0.08)
				devOutcomeRemote:FireServer("ForceWin")
			end)
		end
	end
end)

-- State
local ponrActive = false
local ponrEndAt = 0
local inLifeboat = false
local sirenSound: Sound? = nil
local trauma = 0

-- Cinematic Camera state
local camMode: "None" | "LifeboatEscape" | "HarborWin" | "ShipLost" = "None"
local camStartAt = 0
local camLifeboat: Model? = nil
local camCurrentCF = CFrame.identity
local savedCamType: Enum.CameraType = Enum.CameraType.Custom

local function addTrauma(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
end

local function stopSiren()
	if sirenSound then
		pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
		sirenSound = nil
	end
end

local function clearSinkingVFX()
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	if vessel then
		for _, n in ipairs({ "VS07_RedEmergencyLights", "VS07_EscapeChevrons", "VS07_SinkSmoke" }) do
			local f = vessel:FindFirstChild(n)
			if f then f:Destroy() end
		end
	end
end

local function spawnSinkingVFX()
	clearSinkingVFX()
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	if not (vessel and root) then return end

	-- 1. Flashing Red Emergency Deck Lights
	local lightsFolder = Instance.new("Folder")
	lightsFolder.Name = "VS07_RedEmergencyLights"
	lightsFolder.Parent = vessel
	for i, off in ipairs({
		Vector3.new(0, 22, -26),
		Vector3.new(0, 22, 26),
		Vector3.new(-18, 17, 10),
		Vector3.new(18, 17, 40),
	}) do
		local p = Instance.new("Part")
		p.Name = "RedStrobe_" .. tostring(i)
		p.Size = Vector3.new(1.5, 1.5, 1.5)
		p.Shape = Enum.PartType.Ball
		p.Color = Color3.fromRGB(255, 40, 32)
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CFrame = root.CFrame * CFrame.new(off)
		p:SetAttribute("LocalOffset", off)
		p.Parent = lightsFolder
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 36, 28)
		pl.Range = 55
		pl.Brightness = 3.5
		pl.Parent = p
	end

	-- 2. Neon Orange-Gold Escape Chevrons guiding crew toward Stern Lifeboat (18, 13.5, 44)
	local chevFolder = Instance.new("Folder")
	chevFolder.Name = "VS07_EscapeChevrons"
	chevFolder.Parent = vessel
	for i, off in ipairs({
		Vector3.new(0, 13.8, -10),
		Vector3.new(6, 13.8, 4),
		Vector3.new(10, 13.8, 18),
		Vector3.new(14, 13.8, 30),
		Vector3.new(16, 13.8, 38),
	}) do
		local bar = Instance.new("Part")
		bar.Name = "Chevron_" .. tostring(i)
		bar.Size = Vector3.new(3.6, 0.22, 1.2)
		bar.Color = Color3.fromRGB(255, 188, 36)
		bar.Material = Enum.Material.Neon
		bar.Transparency = 0.15
		bar.Anchored = true
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CFrame = root.CFrame * CFrame.new(off)
		bar:SetAttribute("LocalOffset", off)
		bar.Parent = chevFolder
	end

	-- 3. Thick Black Smokestack Plume
	local smokeAnchor = Instance.new("Part")
	smokeAnchor.Name = "VS07_SinkSmoke"
	smokeAnchor.Size = Vector3.new(4, 1, 4)
	smokeAnchor.Transparency = 1
	smokeAnchor.Anchored = true
	smokeAnchor.CanCollide = false
	smokeAnchor.CanQuery = false
	smokeAnchor.CFrame = root.CFrame * CFrame.new(0, 32, 4)
	smokeAnchor:SetAttribute("LocalOffset", Vector3.new(0, 32, 4))
	smokeAnchor.Parent = vessel
	local sm = Instance.new("ParticleEmitter")
	sm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 24, 28)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(65, 62, 68)),
	})
	sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 14) })
	sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	sm.Lifetime = NumberRange.new(2.2, 3.6)
	sm.Speed = NumberRange.new(14, 24)
	sm.SpreadAngle = Vector2.new(28, 28)
	sm.Rate = 34
	sm.Parent = smokeAnchor
end

local function spawnExplosionFX(pos: Vector3)
	local p = Instance.new("Part")
	p.Name = "VS07_BoilerBlastFX"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(3, 3, 3)
	p.CFrame = CFrame.new(pos)
	p.Color = Color3.fromRGB(255, 142, 36)
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Parent = Workspace
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(18, 18, 18),
		Transparency = 1,
	}):Play()

	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 195, 55), Color3.fromRGB(220, 42, 18))
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(0.6, 1.4)
	embers.Speed = NumberRange.new(18, 38)
	embers.SpreadAngle = Vector2.new(80, 80)
	embers.Parent = p
	embers:Emit(48)
	task.delay(1.6, function() if p.Parent then p:Destroy() end end)
end

local function spawnRescueFlare(pos: Vector3, isVictory: boolean)
	local f = Instance.new("Part")
	f.Name = "VS07_RescueFlare"
	f.Shape = Enum.PartType.Ball
	f.Size = Vector3.new(1.4, 1.4, 1.4)
	f.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
	f.Color = if isVictory then Color3.fromRGB(255, 224, 64) else Color3.fromRGB(255, 92, 24)
	f.Material = Enum.Material.Neon
	f.Anchored = true
	f.CanCollide = false
	f.CanQuery = false
	f.Parent = Workspace

	local pl = Instance.new("PointLight")
	pl.Color = f.Color
	pl.Range = 45
	pl.Brightness = 4.5
	pl.Parent = f

	local tr = Instance.new("ParticleEmitter")
	tr.Color = ColorSequence.new(f.Color, Color3.fromRGB(255, 255, 255))
	tr.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0) })
	tr.Lifetime = NumberRange.new(0.6, 1.2)
	tr.Speed = NumberRange.new(2, 8)
	tr.Rate = 60
	tr.Parent = f

	TweenService:Create(f, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(pos + Vector3.new(math.random(-8, 8), 58, math.random(-8, 8))),
	}):Play()
	task.delay(1.8, function()
		if tr.Parent then
			if isVictory then tr:Emit(65) end
			tr.Rate = 0
		end
		if f.Parent then
			TweenService:Create(f, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			task.delay(1.2, function() if f.Parent then f:Destroy() end end)
		end
	end)
end

local function setLetterbox(active: boolean, title: string?, subtitle: string?)
	local ti = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if letterboxTop then
		TweenService:Create(letterboxTop, ti, { Position = UDim2.new(0, 0, 0, if active then 0 else -90) }):Play()
	end
	if letterboxBot then
		TweenService:Create(letterboxBot, ti, { Position = UDim2.new(0, 0, 1, if active then 0 else 90) }):Play()
	end
	if cinTitleWrap then
		cinTitleWrap.Visible = active and (title ~= nil)
		if cinMainText and title then cinMainText.Text = title end
		if cinSubText and subtitle then cinSubText.Text = subtitle end
	end
end

local function startCinematic(mode: "LifeboatEscape" | "HarborWin" | "ShipLost", lb: Model?)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if camMode == "None" then
		savedCamType = cam.CameraType
		camCurrentCF = cam.CFrame
	end
	camMode = mode
	camStartAt = os.clock()
	camLifeboat = lb
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { FieldOfView = 58 }):Play()
	if mode == "LifeboatEscape" then
		setLetterbox(true, "ESCAPE FROM S.S. MAYDAY", "LIFEBOAT LAUNCHED • CREW ROWING TO SAFETY")
	elseif mode == "HarborWin" then
		setLetterbox(true, "SAFE HARBOR REACHED!", "S.S. MAYDAY RETURNS IN TRIUMPH")
	else
		setLetterbox(true, "LOST TO THE ABYSS", "S.S. MAYDAY SINKS BENEATH THE WAVES")
	end
end

local function stopCinematic()
	setLetterbox(false, nil, nil)
	if camMode == "None" then return end
	camMode = "None"
	camLifeboat = nil
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = savedCamType
		TweenService:Create(cam, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { FieldOfView = 70 }):Play()
	end
end

local function setAwardCard(cardName: string, winner: string, detail: string)
	local card = awardsGrid:FindFirstChild(cardName)
	if not card then return end
	local w = card:FindFirstChild("Winner")
	local d = card:FindFirstChild("Detail")
	if w and w:IsA("TextLabel") then w.Text = winner end
	if d and d:IsA("TextLabel") then d.Text = detail end
end

local function showSpinningNewspaper(summary: any, isCoop: boolean)
	mastMeta.Text = string.format("EDITION #%d  •  5¢", tonumber(summary.RoundId) or 1)
	headlineLbl.Text = tostring(summary.Headline or "VOYAGE COMPLETE!")
	subHeadLbl.Text = tostring(summary.SubHeadline or "")
	photoCaption.Text = tostring(summary.PhotoCaption or "")
	statsText.Text = string.format(
		"CREW SAVED: %d / %d\nSALVAGE: +%d\nBOSS BOUNTY: +%d\nCHEST BONUS: +%d\nTOTAL SCORE: %d",
		tonumber(summary.SurvivedCount) or 0,
		tonumber(summary.TotalCrew) or 1,
		tonumber(summary.SalvageScore) or 0,
		tonumber(summary.BossBounty) or 0,
		tonumber(summary.ChestBonus) or 0,
		tonumber(summary.TotalScore) or 0
	)

	-- Populate 4 Slapstick Award Cards
	local aw = summary.Awards or {}
	if aw.KrakenSlayer then setAwardCard("Award_KrakenSlayer", aw.KrakenSlayer.Winner, aw.KrakenSlayer.Detail) end
	if aw.MasterPlumber then setAwardCard("Award_MasterPlumber", aw.MasterPlumber.Winner, aw.MasterPlumber.Detail) end
	if aw.HumanRagdoll then setAwardCard("Award_HumanRagdoll", aw.HumanRagdoll.Winner, aw.HumanRagdoll.Detail) end
	if aw.GreedyPirate then setAwardCard("Award_GreedyPirate", aw.GreedyPirate.Winner, aw.GreedyPirate.Detail) end

	-- Fetch live Roblox Avatar Headshot for Front-Page Photo
	local uid = tonumber(summary.PhotoUserId) or localPlayer.UserId
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180)
		end)
		if ok and type(img) == "string" then
			crewAvatar.Image = img
		end
	end)

	-- Grade Stamp color & text
	local g = tostring(summary.Grade or "B")
	stampLbl.Text = g
	local gColors = {
		S = Color3.fromRGB(238, 178, 28),
		A = Color3.fromRGB(48, 192, 92),
		B = Color3.fromRGB(52, 146, 232),
		C = Color3.fromRGB(238, 134, 34),
		F = Color3.fromRGB(214, 42, 42),
	}
	stampFrame.BackgroundColor3 = gColors[g] or Color3.fromRGB(214, 42, 42)
	stampFrame.Visible = false

	sailLbl.Text = if isCoop then "SAIL AGAIN! (0/N READY)" else "SAIL AGAIN!"
	sailBtn.BackgroundColor3 = Color3.fromRGB(54, 198, 92)

	-- CLASSIC SPINNING NEWSPAPER SLAM (auto-fit to viewport so masthead & SAIL AGAIN never clip!)
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local targetScale = math.clamp(math.min(vp.X / 840, vp.Y / 590), 0.45, 1.05)

	paper.Rotation = -360
	paperScale.Scale = 0.14
	backdrop.Visible = true
	Sfx.play("wave_crash", nil, 0.05)

	TweenService:Create(paper, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Rotation = -1.8,
	}):Play()
	TweenService:Create(paperScale, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = targetScale,
	}):Play()

	-- Delayed Animated Ink Grade Stamp Slam (0.55s after paper lands!)
	task.delay(0.60, function()
		if not backdrop.Visible then return end
		stampScale.Scale = 2.6
		stampFrame.Visible = true
		Sfx.play("ui_perfect", nil, 0.04)
		TweenService:Create(stampScale, TweenInfo.new(0.24, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
			Scale = 1.0,
		}):Play()
	end)
end

-- Seated Lifeboat [Q] / Button "SHOUT HURRY!"
local function fireShout()
	if inLifeboat then
		shoutRemote:FireServer()
	end
end
shoutBtn.Activated:Connect(fireShout)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and inLifeboat and input.KeyCode == Enum.KeyCode.Q then
		fireShout()
	end
end)

-- SAIL AGAIN! Button
sailBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.08)
	sailBtn.BackgroundColor3 = Color3.fromRGB(38, 148, 72)
	sailLbl.Text = "READY TO SAIL!"
	readyRemote:FireServer()
end)

-- Remote Handler
evacRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	local act = payload.Action

	if act == "Reset" then
		ponrActive = false
		inLifeboat = false
		shoutBtn.Visible = false
		backdrop.Visible = false
		stopSiren()
		clearSinkingVFX()
		stopCinematic()
		if topPill then topPill.Visible = false end

	elseif act == "PONRStart" then
		local dur = tonumber(payload.Duration) or 25
		ponrActive = true
		ponrEndAt = os.clock() + dur
		spawnSinkingVFX()
		addTrauma(0.55)
		stopSiren()
		sirenSound = Sfx.play("brace_siren", Workspace, 0.02)
		if topPill and pillText and pillAccent then
			pillAccent.BackgroundColor3 = Color3.fromRGB(238, 42, 42)
			topPill.Visible = true
		end

	elseif act == "BoilerBlast" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("engine_explode", nil, 0.04)
		spawnExplosionFX(payload.Pos)
		addTrauma(0.75)

	elseif act == "BoardedLifeboat" then
		inLifeboat = true
		shoutBtn.Visible = true
		Sfx.play("ui_perfect", nil, 0.06)

	elseif act == "LifeboatShout" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("ship_horn", nil, 0.08)
		spawnRescueFlare(payload.Pos, false)

	elseif act == "ChestEvent" then
		Sfx.play("ui_perfect", nil, 0.06)
		if topPill and pillText then
			pillText.Text = tostring(payload.Text or "GOLDEN CHEST!")
			topPill.Visible = true
		end

	elseif act == "LifeboatLaunch" then
		ponrActive = false
		shoutBtn.Visible = false
		stopSiren()
		if topPill then topPill.Visible = false end
		Sfx.play("wave_crash", nil, 0.04)
		addTrauma(0.95)
		local lb = if typeof(payload.Lifeboat) == "Instance" and payload.Lifeboat:IsA("Model") then payload.Lifeboat else nil
		if payload.HasSurvivors == true and lb then
			startCinematic("LifeboatEscape", lb)
		else
			startCinematic("ShipLost", nil)
		end

	elseif act == "HarborWinCinematic" then
		Sfx.play("ship_horn", nil, 0.04)
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
		if root then
			spawnRescueFlare(root.CFrame:PointToWorldSpace(Vector3.new(-14, 15, -52)), true)
			spawnRescueFlare(root.CFrame:PointToWorldSpace(Vector3.new(14, 15, -52)), true)
		end
		startCinematic("HarborWin", nil)

	elseif act == "ShowNewspaper" and type(payload.Summary) == "table" then
		setLetterbox(false, nil, nil)
		showSpinningNewspaper(payload.Summary, payload.IsCoop == true)

	elseif act == "ReadyUpdate" then
		local r = tonumber(payload.ReadyCount) or 0
		local t = tonumber(payload.TotalCrew) or 1
		local left = tonumber(payload.AutoStartLeft) or 0
		sailLbl.Text = string.format("READY %d/%d  (AUTO %ds)", r, t, left)
	end
end)

-- Render Loop: Sinking Strobes, Escape Chevrons, Exponential Smooth Cinematic Cameras, Dutch Tilt & Trauma^2 Shake
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil

	-- 1. Update PONR Countdown & Sinking Ship VFX
	if ponrActive and root then
		local left = math.max(0, ponrEndAt - now)
		if topPill and pillText then
			pillText.Text = string.format("ABANDON SHIP! BOARD LIFEBOAT • %.1fs", left)
		end
		local pulse = 0.5 + 0.5 * math.sin(now * 9.0)
		local lights = vessel and vessel:FindFirstChild("VS07_RedEmergencyLights")
		if lights then
			for _, p in ipairs(lights:GetChildren()) do
				if p:IsA("BasePart") then
					local off = p:GetAttribute("LocalOffset")
					if typeof(off) == "Vector3" then p.CFrame = root.CFrame * CFrame.new(off) end
					local pl = p:FindFirstChildOfClass("PointLight")
					if pl then pl.Brightness = 1.2 + pulse * 4.0 end
				end
			end
		end
		local chevs = vessel and vessel:FindFirstChild("VS07_EscapeChevrons")
		if chevs then
			for i, p in ipairs(chevs:GetChildren()) do
				if p:IsA("BasePart") then
					local off = p:GetAttribute("LocalOffset")
					if typeof(off) == "Vector3" then p.CFrame = root.CFrame * CFrame.new(off) end
					p.Transparency = 0.1 + 0.45 * (0.5 + 0.5 * math.sin(now * 7 - i * 0.8))
				end
			end
		end
		local smk = vessel and vessel:FindFirstChild("VS07_SinkSmoke")
		if smk and smk:IsA("BasePart") then
			local off = smk:GetAttribute("LocalOffset")
			if typeof(off) == "Vector3" then smk.CFrame = root.CFrame * CFrame.new(off) end
		end
	end

	-- 2. Decay trauma^2 shake
	trauma = math.max(0, trauma - dt * 1.1)
	local shakeMag = (trauma * trauma) * 1.65
	local shakeCF = if shakeMag > 0.01
		then CFrame.new((math.random() * 2 - 1) * shakeMag, (math.random() * 2 - 1) * shakeMag, 0)
		else CFrame.identity

	-- 3. Dedicated Cinematic Cameras (1 - exp(-rate * dt) frame-rate-independent smoothing)
	if cam and camMode ~= "None" then
		local smoothT = 1 - math.exp(-5.5 * dt)
		local goalCF = camCurrentCF
		local elapsed = now - camStartAt

		if camMode == "LifeboatEscape" and camLifeboat and camLifeboat.Parent and root then
			-- Hero Over-Shoulder Lifeboat Cam tracking live PrimaryPart at 60 Hz (0 jitter!)
			local lbRoot = camLifeboat.PrimaryPart
			local lbPos = if lbRoot then lbRoot.Position else camLifeboat:GetPivot().Position
			local shipPos = root.Position + Vector3.new(0, 14, 0)
			local fromShip = (lbPos - shipPos)
			local flatDir = Vector3.new(fromShip.X, 0, fromShip.Z)
			if flatDir.Magnitude < 1 then flatDir = root.CFrame.RightVector end
			local camPos = lbPos + flatDir.Unit * 21 + Vector3.new(0, 8.5, 0)
			goalCF = CFrame.lookAt(camPos, lbPos:Lerp(shipPos, 0.42))

		elseif camMode == "HarborWin" and root then
			-- Triumphant Harbor Flyby Cam sweeping past the bow!
			local ang = math.rad(-35 + elapsed * 22)
			local camPos = root.CFrame:PointToWorldSpace(Vector3.new(math.sin(ang) * 78, 28, -58 - math.cos(ang) * 28))
			local lookAt = root.CFrame:PointToWorldSpace(Vector3.new(0, 16, -8))
			goalCF = CFrame.lookAt(camPos, lookAt)

		elseif camMode == "ShipLost" and root then
			-- Slow Crane Pull-Up over the sinking vortex & smoke
			local camPos = root.Position + Vector3.new(45 + elapsed * 10, 26 + elapsed * 12, -45)
			goalCF = CFrame.lookAt(camPos, root.Position + Vector3.new(0, 6, 0))
		end

		camCurrentCF = camCurrentCF:Lerp(goalCF, smoothT)
		cam.CFrame = camCurrentCF * shakeCF

	elseif cam and ponrActive then
		-- Subtle Dutch-Angle Tilt (±4 deg) following ship sinking roll + trauma^2 shake
		local sinkRoll = tonumber(workspace:GetAttribute("VS07_SinkRollDeg")) or 0
		local dutchRad = math.rad(math.clamp(sinkRoll * 0.14, -4.5, 4.5))
		cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, dutchRad) * shakeCF
	elseif cam and shakeMag > 0.01 then
		cam.CFrame = cam.CFrame * shakeCF
	end
end)
