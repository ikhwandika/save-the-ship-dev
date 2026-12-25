--!strict
-- DisasterEventService (VS-06 Overhaul): Server-authoritative Multi-Beat Lightning Squall
-- (3 staggered strikes on open deck) & Rogue Wave (4.5s sculpted curling wave telegraph +
-- Brace for Impact + heavy heel & hull surge) with Dynamic Dark Abyssal Weather triggers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DifficultyConfig = require(Shared:WaitForChild("Config"):WaitForChild("DifficultyConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("CrisisSystemsService"))
local HullFloodingService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("HullFloodingService"))
local ShipPhysicsRagdollService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipPhysicsRagdollService"))

local DisasterEventService = {}

local UPPER_DECK_LOCAL_Y = ShipConfig.DeckUpperY -- +13.5 studs above hullRoot (exact Main Deck top)

local _hullRoot: BasePart? = nil
local _alertRemote: RemoteEvent? = nil
local _waveActive = false
local _waveTimer = 0
local _waveSide = 1
local _waveRollImpulse = 0

local _squallRemaining = 0
local _squallToken = 0
local _lightningActive = false
local _lightningTimer = 0
local _lightningLocalPos = Vector3.zero
local _weatherClearAt = 0
local _braceUntil: { [Player]: number } = {}
local _lastBraceAt: { [Player]: number } = {}

local MAX_BRACE_DURATION_SEC = 6.0
local BRACE_COOLDOWN_SEC = 1.2

local function pickOpenDeckLocalPos(): Vector3
	-- Pick open bow (-48..-26) or open stern (+26..+48) so strikes land visibly on open wooden deck
	local useBow = math.random() < 0.55
	local z = if useBow then math.random(-46, -26) else math.random(26, 46)
	local x = math.random(-17, 17)
	return Vector3.new(x, UPPER_DECK_LOCAL_Y, z)
end

local function isBraceAllowedNow(): boolean
	if _waveActive or _lightningActive or _squallRemaining > 0 then
		return true
	end
	local krakenFactor = tonumber(workspace:GetAttribute("VS06_KrakenSpeedFactor")) or 1.0
	return krakenFactor < 0.99
end

function DisasterEventService.Init(_remotesFolder: Folder?)
	_alertRemote = Net.GetEvent(Net.Events.VS06_DisasterAlert)
	local braceRemote = Net.GetEvent(Net.Events.VS06_SetBracing)

	braceRemote.OnServerEvent:Connect(function(player: Player, isBracing: unknown)
		local now = os.clock()
		if isBracing ~= true then
			_braceUntil[player] = nil
			player:SetAttribute("VS06_Bracing", false)
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not (char and hum and hum.Health > 0 and char:GetAttribute("VS01_Ragdolled") ~= true) then
			_braceUntil[player] = nil
			player:SetAttribute("VS06_Bracing", false)
			braceRemote:FireClient(player, false)
			return
		end
		if not isBraceAllowedNow() then
			_braceUntil[player] = nil
			player:SetAttribute("VS06_Bracing", false)
			braceRemote:FireClient(player, false)
			return
		end
		if _braceUntil[player] and now < _braceUntil[player] then
			return
		end
		if now - (_lastBraceAt[player] or 0) < BRACE_COOLDOWN_SEC then
			player:SetAttribute("VS06_Bracing", false)
			braceRemote:FireClient(player, false)
			return
		end
		_lastBraceAt[player] = now
		_braceUntil[player] = now + MAX_BRACE_DURATION_SEC
		player:SetAttribute("VS06_Bracing", true)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_braceUntil[player] = nil
		_lastBraceAt[player] = nil
	end)
end

function DisasterEventService.AttachVessel(vessel: Model)
	_hullRoot = vessel.PrimaryPart
end

function DisasterEventService.Reset()
	local wasWaveActive = _waveActive
	_waveActive = false
	_waveTimer = 0
	_waveRollImpulse = 0
	_squallRemaining = 0
	_squallToken += 1
	_lightningActive = false
	if _alertRemote then
		if wasWaveActive then
			_alertRemote:FireAllClients({ Action = "RogueWaveCancel" })
		end
		_alertRemote:FireAllClients({ Action = "Weather", Mode = "Clear" })
	end
	_lightningTimer = 0
	_weatherClearAt = 0
	table.clear(_braceUntil)
	table.clear(_lastBraceAt)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("VS06_Bracing", false)
	end
	workspace:SetAttribute("VS06_WaveRollBias", 0)
	workspace:SetAttribute("VS06_DisasterActive", false)
end

function DisasterEventService.GetWaveRollBias(): number
	return _waveRollImpulse
end

function DisasterEventService.IsWaveActive(): boolean
	return _waveActive
end

function DisasterEventService.IsLightningActive(): boolean
	return _lightningActive or _squallRemaining > 0
end

function DisasterEventService.IsAnyDisasterActive(): boolean
	return _waveActive or _lightningActive or _squallRemaining > 0
end

function DisasterEventService.TriggerRogueWave(preset: DifficultyConfig.DifficultyPreset): boolean
	if _waveActive then
		return false
	end
	_waveActive = true
	local cd = preset.RogueWaveTelegraphSec
	_waveTimer = cd
	_waveSide = if math.random() < 0.5 then -1 else 1
	_weatherClearAt = 0
	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "Weather", Mode = "Storm" })
		_alertRemote:FireAllClients({
			Action = "RogueWaveStart",
			Countdown = cd,
			Side = _waveSide,
		})
	end
	return true
end

