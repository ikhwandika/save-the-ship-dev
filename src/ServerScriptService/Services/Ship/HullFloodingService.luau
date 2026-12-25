--!strict
-- HullFloodingService (VS-03): Server-authoritative 2-stage progressive flooding (0-100%),
-- hull breach patching, Bilge Pump drainage, Bucket bailing, and wet-floor slip trigger (GDI-L2-Q04, L2-Q05).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared:WaitForChild("Core"):WaitForChild("AssetRegistry"))
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DifficultyConfig = require(Shared:WaitForChild("Config"):WaitForChild("DifficultyConfig"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local SectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))
local SoundBank = require(Shared:WaitForChild("Audio"):WaitForChild("SoundBank"))
local MiniGameService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("MiniGameService"))
local ToolRoleService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ToolRoleService"))

local HullFloodingService = {}
local _activeCrewCountProvider: (() -> number)? = nil

local function getActiveCrewCount(): number
	if _activeCrewCountProvider then
		return math.max(1, _activeCrewCountProvider())
	end
	return math.max(1, #Players:GetPlayers())
end

function HullFloodingService.SetActiveCrewCountProvider(provider: (() -> number)?)
	_activeCrewCountProvider = provider
end

export type FloodState = {
	WaterLevel: number,
	ActiveBreaches: number,
	PumpActive: boolean,
	PumpTimeLeft: number,
	FloodCritical: boolean,
	ListBias: number,
}

type BreachEntry = {
	Part: BasePart,
	Prompt: ProximityPrompt,
	Emitter: ParticleEmitter?,
	Jet: ParticleEmitter?,
	JetSound: Sound?,
	Plank: BasePart?,
	Sign: BillboardGui?,
	Active: boolean,
}

type WaterVolEntry = {
	Part: BasePart,
	Weld: Weld,
	BaseX: number,
	BaseZSize: number,
	BaseZOffset: number,
}

local _breaches: { BreachEntry } = {}
local _waterVolumes: { WaterVolEntry } = {}
local _pumpPrompt: ProximityPrompt? = nil
local _pumpLight: BasePart? = nil

local _waterLevel = 0
local _pumpTimeLeft = 0
local _pumpBlocked = false
local _pumpBlockReason = ""
local _lastBailAt: { [Player]: number } = {}
local _lastLeakTestAt: { [Player]: number } = {}
local _lastSlipAt: { [Player]: number } = {}

local function countActiveBreaches(): number
	local n = 0
	for _, b in ipairs(_breaches) do
		if b.Active then
			n += 1
		end
	end
	return n
end

local function setBreachVisual(entry: BreachEntry, active: boolean, showPlank: boolean?)
	entry.Active = active
	entry.Part.Transparency = if active then 0.08 else 1
	entry.Prompt.Enabled = active
	if entry.Emitter then
		entry.Emitter.Enabled = active
	end
	if entry.Jet then
		entry.Jet.Enabled = active
	end
	if entry.JetSound then
		if active and not entry.JetSound.IsPlaying then
			entry.JetSound:Play()
		elseif not active and entry.JetSound.IsPlaying then
			entry.JetSound:Stop()
		end
	end
	if entry.Plank then
		entry.Plank.Transparency = if (not active and showPlank == true) then 0 else 1
	end
	if entry.Sign then
		entry.Sign.Enabled = active
	end
end

local _pumpPointLight: PointLight? = nil
local _lastPumpVisualKey: string? = nil

local function updatePumpVisuals(force: boolean?)
	local active = _pumpTimeLeft > 0
	local stateKey = string.format("%s|%s|%s", tostring(_pumpBlocked), tostring(active), _pumpBlockReason)
	if not force and stateKey == _lastPumpVisualKey then
		return
	end
	_lastPumpVisualKey = stateKey

	if _pumpPrompt then
		if _pumpBlocked then
			_pumpPrompt.ActionText = "Pump Blocked"
			_pumpPrompt.ObjectText = if _pumpBlockReason ~= "" then _pumpBlockReason else "Bilge Pump (Blocked)"
			_pumpPrompt.Enabled = false
		else
			_pumpPrompt.ObjectText = "Bilge Pump"
			_pumpPrompt.ActionText = if active then "Bilge Pump Running" else "Start Bilge Pump"
			_pumpPrompt.Enabled = not active
		end
	end
	if _pumpLight then
		local col = if _pumpBlocked
			then Color3.fromRGB(140, 82, 42)
			elseif active then Color3.fromRGB(64, 224, 128)
			else Color3.fromRGB(235, 72, 62)
		_pumpLight.Color = col
		if not _pumpPointLight or _pumpPointLight.Parent ~= _pumpLight then
			_pumpPointLight = _pumpLight:FindFirstChildOfClass("PointLight")
		end
		if _pumpPointLight then
			_pumpPointLight.Color = col
		end
	end
end

function HullFloodingService.SetPumpBlocked(blocked: boolean, reason: string?)
	local nextReason = reason or ""
	if _pumpBlocked == blocked and _pumpBlockReason == nextReason then
		return
	end
	_pumpBlocked = blocked
	_pumpBlockReason = nextReason
	Workspace:SetAttribute("VS03_PumpBlocked", blocked)
	Workspace:SetAttribute("VS03_PumpBlockReason", nextReason)
	if blocked then
		if _pumpTimeLeft > 0 then
			_pumpTimeLeft = 0
		end
		MiniGameService.ClearStation("Pump_Bilge")
	end
	updatePumpVisuals()
end

local _lastVisualWaterLevel = -1

local function updateWaterVisual()
	if #_waterVolumes == 0 then
		return
	end
	if math.abs(_waterLevel - _lastVisualWaterLevel) < 0.25 then
		return
	end
	_lastVisualWaterLevel = _waterLevel
	if _waterLevel <= 0.5 then
		for _, v in ipairs(_waterVolumes) do
			if v.Part.Parent then
				v.Part.Transparency = 1
			end
		end
		return
	end
	local surfaceY = -2.45 + (_waterLevel / 100) * 13.0
	for _, v in ipairs(_waterVolumes) do
		if v.Part.Parent and v.Weld.Parent then
			v.Part.Transparency = 0.32
			v.Part.Size = Vector3.new(v.BaseX, 0.15, v.BaseZSize)
			v.Weld.C0 = CFrame.new(0, surfaceY, v.BaseZOffset)
		end
	end
end

function HullFloodingService.Init(_remotesFolder: Folder?)
	local bailRemote = Net.GetEvent(Net.Events.VS03_RequestBucketBail)
	local leakTestRemote = Net.GetEvent(Net.Events.VS03_RequestTestLeak)

	bailRemote.OnServerEvent:Connect(function(player: Player)
		local ph = workspace:GetAttribute("VS08_VoyagePhase")
		if ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "ARRIVED" or workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true then
			return
		end
		if _waterLevel < ShipConfig.BucketBailMinWater then
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hum or hum.Health <= 0 or (char and char:GetAttribute("VS01_Ragdolled") == true) then
			return
		end
		if hrp and hrp:IsA("BasePart") then
			local shipModel = Workspace:FindFirstChild("SaveTheShip_Vessel")
			local hullRoot = if shipModel then shipModel:FindFirstChild("HullRoot") else nil
			if hullRoot and hullRoot:IsA("BasePart") and (hrp.Position - hullRoot.Position).Magnitude > 85 then
				return
			end
		end
		local now = os.clock()
		if now - (_lastBailAt[player] or 0) < ShipConfig.BucketBailCooldownSec then
			return
		end
		_lastBailAt[player] = now
		if player:GetAttribute("VS06_ActiveSlot") ~= "Tool" or ToolRoleService.GetPlayerTool(player) ~= "Bucket" then
			return
		end
		local bailAmt = ShipConfig.BucketBailAmount * 2
		if player:GetAttribute("GP_MasterToolbelt") == true then
			bailAmt *= 1.15
		end
		_waterLevel = math.max(0, _waterLevel - bailAmt)
		updateWaterVisual()
	end)

	leakTestRemote.OnServerEvent:Connect(function(player: Player)
		if not FeatureFlags.IsDevAuthorized(player) then
			return
		end
		local now = os.clock()
		if now - (_lastLeakTestAt[player] or 0) < ShipConfig.RemoteCooldownSec then
			return
		end
		_lastLeakTestAt[player] = now
		HullFloodingService.SpawnBreach()
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_lastBailAt[player] = nil
		_lastLeakTestAt[player] = nil
		_lastSlipAt[player] = nil
	end)
end

function HullFloodingService.AttachVessel(vessel: Model)
	table.clear(_breaches)
	table.clear(_waterVolumes)
	_pumpPrompt = nil
	_pumpLight = nil

	local breachFolder = vessel:FindFirstChild("BreachPoints")
	if breachFolder then
		for _, child in ipairs(breachFolder:GetChildren()) do
			if child:IsA("BasePart") then
				for _, old in ipairs(child:GetChildren()) do
					if (old:IsA("ProximityPrompt") and old.Name == "PatchPrompt")
						or old.Name == "LeakJet"
						or old.Name == "LeakJetSound"
						or old.Name == "PatchPlank"
					then
						old:Destroy()
					end
				end
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "PatchPrompt"
				prompt.KeyboardKeyCode = Enum.KeyCode.E
				prompt.ActionText = "Patch Breach"
				prompt.ObjectText = "Hull Leak"
				prompt.HoldDuration = 0.2
				prompt.MaxActivationDistance = 16
				prompt.RequiresLineOfSight = false
				prompt.Enabled = false
				prompt.Parent = child

				local jet = Instance.new("ParticleEmitter")
				jet.Name = "LeakJet"
				jet.Texture = "rbxasset://textures/particles/smoke_main.dds"
				jet.Color = ColorSequence.new(Color3.fromRGB(215, 244, 255), Color3.fromRGB(64, 178, 245))
				jet.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1.8) })
				jet.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.9) })
				jet.LightEmission = 0.12
				jet.Drag = 1.5
				jet.Lifetime = NumberRange.new(0.35, 0.65)
				jet.Rate = 30
				jet.Speed = NumberRange.new(14, 22)
				jet.SpreadAngle = Vector2.new(14, 14)
				jet.Acceleration = Vector3.new(0, -24, 0)
				jet.EmissionDirection = Enum.NormalId.Front
				jet.Enabled = false
				jet.Parent = child

				local plankTpl = AssetRegistry.GetAsset("PatchPlank", "Ships")
				local plank: BasePart? = nil
				if plankTpl and plankTpl:IsA("BasePart") then
					local pClone = plankTpl:Clone()
					pClone.Name = "PatchPlank"
					pClone.Transparency = 1
					pClone.CFrame = child.CFrame * CFrame.new(0, 0, -0.25) * CFrame.Angles(0, 0, math.rad(6))
					pClone.Parent = child
					local pw = Instance.new("WeldConstraint")
					pw.Part0 = child
					pw.Part1 = pClone
					pw.Parent = pClone
					plank = pClone
				else
					warn("[HullFloodingService] Missing template ReplicatedStorage.Assets.ShipProps.PatchPlank")
				end

				local jetSound = Instance.new("Sound")
				jetSound.Name = "LeakJetSound"
				local lkEntry = SoundBank["leak_jet"]
				jetSound.SoundId = if lkEntry then ("rbxassetid://" .. tostring(lkEntry.id)) else ""
				jetSound.Volume = if lkEntry then lkEntry.volume else 0.45
				jetSound.Looped = true
				jetSound.RollOffMode = Enum.RollOffMode.InverseTapered
				jetSound.RollOffMinDistance = 5
				jetSound.RollOffMaxDistance = 36
				jetSound.Parent = child

				local entry: BreachEntry = {
					Part = child,
					Prompt = prompt,
					Emitter = child:FindFirstChild("LeakSpray") :: ParticleEmitter?,
					Jet = jet,
					JetSound = jetSound,
					Plank = plank,
					Sign = child:FindFirstChild("LeakSign") :: BillboardGui?,
					Active = false,
				}
				local sid = "Patch_" .. child.Name
				MiniGameService.RegisterStation(sid, "Patch", child, function()
					setBreachVisual(entry, false, true)
					if Workspace:GetAttribute("VS08_OnboardingPatchDone") ~= true then
						Workspace:SetAttribute("VS08_OnboardingPatchDone", true)
					end
				end)
				prompt.Triggered:Connect(function(player: Player)
					if entry.Active then
						MiniGameService.OpenForPlayer(player, sid)
					end
				end)
				table.insert(_breaches, entry)
			end
		end
	end

	local waterFolder = vessel:FindFirstChild("FloodWaterVolumes")
	if waterFolder then
		for _, child in ipairs(waterFolder:GetChildren()) do
			local weld = child:FindFirstChild("WaterWeld")
			if child:IsA("BasePart") and weld and weld:IsA("Weld") then
				table.insert(_waterVolumes, {
					Part = child,
					Weld = weld,
					BaseX = (child:GetAttribute("BaseX") :: number?) or 44,
					BaseZSize = (child:GetAttribute("BaseZSize") :: number?) or 76,
					BaseZOffset = (child:GetAttribute("BaseZOffset") :: number?) or 4,
				})
			end
		end
	end

	local colliders = vessel:FindFirstChild("Colliders")
	local pump = if colliders then colliders:FindFirstChild("Col_BilgePump") else nil
	if pump and pump:IsA("BasePart") then
		for _, old in ipairs(pump:GetChildren()) do
			if old.Name == "PumpPrompt" or old.Name == "PumpStatusLight" then
				old:Destroy()
			end
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PumpPrompt"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.ActionText = "Start Bilge Pump"
		prompt.ObjectText = "Bilge Pump"
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Parent = pump
		MiniGameService.RegisterStation("Pump_Bilge", "Pump", pump, function()
			if not _pumpBlocked and _pumpTimeLeft <= 0 then
				_pumpTimeLeft = ShipConfig.PumpRunDurationSec
				updatePumpVisuals()
			end
		end)
		prompt.Triggered:Connect(function(player: Player)
			if not _pumpBlocked and _pumpTimeLeft <= 0 then
				MiniGameService.OpenForPlayer(player, "Pump_Bilge")
			end
		end)
		_pumpPrompt = prompt

		local lightTpl = AssetRegistry.GetAsset("PumpStatusLight", "Ships")
		if lightTpl and lightTpl:IsA("BasePart") then
			local light = lightTpl:Clone()
			light.Name = "PumpStatusLight"
			light.CFrame = pump.CFrame * CFrame.new(0, 4.2, 0)
			light.Parent = pump
			local w = Instance.new("WeldConstraint")
			w.Part0 = pump
			w.Part1 = light
			w.Parent = light
			_pumpLight = light
		else
			warn("[HullFloodingService] Missing template ReplicatedStorage.Assets.ShipProps.PumpStatusLight")
		end
	end

	updateWaterVisual()
	updatePumpVisuals()
