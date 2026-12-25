--!strict
-- CrisisSystemsService (VS-04): Server-authoritative Engine Failure, Electrical Failure, Fire,
-- and shallow 1-2 step readable cascades (Electrical -> Dim Lights + BilgePump OFF; Fire -> Station Blocked) (GDI-L2-Q04, L3-Q01).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerShared = game:GetService("ServerScriptService"):WaitForChild("SharedServices")
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local VoyageStateMachine = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("VoyageStateMachine"))
local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))
local DifficultyConfig = require(Shared:WaitForChild("Config"):WaitForChild("DifficultyConfig"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))
local ShipBuilderService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipBuilderService"))
local MiniGameService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("MiniGameService"))

local SoundBank = require(Shared:WaitForChild("Audio"):WaitForChild("SoundBank"))

local CrisisSystemsService = {}

local function makeSpatialSound(parent: BasePart, name: string, role: string, maxDist: number?): Sound
	local entry = SoundBank[role]
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = if entry then ("rbxassetid://" .. tostring(entry.id)) else ""
	s.Volume = if entry then entry.volume else 0.5
	s.Looped = if entry then entry.looped else false
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = maxDist or 42
	s.Parent = parent
	return s
end

export type CrisisState = {
	EngineFailed: boolean,
	ElectricalFailed: boolean,
	ActiveFires: number,
	FireAtPump: boolean,
	PowerOnline: boolean,
	EngineFactor: number,
}

type FireStation = {
	Key: string,
	Part: BasePart,
	Prompt: ProximityPrompt,
	Flame: ParticleEmitter,
	Core: ParticleEmitter,
	Embers: ParticleEmitter,
	Smoke: ParticleEmitter,
	Steam: ParticleEmitter,
	Light: PointLight,
	RoarSound: Sound,
	Sign: BillboardGui,
	SignLabel: TextLabel,
	Burning: boolean,
	SprayProgress: number,
	BurnAge: number,
}

local _engineFailed = false
local _electricalFailed = false
local _lightingDimmed = false
local _highWaterCascadeAge = 0.0
local _highWaterWarned = false
local _stepClock = 0
local _lastTestAt: { [Player]: number } = {}
local _lastSprayAt: { [Player]: number } = {}

local _enginePrompt: ProximityPrompt? = nil
local _boilerVentPrompt: ProximityPrompt? = nil
local _boilerOverheatWarned = false
local _highWaterFinalWarned = false
local _electrifiedWarned = false
local _fireSpreadWarned: { [string]: boolean } = {}
local _engineSmoke: ParticleEmitter? = nil
local _engineSteam: ParticleEmitter? = nil
local _engineHeatLight: PointLight? = nil
local _engineHumSound: Sound? = nil
local _engineSputterSound: Sound? = nil
local _engineExplodeSound: Sound? = nil
local _engineSign: BillboardGui? = nil

local _elecPrompt: ProximityPrompt? = nil
local _elecSparks: ParticleEmitter? = nil
local _elecStrobeLight: PointLight? = nil
local _elecBuzzSound: Sound? = nil
local _elecSign: BillboardGui? = nil

local _fireStations: { [string]: FireStation } = {}

local function isPlayerAble(player: Player): boolean
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	return hum ~= nil and hum.Health > 0 and (char :: Model):GetAttribute("VS01_Ragdolled") ~= true
end