local function queueNextLightningStrike()
	local root = _hullRoot
	if not root then
		_squallRemaining = 0
		return
	end
	_lightningActive = true
	_lightningTimer = 2.0
	_lightningLocalPos = pickOpenDeckLocalPos()
	local worldPos = root.CFrame:PointToWorldSpace(_lightningLocalPos)
	if _alertRemote then
		_alertRemote:FireAllClients({
			Action = "LightningTelegraph",
			Pos = worldPos,
			LocalPos = _lightningLocalPos,
			Duration = 2.0,
			StrikeIndex = 4 - _squallRemaining,
		})
	end
end

function DisasterEventService.TriggerLightningSquall(): boolean
	local root = _hullRoot
	if not root or _lightningActive or _squallRemaining > 0 then
		return false
	end
	_squallRemaining = 3 -- Multi-beat 3-strike dark abyssal squall!
	_weatherClearAt = 0
	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "Weather", Mode = "Storm" })
	end
	queueNextLightningStrike()
	return true
end

function DisasterEventService.Step(dt: number)
	if math.abs(_waveRollImpulse) > 0.05 then
		_waveRollImpulse *= math.max(0, 1 - dt * 2.0)
	else
		_waveRollImpulse = 0
	end

	-- 1. Rogue Wave Countdown & Impact
	if _waveActive then
		_waveTimer -= dt
		if _waveTimer <= 0 then
			_waveActive = false
			_waveRollImpulse = _waveSide * 20.0
			_weatherClearAt = os.clock() + 3.2
			if _alertRemote then
				_alertRemote:FireAllClients({ Action = "RogueWaveImpact", Side = _waveSide })
			end
			for _, p in ipairs(Players:GetPlayers()) do
				if p:GetAttribute("VS06_Bracing") ~= true then
					local lateral = if _hullRoot
						then _hullRoot.CFrame:VectorToWorldSpace(Vector3.new(_waveSide * 50, 0, 0))
						else Vector3.new(_waveSide * 50, 0, 0)
					ShipPhysicsRagdollService.TriggerRagdoll(p, 2.0, lateral + Vector3.new(0, 22, 0))
				end
			end
			if math.random() < 0.35 and HullFloodingService.GetWaterLevel() < 82 then
				HullFloodingService.SpawnBreach()
			end
		end
	end

	-- 2. Lightning Squall Multi-Beat Strikes
	if _lightningActive and _hullRoot then
		_lightningTimer -= dt
		if _lightningTimer <= 0 then
			_lightningActive = false
			local strikeWorld = _hullRoot.CFrame:PointToWorldSpace(_lightningLocalPos)
			if _alertRemote then
				_alertRemote:FireAllClients({ Action = "LightningStrike", Pos = strikeWorld, LocalPos = _lightningLocalPos })
			end
			for _, p in ipairs(Players:GetPlayers()) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					local lp = _hullRoot.CFrame:PointToObjectSpace(hrp.Position)
					local dx = lp.X - _lightningLocalPos.X
					local dz = lp.Z - _lightningLocalPos.Z
					if math.abs(lp.Y - ShipConfig.DeckUpperY) <= 6.5 and (dx * dx + dz * dz) <= (14 * 14) then
						ShipPhysicsRagdollService.TriggerRagdoll(p, 1.8, Vector3.new(math.random(-28, 28), 26, math.random(-28, 28)))
					end
				end
			end
			if _squallRemaining == 1 then
				if HullFloodingService.GetWaterLevel() < 60 and math.random() < 0.55 then
					CrisisSystemsService.TriggerCrisis("Fire")
				else
					CrisisSystemsService.TriggerCrisis("Electrical")
				end
			end

			_squallRemaining -= 1
			if _squallRemaining > 0 then
				local tok = _squallToken
				task.delay(0.85, function()
					if tok == _squallToken and _squallRemaining > 0 and not _lightningActive then
						queueNextLightningStrike()
					end
				end)
			else
				_weatherClearAt = os.clock() + 2.8
			end
		end
	end

	-- Restore clear weather after disaster ends (only if Kraken Boss is not active)
	if _weatherClearAt > 0 and os.clock() >= _weatherClearAt then
		_weatherClearAt = 0
		local krakenFactor = tonumber(workspace:GetAttribute("VS06_KrakenSpeedFactor")) or 1.0
		if not _waveActive and not _lightningActive and _squallRemaining <= 0 and krakenFactor >= 0.99 then
			if _alertRemote then
				_alertRemote:FireAllClients({ Action = "Weather", Mode = "Clear" })
			end
		end
	end

	-- Auto-expire bracing windows & clear if ragdolled or no threat active
	local nowClock = os.clock()
	local allowBrace = isBraceAllowedNow()
	for p, untilAt in pairs(_braceUntil) do
		local char = p.Character
		local isRag = char ~= nil and char:GetAttribute("VS01_Ragdolled") == true
		if p.Parent == nil or not allowBrace or isRag or nowClock >= untilAt then
			_braceUntil[p] = nil
			if p.Parent ~= nil then
				p:SetAttribute("VS06_Bracing", false)
			end
		end
	end

	local prevRoll = tonumber(workspace:GetAttribute("VS06_WaveRollBias"))
	if prevRoll == nil or math.abs(prevRoll - _waveRollImpulse) > 0.01 then
		workspace:SetAttribute("VS06_WaveRollBias", _waveRollImpulse)
	end
	local disActive = _waveActive or _lightningActive or (_squallRemaining > 0)
	if workspace:GetAttribute("VS06_DisasterActive") ~= disActive then
		workspace:SetAttribute("VS06_DisasterActive", disActive)
	end
end

return DisasterEventService
