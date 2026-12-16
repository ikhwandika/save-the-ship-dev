--!strict
-- VS05ToolActionClient (Track B): Welds Blender 3D tools to RightHand/Right Arm for all players,
-- plays full-body Blender R15 Animator tracks (ReplicatedStorage.Animations) + VFX + /roblox-sfx audio,
-- and handles direct Extinguisher spray onto active fires via VS05_DirectExtinguish.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local ToolsFolder = ReplicatedStorage:WaitForChild("Tools")
local AnimsFolder = ReplicatedStorage:WaitForChild("Animations")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local directExtinguishRemote = remotes:WaitForChild("VS05_DirectExtinguish") :: RemoteEvent

local localPlayer = Players.LocalPlayer
task.spawn(Sfx.preload)

local equippedModels: { [Player]: Model } = {}
local cachedTracks: { [string]: AnimationTrack } = {}
local cachedAnimator: Animator? = nil
local spraySound: Sound? = nil
local lastSprayTick = 0
local lastPulseAt = 0
local mouseHeld = false
local wasSpraying = false

-- Cached local tool VFX/attachments (avoids FindFirstChild(..., true) in RenderStepped)
local localFoamEmitter: ParticleEmitter? = nil
local localNozzleAtt: Attachment? = nil
local localSplashEmitter: ParticleEmitter? = nil
local localSplashAtt: Attachment? = nil
local localImpactEmitter: ParticleEmitter? = nil

local ALL_ANIM_NAMES = {
	"Anim_Extinguisher_Spray",
	"Anim_Hammer_Swing",
	"Anim_Wrench_Crank",
	"Anim_Bucket_Toss",
}

