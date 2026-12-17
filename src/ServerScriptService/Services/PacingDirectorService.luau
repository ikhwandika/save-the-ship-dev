--!strict
-- PacingDirectorService (Phase A): 4-Act Expedition Pacing Director (0-4,800 stud / 6-8 min),
-- 3 Voyage Forecasts, 10-Min Hard Superstorm Timer, Breathing Cooldown, Mercy Brake,
-- Limited Boss Overlap, Hybrid Cause-and-Effect Wear-and-Tear, and Solo/1-6p Dynamic Scaling.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent:WaitForChild("CrisisSystemsService"))
local DisasterEventService = require(script.Parent:WaitForChild("DisasterEventService"))
local HullFloodingService = require(script.Parent:WaitForChild("HullFloodingService"))
local MonsterEventService = require(script.Parent:WaitForChild("MonsterEventService"))

local PacingDirectorService = {}

export type VoyageForecast = "SQUALL WATCH" | "CRAB MIGRATION" | "ABYSSAL HUNT"

local FORECASTS: { VoyageForecast } = { "SQUALL WATCH", "CRAB MIGRATION", "ABYSSAL HUNT" }
local FORECAST_HINTS: { [string]: string } = {
	["SQUALL WATCH"] = "FORECAST: SQUALL WATCH — EXPECT HEAVY LIGHTNING & WAVES!",
	["CRAB MIGRATION"] = "FORECAST: CRAB MIGRATION — KEEP FLINTLOCK [2] READY!",
	["ABYSSAL HUNT"] = "FORECAST: ABYSSAL HUNT — THE KRAKEN PROWLS EARLY!",
}

local _preset: DifficultyConfig.DifficultyPreset = DifficultyConfig.GetPreset("Normal")
local _forecast: VoyageForecast = "SQUALL WATCH"
local _forecastAnnounced = false
local _roundElapsed = 0

local _onboardingDone = false
local _act2ChaosDone = false
local _act3KrakenDone = false
local _act3WaveDone = false
local _act4SprintDone = false

local _breathingLeft = 0.0
local _wasMajorActive = false
local _bossOverlapLightningUsed = false
local _sinceLastTechCrisis = 0.0
local _prevTechCount = 0

local _stormTimeLeft = 600.0
local _warn3mDone = false
local _warn1mDone = false
local _warn30sDone = false
local _superstormTriggered = false
local _onSuperstormExpired: (() -> ())? = nil

local _lastTestAt: { [Player]: number } = {}

local function fireBanner(kind: string, text: string, duration: number)
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
	if alertEv and alertEv:IsA("RemoteEvent") then
		alertEv:FireAllClients({
			Action = "Banner",
			Kind = kind,
			Text = text,
			Duration = duration,
		})
	end
end

function PacingDirectorService.Init(remotesFolder: Folder, onSuperstormExpired: (() -> ())?)
	_onSuperstormExpired = onSuperstormExpired
	Workspace:SetAttribute("VS06_Difficulty", _preset.Name)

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
		elseif kind == "DifficultyNormal" then
			PacingDirectorService.SetDifficulty("Normal")
		elseif kind == "DifficultyHard" then
			PacingDirectorService.SetDifficulty("Hard")
		elseif kind == "DifficultyStorm" then
			PacingDirectorService.SetDifficulty("Storm")
		end
	end)

	Players.PlayerRemoving:Connect(function(p: Player)
		_lastTestAt[p] = nil
	end)
end

function PacingDirectorService.SetDifficulty(name: string)
	_preset = DifficultyConfig.GetPreset(name)
	Workspace:SetAttribute("VS06_Difficulty", _preset.Name)
end

function PacingDirectorService.GetPreset(): DifficultyConfig.DifficultyPreset
	return _preset
end

function PacingDirectorService.GetForecast(): VoyageForecast
	return _forecast
end

function PacingDirectorService.GetStormTimeLeft(): number
	return _stormTimeLeft
end

function PacingDirectorService.OnCastOff()
	if not _forecastAnnounced then
		_forecastAnnounced = true
		fireBanner("Clear", FORECAST_HINTS[_forecast] or ("FORECAST: " .. _forecast), 4.2)
	end
end

