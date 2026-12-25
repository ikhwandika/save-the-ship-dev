--!strict
-- PacingDirectorService (Phase A): 4-Act Expedition Pacing Director (0-6,800 stud),
-- 3 Voyage Forecasts, S1 3-Stage Escalating Storm, Breathing Cooldown, Mercy Brake,
-- Limited Boss Overlap, Hybrid Cause-and-Effect Wear-and-Tear, and Solo/1-6p Dynamic Scaling.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DifficultyConfig = require(Shared:WaitForChild("Config"):WaitForChild("DifficultyConfig"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local SectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("CrisisSystemsService"))
local DisasterEventService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("DisasterEventService"))
local HullFloodingService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("HullFloodingService"))
local MonsterEventService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("MonsterEventService"))

local PacingDirectorService = {}

export type VoyageForecast = "SQUALL WATCH" | "CRAB MIGRATION" | "ABYSSAL HUNT"

local FORECASTS: { VoyageForecast } = { "SQUALL WATCH", "CRAB MIGRATION", "ABYSSAL HUNT" }
local FORECAST_HINTS: { [string]: string } = {
	["SQUALL WATCH"] = "FORECAST: SQUALL WATCH Ã¢â‚¬â€ EXPECT HEAVY LIGHTNING & WAVES!",
	["CRAB MIGRATION"] = "FORECAST: CRAB MIGRATION Ã¢â‚¬â€ KEEP FLINTLOCK [2] READY!",
	["ABYSSAL HUNT"] = "FORECAST: ABYSSAL HUNT Ã¢â‚¬â€ THE KRAKEN PROWLS EARLY!",
}

local _preset: DifficultyConfig.DifficultyPreset = DifficultyConfig.GetPreset("Normal")
local _forecast: VoyageForecast = "SQUALL WATCH"
local _forecastAnnounced = false
local _roundElapsed = 0

local _onboardingDone = false
local _act2ChaosDone = false
local _act3KrakenDone = false
local _krakenTriggerPct = 48
local _act3WaveDone = false
local _act4SprintDone = false

local _breathingLeft = 0.0
local _wasMajorActive = false
local _bossOverlapLightningUsed = false
local _sinceLastTechCrisis = 0.0
local _prevTechCount = 0
local _nextDynamicEventIn = 34.0
local _stormStage = 1
local _abyssalPulseTimer = 0.0
local _activeCrewCountProvider: (() -> number)? = nil