local function makeBillboard(parent: BasePart, text: string, color: Color3, yOffset: number): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(118, 32)
	bb.StudsOffset = Vector3.new(0, yOffset, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 240
	bb.Enabled = false
	bb.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bb
	return bb
end

local function syncVisuals()
	local fireEngine = _fireStations.Engine and _fireStations.Engine.Burning == true
	local fireElec = _fireStations.Electrical and _fireStations.Electrical.Burning == true

	if _enginePrompt then
		_enginePrompt.Enabled = _engineFailed and not fireEngine
	end
	if _engineSmoke then
		_engineSmoke.Enabled = _engineFailed
	end
	if _engineSteam then
		_engineSteam.Enabled = _engineFailed
	end
	if _engineHeatLight then
		_engineHeatLight.Enabled = _engineFailed
	end
	if _engineHumSound then
		if not _engineFailed and not _engineHumSound.IsPlaying then
			_engineHumSound:Play()
		elseif _engineFailed and _engineHumSound.IsPlaying then
			_engineHumSound:Stop()
		end
	end
	if _engineSputterSound then
		if _engineFailed and not _engineSputterSound.IsPlaying then
			_engineSputterSound:Play()
		elseif not _engineFailed and _engineSputterSound.IsPlaying then
			_engineSputterSound:Stop()
		end
	end
	if _engineSign then
		_engineSign.Enabled = _engineFailed and not fireEngine
	end

	if _elecPrompt then
		_elecPrompt.Enabled = _electricalFailed and not fireElec
	end
	if _elecSparks then
		_elecSparks.Enabled = _electricalFailed
	end
	if _elecStrobeLight then
		_elecStrobeLight.Enabled = _electricalFailed
	end
	if _elecBuzzSound then
		if _electricalFailed and not _elecBuzzSound.IsPlaying then
			_elecBuzzSound:Play()
		elseif not _electricalFailed and _elecBuzzSound.IsPlaying then
			_elecBuzzSound:Stop()
		end
	end
	if _elecSign then
		_elecSign.Enabled = _electricalFailed and not fireElec
	end

	for _, st in pairs(_fireStations) do
		st.Prompt.Enabled = st.Burning
		st.Flame.Enabled = st.Burning
		st.Core.Enabled = st.Burning
		st.Embers.Enabled = st.Burning
		st.Smoke.Enabled = st.Burning
		st.Light.Enabled = st.Burning
		st.Sign.Enabled = st.Burning
		if st.Burning then
			local remain = math.clamp(1 - (st.SprayProgress / 100), 0.15, 1)
			st.Flame.Rate = math.floor(26 * remain)
			st.Flame.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.8 * remain),
				NumberSequenceKeypoint.new(0.6, 2.0 * remain),
				NumberSequenceKeypoint.new(1, 0.5 * remain),
			})
			st.Core.Rate = math.floor(16 * remain)
			st.Core.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.8 * remain),
				NumberSequenceKeypoint.new(1, 0.4 * remain),
			})
			st.Embers.Rate = math.floor(11 * remain)
			st.Light.Brightness = 3.4 * remain
			st.RoarSound.Volume = 0.52 * remain
			if not st.RoarSound.IsPlaying then
				st.RoarSound:Play()
			end
			st.Part:SetAttribute("VS05_FireProgress", st.SprayProgress)
		else
			st.BurnAge = 0
			if st.RoarSound.IsPlaying then
				st.RoarSound:Stop()
			end
			st.Part:SetAttribute("VS05_FireProgress", 0)
		end
	end

	-- Lighting dimming during Power Outage is handled client-side by the Unified Atmosphere Controller
	-- via Workspace attribute VS04_PowerOutage (zero conflict with 4-Act Biome & Kraken lighting!).
	if _electricalFailed and not _lightingDimmed then
		_lightingDimmed = true
		workspace:SetAttribute("VS04_PowerOutage", true)
	elseif not _electricalFailed and _lightingDimmed then
		_lightingDimmed = false
		workspace:SetAttribute("VS04_PowerOutage", false)
	end
end

function CrisisSystemsService.Init(_remotesFolder: Folder?)
	local remote = Net.GetEvent(Net.Events.VS04_RequestTestCrisis)

	remote.OnServerEvent:Connect(function(player: Player, kind: any)
		if not FeatureFlags.IsDevAuthorized(player) or typeof(kind) ~= "string" then
			return
		end
		local now = os.clock()
		if now - (_lastTestAt[player] or 0) < ShipConfig.RemoteCooldownSec then
			return
		end
		_lastTestAt[player] = now
		CrisisSystemsService.TriggerCrisis(kind)
	end)

	local directExt = Net.GetEvent(Net.Events.VS05_DirectExtinguish)
	directExt.OnServerEvent:Connect(function(player: Player)
		local ph = workspace:GetAttribute("VS08_VoyagePhase")
		if ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "ARRIVED" or workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true then
			return
		end
		if player:GetAttribute("VS06_ActiveSlot") ~= "Tool" or player:GetAttribute("VS05_ActiveTool") ~= "Extinguisher" or not isPlayerAble(player) then
			return
		end
		local now = os.clock()
		if now - (_lastSprayAt[player] or 0) < 0.18 then
			return
		end
		_lastSprayAt[player] = now
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp then
			return
		end
		local best: FireStation? = nil
		local bestDist = 22
		for _, st in pairs(_fireStations) do
			if st.Burning then
				local d = (st.Part.Position - hrp.Position).Magnitude
				if d <= bestDist then
					bestDist = d
					best = st
				end
			end
		end
		if best then
			best.SprayProgress = math.min(100, best.SprayProgress + 4)
			best.Steam:Emit(14)
			if best.SprayProgress >= 100 then
				best.Burning = false
				best.SprayProgress = 0
				best.BurnAge = 0
				best.SignLabel.Text = "! FIRE"
				best.Steam:Emit(38)
				RoundAwardTracker.RecordRepair(player)
				MiniGameService.ClearStation("Fire_" .. best.Key)
				syncVisuals()
			else
				best.SignLabel.Text = string.format("! FIRE (%d%%)", best.SprayProgress)
				syncVisuals()
			end
		end
	end)

	PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		_lastTestAt[player] = nil
		_lastSprayAt[player] = nil
	end)
