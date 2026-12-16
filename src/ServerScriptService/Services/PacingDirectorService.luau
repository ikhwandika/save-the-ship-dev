--!strict
-- PacingDirectorService (VS-06): 4-Act Expedition Pacing Director (0-4,800 stud / 6-8 min),
-- Zero-Text-Wall Act 1 Onboarding, Solo/1-6p Dynamic Auto-Scaling, and DEV test event trigger.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent:WaitForChild("CrisisSystemsService"))
local DisasterEventService = require(script.Parent:WaitForChild("DisasterEventService"))
local HullFloodingService = require(script.Parent:WaitForChild("HullFloodingService"))
local MonsterEventService = require(script.Parent:WaitForChild("MonsterEventService"))

local PacingDirectorService = {}

local _preset: DifficultyConfig.DifficultyPreset = DifficultyConfig.GetPreset("Normal")
local _onboardingDone = false
local _act2ChaosDone = false
local _act3KrakenDone = false
local _act3WaveDone = false
local _act4SprintDone = false
local _nextTechTimer = 26.0
local _lastTestAt: { [Player]: number } = {}

function PacingDirectorService.Init(remotesFolder: Folder)
	local existing = remotesFolder:FindFirstChild("VS06_RequestTestEvent")
	local r: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		r = existing
	else
		r = Instance.new("RemoteEvent")
		r.Name = "VS06_RequestTestEvent"
		r.Parent = remotesFolder
	end

	r.OnServerEvent:Connect(function(player: Player, kind: any)
		if type(kind) ~= "string" then
			return
		end
		local now = os.clock()
		if now - (_lastTestAt[player] or 0) < ShipConfig.RemoteCooldownSec then
			return
		end
		_lastTestAt[player] = now
		if kind == "Kraken" then
			MonsterEventService.SpawnKraken(_preset)
		elseif kind == "Crabs" then
			MonsterEventService.SpawnCrabs(_preset)
		elseif kind == "Lightning" then
			DisasterEventService.TriggerLightningSquall()
		elseif kind == "RogueWave" then
			DisasterEventService.TriggerRogueWave(_preset)
		end
	end)

	Players.PlayerRemoving:Connect(function(p: Player)
		_lastTestAt[p] = nil
	end)
end

function PacingDirectorService.SetDifficulty(name: string)
	_preset = DifficultyConfig.GetPreset(name)
end

function PacingDirectorService.GetPreset(): DifficultyConfig.DifficultyPreset
	return _preset
end

function PacingDirectorService.Reset()
	_onboardingDone = false
	_act2ChaosDone = false
	_act3KrakenDone = false
	_act3WaveDone = false
	_act4SprintDone = false
	_nextTechTimer = 24.0
end

local function countActiveThreats(floodState: HullFloodingService.FloodState, crisisState: CrisisSystemsService.CrisisState): number
	local krakens, crabs = MonsterEventService.GetActiveCounts()
	local n = floodState.ActiveBreaches + crisisState.ActiveFires + krakens + (if crabs > 0 then 1 else 0)
	if crisisState.EngineFailed then n += 1 end
	if crisisState.ElectricalFailed then n += 1 end
	return n
end

function PacingDirectorService.Step(dt: number, progressPct: number, arrived: boolean, floodState: HullFloodingService.FloodState, crisisState: CrisisSystemsService.CrisisState)
	MonsterEventService.Step(dt, _preset)
	DisasterEventService.Step(dt)

	if arrived then
		return
	end

	local pCount = math.max(1, #Players:GetPlayers())
	local maxThreats = DifficultyConfig.GetMaxConcurrent(_preset, pCount)
	local activeThreats = countActiveThreats(floodState, crisisState)
	local intervalMult = if pCount <= 1 then _preset.CrisisIntervalSoloMult else _preset.CrisisIntervalCoopMult

	-- ACT 1 (BAY: 0-17%) — Zero-Text-Wall Onboarding: 1 gentle breach at 10% with clear alert
	if progressPct >= 10 and not _onboardingDone then
		_onboardingDone = true
		HullFloodingService.SpawnBreach()
		local rem = ReplicatedStorage:FindFirstChild("Remotes")
		local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Crabs",
				Text = "HULL LEAK BELOW DECK! PRESS [F] AUTO & PATCH!",
				Duration = 4.2,
			})
		end
		return
	end

	-- ACT 2 (S-CURVE: 17-42%) — 1st Chaos Event (Giant Crabs or Lightning)
	if progressPct >= 24 and not _act2ChaosDone and activeThreats < maxThreats then
		_act2ChaosDone = true
		if math.random() < 0.6 then
			MonsterEventService.SpawnCrabs(_preset)
		else
			DisasterEventService.TriggerLightningSquall()
		end
		return
	end

	-- ACT 3 (RISKY/SAFE FORK: 42-79%) — Peak Storm: Kraken + Rogue Wave "BRACE!"
	if progressPct >= 48 and not _act3KrakenDone and activeThreats < maxThreats then
		_act3KrakenDone = true
		MonsterEventService.SpawnKraken(_preset)
		return
	end
	if progressPct >= 64 and not _act3WaveDone then
		_act3WaveDone = true
		DisasterEventService.TriggerRogueWave(_preset)
		return
	end

	-- ACT 4 (SPRINT: 79-100%) — Final climactic wave
	if progressPct >= 84 and not _act4SprintDone and activeThreats < maxThreats then
		_act4SprintDone = true
		if math.random() < 0.5 then
			MonsterEventService.SpawnCrabs(_preset)
		else
			DisasterEventService.TriggerRogueWave(_preset)
		end
		return
	end

	-- Periodic background technical crisis pacing (only from Act 2 onward)
	if progressPct >= 18 then
		_nextTechTimer -= dt
		if _nextTechTimer <= 0 then
			_nextTechTimer = math.random(22, 32) * intervalMult
			if activeThreats < maxThreats then
				local roll = math.random(1, 4)
				if roll == 1 then
					HullFloodingService.SpawnBreach()
				elseif roll == 2 then
					CrisisSystemsService.TriggerCrisis("Engine")
				elseif roll == 3 then
					CrisisSystemsService.TriggerCrisis("Electrical")
				else
					CrisisSystemsService.TriggerCrisis("Fire")
				end
			end
		end
	end
end

return PacingDirectorService