end

function HullFloodingService.Reset()
	_waterLevel = 0
	_lastVisualWaterLevel = -1
	_pumpTimeLeft = 0
	_pumpBlocked = false
	_pumpBlockReason = ""
	table.clear(_lastSlipAt)
	for _, entry in ipairs(_breaches) do
		setBreachVisual(entry, false)
	end
	Workspace:SetAttribute("VS08_OnboardingPatchDone", false)
	Workspace:SetAttribute("VS03_ActiveBreachCount", 0)
	Workspace:SetAttribute("VS03_WaterLevel", 0)
	Workspace:SetAttribute("VS03_PumpBlocked", false)
	Workspace:SetAttribute("VS03_PumpBlockReason", "")
	updateWaterVisual()
	updatePumpVisuals()
end

function HullFloodingService.PrepareNextSector()
	_pumpTimeLeft = 0
	_pumpBlocked = false
	_pumpBlockReason = ""
	_waterLevel = math.min(_waterLevel, 85)
	table.clear(_lastSlipAt)
	for _, entry in ipairs(_breaches) do
		setBreachVisual(entry, false)
	end
	Workspace:SetAttribute("VS03_ActiveBreachCount", 0)
	Workspace:SetAttribute("VS03_WaterLevel", math.floor(_waterLevel + 0.5))
	Workspace:SetAttribute("VS03_PumpBlocked", false)
	Workspace:SetAttribute("VS03_PumpBlockReason", "")
	updateWaterVisual()
	updatePumpVisuals()
