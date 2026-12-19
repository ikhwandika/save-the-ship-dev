--!strict
-- DockMatchmakingService (VS-09): Multi-Berth (<30s) departure queues (Solo, QuickJoin 2-6p,
-- Private Party 1-6p), ReserveServer + MemoryStore zero-trust MatchId, TeleportAsync retry,
-- Reconnect Grace check, and Studio simulation bypass.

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

type BerthKind = "Solo" | "QuickJoin" | "Party"

type BerthState = {
	Kind: BerthKind,
	Model: Instance?,
	ZonePad: BasePart?,
	StatusLabel: TextLabel?,
	Players: { Player },
	CountdownLeft: number,
	Difficulty: string,
	Launching: boolean,
}

local _partyService: any = nil
local _queueRemote: RemoteEvent? = nil
local _rejoinRemote: RemoteEvent? = nil
local _berths: { [BerthKind]: BerthState } = {}
local _playerBerth: { [Player]: BerthKind } = {}
local _playerDifficulty: { [Player]: string } = {}
local _activeSessions: { [number]: { MatchId: string, AccessCode: string } } = {}
local _lastPartyWarnAt: { [Player]: number } = {}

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

local function isInsidePad(pos: Vector3, pad: BasePart): boolean
	local rel = pad.CFrame:PointToObjectSpace(pos)
	local half = pad.Size * 0.5
	return math.abs(rel.X) <= (half.X + 1.5)
		and math.abs(rel.Z) <= (half.Z + 1.5)
		and rel.Y >= -4
		and rel.Y <= (half.Y + 14)
end

local function updateBerthVisual(b: BerthState)
	if not b.StatusLabel then return end
	if b.Launching then
		b.StatusLabel.Text = "DEPARTING..."
		return
	end
	local count = #b.Players
	if count == 0 then
		if b.Kind == "Solo" then
			b.StatusLabel.Text = "SOLO BERTH (1P)\nSTEP ON PAD TO SAIL"
		elseif b.Kind == "QuickJoin" then
			b.StatusLabel.Text = "QUICK-JOIN CREW (2-6P)\nSTEP ON PAD TO BOARD"
		else
			b.StatusLabel.Text = "PRIVATE PARTY (1-6P)\nSTEP ON PAD WITH PARTY"
		end
	else
		b.StatusLabel.Text = string.format(
			"%s (%d/%d) • %s\nDEPARTING IN %ds",
			string.upper(b.Kind),
			count,
			if b.Kind == "Solo" then 1 else PlaceConfig.MaxPartySize,
			string.upper(b.Difficulty),
			math.max(0, math.ceil(b.CountdownLeft))
		)
	end
end

local function notifyPlayerQueue(player: Player, b: BerthState?)
	if not _queueRemote then return end
	if not b then
		_queueRemote:FireClient(player, { Action = "QueueState", Active = false })
		return
	end
	_queueRemote:FireClient(player, {
		Action = "QueueState",
		Active = true,
		Berth = b.Kind,
		Count = #b.Players,
		Max = if b.Kind == "Solo" then 1 else PlaceConfig.MaxPartySize,
		Countdown = math.max(0, math.ceil(b.CountdownLeft)),
		Difficulty = b.Difficulty,
		Launching = b.Launching,
	})
end

local function removePlayerFromBerths(player: Player)
	local kind = _playerBerth[player]
	if not kind then return end
	_playerBerth[player] = nil
	local b = _berths[kind]
	if b then
		for i, p in ipairs(b.Players) do
			if p == player then
				table.remove(b.Players, i)
				break
			end
		end
		if #b.Players == 0 then
			b.CountdownLeft = 0
		end
		updateBerthVisual(b)
	end
	notifyPlayerQueue(player, nil)
end

