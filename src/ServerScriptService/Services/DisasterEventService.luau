--!strict
-- DisasterEventService (VS-06): Server-authoritative Lightning Squall & Rogue Wave "BRACE FOR IMPACT!".
-- Tracks player bracing state (Hybrid Rail-Magnet) and sweeps unbraced players into ragdoll on impact.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent:WaitForChild("CrisisSystemsService"))
local ShipPhysicsRagdollService = require(script.Parent:WaitForChild("ShipPhysicsRagdollService"))

local DisasterEventService = {}

local _hullRoot: BasePart? = nil
local _alertRemote: RemoteEvent? = nil
local _waveActive = false
local _waveTimer = 0
local _waveSide = 1
local _waveRollImpulse = 0

local _lightningActive = false
local _lightningTimer = 0
local _lightningLocalPos = Vector3.zero

function DisasterEventService.Init(remotesFolder: Folder)
	local function getRemote(name: string): RemoteEvent
		local existing = remotesFolder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotesFolder
		return r
	end

	_alertRemote = getRemote("VS06_DisasterAlert")
	local braceRemote = getRemote("VS06_SetBracing")

	braceRemote.OnServerEvent:Connect(function(player: Player, isBracing: any)
		player:SetAttribute("VS06_Bracing", isBracing == true)
	end)
end

function DisasterEventService.AttachVessel(vessel: Model)
	_hullRoot = vessel.PrimaryPart
end

function DisasterEventService.Reset()
	_waveActive = false
	_waveTimer = 0
	_waveRollImpulse = 0
	_lightningActive = false
	_lightningTimer = 0
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("VS06_Bracing", false)
	end
end

function DisasterEventService.GetWaveRollBias(): number
	return _waveRollImpulse
end

function DisasterEventService.IsWaveActive(): boolean
	return _waveActive
end

function DisasterEventService.TriggerRogueWave(preset: DifficultyConfig.DifficultyPreset): boolean
	if _waveActive then
		return false
	end
	_waveActive = true
	_waveTimer = preset.RogueWaveTelegraphSec
	_waveSide = if math.random() < 0.5 then -1 else 1
	if _alertRemote then
		_alertRemote:FireAllClients({
			Action = "RogueWaveStart",
			Countdown = preset.RogueWaveTelegraphSec,
			Side = _waveSide,
		})
	end
	return true
end

function DisasterEventService.TriggerLightningSquall(): boolean
	local root = _hullRoot
	if not root or _lightningActive then
		return false
	end
	_lightningActive = true
	_lightningTimer = 2.0
	_lightningLocalPos = Vector3.new(math.random(-18, 18), ShipConfig.DeckUpperY - 6.8, math.random(-34, 34))
	local worldPos = root.CFrame:PointToWorldSpace(_lightningLocalPos)
	if _alertRemote then
		_alertRemote:FireAllClients({
			Action = "LightningTelegraph",
			Pos = worldPos,
			Duration = 2.0,
		})
	end
	return true
end

function DisasterEventService.Step(dt: number)
	if math.abs(_waveRollImpulse) > 0.05 then
		_waveRollImpulse *= math.max(0, 1 - dt * 2.2)
	else
		_waveRollImpulse = 0
	end

	-- 1. Rogue Wave Countdown & Impact
	if _waveActive then
		_waveTimer -= dt
		if _waveTimer <= 0 then
			_waveActive = false
			_waveRollImpulse = _waveSide * 18.0
			if _alertRemote then
				_alertRemote:FireAllClients({ Action = "RogueWaveImpact", Side = _waveSide })
			end
			for _, p in ipairs(Players:GetPlayers()) do
				if p:GetAttribute("VS06_Bracing") ~= true then
					ShipPhysicsRagdollService.TriggerRagdoll(p, 2.0, Vector3.new(_waveSide * 48, 22, 0))
				end
			end
		end
	end

	-- 2. Lightning Squall Telegraph & Strike
	if _lightningActive and _hullRoot then
		_lightningTimer -= dt
		if _lightningTimer <= 0 then
			_lightningActive = false
			local strikeWorld = _hullRoot.CFrame:PointToWorldSpace(_lightningLocalPos)
			if _alertRemote then
				_alertRemote:FireAllClients({ Action = "LightningStrike", Pos = strikeWorld })
			end
			for _, p in ipairs(Players:GetPlayers()) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and (hrp.Position - strikeWorld).Magnitude <= 14 then
					ShipPhysicsRagdollService.TriggerRagdoll(p, 1.8, Vector3.new(math.random(-28, 28), 26, math.random(-28, 28)))
				end
			end
			if math.random() < 0.55 then
				CrisisSystemsService.TriggerCrisis("Fire")
			else
				CrisisSystemsService.TriggerCrisis("Electrical")
			end
		end
	end
	workspace:SetAttribute("VS06_WaveRollBias", _waveRollImpulse)
end

return DisasterEventService