local function getActiveCrewCount(): number
	if _activeCrewCountProvider then
		return math.max(1, _activeCrewCountProvider())
	end
	return math.max(1, #Players:GetPlayers())
end

function PacingDirectorService.SetActiveCrewCountProvider(provider: (() -> number)?)
	_activeCrewCountProvider = provider
end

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

function PacingDirectorService.Init(remotesFolder: Folder, _: (() -> ())?)
	Workspace:SetAttribute("VS06_Difficulty", _preset.Name)

	local r = Net.GetEvent(Net.Events.VS06_RequestTestEvent)

	r.OnServerEvent:Connect(function(player: Player, kind: any)
		if not FeatureFlags.IsDevAuthorized(player) or type(kind) ~= "string" then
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
			PacingDirectorService.SetDifficulty("Sailor's Nightmare")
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

function PacingDirectorService.GetStormStage(): number
	return _stormStage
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
	_krakenTriggerPct = if _forecast == "ABYSSAL HUNT" then math.random(35, 50) else math.random(42, 68)
	_act3WaveDone = false
	_act4SprintDone = false

	_breathingLeft = 0.0
	_wasMajorActive = false
	_bossOverlapLightningUsed = false
	_sinceLastTechCrisis = 0.0
	_prevTechCount = 0
	_nextDynamicEventIn = 32.0
	_stormStage = 1
	_abyssalPulseTimer = 0.0

	Workspace:SetAttribute("VS06_Difficulty", _preset.Name)
	Workspace:SetAttribute("VS08_VoyageForecast", _forecast)
	Workspace:SetAttribute("VS10_KrakenWindowPct", _krakenTriggerPct)
	Workspace:SetAttribute("STS_StormStage", 1)
	Workspace:SetAttribute("STS_StormName", "CALM")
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
	if arrived then
		return
	end

	-- Announce rolled Voyage Forecast cleanly 2.5s into the voyage
	if not _forecastAnnounced and _roundElapsed >= 2.5 then
		_forecastAnnounced = true
		fireBanner("Clear", FORECAST_HINTS[_forecast] or ("FORECAST: " .. _forecast), 4.2)
	end

	-- Track Major Event state & Breathing Cooldown
	local krakens, crabs = MonsterEventService.GetActiveCounts()
	local krakenActive = krakens > 0
	local majorActive = krakenActive or crabs > 0 or DisasterEventService.IsAnyDisasterActive()

	local pCount = getActiveCrewCount()
	local maxThreats = DifficultyConfig.GetMaxConcurrent(_preset, pCount)
	local activeThreats = countActiveThreats(floodState, crisisState)
	local mercyPaused = floodState.WaterLevel >= _preset.MercyWaterThreshold

	-- Blueprint D1 Solo Anchor Safe-State (0.35x storm/crisis progression while solo & anchored)
	local soloAnchorRate = if pCount <= 1 and Workspace:GetAttribute("VS08_AnchorDropped") == true then 0.35 else 1.0
	local sec = tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1
	local sectorDef = SectorConfig.Get(sec)
	local sectorScale = sectorDef.DifficultyScale or 1.0
	local stormMult = sectorDef.StormTimeMult or 1.0

	_roundElapsed += dt * soloAnchorRate

	-- S1 Escalating Storm (no hard 10:00 auto-lose timer; ship only sinks naturally at 100% flood)
	local squallTime = 150.0 * stormMult
	local abyssalTime = 330.0 * stormMult
	if _stormStage < 2 and (progressPct >= 30 or _roundElapsed >= squallTime) then
		_stormStage = 2
		Workspace:SetAttribute("STS_StormStage", 2)
		Workspace:SetAttribute("STS_StormName", "SQUALL")
		Workspace:SetAttribute("VS08_SuperstormWarnStage", 1)
		fireBanner("Lightning", "SQUALL RISING! +25% FISHING LUCK Ã¢â‚¬â€ WATCH THE HULL!", 4.5)
	elseif _stormStage < 3 and (progressPct >= 68 or _roundElapsed >= abyssalTime) then
		_stormStage = 3
		Workspace:SetAttribute("STS_StormStage", 3)
		Workspace:SetAttribute("STS_StormName", "ABYSSAL_STORM")
		Workspace:SetAttribute("VS08_SuperstormWarnStage", 2)
		fireBanner("Kraken", "ABYSSAL STORM! 2x MYTHIC & SECRET ODDS Ã¢â‚¬â€ SURVIVE THE WAVES!", 5.0)
	end

	local anyCrisisActive = majorActive or (activeThreats > 0)
	if _wasMajorActive and not anyCrisisActive then
		local pCountNow = getActiveCrewCount()
		local scaledBreath = _preset.BreathingCooldownSec * DifficultyConfig.GetCrisisIntervalMult(_preset, pCountNow)
		local minBreath = if _preset.Name == "Sailor's Nightmare"
			then (if pCountNow <= 1 then 8.0 else 6.0)
			else (if pCountNow <= 1 then 18.0 else 12.0)
		_breathingLeft = math.max(minBreath, scaledBreath)
		_bossOverlapLightningUsed = false
	end
	_wasMajorActive = anyCrisisActive

	if not anyCrisisActive and _breathingLeft > 0 then
		_breathingLeft = math.max(0, _breathingLeft - dt)
	end

	-- Track technical crisis activity for Hybrid Wear-and-Tear Failsafe (slower in Calm Seas, scaled by sector & solo anchor)
	local calmMult = if _stormStage == 1 then 0.60 elseif _stormStage == 2 then 1.0 else 1.20
	local techNow = countTechCrises(floodState, crisisState)
	if techNow > _prevTechCount then
		_sinceLastTechCrisis = 0.0
	elseif progressPct >= 14 then
		_sinceLastTechCrisis += dt * calmMult * sectorScale * soloAnchorRate
	end
	_prevTechCount = techNow

	if mercyPaused or _breathingLeft > 0 then
		return
	end

	-- ACT 1 (DEPARTURE BAY: 0-24%) Ã¢â‚¬â€ Shifted to 24% so crew can reach Fishing Zone 1 (~22%) before first crisis
	if progressPct >= 24 and not _onboardingDone and activeThreats < maxThreats and not majorActive then
		_onboardingDone = true
		if _forecast == "CRAB MIGRATION" then
			MonsterEventService.SpawnCrabs(_preset)
		else
			DisasterEventService.TriggerLightningSquall()
		end
		return
	end

	-- ACT 2 (SHIPWRECK STRAIT: 24-42%) Ã¢â‚¬â€ 1st Major Chaos Beat (shifted 19% -> 30% for cleaner pacing)
	if progressPct >= 30 and not _act2ChaosDone and activeThreats < maxThreats and not krakenActive then
		_act2ChaosDone = true
		local crabChance = if _forecast == "CRAB MIGRATION" then 0.85 elseif _forecast == "SQUALL WATCH" then 0.25 else 0.55
		if math.random() < crabChance then
			MonsterEventService.SpawnCrabs(_preset)
		else
			DisasterEventService.TriggerLightningSquall()
		end
		return
	end

	-- ACT 3 (SEA-STACK FORK / ABYSSAL: 35-68% randomized window per round) Ã¢â‚¬â€ Abyssal Kraken Boss
	local krakenTriggerPct = _krakenTriggerPct
	if progressPct >= krakenTriggerPct and not _act3KrakenDone and activeThreats < maxThreats then
		_act3KrakenDone = true
		MonsterEventService.SpawnKraken(_preset)
		return
	end

	-- Limited Boss Overlap: 1 Lightning Squall allowed during Kraken (disabled in Solo Normal for fair solo loop!)
	local allowBossLightning = not (pCount <= 1 and _preset.Name == "Normal")
	if allowBossLightning and krakenActive and not _bossOverlapLightningUsed and not DisasterEventService.IsAnyDisasterActive() then
		if progressPct >= (krakenTriggerPct + 8) and activeThreats < maxThreats then
			_bossOverlapLightningUsed = true
			DisasterEventService.TriggerLightningSquall()
			return
		end
	end

	-- ACT 3 Rogue Wave (held back during Kraken unless AllowWaveDuringKraken == true in Storm!)
	if progressPct >= 64 and not _act3WaveDone and activeThreats < maxThreats and not DisasterEventService.IsAnyDisasterActive() then
		if (not krakenActive) or _preset.AllowWaveDuringKraken then
			_act3WaveDone = true
			DisasterEventService.TriggerRogueWave(_preset)
			return
		end
	end

	-- ACT 4 (LIGHTHOUSE HARBOR SPRINT: 79-100%) Ã¢â‚¬â€ Final climactic wave (forecast-weighted)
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

	-- Dynamic Recurring Encounter Scheduler (eliminates dead air between acts while respecting MaxThreats & Forecast!)
	if progressPct >= 20 and not majorActive and activeThreats < maxThreats then
		local stageSpeed = if _stormStage == 1 then 0.65 elseif _stormStage == 2 then 1.0 else 1.25
		_nextDynamicEventIn -= dt * stageSpeed * sectorScale * soloAnchorRate
		if _nextDynamicEventIn <= 0 then
			local mult = DifficultyConfig.GetCrisisIntervalMult(_preset, pCount)
			local baseCd = if progressPct >= 79 then 18.0 elseif progressPct >= 42 then 27.0 else 34.0
			_nextDynamicEventIn = math.max(12.0, baseCd * mult)

			local r = math.random()
			if _forecast == "SQUALL WATCH" then
				if r < 0.48 then
					DisasterEventService.TriggerRogueWave(_preset)
				elseif r < 0.84 then
					DisasterEventService.TriggerLightningSquall()
				else
					MonsterEventService.SpawnCrabs(_preset)
				end
			elseif _forecast == "CRAB MIGRATION" then
				if r < 0.58 then
					MonsterEventService.SpawnCrabs(_preset)
				elseif r < 0.82 then
					DisasterEventService.TriggerLightningSquall()
				else
					DisasterEventService.TriggerRogueWave(_preset)
				end
			else -- ABYSSAL HUNT
				if r < 0.42 then
					DisasterEventService.TriggerRogueWave(_preset)
				elseif r < 0.78 then
					MonsterEventService.SpawnCrabs(_preset)
				else
					DisasterEventService.TriggerLightningSquall()
				end
			end
			return
		end
	end

	-- Physical Encounter Failsafe: keeps crew engaged on long clean-steering stretches via visible world hazards (zero invisible damage!)
	if _preset.WearAndTearSec > 0 and progressPct >= 18 and techNow == 0 and activeThreats < maxThreats and not majorActive then
		if _sinceLastTechCrisis >= _preset.WearAndTearSec then
			_sinceLastTechCrisis = 0.0
			local roll = math.random()
			if roll < 0.40 then
				DisasterEventService.TriggerRogueWave(_preset)
			elseif roll < 0.75 then
				DisasterEventService.TriggerLightningSquall()
			else
				MonsterEventService.SpawnCrabs(_preset)
			end
		end
	end
end

function PacingDirectorService.AddZoneTension(amount: number)
	_nextDynamicEventIn = math.max(8.0, _nextDynamicEventIn - math.max(0, amount))
end

return PacingDirectorService
