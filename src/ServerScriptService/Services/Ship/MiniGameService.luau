--!strict
-- MiniGameService (VS-05): Server-authoritative 5-type repair mini-games with
-- preserved progress on ragdoll/cancel and co-op additive boost (GDI-L2-Q06, L2-Q08).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local MiniGameConfig = require(Shared:WaitForChild("Config"):WaitForChild("MiniGameConfig"))
local ToolRoleService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ToolRoleService"))
local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))
local FishingService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("FishingService"))

local MiniGameService = {}

export type StationKind = MiniGameConfig.StationKind

type StationEntry = {
	Id: string,
	Kind: StationKind,
	Part: BasePart,
	OnComplete: () -> (),
	Progress: number,
}

local _stations: { [string]: StationEntry } = {}
local _playerStation: { [Player]: string } = {}
local _lastStepAt: { [Player]: number } = {}
local _sessionOpenedAt: { [Player]: number } = {}
local _sessionContributed: { [Player]: number } = {}
local _gainBudget: { [Player]: number } = {}
local _lastBudgetAt: { [Player]: number } = {}
local _lastMissAt: { [string]: number } = {}
local _stunnedUntil: { [Player]: number } = {}
local _ragdollConns: { [Player]: RBXScriptConnection } = {}
local _stateRemote: RemoteEvent? = nil

local function isSafeHarborOrDocked(): boolean
	local ph = workspace:GetAttribute("VS08_VoyagePhase")
	return ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "ARRIVED" or workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true
end

local function sendState(player: Player, payload: { [string]: any })
	if _stateRemote then
		_stateRemote:FireClient(player, payload)
	end
end

local function missingRequiredTool(player: Player, kind: StationKind): string?
	local req = MiniGameConfig.MatchTool[kind]
	if req and ToolRoleService.GetPlayerTool(player) ~= req then
		return req
	end
	return nil
end

local function clearPlayerStation(player: Player)
	_playerStation[player] = nil
	if player.Parent then
		player:SetAttribute("VS05_RepairLoop", "")
	end
end

local function isPlayerValidForStation(player: Player, station: StationEntry): boolean
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (char and hum and hrp and hrp:IsA("BasePart") and station.Part.Parent) then
		return false
	end
	if hum.Health <= 0 or char:GetAttribute("VS01_Ragdolled") == true then
		return false
	end
	return (hrp.Position - station.Part.Position).Magnitude <= MiniGameConfig.MaxStationDistance
end