local function getLocalTrack(animName: string): AnimationTrack?
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local animator = if hum then hum:FindFirstChildOfClass("Animator") else nil
	if not animator then
		return nil
	end
	if cachedAnimator ~= animator then
		cachedAnimator = animator
		table.clear(cachedTracks)
	end
	if cachedTracks[animName] then
		return cachedTracks[animName]
	end
	local animObj = AnimsFolder:FindFirstChild(animName)
	if not (animObj and animObj:IsA("Animation")) then
		return nil
	end
	local ok, track = pcall(function()
		return animator:LoadAnimation(animObj)
	end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		cachedTracks[animName] = track
		return track
	end
	return nil
end

local function prewarmAnimations()
	task.spawn(function()
		for _, name in ipairs(ALL_ANIM_NAMES) do
			getLocalTrack(name)
		end
	end)
end

local function stopSprayTrack()
	local tr = cachedTracks["Anim_Extinguisher_Spray"]
	if tr and tr.IsPlaying then
		tr:Stop(0.12)
	end
end

local function findGripPart(char: Model): BasePart?
	return (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
end

local function clearEquippedTool(player: Player)
	local old = equippedModels[player]
	if old then
		old:Destroy()
		equippedModels[player] = nil
	end
	if player == localPlayer then
		localFoamEmitter = nil
		localNozzleAtt = nil
		localSplashEmitter = nil
		localSplashAtt = nil
		localImpactEmitter = nil
	end
end

local function equipToolForPlayer(player: Player)
	clearEquippedTool(player)
	local toolName = player:GetAttribute("VS05_ActiveTool")
	if type(toolName) ~= "string" or toolName == "" then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local gripPart = findGripPart(char)
	local template = ToolsFolder:FindFirstChild(toolName)
	if not (gripPart and template and template:IsA("Model")) then
		return
	end

	local clone = template:Clone()
	clone.Name = "Equipped3DTool_" .. toolName
	local handle = clone.PrimaryPart
	if not handle then
		clone:Destroy()
		return
	end

	local gripOffset = CFrame.new(0, -0.1, -0.25) * CFrame.Angles(math.rad(-75), 0, 0)
	if toolName == "Extinguisher" then
		gripOffset = CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(75), 0, 0)
	elseif toolName == "Bucket" then
		gripOffset = CFrame.new(0, -0.15, 0)
	end

	clone:PivotTo(gripPart.CFrame * gripOffset)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = gripPart
	weld.Part1 = handle
	weld.Parent = handle
	clone.Parent = char
	equippedModels[player] = clone

	if player == localPlayer then
		local noz = clone:FindFirstChild("NozzleAttachment", true)
		if noz and noz:IsA("Attachment") then
			localNozzleAtt = noz
		end
		local foam = clone:FindFirstChild("FoamEmitter", true)
		if foam and foam:IsA("ParticleEmitter") then
			localFoamEmitter = foam
		end
		local splAtt = clone:FindFirstChild("SplashAttachment", true)
		if splAtt and splAtt:IsA("Attachment") then
			localSplashAtt = splAtt
		end
		local spl = clone:FindFirstChild("SplashEmitter", true)
		if spl and spl:IsA("ParticleEmitter") then
			localSplashEmitter = spl
		end
		local imp = clone:FindFirstChild("ImpactEmitter", true)
		if imp and imp:IsA("ParticleEmitter") then
			localImpactEmitter = imp
		end
	end
end

local function hookPlayer(player: Player)
	player:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(function()
		equipToolForPlayer(player)
		if player == localPlayer then
			localPlayer:SetAttribute("VS05_Spraying", false)
			stopSprayTrack()
		end
	end)
	player.CharacterAdded:Connect(function()
		if player == localPlayer then
			cachedAnimator = nil
			table.clear(cachedTracks)
		end
		task.defer(function()
			equipToolForPlayer(player)
			if player == localPlayer then
				prewarmAnimations()
			end
		end)
	end)
	if player.Character then
		equipToolForPlayer(player)
		if player == localPlayer then
			prewarmAnimations()
		end
	end
end

for _, p in ipairs(Players:GetPlayers()) do
	hookPlayer(p)
end
Players.PlayerAdded:Connect(hookPlayer)
Players.PlayerRemoving:Connect(function(p: Player)
	clearEquippedTool(p)
end)

local function setSprayVfx(active: boolean)
	if localFoamEmitter and localFoamEmitter.Enabled ~= active then
		localFoamEmitter.Enabled = active
	end
	if active then
		if localNozzleAtt then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				local pos = localNozzleAtt.WorldPosition
				localNozzleAtt.WorldCFrame = CFrame.lookAt(pos, pos + hrp.CFrame.LookVector * 10)
			end
		end
		local tr = getLocalTrack("Anim_Extinguisher_Spray")
		if tr and not tr.IsPlaying then
			tr:Play(0.1)
		end
		if not spraySound or not spraySound.Parent then
			spraySound = Sfx.play("extinguisher_spray", Workspace, 0.04)
		end
	else
		stopSprayTrack()
		if spraySound then
			pcall(function()
				spraySound:Stop()
				spraySound:Destroy()
			end)
			spraySound = nil
		end
	end
end

localPlayer:GetAttributeChangedSignal("VS05_ToolPulse"):Connect(function()
	local pulse = localPlayer:GetAttribute("VS05_ToolPulse")
	if type(pulse) ~= "string" or pulse == "" then
		return
	end
	local parts = string.split(pulse, "|")
	local kind = parts[1]

	if kind == "Complete" then
		local sub = parts[2] or ""
		if sub == "Fire" then
			Sfx.play("fire_extinguished")
		elseif sub == "Patch" then
			Sfx.play("leak_sealed")
		elseif sub == "Electrical" then
			Sfx.play("breaker_flip")
		elseif sub == "Engine" then
			Sfx.play("wrench_ratchet")
		end
		return
	end

	local now = os.clock()
	if now - lastPulseAt < 0.12 then
		return
	end
	lastPulseAt = now

	if kind == "Patch" then
		local tr = getLocalTrack("Anim_Hammer_Swing")
		if tr then
			tr:Play(0.06, 1, 1.15)
		end
		if localImpactEmitter then
			localImpactEmitter:Emit(16)
		end
		Sfx.play("hammer_hit", nil, 0.08)
	elseif kind == "Engine" then
		local tr = getLocalTrack("Anim_Wrench_Crank")
		if tr then
			tr:Play(0.08, 1, 1.1)
		end
		if localImpactEmitter then
			localImpactEmitter:Emit(14)
		end
		Sfx.play("wrench_ratchet", nil, 0.08)
	elseif kind == "Electrical" then
		local tr = getLocalTrack("Anim_Wrench_Crank")
		if tr then
			tr:Play(0.08, 1, 1.1)
		end
		if localImpactEmitter then
			localImpactEmitter:Emit(14)
		end
		Sfx.play("breaker_flip", nil, 0.08)
	elseif kind == "Pump" then
		local tr = getLocalTrack("Anim_Wrench_Crank")
		if tr then
			tr:Play(0.08, 1, 1.1)
		end
		Sfx.play("wrench_ratchet", nil, 0.08)
	elseif kind == "Fire" then
		local tr = getLocalTrack("Anim_Extinguisher_Spray")
		if tr then
			tr:Play(0.06, 1, 1.1)
		end
		if localFoamEmitter then
			localFoamEmitter:Emit(18)
		end
		Sfx.play("extinguisher_spray", nil, 0.08)
	elseif kind == "Bucket" then
		local tr = getLocalTrack("Anim_Bucket_Toss")
		if tr then
			tr:Play(0.06, 1, 1.1)
		end
		if localSplashAtt then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				local pos = localSplashAtt.WorldPosition
				localSplashAtt.WorldCFrame = CFrame.lookAt(pos, pos + hrp.CFrame.LookVector * 10 + Vector3.new(0, 3, 0))
			end
		end
		if localSplashEmitter then
			localSplashEmitter:Emit(28)
		end
		Sfx.play("bucket_splash", nil, 0.08)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if localPlayer:GetAttribute("VS05_ActiveTool") == "Extinguisher" then
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F then
			mouseHeld = true
			localPlayer:SetAttribute("VS05_Spraying", true)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F then
		if mouseHeld then
			mouseHeld = false
			localPlayer:SetAttribute("VS05_Spraying", false)
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local char = localPlayer.Character
	local tool = localPlayer:GetAttribute("VS05_ActiveTool")
	local isSpraying = (char ~= nil) and (tool == "Extinguisher")
		and (localPlayer:GetAttribute("VS05_Spraying") == true)
		and (char:GetAttribute("VS01_Ragdolled") ~= true)

	if not isSpraying and not wasSpraying then
		return
	end

	wasSpraying = isSpraying
	setSprayVfx(isSpraying)

	if isSpraying then
		local now = os.clock()
		if (now - lastSprayTick) >= 0.22 then
			lastSprayTick = now
			directExtinguishRemote:FireServer()
		end
	end
end)