local function launchCrew(playersList: { Player }, difficulty: string, berthKind: BerthKind)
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
	local leaderId = playersList[1].UserId

	if RunService:IsStudio() then
		-- Studio Dev Start Bypass: simulate ReserveServer & TeleportAsync cleanly
		warn(string.format("[VS-09] Studio Bypass: %s Berth launching %d player(s) -> GameplayPlaceId=%d Difficulty=%s MatchId=%s",
			berthKind, #playersList, PlaceConfig.GameplayPlaceId, difficulty, matchId))
		for _, p in ipairs(playersList) do
			if _queueRemote then
				_queueRemote:FireClient(p, {
					Action = "TeleportStatus",
					Message = string.format("STUDIO BYPASS OK (%s • %s) -> Place %d", berthKind, difficulty, PlaceConfig.GameplayPlaceId),
					Done = true,
				})
			end
			task.delay(1.8, function()
				if p.Parent then removePlayerFromBerths(p) end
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
			if _queueRemote then
				_queueRemote:FireClient(p, { Action = "TeleportStatus", Message = "RESERVE FAILED — TRY AGAIN!", Done = true })
			end
			removePlayerFromBerths(p)
		end
		return
	end

	local matchMap = getMatchMap()
	if matchMap then
		pcall(function()
			matchMap:SetAsync(matchId, {
				AccessCode = accessCode,
				RosterUserIds = rosterIds,
				LeaderUserId = leaderId,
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
			removePlayerFromBerths(p)
		end
	end
end

local function boardBerth(player: Player, kind: BerthKind)
	if _playerBerth[player] == kind then return end
	local b = _berths[kind]
	if not b or b.Launching then return end

	if kind == "Solo" and #b.Players >= 1 then
		return
	elseif kind == "Party" and _partyService then
		local party = _partyService.GetPartyForPlayer(player)
		if party and party.LeaderUserId ~= player.UserId then
			local now = os.clock()
			if now - (_lastPartyWarnAt[player] or 0) >= 3.0 then
				_lastPartyWarnAt[player] = now
				if _queueRemote then
					_queueRemote:FireClient(player, {
						Action = "TeleportStatus",
						Message = "ONLY PARTY LEADER CAN LAUNCH PRIVATE BERTH!",
						Done = true,
					})
				end
			end
			return
		end
	elseif #b.Players >= PlaceConfig.MaxPartySize then
		return
	end

	removePlayerFromBerths(player)
	_playerBerth[player] = kind
	table.insert(b.Players, player)
	logEvent(player, "VS09_LobbyBoarded")

	if #b.Players == 1 then
		local party = if _partyService then _partyService.GetPartyForPlayer(player) else nil
		b.Difficulty = if party then party.Difficulty else (_playerDifficulty[player] or PlaceConfig.DefaultDifficulty)
		b.CountdownLeft = if kind == "Solo" then PlaceConfig.SoloCountdownSec
			elseif kind == "QuickJoin" then PlaceConfig.QuickJoinCountdownSec
			else PlaceConfig.PartyCountdownSec
	end

	if kind == "QuickJoin" and #b.Players >= PlaceConfig.MaxPartySize then
		b.CountdownLeft = math.min(b.CountdownLeft, 2)
	end

	updateBerthVisual(b)
	notifyPlayerQueue(player, b)
end

local function registerBerth(kind: BerthKind, modelName: string)
	local berthsFolder = Workspace:FindFirstChild("LobbyBerths")
	local model = if berthsFolder then berthsFolder:FindFirstChild(modelName) else nil
	local pad = if model then model:FindFirstChild("ZonePad", true) :: BasePart? else nil
	local board = if model then model:FindFirstChild("BoardPart", true) else nil
	local gui = if board then board:FindFirstChildOfClass("SurfaceGui") else nil
	local lbl = if gui then gui:FindFirstChild("StatusLabel", true) :: TextLabel? else nil
	local prompt = if model then model:FindFirstChildOfClass("ProximityPrompt") or model:FindFirstChild("BoardPrompt", true) :: ProximityPrompt? else nil

	local state: BerthState = {
		Kind = kind,
		Model = model,
		ZonePad = pad,
		StatusLabel = lbl,
		Players = {},
		CountdownLeft = 0,
		Difficulty = PlaceConfig.DefaultDifficulty,
		Launching = false,
	}
	_berths[kind] = state
	updateBerthVisual(state)

	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(player: Player)
			boardBerth(player, kind)
		end)
	end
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

function DockMatchmakingService.Init(remotesFolder: Folder, partyService: any)
	_partyService = partyService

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

	registerBerth("Solo", "Berth_Solo")
	registerBerth("QuickJoin", "Berth_QuickJoin")
	registerBerth("Party", "Berth_Party")

	_queueRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local act = payload.Action
		if act == "Leave" then
			removePlayerFromBerths(player)
		elseif act == "DepartNow" then
			local kind = _playerBerth[player]
			local b = if kind then _berths[kind] else nil
			if b and not b.Launching and #b.Players >= 1 and (kind == "Solo" or b.Players[1] == player) then
				b.CountdownLeft = 0
			end
		elseif act == "SetSailParty" then
			local party = if _partyService then _partyService.GetPartyForPlayer(player) else nil
			if party and party.LeaderUserId == player.UserId then
				boardBerth(player, "Party")
			end
		elseif act == "SetDifficulty" and isValidDifficulty(payload.Difficulty) then
			_playerDifficulty[player] = payload.Difficulty
			local kind = _playerBerth[player]
			local b = if kind then _berths[kind] else nil
			if b and b.Players[1] == player then
				b.Difficulty = payload.Difficulty
				updateBerthVisual(b)
				for _, p in ipairs(b.Players) do
					notifyPlayerQueue(p, b)
				end
			end
		end
	end)

	_rejoinRemote.OnServerEvent:Connect(function(player: Player)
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
		_playerDifficulty[p] = PlaceConfig.DefaultDifficulty
		task.spawn(checkReconnectSession, p)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		_playerDifficulty[p] = PlaceConfig.DefaultDifficulty
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		_playerDifficulty[p] = nil
		_activeSessions[p.UserId] = nil
		_lastPartyWarnAt[p] = nil
		removePlayerFromBerths(p)
	end)

	-- 2 Hz ZonePad & Berth Countdown Loop (reliable on PC & Mobile, no Touched flicker)
	task.spawn(function()
		local dt = 0.5
		while true do
			task.wait(dt)
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					local onKind: BerthKind? = nil
					for kind, b in pairs(_berths) do
						if b.ZonePad and isInsidePad(hrp.Position, b.ZonePad) then
							onKind = kind
							break
						end
					end
					if onKind then
						boardBerth(player, onKind)
					end
				end
			end

			for kind, b in pairs(_berths) do
				if #b.Players > 0 and not b.Launching then
					b.CountdownLeft -= dt
					if b.CountdownLeft <= 0 then
						b.Launching = true
						updateBerthVisual(b)
						local crew = table.clone(b.Players)
						if kind == "Party" and _partyService then
							local party = _partyService.GetPartyForPlayer(crew[1])
							if party then
								crew = _partyService.GetPartyPlayers(party)
							end
						end
						local diff = b.Difficulty
						task.spawn(function()
							launchCrew(crew, diff, kind)
							task.wait(1.0)
							b.Launching = false
							table.clear(b.Players)
							b.CountdownLeft = 0
							updateBerthVisual(b)
						end)
					else
						updateBerthVisual(b)
						for _, p in ipairs(b.Players) do
							notifyPlayerQueue(p, b)
						end
					end
				end
			end
		end
	end)
end

return DockMatchmakingService
