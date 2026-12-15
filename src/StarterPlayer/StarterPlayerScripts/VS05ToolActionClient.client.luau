--!strict
-- VS05ToolActionClient (Track B): Welds Blender 3D tools to RightHand/Right Arm for all players,
-- drives Motor6D procedural animations + VFX + /roblox-sfx verified audio, and handles direct
-- Extinguisher spray onto active fires via VS05_DirectExtinguish.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local ToolsFolder = ReplicatedStorage:WaitForChild("Tools")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local directExtinguishRemote = remotes:WaitForChild("VS05_DirectExtinguish") :: RemoteEvent

local localPlayer = Players.LocalPlayer
Sfx.preload()

local equippedModels: { [Player]: Model } = {}
local baseRightShoulderC0: CFrame? = nil
local spraySound: Sound? = nil
local lastSprayTick = 0
local animUntil = 0
local animKind = ""
local mouseHeld = false

local function findGripPart(char: Model): BasePart?
	return (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
end

local function findRightShoulder(char: Model): Motor6D?
	local upperArm = char:FindFirstChild("RightUpperArm")
	if upperArm then
		local m = upperArm:FindFirstChild("RightShoulder")
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	local torso = char:FindFirstChild("Torso")
	if torso then
		local m = torso:FindFirstChild("Right Shoulder")
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	return nil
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

	-- Orient handle cleanly in RightHand (standing upright, pointing forward -Z)
	local gripOffset = CFrame.new(0, -0.1, -0.25) * CFrame.Angles(math.rad(-75), 0, 0)
	if toolName == "Extinguisher" then
		gripOffset = CFrame.new(0, -0.35, -0.35) * CFrame.Angles(0, 0, 0)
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
		end
	end)
	player.CharacterAdded:Connect(function()
		baseRightShoulderC0 = nil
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
		local pe = model:FindFirstChild("FoamEmitter", true)
		if pe and pe:IsA("ParticleEmitter") then
			pe.Enabled = active
		end
	end
	if active then
		if not spraySound or not spraySound.Parent then
			spraySound = Sfx.play("extinguisher_spray", Workspace, 0.04)
		end
	else
		if spraySound then
			pcall(function()
				spraySound:Stop()
				spraySound:Destroy()
			end)
			spraySound = nil
		end
	end
end

-- Listen to tool action pulses from VS05ToolClient & VS05MiniGameClient
localPlayer:GetAttributeChangedSignal("VS05_ToolPulse"):Connect(function()
	local pulse = localPlayer:GetAttribute("VS05_ToolPulse")
	if type(pulse) ~= "string" or pulse == "" then
		return
	end
	local kind = string.split(pulse, "|")[1]
	animKind = kind
	animUntil = os.clock() + 0.36

	if kind == "Patch" then
		emitLocalToolVfx("ImpactEmitter", 16)
		Sfx.play("hammer_hit", nil, 0.08)
	elseif kind == "Engine" then
		emitLocalToolVfx("ImpactEmitter", 14)
		Sfx.play("wrench_ratchet", nil, 0.08)
	elseif kind == "Electrical" then
		emitLocalToolVfx("ImpactEmitter", 14)
		Sfx.play("breaker_flip", nil, 0.08)
	elseif kind == "Bucket" then
		emitLocalToolVfx("SplashEmitter", 24)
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

	local shoulder = findRightShoulder(char)
	if shoulder then
		if not baseRightShoulderC0 then
			baseRightShoulderC0 = shoulder.C0
		end
		local baseC0 = baseRightShoulderC0 :: CFrame
		if isSpraying then
			local recoil = math.sin(now * 24) * math.rad(3)
			shoulder.C0 = shoulder.C0:Lerp(baseC0 * CFrame.Angles(math.rad(72) + recoil, 0, math.rad(-10)), 0.35)
		elseif now < animUntil then
			local t = 1 - ((animUntil - now) / 0.36)
			local swing = math.sin(t * math.pi)
			if animKind == "Patch" or animKind == "Bucket" then
				shoulder.C0 = shoulder.C0:Lerp(baseC0 * CFrame.Angles(math.rad(105 * swing), 0, 0), 0.45)
			else
				shoulder.C0 = shoulder.C0:Lerp(baseC0 * CFrame.Angles(math.rad(68), math.rad(25 * math.sin(t * math.pi * 2)), 0), 0.4)
			end
		else
			shoulder.C0 = shoulder.C0:Lerp(baseC0, 0.25)
		end
	end
end)
