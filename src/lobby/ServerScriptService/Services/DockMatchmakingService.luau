--!strict
-- DockMatchmakingService (VS-09): Walk-in/Walk-out transparent ZoneBox boarding rooms:
--   * SOLO 1/1 (parallel per-player 3s countdown)
--   * RANDOM TEAM 1/6 (shared 18s queue, 3s when full)
--   * PARTY 1/6 (first-in = Captain sets MaxPlayers 1-6, Difficulty, Invite, 30s fail-safe / 5s full)
-- Zero-trust MemoryStore MatchId + ReserveServer + TeleportAsync retry + Reconnect Grace.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))

local DockMatchmakingService = {}

type RoomKind = "Solo" | "QuickJoin" | "Party"

type RoomState = {
	Kind: RoomKind,
	ZoneBox: BasePart?,
	StatusLabel: TextLabel?,
	Players: { Player },
	Captain: Player?,
	MaxPlayers: number,
	CountdownLeft: number,
	Difficulty: string,
	Launching: boolean,
}

local _queueRemote: RemoteEvent? = nil
local _rejoinRemote: RemoteEvent? = nil
local _partyRemote: RemoteEvent? = nil

local _sharedRooms: { [RoomKind]: RoomState } = {}
local _soloRooms: { [Player]: RoomState } = {}
local _playerRoom: { [Player]: RoomState } = {}
local _pendingInvites: { [number]: RoomKind } = {} -- targetUserId -> "Party"
local _activeSessions: { [number]: { MatchId: string, AccessCode: string } } = {}
local _soloBox: BasePart? = nil
local _soloLabel: TextLabel? = nil

local function logEvent(player: Player?, eventName: string)
	pcall(function()
		if player then
			AnalyticsService:LogCustomEvent(player, eventName)
		end
	end)
end

local function getMatchMap()
	local ok, map = pcall(function()
		return MemoryStoreService:GetHashMap(PlaceConfig.MatchStoreName)
	end)
	return if ok then map else nil
end

local function getSessionMap()
	local ok, map = pcall(function()
		return MemoryStoreService:GetHashMap(PlaceConfig.ActiveSessionStoreName)
	end)
	return if ok then map else nil
end

local function isValidDifficulty(diff: any): boolean
	if type(diff) ~= "string" then return false end
	for _, d in ipairs(PlaceConfig.Difficulties) do
		if d == diff then return true end
	end
	return false
end

local function isInsideBox(pos: Vector3, box: BasePart): boolean
	local rel = box.CFrame:PointToObjectSpace(pos)
	local half = box.Size * 0.5
	return math.abs(rel.X) <= (half.X + 0.75)
		and math.abs(rel.Z) <= (half.Z + 0.75)
		and math.abs(rel.Y) <= (half.Y + 4.0)
end

local function displayRoomName(kind: RoomKind): string
	if kind == "Solo" then
		return "SOLO 1/1"
	elseif kind == "QuickJoin" then
		return "RANDOM TEAM"
	end
	return "PARTY"
end

local function updateBoardVisual(room: RoomState)
	if room.Kind == "Solo" then
		if _soloLabel then
			local activeCount = 0
			for _ in pairs(_soloRooms) do activeCount += 1 end
			if activeCount > 0 then
				_soloLabel.Text = string.format("SOLO 1/1\n%d SAILOR BOARDING...", activeCount)
			else
				_soloLabel.Text = "SOLO 1/1\nWALK IN TO DEPART"
			end
		end
		return
	end
	if not room.StatusLabel then return end
	if room.Launching then
		room.StatusLabel.Text = displayRoomName(room.Kind) .. "\nDEPARTING..."
		return
	end
	local count = #room.Players
	if count == 0 then
		if room.Kind == "QuickJoin" then
			room.StatusLabel.Text = "RANDOM TEAM 1/6\nWALK IN TO DEPART"
		else
			room.StatusLabel.Text = "PARTY 1/6\nFIRST IN = CAPTAIN"
		end
	else
		room.StatusLabel.Text = string.format(
			"%s %d/%d • %s\nDEPARTING IN %ds",
			displayRoomName(room.Kind),
			count,
			room.MaxPlayers,
			string.upper(room.Difficulty),
			math.max(0, math.ceil(room.CountdownLeft))
		)
	end
