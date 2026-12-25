--!strict
-- MatchSessionService (VS-09): Zero-trust TeleportData validation, Closed Round Roster,
-- Reconnect Grace pointer in MemoryStoreService, Studio Dev Start bypass,
-- and Return-to-Lobby teleport with retry backoff.

local AnalyticsService = game:GetService("AnalyticsService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local ServerScriptService = game:GetService("ServerScriptService")
local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))
local VoyageStateMachine = require(script.Parent:WaitForChild("VoyageStateMachine"))
local PacingDirectorService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PacingDirectorService"))

local MatchSessionService = {}

local _initialized = false
local _matchId: string? = nil
local _allSessionsCleared = false
local _resolvingMatch = false
local _rosterLocked = false
local _expectedRosterCount = 0
local _arrivedCount = 0
local _allowedRoster: { [number]: boolean } = {}
local _arrivedMap: { [number]: boolean } = {}
local _returnCooldown: { [Player]: number } = {}
local _returnRemote: RemoteEvent? = nil
local _registeredSessionIds: { [number]: boolean } = {}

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

local function teleportWithRetry(placeId: number, players: { Player }, options: TeleportOptions?): boolean
	for attempt = 1, PlaceConfig.TeleportMaxRetries do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(placeId, players, options)
		end)
		if ok then
			return true
		end
		warn(string.format("[VS-09] TeleportAsync attempt %d/%d failed: %s", attempt, PlaceConfig.TeleportMaxRetries, tostring(err)))
		if attempt < PlaceConfig.TeleportMaxRetries then
			task.wait(0.8 * attempt)
		end
	end
	return false
end

local _bankingCheckCbs: { (Player) -> boolean } = {}

function MatchSessionService.AddBankingCheckCallback(cb: (Player) -> boolean)
	if not table.find(_bankingCheckCbs, cb) then
		table.insert(_bankingCheckCbs, cb)
	end
end

function MatchSessionService.SetBankingCheckCallback(cb: ((Player) -> boolean)?)
	if cb then
		MatchSessionService.AddBankingCheckCallback(cb)
	else
		table.clear(_bankingCheckCbs)
	end
end

local function isAnyBankingInFlight(player: Player): boolean
	for _, cb in ipairs(_bankingCheckCbs) do
		if cb(player) then
			return true
		end
	end
	return false
end

function MatchSessionService.TeleportToLobby(player: Player): boolean
	if RunService:IsStudio() then
		warn("[VS-09] Studio bypass: TeleportToLobby requested by " .. player.Name)
		if _returnRemote then
			_returnRemote:FireClient(player, { Status = "StudioBypass", Message = "In Studio, Lobby teleport is simulated." })
		end
		return true
	end
	if VoyageStateMachine.IsCashOutPending(player) or player:GetAttribute("STS_CashOutPending") == true then
		return false
	end
	VoyageStateMachine.SetCashOutPending(player, true)
	player:SetAttribute("STS_CashOutPending", true)
	if #_bankingCheckCbs > 0 then
		local waitStart = os.clock()
		while isAnyBankingInFlight(player) and (os.clock() - waitStart) < 8.0 do
			task.wait(0.05)
		end
	end
	if not player.Parent then
		VoyageStateMachine.SetCashOutPending(player, false)
		return false
	end
	if _returnRemote then
		_returnRemote:FireClient(player, { Status = "Teleporting", Message = "Returning to Social Dock Lobby..." })
	end
	-- CRITICAL: Release DataStore session lock BEFORE TeleportAsync!
	if not DataStoreProfileService.ReleaseSession(player) then
		warn("[VS-09] Aborting TeleportToLobby: ReleaseSession failed for " .. player.Name)
		VoyageStateMachine.SetCashOutPending(player, false)
		if player.Parent then
			player:SetAttribute("STS_CashOutPending", false)
			if _returnRemote then
				_returnRemote:FireClient(player, { Status = "SaveFailed", Message = "Could not finalize save before returning. Please try again." })
			end
		end
		return false
	end
	if not player.Parent then
		VoyageStateMachine.SetCashOutPending(player, false)
		return false
	end
	local okTp = teleportWithRetry(PlaceConfig.LobbyPlaceId, { player }, nil)
	if okTp then
		MatchSessionService.ClearPlayerSession(player)
	elseif player.Parent then
		DataStoreProfileService.ReacquireSession(player)
		VoyageStateMachine.SetCashOutPending(player, false)
		player:SetAttribute("STS_CashOutPending", false)
	end
	return okTp