function MiniGameService.Init(_remotesFolder: Folder?)
	_stateRemote = Net.GetEvent(Net.Events.VS05_MiniGameState)
	local stepRemote = Net.GetEvent(Net.Events.VS05_MiniGameStep)

	stepRemote.OnServerEvent:Connect(function(player: Player, action: unknown, quality: unknown)
		if isSafeHarborOrDocked() then
			clearPlayerStation(player)
			sendState(player, { Action = "Close" })
			return
		end
		local sid = _playerStation[player]
		if not sid then
			return
		end
		if action == "Cancel" then
			clearPlayerStation(player)
			sendState(player, { Action = "Close" })
			return
		end
		if action ~= "Hit" and action ~= "Miss" then
			return
		end

		local station = _stations[sid]
		if not station or not isPlayerValidForStation(player, station) then
			clearPlayerStation(player)
			sendState(player, { Action = "Close" })
			return
		end

		local limits = MiniGameConfig.StepLimits[station.Kind]
		local now = os.clock()

		-- Process StunClose before MinInterval and _lastMissAt rate limits so server never stays stuck repairing.
		if action == "Miss" and quality == "StunClose" then
			clearPlayerStation(player)
			_stunnedUntil[player] = now + MiniGameConfig.StunDurationSec
			if (now - (_lastMissAt[sid] or 0)) >= 1.2 then
				_lastMissAt[sid] = now
				station.Progress = math.max(0, station.Progress - MiniGameConfig.MissPenalty.StunClose)
			end
			sendState(player, {
				Action = "Close",
				Reason = "Stun",
				Progress = station.Progress,
			})
			for p, activeSid in pairs(_playerStation) do
				if activeSid == sid then
					sendState(p, {
						Action = "Update",
						StationId = sid,
						Progress = station.Progress,
						Miss = true,
						Severe = true,
					})
				end
			end
			return
		end

		if now - (_lastStepAt[player] or 0) < limits.MinInterval then
			return
		end
		_lastStepAt[player] = now

		local missing = missingRequiredTool(player, station.Kind)
		if missing then
			clearPlayerStation(player)
			sendState(player, { Action = "NeedTool", RequiredTool = missing })
			return
		end

		if action == "Miss" then
			local nowMiss = os.clock()
			if (nowMiss - (_lastMissAt[sid] or 0)) < 1.2 then
				return
			end
			_lastMissAt[sid] = nowMiss
			local penalty = if quality == "Overheat"
				then MiniGameConfig.MissPenalty.Overheat
				else MiniGameConfig.MissPenalty.Normal
			station.Progress = math.max(0, station.Progress - penalty)
			for p, activeSid in pairs(_playerStation) do
				if activeSid == sid then
					sendState(p, {
						Action = "Update",
						StationId = sid,
						Progress = station.Progress,
						Miss = true,
						Severe = (quality == "Overheat"),
					})
				end
			end
			return
		end

		local q = if quality == "Perfect"
			then "Perfect"
			elseif quality == "Great" then "Great"
			elseif quality == "FastFlip" then "FastFlip"
			elseif quality == "SeqFast" then "SeqFast"
			elseif quality == "SeqStep" then "SeqStep"
			elseif quality == "NailHalf" then "NailHalf"
			elseif quality == "NailFull" then "NailFull"
			elseif quality == "PassiveTick" then "PassiveTick"
			elseif quality == "Good" then "Good"
			elseif quality == "TurboTick" then "TurboTick"
			elseif quality == "Tick" then "Tick"
			else "Normal"

		local rawGain = MiniGameConfig.ComputeGain(station.Kind, q)
		local hasToolbelt = player:GetAttribute("GP_MasterToolbelt") == true
		if hasToolbelt then
			rawGain *= 1.15
		end
		local prevBudgetAt = _lastBudgetAt[player] or (now - 1.0)
		local mult = if hasToolbelt then 1.15 else 1.0
		local effectiveMaxPerSec = limits.MaxPerSec * mult
		local effectiveBurst = limits.Burst * mult
		local budget = math.min(effectiveBurst, (_gainBudget[player] or effectiveBurst) + (now - prevBudgetAt) * effectiveMaxPerSec)
		_lastBudgetAt[player] = now
		local appliedGain = math.min(rawGain, budget)

		-- Enforce cumulative session duration ceiling tied to station kind limits (prevents speed-hack spoofing without throttling legitimate Great/Turbo/Patch hits)
		local openedAt = _sessionOpenedAt[player] or now
		local elapsed = math.max(0, now - openedAt)
		local maxAllowedTotal = effectiveBurst + elapsed * effectiveMaxPerSec
		local contributed = _sessionContributed[player] or 0
		appliedGain = math.min(appliedGain, math.max(0, maxAllowedTotal - contributed))
		if appliedGain <= 0.01 then
			return
		end
		_gainBudget[player] = budget - appliedGain
		_sessionContributed[player] = contributed + appliedGain

		station.Progress = math.clamp(station.Progress + appliedGain, 0, 100)

		if station.Progress >= 100 then
			station.Progress = 0
			for p, activeSid in pairs(_playerStation) do
				if activeSid == sid then
					clearPlayerStation(p)
					RoundAwardTracker.RecordRepair(p)
					sendState(p, { Action = "Complete", StationId = sid })
				end
			end
			station.OnComplete()
		else
			for p, activeSid in pairs(_playerStation) do
				if activeSid == sid then
					sendState(p, {
						Action = "Update",
						StationId = sid,
						Progress = station.Progress,
					})
				end
			end
		end
	end)

	local function disconnectRagdollConn(player: Player)
		local conn = _ragdollConns[player]
		if conn then
			conn:Disconnect()
			_ragdollConns[player] = nil
		end
	end

	PlayerLifecycle.OnCharacterAdded(function(player: Player, char: Model)
		disconnectRagdollConn(player)
		_ragdollConns[player] = char:GetAttributeChangedSignal("VS01_Ragdolled"):Connect(function()
			if char:GetAttribute("VS01_Ragdolled") == true and _playerStation[player] then
				clearPlayerStation(player)
				sendState(player, { Action = "Close" })
			end
		end)
	end)

	PlayerLifecycle.OnCharacterRemoving(function(player: Player)
		disconnectRagdollConn(player)
		if _playerStation[player] then
			clearPlayerStation(player)
			sendState(player, { Action = "Close" })
		end
	end)

	PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		disconnectRagdollConn(player)
		_playerStation[player] = nil
		_lastStepAt[player] = nil
		_sessionOpenedAt[player] = nil
		_sessionContributed[player] = nil
		_gainBudget[player] = nil
		_lastBudgetAt[player] = nil
		_stunnedUntil[player] = nil
	end)
end

function MiniGameService.RegisterStation(stationId: string, kind: StationKind, part: BasePart, onComplete: () -> ())
	_stations[stationId] = {
		Id = stationId,
		Kind = kind,
		Part = part,
		OnComplete = onComplete,
		Progress = 0,
	}
end

function MiniGameService.OpenForPlayer(player: Player, stationId: string)
	if isSafeHarborOrDocked() then
		return
	end
	if os.clock() < (_stunnedUntil[player] or 0) then
		return
	end
	local station = _stations[stationId]
	if not station or not isPlayerValidForStation(player, station) then
		return
	end
	local missing = missingRequiredTool(player, station.Kind)
	if missing then
		sendState(player, { Action = "NeedTool", RequiredTool = missing })
		return
	end
	FishingService.ForceCancel(player)
	if MiniGameConfig.MatchTool[station.Kind] ~= nil then
		player:SetAttribute("VS06_ActiveSlot", "Tool")
		FishingService.UnequipRodTool(player)
	end
	_playerStation[player] = stationId
	player:SetAttribute("VS05_RepairLoop", station.Kind)
	_sessionOpenedAt[player] = os.clock()
	_sessionContributed[player] = 0
	sendState(player, {
		Action = "Open",
		StationId = stationId,
		Kind = station.Kind,
		Progress = station.Progress,
		StationPart = station.Part,
	})
end

function MiniGameService.ClearStation(stationId: string)
	local station = _stations[stationId]
	if station then
		station.Progress = 0
	end
	for p, sid in pairs(_playerStation) do
		if sid == stationId then
			clearPlayerStation(p)
			sendState(p, { Action = "Close" })
		end
	end
end

function MiniGameService.Reset()
	for _, st in pairs(_stations) do
		st.Progress = 0
	end
	for p in pairs(_playerStation) do
		if p.Parent then
			p:SetAttribute("VS05_RepairLoop", "")
		end
		sendState(p, { Action = "Close" })
	end
	table.clear(_playerStation)
	table.clear(_sessionOpenedAt)
	table.clear(_sessionContributed)
	table.clear(_gainBudget)
	table.clear(_lastBudgetAt)
	table.clear(_lastMissAt)
	table.clear(_stunnedUntil)
end

return MiniGameService