end

function CrisisSystemsService.AttachVessel(vessel: Model)
	table.clear(_fireStations)
	_enginePrompt = nil
	_engineSmoke = nil
	_engineSteam = nil
	_engineHeatLight = nil
	_engineSign = nil
	_elecPrompt = nil
	_elecSparks = nil
	_elecStrobeLight = nil
	_elecSign = nil
	_boilerVentPrompt = nil
	_engineHumSound = nil
	_engineSputterSound = nil
	_engineExplodeSound = nil
	_elecBuzzSound = nil

	local colliders = vessel:FindFirstChild("Colliders")
	if not colliders then
		return
	end

	local enginePart = colliders:FindFirstChild("Col_EngineBoiler")
	local elecPart = colliders:FindFirstChild("Col_ElectricalPanel")
	local pumpPart = colliders:FindFirstChild("Col_BilgePump")

	local staleNames = {
		EngineRepairPrompt = true, BoilerVentPrompt = true, EngineSmoke = true, EngineSteamJet = true, EngineHeatLight = true,
		EngineHumSound = true, EngineSputterSound = true, EngineExplodeSound = true,
		ElectricalRepairPrompt = true, ElectricalSparks = true, EmergencyStrobeLight = true, ElectricBuzzSound = true,
		ExtinguishPrompt = true, FireFlame = true, FireCore = true, FireEmbers = true, FireSmoke = true,
		FireSteamBurst = true, FireLight = true, FireRoarSound = true,
	}
	for _, part in ipairs({ enginePart, elecPart, pumpPart }) do
		if part then
			for _, child in ipairs(part:GetChildren()) do
				if staleNames[child.Name] or child:IsA("BillboardGui") then
					child:Destroy()
				end
			end
		end
	end

	if enginePart and enginePart:IsA("BasePart") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EngineRepairPrompt"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.ActionText = "Repair Engine"
		prompt.ObjectText = "Engine Boiler"
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = enginePart
		MiniGameService.RegisterStation("Engine_Boiler", "Engine", enginePart, function()
			_engineFailed = false
			syncVisuals()
		end)
		prompt.Triggered:Connect(function(player: Player)
			local fireEng = _fireStations.Engine and _fireStations.Engine.Burning == true
			if _engineFailed and not fireEng then
				MiniGameService.OpenForPlayer(player, "Engine_Boiler")
			end
		end)
		_enginePrompt = prompt

		local ventPrompt = Instance.new("ProximityPrompt")
		ventPrompt.Name = "BoilerVentPrompt"
		ventPrompt.KeyboardKeyCode = Enum.KeyCode.E
		ventPrompt.ActionText = "Vent Steam (-35% Heat)"
		ventPrompt.ObjectText = "Boiler Vent Valve"
		ventPrompt.HoldDuration = 0.15
		ventPrompt.MaxActivationDistance = 16
		ventPrompt.RequiresLineOfSight = false
		ventPrompt.Enabled = false
		ventPrompt.Parent = enginePart
		ventPrompt.Triggered:Connect(function(player: Player)
			VoyageStateMachine.BoilerVented:Fire(player)
		end)
		_boilerVentPrompt = ventPrompt

		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "EngineSmoke"
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(58, 62, 68))
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 4.5) })
		smoke.Drag = 1.5
		smoke.Lifetime = NumberRange.new(1.0, 1.8)
		smoke.Rate = 14
		smoke.Speed = NumberRange.new(4, 8)
		smoke.Enabled = false
		smoke.Parent = enginePart
		_engineSmoke = smoke

		local steam = Instance.new("ParticleEmitter")
		steam.Name = "EngineSteamJet"
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
		steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.8) })
		steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		steam.Drag = 1.8
		steam.Lifetime = NumberRange.new(0.45, 0.8)
		steam.Rate = 18
		steam.Speed = NumberRange.new(12, 18)
		steam.SpreadAngle = Vector2.new(18, 18)
		steam.Enabled = false
		steam.Parent = enginePart
		_engineSteam = steam

		local heatLight = Instance.new("PointLight")
		heatLight.Name = "EngineHeatLight"
		heatLight.Color = Color3.fromRGB(255, 86, 36)
		heatLight.Brightness = 3.2
		heatLight.Range = 22
		heatLight.Enabled = false
		heatLight.Parent = enginePart
		_engineHeatLight = heatLight
		_engineHumSound = makeSpatialSound(enginePart, "EngineHumSound", "engine_hum", 46)
		_engineSputterSound = makeSpatialSound(enginePart, "EngineSputterSound", "engine_sputter", 46)
		_engineExplodeSound = makeSpatialSound(enginePart, "EngineExplodeSound", "engine_explode", 65)

		_engineSign = makeBillboard(enginePart, "! ENGINE", Color3.fromRGB(255, 168, 62), 6.5)
	end

	if elecPart and elecPart:IsA("BasePart") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ElectricalRepairPrompt"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.ActionText = "Restore Power"
		prompt.ObjectText = "Electrical Panel"
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = elecPart
		MiniGameService.RegisterStation("Electrical_Panel", "Electrical", elecPart, function()
			_electricalFailed = false
			workspace:SetAttribute("VS04_PowerCutByCrab", false)
			syncVisuals()
		end)
		prompt.Triggered:Connect(function(player: Player)
			local fireElec = _fireStations.Electrical and _fireStations.Electrical.Burning == true
			-- Only block Electrical repair if a Giant Crab is physically guarding the panel (<= 18 studs),
			-- preventing unfair double Bilge-Pump lockout during Storm + Kraken Phase 2!
			local crabNearPanel = false
			local monsters = workspace:FindFirstChild("VS06_ActiveMonsters")
			if monsters then
				for _, m in ipairs(monsters:GetChildren()) do
					if m:IsA("Model") and m:GetAttribute("VS06_CrabId") ~= nil then
						local p = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
						if p and (p.Position - elecPart.Position).Magnitude <= 18 then
							crabNearPanel = true
							break
						end
					end
				end
			end
			if crabNearPanel then
				local rem = ReplicatedStorage:FindFirstChild("Remotes")
				local mgRem = rem and rem:FindFirstChild("VS05_MiniGameState")
				if mgRem and mgRem:IsA("RemoteEvent") then
					mgRem:FireClient(player, { Action = "NeedTool", RequiredTool = "Flintlock_Crab" })
				end
				return
			end
			if _electricalFailed and not fireElec then
				MiniGameService.OpenForPlayer(player, "Electrical_Panel")
			end
		end)
		_elecPrompt = prompt

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "ElectricalSparks"
		sparks.Texture = "rbxasset://textures/particles/fire_main.dds"
		sparks.LightEmission = 0.85
		sparks.Drag = 1.5
		sparks.Color = ColorSequence.new(Color3.fromRGB(110, 224, 255), Color3.fromRGB(255, 232, 110))
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 0.2) })
		sparks.Lifetime = NumberRange.new(0.22, 0.45)
		sparks.Rate = 22
		sparks.Speed = NumberRange.new(8, 15)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Enabled = false
		sparks.Parent = elecPart
		_elecSparks = sparks

		local strobe = Instance.new("PointLight")
		strobe.Name = "EmergencyStrobeLight"
		strobe.Color = Color3.fromRGB(255, 42, 42)
		strobe.Brightness = 3.5
		strobe.Range = 36
		strobe.Enabled = false
		strobe.Parent = elecPart
		_elecStrobeLight = strobe
		_elecBuzzSound = makeSpatialSound(elecPart, "ElectricBuzzSound", "electric_buzz", 38)

		_elecSign = makeBillboard(elecPart, "! POWER", Color3.fromRGB(255, 218, 72), 5.5)
	end

	local fireTargets: { { Key: string, Part: Instance?, Label: string } } = {
		{ Key = "Engine", Part = enginePart, Label = "Engine Fire" },
		{ Key = "Electrical", Part = elecPart, Label = "Panel Fire" },
		{ Key = "Pump", Part = pumpPart, Label = "Pump Fire" },
	}
	for _, target in ipairs(fireTargets) do
		local part = target.Part
		if part and part:IsA("BasePart") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ExtinguishPrompt"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.ActionText = "Extinguish Fire"
			prompt.ObjectText = target.Label
			prompt.HoldDuration = 0.2
			prompt.MaxActivationDistance = 16
			prompt.RequiresLineOfSight = false
			prompt.Enabled = false
			prompt.Parent = part

			-- 4-Layer Stylized Cartoon Fire VFX (Outer Flame + Incandescent Core + Embers + Billowing Smoke)
			local flame = Instance.new("ParticleEmitter")
			flame.Name = "FireFlame"
			flame.Texture = "rbxasset://textures/particles/fire_main.dds"
			flame.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 155, 28)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(238, 68, 22)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 24, 14)),
			})
			flame.LightEmission = 0.85
			flame.Squash = NumberSequence.new(-0.28)
			flame.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.8),
				NumberSequenceKeypoint.new(0.6, 2.0),
				NumberSequenceKeypoint.new(1, 0.5),
			})
			flame.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.75, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			})
			flame.RotSpeed = NumberRange.new(-65, 65)
			flame.Rotation = NumberRange.new(0, 360)
			flame.Lifetime = NumberRange.new(0.45, 0.85)
			flame.Rate = 26
			flame.Speed = NumberRange.new(4, 8)
			flame.SpreadAngle = Vector2.new(26, 26)
			flame.Drag = 1.5
			flame.Enabled = false
			flame.Parent = part

			local core = Instance.new("ParticleEmitter")
			core.Name = "FireCore"
			core.Texture = "rbxasset://textures/particles/fire_main.dds"
			core.Color = ColorSequence.new(Color3.fromRGB(255, 250, 180), Color3.fromRGB(255, 198, 42))
			core.LightEmission = 1
			core.Squash = NumberSequence.new(-0.35)
			core.ZOffset = 0.35
			core.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0.35) })
			core.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
			core.RotSpeed = NumberRange.new(-40, 40)
			core.Lifetime = NumberRange.new(0.28, 0.52)
			core.Rate = 16
			core.Speed = NumberRange.new(3, 6)
			core.SpreadAngle = Vector2.new(16, 16)
			core.Enabled = false
			core.Parent = part

			local embers = Instance.new("ParticleEmitter")
			embers.Name = "FireEmbers"
			embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			embers.Color = ColorSequence.new(Color3.fromRGB(255, 232, 92), Color3.fromRGB(255, 92, 24))
			embers.LightEmission = 1
			embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 0.08) })
			embers.Lifetime = NumberRange.new(0.7, 1.35)
			embers.Rate = 11
			embers.Speed = NumberRange.new(8, 15)
			embers.SpreadAngle = Vector2.new(42, 42)
			embers.Acceleration = Vector3.new(0, 6, 0)
			embers.Enabled = false
			embers.Parent = part

			local smoke = Instance.new("ParticleEmitter")
			smoke.Name = "FireSmoke"
			smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
			smoke.Color = ColorSequence.new(Color3.fromRGB(42, 42, 46), Color3.fromRGB(22, 22, 26))
			smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 4.6) })
			smoke.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.35),
				NumberSequenceKeypoint.new(0.7, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			smoke.RotSpeed = NumberRange.new(-30, 30)
			smoke.Lifetime = NumberRange.new(1.0, 1.8)
			smoke.Rate = 12
			smoke.Speed = NumberRange.new(4, 7)
			smoke.Enabled = false
			smoke.Parent = part

			local steamBurst = Instance.new("ParticleEmitter")
			steamBurst.Name = "FireSteamBurst"
			steamBurst.Texture = "rbxasset://textures/particles/smoke_main.dds"
			steamBurst.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
			steamBurst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 4.0) })
			steamBurst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
			steamBurst.Lifetime = NumberRange.new(0.5, 0.9)
			steamBurst.Rate = 0
			steamBurst.Speed = NumberRange.new(6, 12)
			steamBurst.SpreadAngle = Vector2.new(75, 75)
			steamBurst.Parent = part

			local fireLight = Instance.new("PointLight")
			fireLight.Name = "FireLight"
			fireLight.Color = Color3.fromRGB(255, 138, 42)
			fireLight.Brightness = 3.4
			fireLight.Range = 26
			fireLight.Enabled = false
			fireLight.Parent = part

			local roarSound = makeSpatialSound(part, "FireRoarSound", "fire_roar", 42)

			local sign = makeBillboard(part, "! FIRE", Color3.fromRGB(255, 88, 56), 8.0)
			local signLbl = sign:FindFirstChildOfClass("TextLabel") :: TextLabel

			local station: FireStation = {
				Key = target.Key,
				Part = part,
				Prompt = prompt,
				Flame = flame,
				Core = core,
				Embers = embers,
				Smoke = smoke,
				Steam = steamBurst,
				Light = fireLight,
				RoarSound = roarSound,
				Sign = sign,
				SignLabel = signLbl,
				Burning = false,
				SprayProgress = 0,
				BurnAge = 0,
			}
			local fireSid = "Fire_" .. target.Key
			MiniGameService.RegisterStation(fireSid, "Fire", part, function()
				station.Burning = false
				station.SprayProgress = 0
				station.BurnAge = 0
				station.SignLabel.Text = "! FIRE"
				station.Steam:Emit(38)
				syncVisuals()
			end)
			prompt.Triggered:Connect(function(player: Player)
				if station.Burning then
					MiniGameService.OpenForPlayer(player, fireSid)
				end
			end)
			_fireStations[target.Key] = station
		end
	end

	syncVisuals()