end

local _cachedReservedServerId: string? = nil

local function registerActiveSession(userId: number, matchId: string, accessCode: string?)
	if RunService:IsStudio() or not accessCode or accessCode == "" then
		return
	end
	_registeredSessionIds[userId] = true
	local sessionMap = getSessionMap()
	if not sessionMap then return end
	pcall(function()
		sessionMap:SetAsync(tostring(userId), {
			MatchId = matchId,
			AccessCode = accessCode,
			PlaceId = PlaceConfig.GameplayPlaceId,
			UpdatedAt = os.time(),
		}, PlaceConfig.SessionTTLSeconds)
	end)
end

local _returnInFlight: { [Player]: boolean } = {}
local _validatedJoiners: { [number]: boolean } = {}
local _validatingJoiners: { [number]: boolean } = {}

local function bounceUnauthorizedJoiner(player: Player)
	task.delay(0.5, function()
		if not player.Parent then return end
		local ok = teleportWithRetry(PlaceConfig.LobbyPlaceId, { player }, nil)
		if not ok and player.Parent then
			player:Kick("Unauthorized voyage session. Please rejoin from the Lobby.")
		end
	end)
end

local function validateJoinerInner(player: Player): boolean
	local joinData = player:GetJoinData()
	local tpData = joinData and joinData.TeleportData
	local incomingMatchId = if type(tpData) == "table" and type(tpData.MatchId) == "string" then tpData.MatchId else nil

	-- First player arriving sets the authoritative match session from MemoryStore
	if not _matchId and not _resolvingMatch and incomingMatchId then
		_resolvingMatch = true
		local matchMap = getMatchMap()
		if matchMap then
			local ok = false
			local record: any = nil
			for attempt = 1, 3 do
				ok, record = pcall(function()
					return matchMap:GetAsync(incomingMatchId)
				end)
				if ok and type(record) == "table" then
					break
				end
				if attempt < 3 then
					task.wait(0.5 * attempt)
				end
			end
			if ok and type(record) == "table" then
				_matchId = incomingMatchId
				_allSessionsCleared = false
				_rosterLocked = true
				table.clear(_allowedRoster)
				_expectedRosterCount = 0
				if type(record.RosterUserIds) == "table" then
					for _, uid in ipairs(record.RosterUserIds) do
						if typeof(uid) == "number" then
							_allowedRoster[uid] = true
							_expectedRosterCount += 1
						end
					end
				end
				if type(record.Difficulty) == "string" then
					PacingDirectorService.SetDifficulty(record.Difficulty)
				end
				if type(record.ReservedServerId) == "string" and record.ReservedServerId ~= "" then
					_cachedReservedServerId = record.ReservedServerId
				elseif type(record.AccessCode) == "string" and record.AccessCode ~= "" then
					_cachedReservedServerId = record.AccessCode
				end
			end
		end
		_resolvingMatch = false
	end
	-- If another player is currently resolving the match, wait briefly before checking _rosterLocked
	local waitStart = os.clock()
	while _resolvingMatch and (os.clock() - waitStart) < 10.0 do
		task.wait(0.1)
	end

	-- Reject unauthorized joiners lacking a valid MatchId on live reserved servers (fail closed)
	if not _rosterLocked and game.PrivateServerId ~= "" then
		warn(string.format("[VS-09] Rejecting uninvited reserved-server joiner %s (%d)", player.Name, player.UserId))
		bounceUnauthorizedJoiner(player)
		return false
	end

	-- Closed Round Roster enforcement for live reserved servers
	if _rosterLocked then
		if not _allowedRoster[player.UserId] then
			warn(string.format("[VS-09] Rejecting unauthorized joiner %s (%d)", player.Name, player.UserId))
			bounceUnauthorizedJoiner(player)
			return false
		end
		if not _arrivedMap[player.UserId] then
			_arrivedMap[player.UserId] = true
			_arrivedCount += 1
		end
		logEvent(player, "VS09_GameplayArrived")
		if _matchId then
			local accessCode: string? = _cachedReservedServerId
			if not accessCode then
				local matchMap = getMatchMap()
				if matchMap then
					local ok, record = pcall(function()
						return matchMap:GetAsync(_matchId :: string)
					end)
					if ok and type(record) == "table" then
						accessCode = if type(record.ReservedServerId) == "string" then record.ReservedServerId elseif type(record.AccessCode) == "string" then record.AccessCode else nil
						_cachedReservedServerId = accessCode
					end
				end
			end
			registerActiveSession(player.UserId, _matchId :: string, accessCode)
		end
	end
	return true