end

local function pushRoomStateToPlayer(player: Player, room: RoomState?)
	if not _queueRemote then return end
	if not room then
		_queueRemote:FireClient(player, { Action = "RoomState", Active = false })
		return
	end
	local members = {}
	for _, p in ipairs(room.Players) do
		table.insert(members, {
			UserId = p.UserId,
			DisplayName = p.DisplayName,
			IsCaptain = (room.Captain == p),
		})
	end
	_queueRemote:FireClient(player, {
		Action = "RoomState",
		Active = true,
		Kind = room.Kind,
		Title = displayRoomName(room.Kind),
		Count = #room.Players,
		MaxPlayers = room.MaxPlayers,
		IsCaptain = (room.Captain == player),
		Difficulty = room.Difficulty,
		Countdown = math.max(0, math.ceil(room.CountdownLeft)),
		Launching = room.Launching,
		Members = members,
	})
end

local function pushRoomState(room: RoomState)
	for _, p in ipairs(room.Players) do
		pushRoomStateToPlayer(p, room)
	end
	updateBoardVisual(room)
end

local function removePlayerFromRoom(player: Player)
	local room = _playerRoom[player]
	if not room then return end
	_playerRoom[player] = nil

	if room.Kind == "Solo" then
		_soloRooms[player] = nil
		pushRoomStateToPlayer(player, nil)
		updateBoardVisual(room)
		return
	end

	for i, p in ipairs(room.Players) do
		if p == player then
			table.remove(room.Players, i)
			break
		end
	end
	pushRoomStateToPlayer(player, nil)

	if #room.Players == 0 then
		room.Captain = nil
		room.CountdownLeft = 0
		room.Difficulty = PlaceConfig.DefaultDifficulty
		if room.Kind == "Party" then
			room.MaxPlayers = PlaceConfig.MaxPartySize
		end
	elseif room.Captain == player then
		room.Captain = room.Players[1]
	end
	pushRoomState(room)
end