end

function CrisisSystemsService.Reset()
	_engineFailed = false
	_electricalFailed = false
	for _, st in pairs(_fireStations) do
		st.Burning = false
		st.SprayProgress = 0
		st.BurnAge = 0
		st.SignLabel.Text = "! FIRE"
	end
	_lightingDimmed = false
	_highWaterCascadeAge = 0.0
	_highWaterWarned = false
	_highWaterFinalWarned = false
	_electrifiedWarned = false
	_boilerOverheatWarned = false
	table.clear(_fireSpreadWarned)
	workspace:SetAttribute("VS04_PowerOutage", false)
	workspace:SetAttribute("VS04_PowerCutByCrab", false)
	workspace:SetAttribute("VS04_ActiveFires", 0)
	workspace:SetAttribute("VS04_EngineFailed", false)
	workspace:SetAttribute("VS05_ElectrifiedWater", false)
	if _boilerVentPrompt then
		_boilerVentPrompt.Enabled = false
	end
	ShipBuilderService.ApplyMaritimeLighting()
	syncVisuals()
end

function CrisisSystemsService.TriggerCrisis(kind: string): boolean
	local phase = workspace:GetAttribute("VS08_VoyagePhase")
	if phase == "PORT_PITSTOP" or phase == "ARRIVED" or workspace:GetAttribute("VS07_PONRActive") == true then
		return false
	end
	if kind == "Engine" then
		if _engineFailed then
			return false
		end
		_engineFailed = true
		if _engineExplodeSound then
			_engineExplodeSound:Play()
		end
		syncVisuals()
		return true
	elseif kind == "Electrical" then
		if _electricalFailed then
			return false
		end
		_electricalFailed = true
		syncVisuals()
		return true
	elseif kind == "Fire" then
		local candidates: { FireStation } = {}
		for _, st in pairs(_fireStations) do
			if not st.Burning then
				table.insert(candidates, st)
			end
		end
		if #candidates == 0 then
			return false
		end
		-- Ignite up to 2 fire spots at once so firefighting feels multi-point & exciting!
		local igniteCount = math.min(2, #candidates)
		for _ = 1, igniteCount do
			local idx = math.random(1, #candidates)
			local chosen = table.remove(candidates, idx)
			if chosen then
				chosen.Burning = true
			end
		end
		syncVisuals()
		return true
	end
	return false
end

function CrisisSystemsService.Step(dt: number, waterLevel: number): CrisisState
	local phase = workspace:GetAttribute("VS08_VoyagePhase")
	if phase == "PORT_PITSTOP" or phase == "ARRIVED" or workspace:GetAttribute("VS07_PONRActive") == true then
		if _boilerVentPrompt then
			_boilerVentPrompt.Enabled = false
		end
		return {
			EngineFailed = false,
			ElectricalFailed = false,
			ActiveFires = 0,
			FireAtPump = false,
			PowerOnline = true,
			EngineFactor = 1.0,
		}
	end
	_stepClock += dt

	local heat = tonumber(workspace:GetAttribute("VS08_BoilerHeat")) or 0
	if _boilerVentPrompt then
		local fireEng = _fireStations.Engine and _fireStations.Engine.Burning == true
		local nextEnabled = (heat >= 25) and (not _engineFailed) and (not fireEng)
		if _boilerVentPrompt.Enabled ~= nextEnabled then
			_boilerVentPrompt.Enabled = nextEnabled
		end
		local nextText = if heat >= 60 then "VENT STEAM NOW! (-35% Heat)" else "Vent Steam (-35% Heat)"
		if _boilerVentPrompt.ActionText ~= nextText then
			_boilerVentPrompt.ActionText = nextText
		end
	end
	if heat >= 60 and not _engineFailed then
		if not _boilerOverheatWarned then
			_boilerOverheatWarned = true
			local rem = ReplicatedStorage:FindFirstChild("Remotes")
			local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
			if alertEv and alertEv:IsA("RemoteEvent") then
				alertEv:FireAllClients({
					Action = "Banner",
					Kind = "Warning",
					Text = "BOILER OVERHEATING (60%+)! VENT STEAM [E] AT ENGINE!",
					Duration = 3.5,
				})
			end
		end
	elseif heat < 45 then
		_boilerOverheatWarned = false
	end

	-- Transition-only server PointLight updates (avoid per-tick Brightness replication)
	if _elecStrobeLight then
		local wantElecBright = if _electricalFailed then 3.2 else 0
		if _elecStrobeLight.Brightness ~= wantElecBright then
			_elecStrobeLight.Brightness = wantElecBright
		end
	end
	if _engineHeatLight then
		local wantEnabled = _engineFailed or heat >= 60
		local wantBright = if _engineFailed then 3.2 elseif heat >= 60 then 2.2 else 0
		if _engineHeatLight.Enabled ~= wantEnabled then
			_engineHeatLight.Enabled = wantEnabled
		end
		if wantEnabled and _engineHeatLight.Brightness ~= wantBright then
			_engineHeatLight.Brightness = wantBright
		end
	end

	if workspace:GetAttribute("VS04_PowerOutage") ~= _electricalFailed then
		workspace:SetAttribute("VS04_PowerOutage", _electricalFailed)
	end

	-- Shallow 1-Step Cascade: Water >= 75% (Normal) / 65% (Hard/Storm) -> warning -> Electrical Short-Circuit
	local preset = DifficultyConfig.GetActivePreset()
	local cascadeThreshold = if preset.Name == "Normal" then 75 else 65
	if waterLevel >= cascadeThreshold and not _electricalFailed then
		if not _highWaterWarned then
			_highWaterWarned = true
			local rem = ReplicatedStorage:FindFirstChild("Remotes")
			local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
			if alertEv and alertEv:IsA("RemoteEvent") then
				alertEv:FireAllClients({
					Action = "Banner",
					Kind = "Lightning",
					Text = string.format("BILGE WATER NEARING BREAKER! PUMP NOW (%.0fs)!", preset.ShallowCascadeWarningSec),
					Duration = 4.2,
				})
			end
		end
		_highWaterCascadeAge += dt
		if not _highWaterFinalWarned and _highWaterCascadeAge >= math.max(1, preset.ShallowCascadeWarningSec - 3.0) then
			_highWaterFinalWarned = true
			local rem = ReplicatedStorage:FindFirstChild("Remotes")
			local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
			if alertEv and alertEv:IsA("RemoteEvent") then
				alertEv:FireAllClients({
					Action = "Banner",
					Kind = "Lightning",
					Text = "BREAKER SHORTING IN 3s — PUMP BILGE NOW!",
					Duration = 2.8,
				})
			end
		end
		if _highWaterCascadeAge >= preset.ShallowCascadeWarningSec then
			_highWaterCascadeAge = 0.0
			_highWaterWarned = false
			_highWaterFinalWarned = false
			CrisisSystemsService.TriggerCrisis("Electrical")
		end
	else
		_highWaterCascadeAge = 0.0
		_highWaterWarned = false
		_highWaterFinalWarned = false
	end

	-- Systemic Combo #1: Electrical Outage + Water >= 40% => Electrified Bilge Water
	local electrified = _electricalFailed and waterLevel >= 40
	if workspace:GetAttribute("VS05_ElectrifiedWater") ~= electrified then
		workspace:SetAttribute("VS05_ElectrifiedWater", electrified)
	end
	if electrified and not _electrifiedWarned then
		_electrifiedWarned = true
		local rem = ReplicatedStorage:FindFirstChild("Remotes")
		local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Lightning",
				Text = "ELECTRIFIED BILGE WATER! STAY OFF LOWER DECK OR FIX BREAKER!",
				Duration = 4.2,
			})
		end
	elseif not electrified then
		_electrifiedWarned = false
	end

	if waterLevel >= 60 then
		local extinguished = false
		for _, st in pairs(_fireStations) do
			if st.Burning then
				st.Burning = false
				st.SprayProgress = 0
				st.BurnAge = 0
				st.SignLabel.Text = "! FIRE"
				_fireSpreadWarned[st.Key] = nil
				MiniGameService.ClearStation("Fire_" .. st.Key)
				extinguished = true
			end
		end
		if extinguished then
			syncVisuals()
		end
	end

	-- Systemic Combo #2: Unextinguished fire flickers & spreads to another station after 28s
	local spreadTriggered = false
	local fireCount = 0
	for _, st in pairs(_fireStations) do
		if st.Burning then
			fireCount += 1
			st.BurnAge += dt
			local remain = math.clamp(1 - (st.SprayProgress / 100), 0.15, 1)
			local targetBright = math.floor(2.8 * remain * 4 + 0.5) / 4
			if math.abs(st.Light.Brightness - targetBright) > 0.05 then
				st.Light.Brightness = targetBright
			end
			if st.BurnAge >= 22 and not _fireSpreadWarned[st.Key] then
				_fireSpreadWarned[st.Key] = true
				local rem = ReplicatedStorage:FindFirstChild("Remotes")
				local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
				if alertEv and alertEv:IsA("RemoteEvent") then
					alertEv:FireAllClients({
						Action = "Banner",
						Kind = "Warning",
						Text = if preset.Name ~= "Normal"
							then "FIRE SPREADING SOON! SPRAY WITH EXTINGUISHER!"
							else "FIRE GROWING! SPRAY WITH EXTINGUISHER!",
						Duration = 3.2,
					})
				end
			end
			if preset.Name ~= "Normal" and st.BurnAge >= 28 and not spreadTriggered then
				for _, other in pairs(_fireStations) do
					if not other.Burning then
						other.Burning = true
						other.BurnAge = 0
						st.BurnAge = 12
						_fireSpreadWarned[st.Key] = nil
						spreadTriggered = true
						break
					end
				end
			end
		else
			_fireSpreadWarned[st.Key] = nil
		end
	end
	if spreadTriggered then
		local rem = ReplicatedStorage:FindFirstChild("Remotes")
		local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Warning",
				Text = "FIRE SPREAD TO ANOTHER STATION! EXTINGUISH NOW!",
				Duration = 3.5,
			})
		end
		syncVisuals()
	end

	if workspace:GetAttribute("VS04_ActiveFires") ~= fireCount then
		workspace:SetAttribute("VS04_ActiveFires", fireCount)
	end
	if workspace:GetAttribute("VS04_EngineFailed") ~= _engineFailed then
		workspace:SetAttribute("VS04_EngineFailed", _engineFailed)
	end

	return {
		EngineFailed = _engineFailed,
		ElectricalFailed = _electricalFailed,
		ActiveFires = fireCount,
		FireAtPump = _fireStations.Pump ~= nil and _fireStations.Pump.Burning,
		PowerOnline = not _electricalFailed,
		EngineFactor = if _engineFailed then 0.15 else 1.0,
	}
end

return CrisisSystemsService
