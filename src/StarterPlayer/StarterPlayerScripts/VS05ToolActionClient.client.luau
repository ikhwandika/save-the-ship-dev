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
Sfx.preload()

local equippedModels: { [Player]: Model } = {}
local cachedTracks: { [string]: AnimationTrack } = {}
local cachedAnimator: Animator? = nil
local spraySound: Sound? = nil
local lastSprayTick = 0
local mouseHeld = false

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
		end)
	end)
	if player.Character then
		equipToolForPlayer(player)
	end
end

for _, p in ipairs(Players:GetPlayers()) do
	hookPlayer(p)
end
Players.PlayerAdded:Connect(hookPlayer)
Players.PlayerRemoving:Connect(function(p: Player)
	clearEquippedTool(p)
end)

local function emitLocalToolVfx(emitterName: string, count: number)
	local model = equippedModels[localPlayer]
	if not model then
		return
	end
	local pe = model:FindFirstChild(emitterName, true)
	if pe and pe:IsA("ParticleEmitter") then
		pe:Emit(count)
	end
end

local function setSprayVfx(active: boolean)
	local model = equippedModels[localPlayer]
	if model then
		local att = model:FindFirstChild("NozzleAttachment", true)
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if active and att and att:IsA("Attachment") and hrp then
			local pos = att.WorldPosition
			att.WorldCFrame = CFrame.lookAt(pos, pos + hrp.CFrame.LookVector * 10)
		end
		local pe = model:FindFirstChild("FoamEmitter", true)
		if pe and pe:IsA("ParticleEmitter") then
			pe.Enabled = active
		end
	end
	if active then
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
	local kind = string.split(pulse, "|")[1]

	if kind == "Patch" then
		local tr = getLocalTrack("Anim_Hammer_Swing")
		if tr then
			tr:Play(0.06, 1, 1.15)
		end
		emitLocalToolVfx("ImpactEmitter", 16)
		Sfx.play("hammer_hit", nil, 0.08)
	elseif kind == "Engine" then
		local tr = getLocalTrack("Anim_Wrench_Crank")
		if tr then
			tr:Play(0.08, 1, 1.1)
		end
		emitLocalToolVfx("ImpactEmitter", 14)
		Sfx.play("wrench_ratchet", nil, 0.08)
	elseif kind == "Electrical" then
		local tr = getLocalTrack("Anim_Wrench_Crank")
		if tr then
			tr:Play(0.08, 1, 1.1)
		end
		emitLocalToolVfx("ImpactEmitter", 14)
		Sfx.play("breaker_flip", nil, 0.08)
	elseif kind == "Bucket" then
		local tr = getLocalTrack("Anim_Bucket_Toss")
		if tr then
			tr:Play(0.06, 1, 1.1)
		end
		local model = equippedModels[localPlayer]
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local att = if model then model:FindFirstChild("SplashAttachment", true) else nil
		if att and att:IsA("Attachment") and hrp then
			local pos = att.WorldPosition
			att.WorldCFrame = CFrame.lookAt(pos, pos + hrp.CFrame.LookVector * 10 + Vector3.new(0, 3, 0))
		end
		emitLocalToolVfx("SplashEmitter", 28)
		Sfx.play("bucket_splash", nil, 0.08)
	elseif kind == "Complete" then
		local sub = string.split(pulse, "|")[2] or ""
		if sub == "Fire" then
			Sfx.play("fire_extinguished")
		elseif sub == "Patch" then
			Sfx.play("leak_sealed")
		elseif sub == "Electrical" then
			Sfx.play("breaker_flip")
		elseif sub == "Engine" then
			Sfx.play("wrench_ratchet")
		end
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
	if not char then
		setSprayVfx(false)
		return
	end
	local tool = localPlayer:GetAttribute("VS05_ActiveTool")
	local isSpraying = (tool == "Extinguisher") and (localPlayer:GetAttribute("VS05_Spraying") == true)
		and (char:GetAttribute("VS01_Ragdolled") ~= true)
	setSprayVfx(isSpraying)

	local now = os.clock()
	if isSpraying and (now - lastSprayTick) >= 0.22 then
		lastSprayTick = now
		directExtinguishRemote:FireServer()
	end
end)