local function launchCrew(playersList: { Player }, difficulty: string, kind: RoomKind)
	if #playersList == 0 then return end
	local rosterIds = {}
	for _, p in ipairs(playersList) do
		table.insert(rosterIds, p.UserId)
		logEvent(p, "VS09_TeleportInitiated")
		if _queueRemote then
			_queueRemote:FireClient(p, {
				Action = "TeleportStatus",
				Message = "RESERVING SHIP SERVER...",
			})
		end
	end

	local matchId = HttpService:GenerateGUID(false)
	local captainId = playersList[1].UserId

	if RunService:IsStudio() then
		warn(string.format("[VS-09] Studio Bypass: %s Depart launching %d player(s) -> GameplayPlaceId=%d Difficulty=%s MatchId=%s",
			displayRoomName(kind), #playersList, PlaceConfig.GameplayPlaceId, difficulty, matchId))
		for _, p in ipairs(playersList) do
			if _queueRemote then
				_queueRemote:FireClient(p, {
					Action = "TeleportStatus",
					Message = string.format("STUDIO BYPASS OK (%s • %s) -> Place %d", displayRoomName(kind), difficulty, PlaceConfig.GameplayPlaceId),
					Done = true,
				})
			end
			task.delay(1.8, function()
				if p.Parent then removePlayerFromRoom(p) end
			end)
		end
		return
	end

	local okReserve, accessCode = pcall(function()
		return TeleportService:ReserveServer(PlaceConfig.GameplayPlaceId)
	end)
	if not okReserve or type(accessCode) ~= "string" then
		warn("[VS-09] ReserveServer failed:", tostring(accessCode))
		for _, p in ipairs(playersList) do
			logEvent(p, "VS09_TeleportFailed")
			if _queueRemote then
				_queueRemote:FireClient(p, { Action = "TeleportStatus", Message = "RESERVE FAILED — TRY AGAIN!", Done = true })
			end
			removePlayerFromRoom(p)
		end
		return
	end

	local matchMap = getMatchMap()
	if matchMap then
		pcall(function()
			matchMap:SetAsync(matchId, {
				AccessCode = accessCode,
				RosterUserIds = rosterIds,
				LeaderUserId = captainId,
				Difficulty = difficulty,
				CreatedAt = os.time(),
			}, PlaceConfig.MatchTTLSeconds)
		end)
	end

	local tpOptions = Instance.new("TeleportOptions")
	tpOptions.ReservedServerAccessCode = accessCode
	tpOptions:SetTeleportData({ MatchId = matchId })

	local success = false
	for attempt = 1, PlaceConfig.TeleportMaxRetries do
		local okTp, errTp = pcall(function()
			TeleportService:TeleportAsync(PlaceConfig.GameplayPlaceId, playersList, tpOptions)
		end)
		if okTp then
			success = true
			break
		end
		warn(string.format("[VS-09] TeleportAsync attempt %d/%d failed: %s", attempt, PlaceConfig.TeleportMaxRetries, tostring(errTp)))
		if attempt < PlaceConfig.TeleportMaxRetries then
			task.wait(0.8 * attempt)
		end
	end

	if not success then
		for _, p in ipairs(playersList) do
			logEvent(p, "VS09_TeleportFailed")
			if _queueRemote then
				_queueRemote:FireClient(p, { Action = "TeleportStatus", Message = "BOARDING FAILED — PLEASE RETRY!", Done = true })
			end
			removePlayerFromRoom(p)
		end
	end
end

local function enterRoom(player: Player, kind: RoomKind)
	local current = _playerRoom[player]
	if current and current.Kind == kind then
		return
	end

	if kind == "Solo" then
		removePlayerFromRoom(player)
		local soloRoom: RoomState = {
			Kind = "Solo",
			ZoneBox = _soloBox,
			StatusLabel = _soloLabel,
			Players = { player },
			Captain = player,
			MaxPlayers = 1,
			CountdownLeft = PlaceConfig.SoloCountdownSec,
			Difficulty = PlaceConfig.DefaultDifficulty,
			Launching = false,
		}
		_soloRooms[player] = soloRoom
		_playerRoom[player] = soloRoom
		logEvent(player, "VS09_LobbyBoarded")
		pushRoomState(soloRoom)
		return
	end

	local room = _sharedRooms[kind]
	if not room or room.Launching then return end
	if #room.Players >= room.MaxPlayers then
		return
	end

	removePlayerFromRoom(player)
	_playerRoom[player] = room
	table.insert(room.Players, player)
	logEvent(player, "VS09_LobbyBoarded")

	if #room.Players == 1 then
		room.Captain = player
		room.Difficulty = PlaceConfig.DefaultDifficulty
		if kind == "QuickJoin" then
			room.MaxPlayers = PlaceConfig.MaxPartySize
			room.CountdownLeft = PlaceConfig.QuickJoinCountdownSec
		else
			room.MaxPlayers = PlaceConfig.MaxPartySize
			room.CountdownLeft = PlaceConfig.PartyFailSafeCountdownSec
		end
	elseif kind == "QuickJoin" and #room.Players >= room.MaxPlayers then
		room.CountdownLeft = math.min(room.CountdownLeft, 3)
	elseif kind == "Party" and #room.Players >= room.MaxPlayers then
		room.CountdownLeft = math.min(room.CountdownLeft, PlaceConfig.PartyFullCountdownSec)
	end

	pushRoomState(room)
end

local function registerSharedBerth(kind: RoomKind, modelName: string)
	local berthsFolder = Workspace:FindFirstChild("LobbyBerths")
	local model = if berthsFolder then berthsFolder:FindFirstChild(modelName) else nil
	local box = if model then (model:FindFirstChild("ZoneBox", true) or model:FindFirstChild("ZonePad", true)) :: BasePart? else nil
	local board = if model then model:FindFirstChild("BoardPart", true) else nil
	local gui = if board then board:FindFirstChildOfClass("SurfaceGui") else nil
	local lbl = if gui then gui:FindFirstChild("StatusLabel", true) :: TextLabel? else nil

	if kind == "Solo" then
		_soloBox = box
		_soloLabel = lbl
		if _soloLabel then
			_soloLabel.Text = "SOLO 1/1\nWALK IN TO DEPART"
		end
		return
	end

	local state: RoomState = {
		Kind = kind,
		ZoneBox = box,
		StatusLabel = lbl,
		Players = {},
		Captain = nil,
		MaxPlayers = PlaceConfig.MaxPartySize,
		CountdownLeft = 0,
		Difficulty = PlaceConfig.DefaultDifficulty,
		Launching = false,
	}
	_sharedRooms[kind] = state
	updateBoardVisual(state)
end

local function checkReconnectSession(player: Player)
	if RunService:IsStudio() then return end
	local sessionMap = getSessionMap()
	if not sessionMap then return end
	local ok, rec = pcall(function()
		return sessionMap:GetAsync(tostring(player.UserId))
	end)
	if ok and type(rec) == "table" and type(rec.AccessCode) == "string" and type(rec.MatchId) == "string" then
		_activeSessions[player.UserId] = { MatchId = rec.MatchId, AccessCode = rec.AccessCode }
		if _rejoinRemote then
			_rejoinRemote:FireClient(player, { Action = "OfferRejoin", MatchId = rec.MatchId })
		end
	end
end

function DockMatchmakingService.Init(remotesFolder: Folder, _partyService: any)
	local function ensureRemote(name: string): RemoteEvent
		local ex = remotesFolder:FindFirstChild(name)
		if ex and ex:IsA("RemoteEvent") then return ex end
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotesFolder
		return r
	end

	_queueRemote = ensureRemote("VS09_BerthQueue")
	_rejoinRemote = ensureRemote("VS09_RejoinVoyage")
	_partyRemote = ensureRemote("VS09_PartyAction")

	registerSharedBerth("Solo", "Berth_Solo")
	registerSharedBerth("QuickJoin", "Berth_QuickJoin")
	registerSharedBerth("Party", "Berth_Party")

	_queueRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local act = payload.Action
		local room = _playerRoom[player]
		if not room then return end

		if act == "Leave" then
			removePlayerFromRoom(player)
		elseif act == "DepartNow" then
			if not room.Launching and room.Captain == player then
				room.CountdownLeft = 0
			end
		elseif act == "SetDifficulty" and isValidDifficulty(payload.Difficulty) then
			if room.Captain == player and not room.Launching then
				room.Difficulty = payload.Difficulty
				pushRoomState(room)
			end
		elseif act == "SetMaxPlayers" and typeof(payload.MaxPlayers) == "number" then
			if room.Kind == "Party" and room.Captain == player and not room.Launching then
				local clamped = math.clamp(math.floor(payload.MaxPlayers), math.max(1, #room.Players), PlaceConfig.MaxPartySize)
				room.MaxPlayers = clamped
				if #room.Players >= room.MaxPlayers then
					room.CountdownLeft = math.min(room.CountdownLeft, PlaceConfig.PartyFullCountdownSec)
				end
				pushRoomState(room)
			end
		end
	end)

	local _lastInviteAt: { [Player]: number } = {}
	local _lastRejoinAt: { [Player]: number } = {}

	_partyRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local act = payload.Action
		if act == "InvitePlayer" and typeof(payload.TargetUserId) == "number" then
			local now = os.clock()
			if now - (_lastInviteAt[player] or 0) < 2.0 then return end
			_lastInviteAt[player] = now
			local room = _playerRoom[player]
			if not room or room.Kind ~= "Party" or room.Captain ~= player then return end
			local target = Players:GetPlayerByUserId(payload.TargetUserId)
			if not target or target == player then return end
			_pendingInvites[target.UserId] = "Party"
			_partyRemote:FireClient(target, {
				Action = "InviteReceived",
				PartyId = "Party",
				FromName = player.DisplayName,
			})
		elseif act == "AcceptInvite" then
			if _pendingInvites[player.UserId] == "Party" then
				_pendingInvites[player.UserId] = nil
				local room = _sharedRooms["Party"]
				if room and not room.Launching and #room.Players < room.MaxPlayers then
					-- Move player inside Party ZoneBox & join room
					local char = player.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if hrp and room.ZoneBox then
						hrp.CFrame = room.ZoneBox.CFrame + Vector3.new(0, 2, 0)
					end
					enterRoom(player, "Party")
				end
			end
		elseif act == "DeclineInvite" then
			_pendingInvites[player.UserId] = nil
		end
	end)

	_rejoinRemote.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (_lastRejoinAt[player] or 0) < 3.0 then return end
		_lastRejoinAt[player] = now
		local sess = _activeSessions[player.UserId]
		if not sess then return end
		local tpOptions = Instance.new("TeleportOptions")
		tpOptions.ReservedServerAccessCode = sess.AccessCode
		tpOptions:SetTeleportData({ MatchId = sess.MatchId })
		pcall(function()
			TeleportService:TeleportAsync(PlaceConfig.GameplayPlaceId, { player }, tpOptions)
		end)
	end)

	Players.PlayerAdded:Connect(function(p: Player)
		task.spawn(checkReconnectSession, p)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(checkReconnectSession, p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		_activeSessions[p.UserId] = nil
		_pendingInvites[p.UserId] = nil
		_lastInviteAt[p] = nil
		_lastRejoinAt[p] = nil
		removePlayerFromRoom(p)
	end)

	-- 2 Hz Transparent ZoneBox Entry/Exit + Parallel Solo & Shared Room Countdowns
	task.spawn(function()
		local dt = 0.5
		while true do
			task.wait(dt)
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					local insideKind: RoomKind? = nil
					if _soloBox and isInsideBox(hrp.Position, _soloBox) then
						insideKind = "Solo"
					else
						for kind, r in pairs(_sharedRooms) do
							if r.ZoneBox and isInsideBox(hrp.Position, r.ZoneBox) then
								insideKind = kind
								break
							end
						end
					end

					local current = _playerRoom[player]
					if insideKind then
						if not current or current.Kind ~= insideKind then
							enterRoom(player, insideKind)
						end
					elseif current and not current.Launching then
						-- Walked out of the transparent box -> automatically leave room!
						removePlayerFromRoom(player)
					end
				end
			end

			-- Step Parallel Solo Rooms
			for player, sRoom in pairs(_soloRooms) do
				if not sRoom.Launching then
					sRoom.CountdownLeft -= dt
					if sRoom.CountdownLeft <= 0 then
						sRoom.Launching = true
						pushRoomState(sRoom)
						local diff = sRoom.Difficulty
						task.spawn(function()
							launchCrew({ player }, diff, "Solo")
							task.wait(1.0)
							if _soloRooms[player] == sRoom then
								removePlayerFromRoom(player)
							end
						end)
					else
						pushRoomState(sRoom)
					end
				end
			end

			-- Step Shared Rooms (QuickJoin & Party)
			for kind, room in pairs(_sharedRooms) do
				if #room.Players > 0 and not room.Launching then
					room.CountdownLeft -= dt
					if room.CountdownLeft <= 0 then
						room.Launching = true
						pushRoomState(room)
						local crew = table.clone(room.Players)
						local diff = room.Difficulty
						task.spawn(function()
							launchCrew(crew, diff, kind)
							task.wait(1.0)
							room.Launching = false
							for _, p in ipairs(crew) do
								if _playerRoom[p] == room then
									_playerRoom[p] = nil
									pushRoomStateToPlayer(p, nil)
								end
							end
							table.clear(room.Players)
							room.Captain = nil
							room.CountdownLeft = 0
							room.MaxPlayers = PlaceConfig.MaxPartySize
							updateBoardVisual(room)
						end)
					else
						pushRoomState(room)
					end
				end
			end
		end
	end)
end

return DockMatchmakingService
