--!strict
-- MiniGameService (VS-05): Server-authoritative 5-type repair mini-games with
-- preserved progress on ragdoll/cancel and co-op additive boost (GDI-L2-Q06, L2-Q08).

local Players = game:GetService("Players")

local ToolRoleService = require(script.Parent:WaitForChild("ToolRoleService"))

local MiniGameService = {}

export type StationKind = "Patch" | "Engine" | "Electrical" | "Fire" | "Pump"

type StationEntry = {
	Id: string,
	Kind: StationKind,
	Part: BasePart,
	OnComplete: () -> (),
	Progress: number,
}

local MATCH_TOOL: { [StationKind]: string } = {
	Patch = "Hammer",
	Engine = "Wrench",
	Electrical = "Wrench",
	Fire = "Extinguisher",
	Pump = "Wrench",
}

local _stations: { [string]: StationEntry } = {}
local _playerStation: { [Player]: string } = {}
local _lastStepAt: { [Player]: number } = {}
local _stateRemote: RemoteEvent? = nil

local function sendState(player: Player, payload: { [string]: any })
	if _stateRemote then
		_stateRemote:FireClient(player, payload)
	end
end

local function hasBonusTool(player: Player, kind: StationKind): boolean
	return ToolRoleService.GetPlayerTool(player) == MATCH_TOOL[kind]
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
	return (hrp.Position - station.Part.Position).Magnitude <= 16
end

local function computeGain(kind: StationKind, quality: string, bonus: boolean): number
	if kind == "Patch" then
		return if bonus then 34 else 20
	elseif kind == "Engine" then
		if quality == "Good" then
			return if bonus then 46 else 28
		end
		return if bonus then 18 else 12
	elseif kind == "Electrical" then
		return if bonus then 34 else 25
	elseif kind == "Fire" then
		return if bonus then 32 else 18
	elseif kind == "Pump" then
		return 34
	end
	return 20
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

	stepRemote.OnServerEvent:Connect(function(player: Player, action: any, quality: any)
		local sid = _playerStation[player]
		if not sid then
			return
		end
		if action == "Cancel" then
			_playerStation[player] = nil
			sendState(player, { Action = "Close" })
			return
		end
		if action ~= "Hit" then
			return
		end

		local now = os.clock()
		if now - (_lastStepAt[player] or 0) < 0.16 then
			return
		end
		_lastStepAt[player] = now

		local station = _stations[sid]
		if not station or not isPlayerValidForStation(player, station) then
			_playerStation[player] = nil
			sendState(player, { Action = "Close" })
			return
		end

		local q = if quality == "Good" then "Good" else "Normal"
		local bonus = hasBonusTool(player, station.Kind)
		station.Progress = math.clamp(station.Progress + computeGain(station.Kind, q, bonus), 0, 100)

		if station.Progress >= 100 then
			station.Progress = 0
			for p, activeSid in pairs(_playerStation) do
				if activeSid == sid then
					_playerStation[p] = nil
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
						HasBonusTool = hasBonusTool(p, station.Kind),
					})
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_playerStation[player] = nil
		_lastStepAt[player] = nil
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
	local station = _stations[stationId]
	if not station or not isPlayerValidForStation(player, station) then
		return
	end
	_playerStation[player] = stationId
	sendState(player, {
		Action = "Open",
		StationId = stationId,
		Kind = station.Kind,
		Progress = station.Progress,
		HasBonusTool = hasBonusTool(player, station.Kind),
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
end

return MiniGameService
