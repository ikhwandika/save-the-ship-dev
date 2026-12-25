--!strict
-- DockMatchmakingService (VS-10B Unified Lobby):
--   * 4 identical walk-in/walk-out Berths (Berth_1..4, Max 6p) in Workspace.LobbyBerths.
--   * Default = PUBLIC (green board, 18s countdown at >= 2p, 3s at 6/6 or Captain DEPART NOW).
--   * Host toggle = LOCK PARTY (gold board + lock, ONLY allowed at 1/6 or when all members are friends/invited;
--     zero kick button in PUBLIC; 2-min idle auto-unlock if still 1/6).
--   * HUD Shortcuts: SMART QUICK PLAY & SOLO CHALLENGE (1p, no AI bots).
--   * Leave Fix: step character outside ZoneBox + 2.5s re-entry grace cooldown.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local ServerScriptService = game:GetService("ServerScriptService")
local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local LobbyFishingService = require(script.Parent:WaitForChild("LobbyFishingService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))

local DockMatchmakingService = {}

type BerthState = {
	Id: string,
	DisplayIndex: number,
	ZoneBox: BasePart?,
	BoardPart: BasePart?,
	StatusLabel: TextLabel?,
	Players: { Player },
	Captain: Player?,
	MaxPlayers: number,
	Locked: boolean,
	LockedIdleSec: number,
	CountdownLeft: number,
	Difficulty: string,
	Launching: boolean,
	InvitedUserIds: { [number]: boolean },
}

local PUBLIC_COLOR = Color3.fromRGB(46, 174, 96)
local LOCKED_COLOR = Color3.fromRGB(240, 170, 20)
local IDLE_AUTO_UNLOCK_SEC = 120

local _queueRemote: RemoteEvent? = nil
local _rejoinRemote: RemoteEvent? = nil
local _partyRemote: RemoteEvent? = nil

local _berths: { BerthState } = {}
local _berthById: { [string]: BerthState } = {}
local _soloRooms: { [Player]: BerthState } = {}
local _playerBerth: { [Player]: BerthState } = {}
local _pendingInvites: { [number]: string } = {} -- targetUserId -> berthId
local _activeSessions: { [number]: { MatchId: string, AccessCode: string } } = {}
local _leaveGraceUntil: { [Player]: number } = {}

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

local _friendCache: { [string]: boolean } = {}
local _friendPending: { [string]: boolean } = {}
local _enteringBerth: { [Player]: boolean } = {}

local function friendKey(uidA: number, uidB: number): string
	return if uidA < uidB then (uidA .. ":" .. uidB) else (uidB .. ":" .. uidA)
end

local function clearPendingInvitesForBerth(berthId: string)
	for targetUid, bId in pairs(_pendingInvites) do
		if bId == berthId then
			_pendingInvites[targetUid] = nil
		end
	end
end

local function purgeFriendCacheForUser(userId: number)
	local uidStr = tostring(userId)
	local prefix = uidStr .. ":"
	local suffix = ":" .. uidStr
	for k in pairs(_friendCache) do
		if string.sub(k, 1, #prefix) == prefix or string.sub(k, -#suffix) == suffix then
			_friendCache[k] = nil
		end
	end
	for k in pairs(_friendPending) do
		if string.sub(k, 1, #prefix) == prefix or string.sub(k, -#suffix) == suffix then
			_friendPending[k] = nil
		end
	end
end

local function warmFriendCache(cap: Player, other: Player)
	local k = friendKey(cap.UserId, other.UserId)
	if _friendCache[k] ~= nil or _friendPending[k] then
		return
	end
	_friendPending[k] = true
	task.spawn(function()
		local ok, isFriend = pcall(function()
			return cap:IsFriendsWithAsync(other.UserId)
		end)
		if ok and cap.Parent and other.Parent then
			_friendCache[k] = (isFriend == true)
		end
		_friendPending[k] = nil
	end)
end

-- Non-blocking check for 2 Hz loop / pushRoomState. Warms cache asynchronously on miss.
local function isFriendOrInvitedCached(berth: BerthState, player: Player): boolean
	if berth.InvitedUserIds[player.UserId] then
		return true
	end
	local cap = berth.Captain
	if not cap or cap == player then
		return true
	end
	local k = friendKey(cap.UserId, player.UserId)
	if _friendCache[k] ~= nil then
		return _friendCache[k]
	end
	warmFriendCache(cap, player)
	return false
end

-- Async check ONLY for spawned/event handlers (enterBerth, ToggleLock).
local function isFriendOrInvitedAsync(berth: BerthState, player: Player): boolean
	if berth.InvitedUserIds[player.UserId] then
		return true
	end
	local cap = berth.Captain
	if not cap or cap == player then
		return true
	end
	local k = friendKey(cap.UserId, player.UserId)
	if _friendCache[k] ~= nil then
		return _friendCache[k]
	end
	local ok, isFriend = pcall(function()
		return cap:IsFriendsWithAsync(player.UserId)
	end)
	if ok then
		_friendCache[k] = (isFriend == true)
		return _friendCache[k]
	end
	warmFriendCache(cap, player)
	return false
end

local function isPlayerLaunching(player: Player): boolean
	if player:GetAttribute("STS_Launching") == true then
		return true
	end
	local b = _playerBerth[player]
	if b and b.Launching then
		return true
	end
	return DataStoreProfileService.IsSessionReleased(player)
end

local function canLockBerth(berth: BerthState): boolean
	if #berth.Players <= 1 then
		return true
	end
	for _, p in ipairs(berth.Players) do
		if p ~= berth.Captain and not isFriendOrInvitedCached(berth, p) then
			return false
		end
	end
	return true
end

local function canLockBerthAsync(berth: BerthState): boolean
	if #berth.Players <= 1 then
		return true
	end
	for _, p in ipairs(berth.Players) do
		if p ~= berth.Captain and not isFriendOrInvitedAsync(berth, p) then
			return false
		end
	end
	return true
end

local function updateBoardVisual(berth: BerthState)
	if berth.Id == "Solo" then return end
	if berth.ZoneBox then
		berth.ZoneBox.Color = if berth.Locked then LOCKED_COLOR else PUBLIC_COLOR
	end
	if not berth.StatusLabel then return end

	if berth.Launching then
		berth.StatusLabel.Text = string.format("BERTH %d\nDEPARTING...", berth.DisplayIndex)
		return
	end

	local count = #berth.Players
	if count == 0 then
		berth.StatusLabel.Text = string.format("BERTH %d • PUBLIC 0/%d\nWALK IN TO BOARD", berth.DisplayIndex, berth.MaxPlayers)
	elseif berth.Locked then
		berth.StatusLabel.Text = string.format("BERTH %d • 🔒 LOCKED %d/%d\nINVITE ONLY • %s", berth.DisplayIndex, count, berth.MaxPlayers, string.upper(berth.Difficulty))
	elseif count < 2 then
		berth.StatusLabel.Text = string.format("BERTH %d • PUBLIC %d/%d\nWAITING FOR CREW...", berth.DisplayIndex, count, berth.MaxPlayers)
	else
		berth.StatusLabel.Text = string.format(
			"BERTH %d • PUBLIC %d/%d • %s\nDEPARTING IN %ds",
			berth.DisplayIndex,
			count,
			berth.MaxPlayers,
			string.upper(berth.Difficulty),
			math.max(0, math.ceil(berth.CountdownLeft))
		)
	end
end

local function pushRoomStateToPlayer(player: Player, berth: BerthState?, canLockOverride: boolean?)
	if not _queueRemote then return end
	if not berth then
		_queueRemote:FireClient(player, { Action = "RoomState", Active = false })
		return
	end
	local members = {}
	for _, p in ipairs(berth.Players) do
		table.insert(members, {
			UserId = p.UserId,
			DisplayName = p.DisplayName,
			IsCaptain = (berth.Captain == p),
		})
	end
	_queueRemote:FireClient(player, {
		Action = "RoomState",
		Active = true,
		Kind = if berth.Id == "Solo" then "Solo" else (if berth.Locked then "Party" else "QuickJoin"),
		BerthId = berth.Id,
		Title = if berth.Id == "Solo" then "SOLO CHALLENGE" else string.format("BERTH %d", berth.DisplayIndex),
		Count = #berth.Players,
		MaxPlayers = berth.MaxPlayers,
		Locked = berth.Locked,
		CanLock = if canLockOverride ~= nil then canLockOverride else canLockBerth(berth),
		IsCaptain = (berth.Captain == player),
		Difficulty = berth.Difficulty,
		Countdown = math.max(0, math.ceil(berth.CountdownLeft)),
		Launching = berth.Launching,
		Members = members,
	})
end

local function pushRoomState(berth: BerthState)
	local canLock = canLockBerth(berth)
	for _, p in ipairs(berth.Players) do
		pushRoomStateToPlayer(p, berth, canLock)
	end
	updateBoardVisual(berth)
end

local function removePlayerFromBerth(player: Player, stepOut: boolean?)
	player:SetAttribute("STS_InBerth", nil)
	local berth = _playerBerth[player]
	if stepOut then
		_leaveGraceUntil[player] = os.clock() + 2.5
		local box = berth and berth.ZoneBox
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and box then
			hrp.CFrame = box.CFrame * CFrame.new(0, 2.5, (box.Size.Z * 0.5) + 7.5)
		end
	end

	if not berth then return end
	_playerBerth[player] = nil

	if berth.Id == "Solo" then
		_soloRooms[player] = nil
		pushRoomStateToPlayer(player, nil)
		return
	end

	for i, p in ipairs(berth.Players) do
		if p == player then
			table.remove(berth.Players, i)
			break
		end
	end
	pushRoomStateToPlayer(player, nil)

	if #berth.Players == 0 then
		berth.Captain = nil
		berth.CountdownLeft = 0
		berth.Difficulty = PlaceConfig.DefaultDifficulty
		berth.MaxPlayers = PlaceConfig.MaxPartySize
		berth.Locked = false
		berth.LockedIdleSec = 0
		table.clear(berth.InvitedUserIds)
		clearPendingInvitesForBerth(berth.Id)
	else
		if berth.Captain == player then
			berth.Captain = berth.Players[1]
			table.clear(berth.InvitedUserIds)
			clearPendingInvitesForBerth(berth.Id)
		end
		if #berth.Players < 2 or (berth.Locked and #berth.Players < berth.MaxPlayers) then
			berth.CountdownLeft = 0
		end
	end
	pushRoomState(berth)
end

local function launchCrew(playersList: { Player }, difficulty: string, label: string): boolean
	if #playersList == 0 then return false end
	local rosterIds = {}
	local activePlayers: { Player } = {}
	for _, p in ipairs(playersList) do
		if p.Parent then
			p:SetAttribute("STS_Launching", true)
			LobbyFishingService.ForceCancel(p)
			logEvent(p, "VS09_TeleportInitiated")
			if _queueRemote then
				_queueRemote:FireClient(p, {
					Action = "TeleportStatus",
					Message = "RESERVING SHIP SERVER...",
				})
			end
			table.insert(activePlayers, p)
		end
	end
	if #activePlayers == 0 then return false end

	local matchId = HttpService:GenerateGUID(false)
	local captainId = activePlayers[1].UserId

	if RunService:IsStudio() then
		warn(string.format("[VS-10B] Studio Bypass: %s Depart launching %d player(s) -> GameplayPlaceId=%d Difficulty=%s MatchId=%s",
			label, #activePlayers, PlaceConfig.GameplayPlaceId, difficulty, matchId))
		for _, p in ipairs(activePlayers) do
			p:SetAttribute("STS_Launching", nil)
			p:SetAttribute("STS_InBerth", nil)
			if _queueRemote then
				_queueRemote:FireClient(p, {
					Action = "TeleportStatus",
					Message = string.format("STUDIO BYPASS OK (%s • %s) -> Place %d", label, difficulty, PlaceConfig.GameplayPlaceId),
					Done = true,
				})
			end
		end
		return false
	end

	-- CRITICAL: Release DataStore session locks BEFORE TeleportAsync to avoid contention!
	local releasedPlayers: { Player } = {}
	local failedPlayers: { Player } = {}
	for _, p in ipairs(activePlayers) do
		if not p.Parent then
			continue
		end
		_leaveGraceUntil[p] = os.clock() + 8.0
		if DataStoreProfileService.ReleaseSession(p) then
			table.insert(releasedPlayers, p)
		else
			warn("[VS-10B] launchCrew: ReleaseSession failed for " .. p.Name)
			table.insert(failedPlayers, p)
		end
	end

	for _, fp in ipairs(failedPlayers) do
		_leaveGraceUntil[fp] = 0
		fp:SetAttribute("STS_Launching", nil)
		if _queueRemote then
			_queueRemote:FireClient(fp, { Action = "TeleportStatus", Message = "SAVE LOCK BUSY — PLEASE RETRY!", Done = true })
		end
		removePlayerFromBerth(fp, false)
	end

	if #releasedPlayers == 0 then
		return false
	end

	-- Build roster strictly from releasedPlayers who will actually teleport
	for _, rp in ipairs(releasedPlayers) do
		table.insert(rosterIds, rp.UserId)
	end

	local reservedId = HttpService:GenerateGUID(false)
	local matchMap = getMatchMap()
	local setOk = false
	local setErr: any = if matchMap then nil else "MemoryStore unavailable"
	if matchMap then
		for attempt = 1, 2 do
			local ok, err = pcall(function()
				matchMap:SetAsync(matchId, {
					ReservedServerId = reservedId,
					RosterUserIds = rosterIds,
					LeaderUserId = captainId,
					Difficulty = difficulty,
					CreatedAt = os.time(),
				}, PlaceConfig.MatchTTLSeconds)
			end)
			if ok then
				setOk = true
				break
			end
			setErr = err
			if attempt < 2 then
				task.wait(0.4)
			end
		end
	end
	if not setOk then
		warn(string.format("[VS-10B] Aborting launchCrew: matchMap:SetAsync failed for %s: %s", matchId, tostring(setErr)))
		for _, p in ipairs(releasedPlayers) do
			_leaveGraceUntil[p] = 0
			p:SetAttribute("STS_Launching", nil)
			if p.Parent then
				DataStoreProfileService.ReacquireSession(p)
			end
			if _queueRemote then
				_queueRemote:FireClient(p, { Action = "TeleportStatus", Message = "MATCH SERVICE BUSY — PLEASE RETRY!", Done = true })
			end
			removePlayerFromBerth(p, false)
		end
		return false
	end

	local tpOptions = Instance.new("TeleportOptions")
	;(tpOptions :: any).ReservedServerId = reservedId
	tpOptions:SetTeleportData({ MatchId = matchId })

	local success = false
	for attempt = 1, PlaceConfig.TeleportMaxRetries do
		local batch: { Player } = {}
		for _, p in ipairs(releasedPlayers) do
			if p.Parent then
				table.insert(batch, p)
			end
		end
		if #batch == 0 then break end
		local okTp, errTp = pcall(function()
			TeleportService:TeleportAsync(PlaceConfig.GameplayPlaceId, batch, tpOptions)
		end)
		if okTp then
			success = true
			break
		end
		warn(string.format("[VS-10B] TeleportAsync attempt %d/%d failed: %s", attempt, PlaceConfig.TeleportMaxRetries, tostring(errTp)))
		if attempt < PlaceConfig.TeleportMaxRetries then
			task.wait(0.8 * attempt)
		end
	end

	if not success then
		for _, p in ipairs(releasedPlayers) do
			p:SetAttribute("STS_Launching", nil)
			if p.Parent then
				_leaveGraceUntil[p] = 0
				DataStoreProfileService.ReacquireSession(p)
			end
			logEvent(p, "VS09_TeleportFailed")
			if p.Parent and _queueRemote then
				_queueRemote:FireClient(p, { Action = "TeleportStatus", Message = "BOARDING FAILED — PLEASE RETRY!", Done = true })
			end
			removePlayerFromBerth(p, false)
		end
		return false
	end
	return true
end

local _lastLockDenyAt: { [Player]: number } = {}

local function enterBerth(player: Player, berth: BerthState)
	if _enteringBerth[player] or isPlayerLaunching(player) then return end
	local current = _playerBerth[player]
	if current == berth then return end
	if berth.Launching or #berth.Players >= berth.MaxPlayers then return end

	if berth.Locked then
		_enteringBerth[player] = true
		local allowed = isFriendOrInvitedAsync(berth, player)
		_enteringBerth[player] = nil
		if not allowed then
			local nowDeny = os.clock()
			if player.Parent and _queueRemote and (nowDeny - (_lastLockDenyAt[player] or 0)) >= 3.0 then
				_lastLockDenyAt[player] = nowDeny
				_queueRemote:FireClient(player, {
					Action = "TeleportStatus",
					Message = "BERTH LOCKED — INVITE ONLY!",
					Done = true,
				})
			end
			return
		end
		-- Re-verify after async IsFriendsWithAsync yield
		if not player.Parent or berth.Launching or #berth.Players >= berth.MaxPlayers or _playerBerth[player] == berth or isPlayerLaunching(player) then
			return
		end
		if berth.Locked and not isFriendOrInvitedCached(berth, player) then
			return
		end
	end

	removePlayerFromBerth(player, false)
	LobbyFishingService.ForceCancel(player)
	player:SetAttribute("STS_InBerth", true)
	_playerBerth[player] = berth
	table.insert(berth.Players, player)
	berth.LockedIdleSec = 0
	logEvent(player, "VS09_LobbyBoarded")
	OnboardingFunnel.LogStep(player, 2, "BerthOrMatchInitiated")

	if #berth.Players == 1 then
		berth.Captain = player
		berth.Difficulty = PlaceConfig.DefaultDifficulty
		berth.MaxPlayers = PlaceConfig.MaxPartySize
		berth.CountdownLeft = 0
	elseif not berth.Locked and #berth.Players >= 2 and berth.CountdownLeft <= 0 then
		berth.CountdownLeft = PlaceConfig.QuickJoinCountdownSec -- 18s
	end

	if not berth.Locked and #berth.Players >= berth.MaxPlayers then
		berth.CountdownLeft = math.min(if berth.CountdownLeft > 0 then berth.CountdownLeft else 3, 3)
	elseif berth.Locked and #berth.Players >= berth.MaxPlayers then
		berth.CountdownLeft = math.min(if berth.CountdownLeft > 0 then berth.CountdownLeft else PlaceConfig.PartyFullCountdownSec, PlaceConfig.PartyFullCountdownSec)
	end

	pushRoomState(berth)
end

local function startSoloChallenge(player: Player)
	removePlayerFromBerth(player, false)
	player:SetAttribute("STS_InBerth", true)
	LobbyFishingService.ForceCancel(player)
	local soloRoom: BerthState = {
		Id = "Solo",
		DisplayIndex = 0,
		ZoneBox = nil,
		BoardPart = nil,
		StatusLabel = nil,
		Players = { player },
		Captain = player,
		MaxPlayers = 1,
		Locked = true,
		LockedIdleSec = 0,
		CountdownLeft = PlaceConfig.SoloCountdownSec,
		Difficulty = PlaceConfig.DefaultDifficulty,
		Launching = false,
		InvitedUserIds = {},
	}
	_soloRooms[player] = soloRoom
	_playerBerth[player] = soloRoom
	logEvent(player, "VS09_LobbyBoarded")
	OnboardingFunnel.LogStep(player, 2, "BerthOrMatchInitiated")
	pushRoomState(soloRoom)
end

local function registerUnifiedBerths()
	local berthsFolder = Workspace:FindFirstChild("LobbyBerths")
	if not berthsFolder then return end
	local models = {}
	for _, child in ipairs(berthsFolder:GetChildren()) do
		if child.Name:sub(1, 6) == "Berth_" then
			table.insert(models, child)
		end
	end
	table.sort(models, function(a, b) return a.Name < b.Name end)

	for idx, model in ipairs(models) do
		local box = (model:FindFirstChild("ZoneBox", true) or model:FindFirstChild("ZonePad", true)) :: BasePart?
		local board = model:FindFirstChild("BoardPart", true) :: BasePart?
		local gui = if board then board:FindFirstChildOfClass("SurfaceGui") else nil
		local lbl = if gui then gui:FindFirstChild("StatusLabel", true) :: TextLabel? else nil
		local state: BerthState = {
			Id = model.Name,
			DisplayIndex = idx,
			ZoneBox = box,
			BoardPart = board,
			StatusLabel = lbl,
			Players = {},
			Captain = nil,
			MaxPlayers = PlaceConfig.MaxPartySize,
			Locked = false,
			LockedIdleSec = 0,
			CountdownLeft = 0,
			Difficulty = PlaceConfig.DefaultDifficulty,
			Launching = false,
			InvitedUserIds = {},
		}
		table.insert(_berths, state)
		_berthById[state.Id] = state
		updateBoardVisual(state)
	end
end

local function checkReconnectSession(player: Player)
	if RunService:IsStudio() then return end
	local sessionMap = getSessionMap()
	if not sessionMap then return end
	local ok, rec = pcall(function()
		return sessionMap:GetAsync(tostring(player.UserId))
	end)
	if ok and type(rec) == "table" and type(rec.MatchId) == "string" and (type(rec.ReservedServerId) == "string" or type(rec.AccessCode) == "string") then
		local code = if type(rec.ReservedServerId) == "string" then rec.ReservedServerId else rec.AccessCode
		_activeSessions[player.UserId] = { MatchId = rec.MatchId, AccessCode = code }
		if _rejoinRemote then
			_rejoinRemote:FireClient(player, { Action = "OfferRejoin", MatchId = rec.MatchId })
		end
	end
end

function DockMatchmakingService.Init(_remotesFolder: Folder?, _partyService: any)
	_queueRemote = Net.GetEvent(Net.Events.VS09_BerthQueue)
	_rejoinRemote = Net.GetEvent(Net.Events.VS09_RejoinVoyage)
	_partyRemote = Net.GetEvent(Net.Events.VS09_PartyAction)

	registerUnifiedBerths()

	local _queueCooldown: { [Player]: number } = {}
	local QUEUE_COOLDOWN_SEC = 0.4

	_queueRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		if isPlayerLaunching(player) then return end
		local now = os.clock()
		if (_queueCooldown[player] or 0) > now then return end
		_queueCooldown[player] = now + QUEUE_COOLDOWN_SEC
		local act = payload.Action

		if act == "SmartQuickPlay" then
			local best: BerthState? = nil
			local bestCount = -1
			for _, b in ipairs(_berths) do
				if not b.Locked and not b.Launching and #b.Players < b.MaxPlayers then
					if #b.Players > bestCount then
						bestCount = #b.Players
						best = b
					end
				end
			end
			if best and best.ZoneBox then
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					hrp.CFrame = best.ZoneBox.CFrame + Vector3.new(0, 2.5, 0)
				end
				_leaveGraceUntil[player] = 0
				enterBerth(player, best)
			else
				_queueRemote:FireClient(player, { Action = "TeleportStatus", Message = "ALL PUBLIC BERTHS FULL!", Done = true })
			end
			return
		elseif act == "StartSolo" then
			startSoloChallenge(player)
			return
		end

		local berth = _playerBerth[player]
		if not berth then return end

		if act == "Leave" then
			removePlayerFromBerth(player, true)
		elseif act == "DepartNow" then
			if not berth.Launching and berth.Captain == player then
				if berth.Id == "Solo" or #berth.Players >= 2 or berth.Locked then
					berth.CountdownLeft = math.min(if berth.CountdownLeft > 0 then berth.CountdownLeft else 3, 3)
					pushRoomState(berth)
				end
			end
		elseif act == "ToggleLock" then
			if berth.Id == "Solo" or berth.Launching or berth.Captain ~= player then return end
			if berth.Locked then
				berth.Locked = false
				berth.MaxPlayers = PlaceConfig.MaxPartySize
				berth.LockedIdleSec = 0
				table.clear(berth.InvitedUserIds)
				clearPendingInvitesForBerth(berth.Id)
				if #berth.Players >= 2 then
					berth.CountdownLeft = PlaceConfig.QuickJoinCountdownSec
				else
					berth.CountdownLeft = 0
				end
				pushRoomState(berth)
			else
				local canLock = canLockBerthAsync(berth)
				if not player.Parent or berth.Id == "Solo" or berth.Launching or berth.Captain ~= player or _playerBerth[player] ~= berth or berth.Locked then
					return
				end
				if canLock then
					for _, m in ipairs(berth.Players) do
						if m ~= player and not isFriendOrInvitedCached(berth, m) then
							canLock = false
							break
						end
					end
				end
				if not canLock then
					_queueRemote:FireClient(player, {
						Action = "TeleportStatus",
						Message = "LOCK ONLY AT 1/6 OR WITH FRIENDS!",
						Done = true,
					})
					return
				end
				berth.Locked = true
				berth.LockedIdleSec = 0
				berth.CountdownLeft = 0 -- pause countdown while locked until full or DepartNow
				pushRoomState(berth)
			end
		elseif act == "SetDifficulty" and isValidDifficulty(payload.Difficulty) then
			if berth.Captain == player and not berth.Launching then
				berth.Difficulty = payload.Difficulty
				pushRoomState(berth)
			end
		elseif act == "SetMaxPlayers" and typeof(payload.MaxPlayers) == "number" then
			if payload.MaxPlayers ~= payload.MaxPlayers or math.abs(payload.MaxPlayers) == math.huge then return end
			if berth.Locked and berth.Id ~= "Solo" and berth.Captain == player and not berth.Launching then
				local clamped = math.clamp(math.floor(payload.MaxPlayers), math.max(2, #berth.Players), PlaceConfig.MaxPartySize)
				berth.MaxPlayers = clamped
				if #berth.Players >= berth.MaxPlayers then
					berth.CountdownLeft = math.min(if berth.CountdownLeft > 0 then berth.CountdownLeft else PlaceConfig.PartyFullCountdownSec, PlaceConfig.PartyFullCountdownSec)
				elseif #berth.Players < berth.MaxPlayers then
					berth.CountdownLeft = 0
				end
				pushRoomState(berth)
			end
		end
	end)

	local _lastInviteAt: { [Player]: number } = {}
	local _lastRejoinAt: { [Player]: number } = {}

	_partyRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local act = payload.Action
		if act == "InvitePlayer" and typeof(payload.TargetUserId) == "number" and payload.TargetUserId > 0 and math.floor(payload.TargetUserId) == payload.TargetUserId and payload.TargetUserId == payload.TargetUserId and math.abs(payload.TargetUserId) < math.huge then
			local now = os.clock()
			if now - (_lastInviteAt[player] or 0) < 2.0 then return end
			_lastInviteAt[player] = now
			local berth = _playerBerth[player]
			if not berth or berth.Launching or #berth.Players >= berth.MaxPlayers or not berth.Locked or berth.Id == "Solo" or berth.Captain ~= player then return end
			local target = Players:GetPlayerByUserId(payload.TargetUserId)
			if not target or target == player then return end
			local prevBerthId = _pendingInvites[target.UserId]
			if prevBerthId and prevBerthId ~= berth.Id and _berthById[prevBerthId] then
				_berthById[prevBerthId].InvitedUserIds[target.UserId] = nil
			end
			berth.InvitedUserIds[target.UserId] = true
			_pendingInvites[target.UserId] = berth.Id
			_partyRemote:FireClient(target, {
				Action = "InviteReceived",
				BerthId = berth.Id,
				FromName = player.DisplayName,
			})
		elseif act == "AcceptInvite" then
			if isPlayerLaunching(player) then return end
			local bId = _pendingInvites[player.UserId]
			_pendingInvites[player.UserId] = nil
			local berth = if bId then _berthById[bId] else nil
			if berth and berth.Captain ~= nil and not berth.Launching and #berth.Players < berth.MaxPlayers and berth.InvitedUserIds[player.UserId] == true then
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp and berth.ZoneBox then
					hrp.CFrame = berth.ZoneBox.CFrame + Vector3.new(0, 2.5, 0)
				end
				_leaveGraceUntil[player] = 0
				enterBerth(player, berth)
			end
		elseif act == "DeclineInvite" then
			local bId = _pendingInvites[player.UserId]
			_pendingInvites[player.UserId] = nil
			if bId and _berthById[bId] then
				_berthById[bId].InvitedUserIds[player.UserId] = nil
			end
		end
	end)

	_rejoinRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) == "table" and payload.Action == "CheckRejoin" then
			local sess = _activeSessions[player.UserId]
			if sess then
				_rejoinRemote:FireClient(player, { Action = "OfferRejoin", MatchId = sess.MatchId })
			else
				task.spawn(checkReconnectSession, player)
			end
			return
		end
		if isPlayerLaunching(player) then return end
		local now = os.clock()
		if now - (_lastRejoinAt[player] or 0) < 3.0 then return end
		_lastRejoinAt[player] = now
		local sess = _activeSessions[player.UserId]
		if not sess then return end
		removePlayerFromBerth(player, false)
		player:SetAttribute("STS_Launching", true)
		LobbyFishingService.ForceCancel(player)
		local tpOptions = Instance.new("TeleportOptions")
		;(tpOptions :: any).ReservedServerId = sess.AccessCode
		tpOptions:SetTeleportData({ MatchId = sess.MatchId })
		if not player.Parent then
			player:SetAttribute("STS_Launching", nil)
			return
		end
		if not DataStoreProfileService.ReleaseSession(player) then
			player:SetAttribute("STS_Launching", nil)
			warn("[VS-10B] Aborting Rejoin: ReleaseSession failed for " .. player.Name)
			if player.Parent and _queueRemote then
				_queueRemote:FireClient(player, { Action = "TeleportStatus", Message = "SAVE LOCK BUSY — PLEASE RETRY!", Done = true })
			end
			return
		end
		if not player.Parent then
			return
		end
		local okTp = false
		for attempt = 1, PlaceConfig.TeleportMaxRetries do
			if not player.Parent then
				break
			end
			local ok = pcall(function()
				TeleportService:TeleportAsync(PlaceConfig.GameplayPlaceId, { player }, tpOptions)
			end)
			if ok then
				okTp = true
				break
			end
			if attempt < PlaceConfig.TeleportMaxRetries then
				task.wait(0.8 * attempt)
			end
		end
		if not okTp and player.Parent then
			player:SetAttribute("STS_Launching", nil)
			DataStoreProfileService.ReacquireSession(player)
			if _queueRemote then
				_queueRemote:FireClient(player, { Action = "TeleportStatus", Message = "REJOIN FAILED — PLEASE RETRY!", Done = true })
			end
		end
	end)

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _tpResult, errMsg)
		warn(string.format("[VS-10B] TeleportInitFailed for %s: %s", player.Name, tostring(errMsg)))
		_leaveGraceUntil[player] = 0
		player:SetAttribute("STS_Launching", nil)
		if player.Parent then
			DataStoreProfileService.ReacquireSession(player)
			removePlayerFromBerth(player, false)
			if _queueRemote then
				_queueRemote:FireClient(player, { Action = "RoomState", Active = false })
				_queueRemote:FireClient(player, { Action = "TeleportStatus", Message = "BOARDING FAILED — PLEASE RETRY!", Done = true })
			end
		end
	end)

	PlayerLifecycle.OnPlayerAdded(function(p: Player)
		task.spawn(checkReconnectSession, p)
	end)
	PlayerLifecycle.OnPlayerRemoving(function(p: Player)
		_activeSessions[p.UserId] = nil
		_pendingInvites[p.UserId] = nil
		_enteringBerth[p] = nil
		_lastInviteAt[p] = nil
		_lastRejoinAt[p] = nil
		_queueCooldown[p] = nil
		_leaveGraceUntil[p] = nil
		_lastLockDenyAt[p] = nil
		purgeFriendCacheForUser(p.UserId)
		removePlayerFromBerth(p, false)
	end)

	-- 2 Hz ZoneBox Entry/Exit + Solo & Unified Berth Countdowns + 2-min Idle Auto-Unlock
	local function waitForCrewDisconnect(crew: { Player }, maxWaitSec: number)
		local elapsed = 0
		while elapsed < maxWaitSec do
			local anyStillHere = false
			for _, p in ipairs(crew) do
				if p.Parent ~= nil then
					anyStillHere = true
					break
				end
			end
			if not anyStillHere then
				break
			end
			task.wait(0.25)
			elapsed += 0.25
		end
	end

	task.spawn(function()
		local dt = 0.5
		while true do
			task.wait(dt)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				if player:GetAttribute("STS_Launching") == true then
					continue
				end
				local current = _playerBerth[player]
				if current and current.Id == "Solo" then
					continue
				end
				if now < (_leaveGraceUntil[player] or 0) then
					continue
				end
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					local insideBerth: BerthState? = nil
					for _, b in ipairs(_berths) do
						if b.ZoneBox and isInsideBox(hrp.Position, b.ZoneBox) then
							insideBerth = b
							break
						end
					end

					if insideBerth then
						if current ~= insideBerth and not _enteringBerth[player] then
							task.spawn(enterBerth, player, insideBerth)
						end
					elseif current and not current.Launching then
						removePlayerFromBerth(player, false)
					end
				end
			end

			-- Step Parallel Solo Challenges
			for player, sRoom in pairs(_soloRooms) do
				if not sRoom.Launching then
					sRoom.CountdownLeft -= dt
					if sRoom.CountdownLeft <= 0 then
						sRoom.Launching = true
						pushRoomState(sRoom)
						local diff = sRoom.Difficulty
						task.spawn(function()
							local okL, launched = pcall(launchCrew, { player }, diff, "SOLO CHALLENGE")
							if not okL then
								warn("[VS-10B] Solo launchCrew error: " .. tostring(launched))
							elseif launched == true then
								waitForCrewDisconnect({ player }, 3.5)
							end
							if _soloRooms[player] == sRoom then
								removePlayerFromBerth(player, false)
							end
						end)
					else
						pushRoomState(sRoom)
					end
				end
			end

			-- Step 4 Unified Berths
			for _, berth in ipairs(_berths) do
				if #berth.Players > 0 and not berth.Launching then
					if berth.Locked and #berth.Players == 1 then
						berth.LockedIdleSec += dt
						if berth.LockedIdleSec >= IDLE_AUTO_UNLOCK_SEC then
							berth.Locked = false
							berth.MaxPlayers = PlaceConfig.MaxPartySize
							berth.LockedIdleSec = 0
							table.clear(berth.InvitedUserIds)
							clearPendingInvitesForBerth(berth.Id)
							if berth.Captain and _queueRemote then
								_queueRemote:FireClient(berth.Captain, {
									Action = "TeleportStatus",
									Message = "PARTY AUTO-UNLOCKED (2m IDLE)",
									Done = true,
								})
							end
							pushRoomState(berth)
						end
					else
						berth.LockedIdleSec = 0
					end

					if berth.CountdownLeft > 0 then
						berth.CountdownLeft -= dt
						if berth.CountdownLeft <= 0 then
							berth.Launching = true
							pushRoomState(berth)
							local crew = table.clone(berth.Players)
							local diff = berth.Difficulty
							local lbl = string.format("BERTH %d", berth.DisplayIndex)
							task.spawn(function()
								local okL, launched = pcall(launchCrew, crew, diff, lbl)
								if not okL then
									warn("[VS-10B] Berth launchCrew error: " .. tostring(launched))
								elseif launched == true then
									waitForCrewDisconnect(crew, 3.5)
								end
								berth.Launching = false
								for _, p in ipairs(crew) do
									p:SetAttribute("STS_InBerth", nil)
									if _playerBerth[p] == berth then
										_playerBerth[p] = nil
										pushRoomStateToPlayer(p, nil)
									end
								end
								table.clear(berth.Players)
								table.clear(berth.InvitedUserIds)
								clearPendingInvitesForBerth(berth.Id)
								berth.Captain = nil
								berth.CountdownLeft = 0
								berth.MaxPlayers = PlaceConfig.MaxPartySize
								berth.Locked = false
								berth.LockedIdleSec = 0
								updateBoardVisual(berth)
							end)
						else
							pushRoomState(berth)
						end
					end
				end
			end
		end
	end)
end

return DockMatchmakingService
