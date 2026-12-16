--!strict
-- VS06DisasterClient (VS-06): Binds to physical StarterGui.VS06_DisasterHUD for
-- Kraken/Crab/Lightning/RogueWave alerts, 3D telegraph rings, lightning bolts,
-- and Hybrid Rail-Magnet "HOLD BRACE! [E]" during 3s Rogue Wave warning.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local alertRemote = remotes:WaitForChild("VS06_DisasterAlert") :: RemoteEvent
local braceRemote = remotes:WaitForChild("VS06_SetBracing") :: RemoteEvent

-- Bind directly to physical StarterGui.VS06_DisasterHUD
local disGui = playerGui:WaitForChild("VS06_DisasterHUD", 15) :: ScreenGui
local banner = disGui:WaitForChild("DisasterBanner") :: Frame
local bannerFace = banner:WaitForChild("Face") :: Frame
local bannerTitle = bannerFace:WaitForChild("BannerTitle") :: TextLabel
local braceBtn = disGui:WaitForChild("Btn_HoldBrace") :: TextButton
local braceFace = braceBtn:WaitForChild("Face") :: Frame
local braceLbl = braceFace:WaitForChild("Label") :: TextLabel

local bannerToken = 0
local waveActive = false
local waveEndAt = 0
local isBracing = false
local sirenSound: Sound? = nil
local animsFolder = ReplicatedStorage:WaitForChild("Animations")
local braceTrack: AnimationTrack? = nil
local braceAnimator: Animator? = nil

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
	braceLbl.Text = if val then "BRACING! SAFE!" else "HOLD BRACE! [E]"
	TweenService:Create(braceFace, TweenInfo.new(0.08, Enum.EasingStyle.Quad), {
		Position = UDim2.fromOffset(0, if val then 5 else 0),
	}):Play()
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

local function showBanner(text: string, duration: number, topC: Color3?, botC: Color3?)
	bannerToken += 1
	local tok = bannerToken
	bannerTitle.Text = text
	local g = bannerFace:FindFirstChildOfClass("UIGradient")
	if g and topC and botC then
		g.Color = ColorSequence.new(topC, botC)
	end
	banner.Visible = true
	task.delay(duration, function()
		if bannerToken == tok and not waveActive then
			banner.Visible = false
		end
	end)
end

local function spawnTelegraphRing(pos: Vector3, radius: number, color: Color3, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "VS06_TelegraphRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.35, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 0.08,
	}):Play()
	task.delay(duration, function() if ring.Parent then ring:Destroy() end end)
end

local function spawnLightningBolt(pos: Vector3)
	local bolt = Instance.new("Part")
	bolt.Name = "VS06_LightningBolt"
	bolt.Size = Vector3.new(1.8, 120, 1.8)
	bolt.CFrame = CFrame.new(pos + Vector3.new(0, 60, 0))
	bolt.Color = Color3.fromRGB(190, 240, 255)
	bolt.Material = Enum.Material.Neon
	bolt.Anchored = true
	bolt.CanCollide = false
	bolt.CanQuery = false
	bolt.Parent = Workspace
	TweenService:Create(bolt, TweenInfo.new(0.28, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
	task.delay(0.30, function() if bolt.Parent then bolt:Destroy() end end)
end

local function spawnRogueWaveVisual(side: number)
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	if not root then return end
	local wave = Instance.new("Part")
	wave.Name = "VS06_RogueWaveWall"
	wave.Size = Vector3.new(12, 24, 150)
	wave.Color = Color3.fromRGB(48, 168, 238)
	wave.Material = Enum.Material.SmoothPlastic
	wave.Transparency = 0.32
	wave.Anchored = true
	wave.CanCollide = false
	wave.CanQuery = false
	wave.CFrame = root.CFrame * CFrame.new(-side * 75, 4, 0)
	wave.Parent = Workspace
	TweenService:Create(wave, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = root.CFrame * CFrame.new(side * 65, 2, 0),
		Transparency = 1,
	}):Play()
	task.delay(1.15, function() if wave.Parent then wave:Destroy() end end)
end

alertRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	local act = payload.Action
	if act == "Banner" then
		local kind = tostring(payload.Kind or "")
		if kind == "Kraken" then
			Sfx.play("kraken_roar", nil, 0.04)
			showBanner(tostring(payload.Text), tonumber(payload.Duration) or 3.2, UITheme.Colors.GlossPurple, UITheme.Colors.GlossPurpleBot)
		elseif kind == "Clear" then
			Sfx.play("ui_perfect", nil, 0.04)
			showBanner(tostring(payload.Text), tonumber(payload.Duration) or 2.4, UITheme.Colors.GlossGreen, UITheme.Colors.GlossGreenBot)
		else
			showBanner(tostring(payload.Text), tonumber(payload.Duration) or 3.0, UITheme.Colors.GlossOrange, UITheme.Colors.GlossOrangeBot)
		end
	elseif act == "KrakenSlamTelegraph" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("kraken_roar", nil, 0.06)
		spawnTelegraphRing(payload.Pos, 16, Color3.fromRGB(255, 58, 58), 1.5)
	elseif act == "LightningTelegraph" and typeof(payload.Pos) == "Vector3" then
		showBanner("LIGHTNING SQUALL! WATCH THE DECK!", 2.0, UITheme.Colors.GlossBlue, UITheme.Colors.GlossBlueBot)
		spawnTelegraphRing(payload.Pos, 12, Color3.fromRGB(96, 224, 255), tonumber(payload.Duration) or 2.0)
	elseif act == "LightningStrike" and typeof(payload.Pos) == "Vector3" then
		Sfx.play("thunder_crack", nil, 0.05)
		spawnLightningBolt(payload.Pos)
	elseif act == "RogueWaveStart" then
		local cd = tonumber(payload.Countdown) or 3.2
		waveActive = true
		waveEndAt = os.clock() + cd
		braceBtn.Visible = true
		banner.Visible = true
		local g = bannerFace:FindFirstChildOfClass("UIGradient")
		if g then g.Color = ColorSequence.new(UITheme.Colors.GlossRed, UITheme.Colors.GlossRedBot) end
		if sirenSound then pcall(function() sirenSound:Stop(); sirenSound:Destroy() end) end
		sirenSound = Sfx.play("brace_siren", Workspace, 0.02)
	elseif act == "RogueWaveImpact" then
		waveActive = false
		braceBtn.Visible = false
		setBracing(false)
		if sirenSound then
			pcall(function() sirenSound:Stop(); sirenSound:Destroy() end)
			sirenSound = nil
		end
		Sfx.play("wave_crash", nil, 0.04)
		spawnRogueWaveVisual(tonumber(payload.Side) or 1)
		showBanner("ROGUE WAVE IMPACT!", 1.5, UITheme.Colors.GlossBlue, UITheme.Colors.GlossBlueBot)
	end
end)

RunService.RenderStepped:Connect(function()
	if waveActive then
		local left = math.max(0, waveEndAt - os.clock())
		bannerTitle.Text = string.format("BRACE FOR IMPACT!  %.1fs", left)
	end
end)