function PacingDirectorService.Reset()
	_forecast = FORECASTS[math.random(1, #FORECASTS)]
	_forecastAnnounced = false
	_roundElapsed = 0

	_onboardingDone = false
	_act2ChaosDone = false
	_act3KrakenDone = false
	_act3WaveDone = false
	_act4SprintDone = false

	_breathingLeft = 0.0
	_wasMajorActive = false
	_bossOverlapLightningUsed = false
	_sinceLastTechCrisis = 0.0
	_prevTechCount = 0

	_stormTimeLeft = _preset.SuperstormDurationSec
	_warn3mDone = false
	_warn1mDone = false
	_warn30sDone = false
	_superstormTriggered = false

	Workspace:SetAttribute("VS06_Difficulty", _preset.Name)
	Workspace:SetAttribute("VS08_VoyageForecast", _forecast)
	Workspace:SetAttribute("VS08_StormTimeLeft", math.ceil(_stormTimeLeft))
	Workspace:SetAttribute("VS08_SuperstormWarnStage", 0)
end

local function countActiveThreats(floodState: HullFloodingService.FloodState, crisisState: CrisisSystemsService.CrisisState): number
	local krakens, crabs = MonsterEventService.GetActiveCounts()
	local n = floodState.ActiveBreaches + crisisState.ActiveFires + krakens + (if crabs > 0 then 1 else 0)
	if crisisState.EngineFailed then n += 1 end
	if crisisState.ElectricalFailed then n += 1 end
	return n
end

local function countTechCrises(floodState: HullFloodingService.FloodState, crisisState: CrisisSystemsService.CrisisState): number
	local n = floodState.ActiveBreaches + crisisState.ActiveFires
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

	_roundElapsed += dt

	-- Announce rolled Voyage Forecast cleanly 2.5s into the voyage
	if not _forecastAnnounced and _roundElapsed >= 2.5 then
		_forecastAnnounced = true
		fireBanner("Clear", FORECAST_HINTS[_forecast] or ("FORECAST: " .. _forecast), 4.2)
	end

	-- 10-Minute Hard Voyage Superstorm Timer (prevents infinite STOP parking, incentivizes OVERDRIVE)
	if not _superstormTriggered then
		_stormTimeLeft = math.max(0, _stormTimeLeft - dt)
		local ceilSec = math.ceil(_stormTimeLeft)
		if Workspace:GetAttribute("VS08_StormTimeLeft") ~= ceilSec then
			Workspace:SetAttribute("VS08_StormTimeLeft", ceilSec)
		end

		if not _warn3mDone and _stormTimeLeft <= 180 then
			_warn3mDone = true
			Workspace:SetAttribute("VS08_SuperstormWarnStage", 1)
			fireBanner("Lightning", "SUPERSTORM CLOSING IN — 3:00 LEFT TO REACH HARBOR!", 4.5)
		elseif not _warn1mDone and _stormTimeLeft <= 60 then
			_warn1mDone = true
			Workspace:SetAttribute("VS08_SuperstormWarnStage", 2)
			fireBanner("Kraken", "SUPERSTORM CLOSING IN — 1:00 LEFT! PUSH OVERDRIVE!", 5.0)
		elseif not _warn30sDone and _stormTimeLeft <= 30 then
			_warn30sDone = true
			Workspace:SetAttribute("VS08_SuperstormWarnStage", 3)
			fireBanner("Kraken", "SUPERSTORM IMMINENT — 0:30 LEFT TO HARBOR!", 5.0)
		elseif _stormTimeLeft <= 0 then
			_superstormTriggered = true
			fireBanner("Kraken", "SUPERSTORM HIT THE SHIP! ABANDON SHIP!", 5.0)
			if _onSuperstormExpired then
				_onSuperstormExpired()
			end
			return
		end
	end

	-- Track Major Event state & Breathing Cooldown
	local krakens, crabs = MonsterEventService.GetActiveCounts()
	local krakenActive = krakens > 0
	local majorActive = krakenActive or crabs > 0 or DisasterEventService.IsAnyDisasterActive()
	if _wasMajorActive and not majorActive then
		_breathingLeft = _preset.BreathingCooldownSec
		_bossOverlapLightningUsed = false
	end
	_wasMajorActive = majorActive

	if not majorActive and _breathingLeft > 0 then
		_breathingLeft = math.max(0, _breathingLeft - dt)
	end

	-- Track technical crisis activity for Hybrid Wear-and-Tear Failsafe
	local techNow = countTechCrises(floodState, crisisState)
	if techNow > _prevTechCount then
		_sinceLastTechCrisis = 0.0
	elseif progressPct >= 18 then
		_sinceLastTechCrisis += dt
	end
	_prevTechCount = techNow

	local pCount = math.max(1, #Players:GetPlayers())
	local maxThreats = DifficultyConfig.GetMaxConcurrent(_preset, pCount)
	local activeThreats = countActiveThreats(floodState, crisisState)
	local mercyPaused = floodState.WaterLevel >= _preset.MercyWaterThreshold

	-- ACT 1 (BAY: 0-17%) — Zero-Text-Wall Onboarding: 1 gentle breach at 10% with clear story banner
	if progressPct >= 10 and not _onboardingDone then
		_onboardingDone = true
		HullFloodingService.SpawnBreach()
		fireBanner("Crabs", "RUSTY PIPE BURST BELOW DECK! PRESS [F] AUTO & PATCH!", 4.5)
		return
	end

	-- Mercy Brake & Breathing Cooldown gate all new chaos/wear spawns
	if mercyPaused or _breathingLeft > 0 then
		return
	end

	-- ACT 2 (SHIPWRECK STRAIT: 17-42%) — 1st Chaos Event (biased by Voyage Forecast)
	if progressPct >= 24 and not _act2ChaosDone and activeThreats < maxThreats and not krakenActive then
		_act2ChaosDone = true
		local crabChance = if _forecast == "CRAB MIGRATION" then 0.85 elseif _forecast == "SQUALL WATCH" then 0.25 else 0.55
		if math.random() < crabChance then
			MonsterEventService.SpawnCrabs(_preset)
		else
			DisasterEventService.TriggerLightningSquall()
		end
		return
	end

	-- ACT 3 (SEA-STACK FORK: 42-79%) — Abyssal Kraken Boss (earlier under ABYSSAL HUNT forecast!)
	local krakenTriggerPct = if _forecast == "ABYSSAL HUNT" then 42 else 48
	if progressPct >= krakenTriggerPct and not _act3KrakenDone and activeThreats < maxThreats then
		_act3KrakenDone = true
		MonsterEventService.SpawnKraken(_preset)
		return
	end

	-- Limited Boss Overlap: 1 Lightning Squall allowed during Kraken (especially under SQUALL WATCH / ABYSSAL HUNT)
	if krakenActive and not _bossOverlapLightningUsed and not DisasterEventService.IsAnyDisasterActive() then
		if progressPct >= (krakenTriggerPct + 8) and activeThreats < maxThreats then
			_bossOverlapLightningUsed = true
			DisasterEventService.TriggerLightningSquall()
			return
		end
	end

	-- ACT 3 Rogue Wave (held back during Kraken unless AllowWaveDuringKraken == true in Storm!)
	if progressPct >= 64 and not _act3WaveDone then
		if (not krakenActive) or _preset.AllowWaveDuringKraken then
			_act3WaveDone = true
			DisasterEventService.TriggerRogueWave(_preset)
			return
		end
	end

	-- ACT 4 (LIGHTHOUSE HARBOR SPRINT: 79-100%) — Final climactic wave (forecast-weighted)
	if progressPct >= 84 and not _act4SprintDone and activeThreats < maxThreats then
		if (not krakenActive) or _preset.AllowWaveDuringKraken then
			_act4SprintDone = true
			local waveChance = if _forecast == "SQUALL WATCH" then 0.80 elseif _forecast == "CRAB MIGRATION" then 0.20 else 0.50
			if math.random() < waveChance then
				DisasterEventService.TriggerRogueWave(_preset)
			else
				MonsterEventService.SpawnCrabs(_preset)
			end
			return
		end
	end

	-- Hybrid Light Wear-and-Tear Failsafe (only if no technical crisis happened for WearAndTearSec)
	if progressPct >= 18 and _sinceLastTechCrisis >= _preset.WearAndTearSec and activeThreats < maxThreats and not krakenActive then
		_sinceLastTechCrisis = 0.0
		if not crisisState.EngineFailed and math.random() < 0.5 then
			CrisisSystemsService.TriggerCrisis("Engine")
			fireBanner("Lightning", "OLD ENGINE STRAINED! GRAB WRENCH & REPAIR!", 3.8)
		elseif not crisisState.ElectricalFailed then
			CrisisSystemsService.TriggerCrisis("Electrical")
			fireBanner("Lightning", "LOOSE WIRING SPARKED! FIX BREAKER PANEL!", 3.8)
		else
			HullFloodingService.SpawnBreach()
			fireBanner("Crabs", "HULL SEAM WEAKENED UNDER PRESSURE! PATCH LEAK!", 3.8)
		end
	end
end

return PacingDirectorService