end

function HullFloodingService.ClearBreachesForPONR()
	_pumpTimeLeft = 0
	_pumpBlocked = true
	_pumpBlockReason = "Evacuating"
	for _, entry in ipairs(_breaches) do
		setBreachVisual(entry, false)
	end
	Workspace:SetAttribute("VS03_ActiveBreachCount", 0)
	Workspace:SetAttribute("VS03_PumpBlocked", true)
	Workspace:SetAttribute("VS03_PumpBlockReason", "Evacuating")
	updatePumpVisuals()
end

function HullFloodingService.GetWaterLevel(): number
	return _waterLevel
end

function HullFloodingService.DrainAmount(pct: number)
	_waterLevel = math.max(0, _waterLevel - math.max(0, pct))
	updateWaterVisual()
end

function HullFloodingService.SpawnBreach(): boolean
	local intact: { BreachEntry } = {}
	for _, entry in ipairs(_breaches) do
		if not entry.Active then
			table.insert(intact, entry)
		end
	end
	if #intact == 0 then
		return false
	end
	local picked = intact[math.random(1, #intact)]
	setBreachVisual(picked, true)
	return true
end

function HullFloodingService.Step(dt: number, hullRoot: BasePart?, onSlip: (Player) -> ()): FloodState
	local activeBreaches = countActiveBreaches()
	if Workspace:GetAttribute("VS03_ActiveBreachCount") ~= activeBreaches then
		Workspace:SetAttribute("VS03_ActiveBreachCount", activeBreaches)
	end

	local voyagePhase = Workspace:GetAttribute("VS08_VoyagePhase")
	if voyagePhase == "PORT_PITSTOP" or voyagePhase == "DOCKED" then
		return {
			WaterLevel = math.floor(_waterLevel + 0.5),
			ActiveBreaches = activeBreaches,
			PumpActive = _pumpTimeLeft > 0,
			PumpTimeLeft = _pumpTimeLeft,
			FloodCritical = _waterLevel >= 75,
			ListBias = 0,
		}
	end

	if activeBreaches > 0 then
		local preset = DifficultyConfig.GetActivePreset()
		local inflowMult = DifficultyConfig.GetFloodInflowMult(preset, getActiveCrewCount())
		local sec = tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1
		local secMult = math.min(1.4, SectorConfig.Get(sec).DifficultyScale or 1.0)
		inflowMult *= secMult
		if Workspace:GetAttribute("STS_RunUpgrade_ReinforcedHull") == true then
			inflowMult *= 0.75
		end
		_waterLevel += activeBreaches * ShipConfig.BreachInflowPerSec * inflowMult * dt
	end

	if _pumpTimeLeft > 0 then
		_pumpTimeLeft = math.max(0, _pumpTimeLeft - dt)
		_waterLevel -= ShipConfig.PumpDrainPerSec * dt
		if _waterLevel <= 0 then
			_waterLevel = 0
			_pumpTimeLeft = 0
		end
		updatePumpVisuals()
	end

	_waterLevel = math.clamp(_waterLevel, 0, 100)
	updateWaterVisual()

	if _waterLevel >= ShipConfig.WetSlipMinWater and hullRoot then
		local now = os.clock()
		local forceSlip = RunService:IsStudio() and Workspace:GetAttribute("VS03_ForceSlip") == true
		if forceSlip then
			Workspace:SetAttribute("VS03_ForceSlip", nil)
		end
		if forceSlip or _waterLevel < 50 then
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if char and hum and hrp and hum.Health > 0 and char:GetAttribute("VS01_Ragdolled") ~= true then
					local localPos = hullRoot.CFrame:PointToObjectSpace(hrp.Position)
					local onLowerFloor = localPos.Y < 2.8
					local shipPointVel = hullRoot.AssemblyLinearVelocity + hullRoot.AssemblyAngularVelocity:Cross(hrp.Position - hullRoot.Position)
					local relVel = hrp.AssemblyLinearVelocity - shipPointVel
					local horizSpeed = Vector3.new(relVel.X, 0, relVel.Z).Magnitude
					local fastMoving = hum.MoveDirection.Magnitude > 0.5 and horizSpeed > 17.5 and hum:GetState() ~= Enum.HumanoidStateType.Swimming
					if forceSlip or (onLowerFloor and fastMoving and (now - (_lastSlipAt[player] or 0) >= ShipConfig.WetSlipCooldownSec)) then
						if forceSlip or math.random() < (ShipConfig.WetSlipChancePerSec * dt) then
							_lastSlipAt[player] = now
							onSlip(player)
						end
					end
				end
			end
		end
	end

	local portCount, stbdCount = 0, 0
	for _, entry in ipairs(_breaches) do
		if entry.Active then
			if string.find(entry.Part.Name, "Port", 1, true) then
				portCount += 1
			elseif string.find(entry.Part.Name, "Stbd", 1, true) then
				stbdCount += 1
			end
		end
	end

	local roundedWater = math.floor(_waterLevel + 0.5)
	if Workspace:GetAttribute("VS03_WaterLevel") ~= roundedWater then
		Workspace:SetAttribute("VS03_WaterLevel", roundedWater)
	end

	return {
		WaterLevel = roundedWater,
		ActiveBreaches = activeBreaches,
		PumpActive = _pumpTimeLeft > 0,
		PumpTimeLeft = _pumpTimeLeft,
		FloodCritical = _waterLevel >= 75,
		ListBias = math.clamp((portCount - stbdCount) * 0.5, -1, 1),
	}
end

return HullFloodingService