end

local function validateJoiner(player: Player): boolean
	-- Studio Dev Start bypass: allow Play Solo / Local Server testing with zero TeleportData
	if RunService:IsStudio() then
		return true
	end
	local uid = player.UserId
	if _validatedJoiners[uid] ~= nil then
		return _validatedJoiners[uid]
	end
	if _validatingJoiners[uid] then
		local waitStart = os.clock()
		while _validatingJoiners[uid] and (os.clock() - waitStart) < 12.0 do
			task.wait(0.05)
		end
		return _validatedJoiners[uid] == true
	end
	_validatingJoiners[uid] = true
	local ok, res = pcall(validateJoinerInner, player)
	_validatingJoiners[uid] = nil
	if not ok then
		warn(string.format("[VS-09] validateJoiner error for %s (%d): %s", player.Name, uid, tostring(res)))
	end
	local allowed = ok and res == true
	_validatedJoiners[uid] = allowed
	return allowed
end

function MatchSessionService.ValidateJoiner(player: Player): boolean
	return validateJoiner(player)
end

function MatchSessionService.WaitForExpectedCrew(timeoutSec: number)
	if RunService:IsStudio() then
		return
	end
	local deadline = os.clock() + math.max(3, timeoutSec)
	while os.clock() < deadline do
		if _rosterLocked and _expectedRosterCount > 0 and _arrivedCount >= _expectedRosterCount then
			break
		end
		task.wait(0.25)
	end
end

function MatchSessionService.ClearPlayerSession(playerOrUserId: Player | number)
	local uid = if typeof(playerOrUserId) == "Instance" then playerOrUserId.UserId else playerOrUserId
	_registeredSessionIds[uid] = nil
	if RunService:IsStudio() then
		return
	end
	local sessionMap = getSessionMap()
	if not sessionMap then return end
	pcall(function()
		sessionMap:RemoveAsync(tostring(uid))
	end)
end

function MatchSessionService.ClearAllSessions()
	_allSessionsCleared = true
	if RunService:IsStudio() then
		table.clear(_registeredSessionIds)
		return
	end
	local sessionMap = getSessionMap()
	if not sessionMap then return end
	local seen: { [number]: boolean } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		seen[p.UserId] = true
	end
	for uid in pairs(_registeredSessionIds) do
		seen[uid] = true
	end
	table.clear(_registeredSessionIds)
	for uid in pairs(seen) do
		pcall(function()
			sessionMap:RemoveAsync(tostring(uid))
		end)
	end
end

function MatchSessionService.Init(remotesFolder: Folder)
	if _initialized then return end
	_initialized = true

	local re = Net.GetEvent(Net.Events.VS09_ReturnToLobby)
	_returnRemote = re

	re.OnServerEvent:Connect(function(player: Player)
		if _returnInFlight[player] then
			return
		end
		local now = os.clock()
		if now - (_returnCooldown[player] or 0) < 2.0 then
			return
		end
		_returnCooldown[player] = now
		_returnInFlight[player] = true
		local ok = MatchSessionService.TeleportToLobby(player)
		if not ok or RunService:IsStudio() then
			_returnInFlight[player] = nil
		end
	end)

	DataStoreProfileService.SetJoinerValidator(validateJoiner)
	PlayerLifecycle.OnPlayerRemoving(function(p: Player)
		_returnCooldown[p] = nil
		_returnInFlight[p] = nil
		_validatedJoiners[p.UserId] = nil
		_validatingJoiners[p.UserId] = nil
	end)

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _tpResult, errMsg)
		if not _returnInFlight[player] then
			return
		end
		warn(string.format("[VS-09] TeleportInitFailed for %s: %s", player.Name, tostring(errMsg)))
		_returnInFlight[player] = nil
		VoyageStateMachine.SetCashOutPending(player, false)
		if player.Parent then
			DataStoreProfileService.ReacquireSession(player)
			player:SetAttribute("STS_CashOutPending", false)
			if (not _allSessionsCleared) and _matchId and _cachedReservedServerId then
				task.spawn(registerActiveSession, player.UserId, _matchId, _cachedReservedServerId)
			end
		end
	end)

	game:BindToClose(function()
		MatchSessionService.ClearAllSessions()
	end)
end

return MatchSessionService
