--!strict
-- MiniGameService (VS-05): Server-authoritative 5-type repair mini-games with
-- preserved progress on ragdoll/cancel and co-op additive boost (GDI-L2-Q06, L2-Q08).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MiniGameConfig = require(Shared:WaitForChild("MiniGameConfig"))
local ToolRoleService = require(script.Parent:WaitForChild("ToolRoleService"))
local RoundAwardTracker = require(script.Parent:WaitForChild("RoundAwardTracker"))
local FishingService = require(script.Parent:WaitForChild("FishingService"))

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
local _gainBudget: { [Player]: number } = {}
local _lastBudgetAt: { [Player]: number } = {}
local _lastMissAt: { [string]: number } = {}
local _stateRemote: RemoteEvent? = nil

local function isSafeHarborOrDocked(): boolean
	local ph = workspace:GetAttribute("VS08_VoyagePhase")
	return ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "ARRIVED" or workspace:GetAttribute("VS07_PONRActive") == true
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

function MiniGameService.Init(remotesFolder: Folder)
	local function ensureRemote(name: string): RemoteEvent
		local existing = remotesFolder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = remotesFolder
		return re
	end

	_stateRemote = ensureRemote("VS05_MiniGameState")
	local stepRemote = ensureRemote("VS05_MiniGameStep")

	stepRemote.OnServerEvent:Connect(function(player: Player, action: unknown, quality: unknown)
		if isSafeHarborOrDocked() then
			_playerStation[player] = nil
			sendState(player, { Action = "Close" })
			return
		end
		local sid = _playerStation[player]
		if not sid then
			return
		end
		if action == "Cancel" then
			_playerStation[player] = nil
			sendState(player, { Action = "Close" })
			return
		end
		if action ~= "Hit" and action ~= "Miss" then
			return
		end

		local station = _stations[sid]
		if not station or not isPlayerValidForStation(player, station) then
			_playerStation[player] = nil
			sendState(player, { Action = "Close" })
			return
		end

		local limits = MiniGameConfig.StepLimits[station.Kind]
		local now = os.clock()
		if now - (_lastStepAt[player] or 0) < limits.MinInterval then
			return
		end
		_lastStepAt[player] = now

		local missing = missingRequiredTool(player, station.Kind)
		if missing then
			_playerStation[player] = nil
			sendState(player, { Action = "NeedTool", RequiredTool = missing })
			return
		end

		if action == "Miss" then
			local nowMiss = os.clock()
			if (nowMiss - (_lastMissAt[sid] or 0)) < 1.2 then
				return
			end
			_lastMissAt[sid] = nowMiss
			local isStunClose = (quality == "StunClose")
			local penalty = if isStunClose
				then MiniGameConfig.MissPenalty.StunClose
				elseif quality == "Overheat" then MiniGameConfig.MissPenalty.Overheat
				else MiniGameConfig.MissPenalty.Normal
			station.Progress = math.max(0, station.Progress - penalty)
			if isStunClose then
				_playerStation[player] = nil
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
		if player:GetAttribute("GP_MasterToolbelt") == true then
			rawGain *= 1.15
		end
		local prevBudgetAt = _lastBudgetAt[player] or (now - 1.0)
		local budget = math.min(limits.Burst, (_gainBudget[player] or limits.Burst) + (now - prevBudgetAt) * limits.MaxPerSec)
		_lastBudgetAt[player] = now
		local appliedGain = math.min(rawGain, budget)
		if appliedGain <= 0.01 then
			return
		end
		_gainBudget[player] = budget - appliedGain

		station.Progress = math.clamp(station.Progress + appliedGain, 0, 100)

		if station.Progress >= 100 then
			station.Progress = 0
			for p, activeSid in pairs(_playerStation) do
				if activeSid == sid then
					_playerStation[p] = nil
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

	Players.PlayerRemoving:Connect(function(player: Player)
		_playerStation[player] = nil
		_lastStepAt[player] = nil
		_gainBudget[player] = nil
		_lastBudgetAt[player] = nil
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
	_playerStation[player] = stationId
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
			_playerStation[p] = nil
			sendState(p, { Action = "Close" })
		end
	end
end

function MiniGameService.Reset()
	for _, st in pairs(_stations) do
		st.Progress = 0
	end
	for p in pairs(_playerStation) do
		sendState(p, { Action = "Close" })
	end
	table.clear(_playerStation)
	table.clear(_gainBudget)
	table.clear(_lastBudgetAt)
	table.clear(_lastMissAt)
end

return MiniGameService
