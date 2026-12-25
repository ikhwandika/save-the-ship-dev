--!strict
-- VS05ToolActionClient (Track B): Welds Blender 3D tools to RightHand/Right Arm for all players,
-- plays full-body Blender R15 Animator tracks (ReplicatedStorage.Animations) + VFX + /roblox-sfx audio,
-- and handles direct Extinguisher spray onto active fires via VS05_DirectExtinguish.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local AssetRegistry = require(Core:WaitForChild("AssetRegistry"))
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local ToolsFolder = AssetRegistry.GetFolder("Assets", "Tools") or ReplicatedStorage:FindFirstChild("Tools")
	if not ToolsFolder then
		warn("[VS05ToolActionClient] Missing Assets.Tools folder in ReplicatedStorage.")
	end

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local directExtinguishRemote = remotes:WaitForChild("VS05_DirectExtinguish") :: RemoteEvent

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	task.spawn(Sfx.preload)

	-- Ambient Ocean Waves + periodic Ship Hull Wood Creak (8-16s) + Ship Fog Horn on departure / [H] key
	task.delay(0.8, function()
		Sfx.play("ocean_waves")
		Sfx.play("ship_horn")
	end)

	task.spawn(function()
		while true do
			task.wait(math.random(8, 16))
			if Workspace:GetAttribute("VS07_PONRActive") == true then
				continue
			end
			local newsGui = playerGui:FindFirstChild("VS07_NewspaperHUD")
			local backdrop = if newsGui then newsGui:FindFirstChild("NewspaperBackdrop") :: Frame? else nil
			if backdrop and backdrop.Visible then
				continue
			end
			local spd = tonumber(Workspace:GetAttribute("VS08_ShipSpeed")) or 0
			if spd > 2 then
				Sfx.play("hull_wood_creak", nil, 0.08)
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.H then
			if localPlayer:GetAttribute("VS02_IsHelmsman") == true or Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
				return
			end
			Sfx.play("ship_horn", nil, 0.04)
		end
	end)

	local equippedModels: { [Player]: Model } = {}
	local cachedTracks: { [string]: AnimationTrack } = {}
	local cachedAnimator: Animator? = nil
	local spraySound: Sound? = nil
	local lastSprayTick = 0
	local lastPulseAt = 0
	local lastElecZapAt = 0
	local mouseHeld = false
	local wasSpraying = false
	local activeLoopTrack: AnimationTrack? = nil
	local activeLoopKind = ""
	local baseFov = 70
	local fireRingGui: BillboardGui? = nil
	local fireRingFill: Frame? = nil
	local fireRingLbl: TextLabel? = nil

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
		local animObj = AssetRegistry.GetAnimation(animName, "Tools")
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
		local slot = player:GetAttribute("VS06_ActiveSlot")
		if slot ~= nil and slot ~= "Tool" then
			return
		end
		local toolName = player:GetAttribute("VS05_ActiveTool")
		if type(toolName) ~= "string" or toolName == "" then
			return
		end
		local char = player.Character
		if not char then
			return
		end
		local gripPart = findGripPart(char)
		if not ToolsFolder then
			return
		end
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

	local playerConns: { [Player]: { RBXScriptConnection } } = {}

	local function disconnectPlayer(player: Player)
		local list = playerConns[player]
		if list then
			for _, conn in ipairs(list) do
				conn:Disconnect()
			end
			playerConns[player] = nil
		end
	end

	local function hookPlayer(player: Player)
		disconnectPlayer(player)
		local conns: { RBXScriptConnection } = {}
		table.insert(conns, player:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(function()
			equipToolForPlayer(player)
			if player == localPlayer then
				localPlayer:SetAttribute("VS05_Spraying", false)
				stopSprayTrack()
			end
		end))
		table.insert(conns, player:GetAttributeChangedSignal("VS06_ActiveSlot"):Connect(function()
			equipToolForPlayer(player)
			if player == localPlayer and player:GetAttribute("VS06_ActiveSlot") ~= "Tool" then
				localPlayer:SetAttribute("VS05_Spraying", false)
				stopSprayTrack()
			end
		end))
		table.insert(conns, player.CharacterAdded:Connect(function()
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
		end))
		playerConns[player] = conns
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
		disconnectPlayer(p)
		clearEquippedTool(p)
	end)

	local function getLocalRootPart(): BasePart?
		local char = localPlayer.Character
		return if char then (char:FindFirstChild("HumanoidRootPart") :: BasePart?) else nil
	end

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
				spraySound = Sfx.play("extinguisher_spray", getLocalRootPart() or Workspace, 0.04)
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

	local activeWrenchLoop: Sound? = nil
	local function stopWrenchLoop()
		if activeWrenchLoop then
			pcall(function()
				activeWrenchLoop:Stop()
				activeWrenchLoop:Destroy()
			end)
			activeWrenchLoop = nil
		end
	end

	localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(function()
		local kind = localPlayer:GetAttribute("VS05_RepairLoop")
		local k = if type(kind) == "string" then kind else ""
		if k == activeLoopKind then
			return
		end
		if activeLoopTrack and activeLoopTrack.IsPlaying then
			activeLoopTrack:Stop(0.08)
		end
		activeLoopTrack = nil
		stopWrenchLoop()
		activeLoopKind = k
		if k == "" then
			return
		end
		local animName = if k == "Patch"
			then "Anim_Hammer_Swing"
			elseif k == "Engine" or k == "Electrical" or k == "Pump" then "Anim_Wrench_Crank"
			else ""
		if animName ~= "" then
			local tr = getLocalTrack(animName)
			if tr then
				tr.Looped = true
				tr:Play(0.08, 1, if k == "Patch" then 0.85 else 1.05)
				activeLoopTrack = tr
			end
		end
		-- Start wrench ratchet loop IMMEDIATELY on Engine repair (direct Sound avoids Sfx Debris:AddItem 4.6s cutoff!)
		if k == "Engine" then
			local s = Instance.new("Sound")
			s.Name = "VS05_WrenchLoop"
			s.SoundId = "rbxassetid://9118046160"
			s.Looped = true
			s.Volume = 0.28
			s.Parent = Workspace
			s:Play()
			activeWrenchLoop = s
		end
	end)

	localPlayer:GetAttributeChangedSignal("VS05_ToolPulse"):Connect(function()
		local pulse = localPlayer:GetAttribute("VS05_ToolPulse")
		if type(pulse) ~= "string" or pulse == "" then
			return
		end
		local parts = string.split(pulse, "|")
		local kind = parts[1]

		if kind == "Miss" then
			stopWrenchLoop()
			local sub = parts[2] or ""
			if sub == "Electrical" then
				Sfx.play("breaker_flip", nil, 0.14)
			elseif sub == "Patch" then
				Sfx.play("bucket_splash", nil, 0.12)
			end
			return
		end

		if kind == "Complete" then
			stopWrenchLoop()
			local sub = parts[2] or ""
			local root = getLocalRootPart()
			if sub == "Fire" then
				Sfx.play("fire_extinguished", root)
			elseif sub == "Patch" then
				Sfx.play("leak_sealed", root)
			elseif sub == "Electrical" then
				Sfx.play("breaker_flip", root)
			end
			return
		end

		local now = os.clock()
		if now - lastPulseAt < 0.12 then
			return
		end
		lastPulseAt = now
		local root = getLocalRootPart()

		if kind == "Patch" then
			local tr = getLocalTrack("Anim_Hammer_Swing")
			if tr then
				if tr.IsPlaying then tr:Stop(0.02) end
				tr:Play(0.04, 1, 1.22)
			end
			if localImpactEmitter then
				localImpactEmitter:Emit(16)
			end
			Sfx.play("hammer_hit", root, 0.08)
		elseif kind == "Engine" then
			local tr = getLocalTrack("Anim_Wrench_Crank")
			if tr then
				if not tr.IsPlaying then
					tr:Play(0.06, 1, 1.05)
				end
			end
			if localImpactEmitter then
				localImpactEmitter:Emit(14)
			end
		elseif kind == "Electrical" then
			local tr = getLocalTrack("Anim_Wrench_Crank")
			if tr then
				if not tr.IsPlaying then
					tr:Play(0.06, 1, 1.05)
				end
			end
			if localImpactEmitter then
				localImpactEmitter:Emit(14)
			end
			Sfx.play("breaker_flip", root, 0.08)
		elseif kind == "Pump" then
			local tr = getLocalTrack("Anim_Wrench_Crank")
			if tr then
				if not tr.IsPlaying then
					tr:Play(0.06, 1, 1.05)
				end
			end
			Sfx.play("wrench_ratchet", root, 0.08)
		elseif kind == "Fire" then
			local tr = getLocalTrack("Anim_Extinguisher_Spray")
			if tr then
				if not tr.IsPlaying then
					tr:Play(0.08, 1, 1.08)
				end
			end
			if localFoamEmitter then
				localFoamEmitter:Emit(18)
			end
		elseif kind == "Bucket" then
			local tr = getLocalTrack("Anim_Bucket_Toss")
			if tr then
				if tr.IsPlaying then tr:Stop(0.02) end
				tr:Play(0.05, 1, 1.18)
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
			Sfx.play("bucket_splash", root, 0.08)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if (localPlayer:GetAttribute("VS06_ActiveSlot") or "Tool") ~= "Tool"
			or localPlayer:GetAttribute("VS02_IsHelmsman") == true
			or UIManager.IsAnyModalOpen()
			or tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
			or localPlayer:GetAttribute("VS07_InLifeboat") == true
			or localPlayer:GetAttribute("VS07_CutsceneActive") == true
		then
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
			if mouseHeld or localPlayer:GetAttribute("VS05_Spraying") == true then
				mouseHeld = false
				localPlayer:SetAttribute("VS05_Spraying", false)
			end
		end
	end)

	local function updateFire3DRing(active: boolean, char: Model?)
		if not active or not char then
			if fireRingGui then
				fireRingGui.Enabled = false
			end
			return
		end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return
		end
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		local colliders = vessel and vessel:FindFirstChild("Colliders")
		local bestPart: BasePart? = nil
		local bestDist = 24
		if colliders then
			for _, name in ipairs({ "Col_EngineBoiler", "Col_ElectricalPanel", "Col_BilgePump" }) do
				local p = colliders:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					local flame = p:FindFirstChild("FireFlame")
					if flame and flame:IsA("ParticleEmitter") and flame.Enabled then
						local d = (hrp.Position - p.Position).Magnitude
						if d < bestDist then
							bestDist = d
							bestPart = p
						end
					end
				end
			end
		end
		if not bestPart then
			if fireRingGui then
				fireRingGui.Enabled = false
			end
			return
		end
		if not fireRingGui or not fireRingGui.Parent then
			local worldTpl = playerGui:FindFirstChild("STS_WorldTemplates")
			local tpl = if worldTpl then worldTpl:FindFirstChild("FireProgressBillboard") else nil
			if not (tpl and tpl:IsA("BillboardGui")) then return end
			local bb = tpl:Clone()
			bb.Name = "VS05_FireProgress3DRing"
			local bg = bb:WaitForChild("Bg") :: Frame
			local fill = bg:WaitForChild("Fill") :: Frame
			local lbl = bg:WaitForChild("Label") :: TextLabel
			lbl.Text = Localization.T("FOAM_PCT", 0)
			fireRingGui = bb
			fireRingFill = fill
			fireRingLbl = lbl
		end
		if fireRingGui then
			fireRingGui.Adornee = bestPart
			fireRingGui.Parent = bestPart
			fireRingGui.Enabled = true
		end
		local pct = tonumber(bestPart:GetAttribute("VS05_FireProgress")) or 0
		if fireRingFill then
			fireRingFill.Size = UDim2.fromScale(math.clamp(pct / 100, 0, 1), 1)
		end
		if fireRingLbl then
			fireRingLbl.Text = Localization.T("FOAM_PCT", math.floor(pct))
		end
	end

	RunService.RenderStepped:Connect(function(dt: number)
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local tool = localPlayer:GetAttribute("VS05_ActiveTool")
		local slotIsTool = (localPlayer:GetAttribute("VS06_ActiveSlot") or "Tool") == "Tool"
		local isSpraying = slotIsTool and (char ~= nil) and (hum ~= nil and hum.Health > 0) and (tool == "Extinguisher")
			and (localPlayer:GetAttribute("VS05_Spraying") == true)
			and (char:GetAttribute("VS01_Ragdolled") ~= true)
			and (localPlayer:GetAttribute("VS02_IsHelmsman") ~= true)
			and (localPlayer:GetAttribute("VS07_InLifeboat") ~= true)
			and (localPlayer:GetAttribute("VS07_CutsceneActive") ~= true)
			and (tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") == "")
			and (not UIManager.IsAnyModalOpen())

		if not isSpraying and localPlayer:GetAttribute("VS05_Spraying") == true then
			mouseHeld = false
			localPlayer:SetAttribute("VS05_Spraying", false)
		end

		-- Systemic Combo #1: Electrified Bilge Water light slapstick zap
		if char and Workspace:GetAttribute("VS05_ElectrifiedWater") == true then
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hrp and hum:GetState() == Enum.HumanoidStateType.Swimming then
				local now = os.clock()
				if now - lastElecZapAt >= 2.4 then
					lastElecZapAt = now
					Sfx.play("breaker_flip", nil, 0.15)
					localPlayer:SetAttribute("VS05_ElecZapUntil", now + 0.25)
					hrp.AssemblyLinearVelocity += Vector3.new(0, 18, 0)
				end
			end
		end

		-- Smooth Over-the-Shoulder FOV zoom ONLY while spraying Extinguisher via CameraInputController
		if slotIsTool and isSpraying then
			CameraInputController.SetFOVLayer("ToolAction", 20, 58)
		else
			CameraInputController.ClearFOVLayer("ToolAction")
		end

		if not isSpraying and not wasSpraying then
			return
		end

		wasSpraying = isSpraying
		setSprayVfx(isSpraying)
		updateFire3DRing(isSpraying, char)

		if isSpraying then
			local now = os.clock()
			if (now - lastSprayTick) >= 0.22 then
				lastSprayTick = now
				directExtinguishRemote:FireServer()
			end
		end
	end)

end

return Controller
