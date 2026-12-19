--!strict
-- LobbyPartyService (VS-09): Party creation, invite/join/leave (1-6p),
-- difficulty selection (Normal / Hard / Sailor's Nightmare), and state replication.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))

export type Party = {
	Id: string,
	LeaderUserId: number,
	MemberUserIds: { number },
	Difficulty: string,
}

local LobbyPartyService = {}

local _parties: { [string]: Party } = {}
local _playerPartyId: { [number]: string } = {}
local _pendingInvites: { [number]: string } = {} -- targetUserId -> partyId
local _nextPartySeq = 0
local _partyRemote: RemoteEvent? = nil
local _cooldown: { [Player]: number } = {}

local function isValidDifficulty(diff: any): boolean
	if type(diff) ~= "string" then return false end
	for _, d in ipairs(PlaceConfig.Difficulties) do
		if d == diff then return true end
	end
	return false
end

local function broadcastToParty(party: Party)
	if not _partyRemote then return end
	local membersInfo = {}
	for _, uid in ipairs(party.MemberUserIds) do
		local p = Players:GetPlayerByUserId(uid)
		table.insert(membersInfo, {
			UserId = uid,
			DisplayName = if p then p.DisplayName else ("User_" .. tostring(uid)),
			IsLeader = (uid == party.LeaderUserId),
		})
	end
	local payload = {
		Action = "PartyState",
		Party = {
			Id = party.Id,
			LeaderUserId = party.LeaderUserId,
			Difficulty = party.Difficulty,
			Members = membersInfo,
		},
	}
	for _, uid in ipairs(party.MemberUserIds) do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			_partyRemote:FireClient(p, payload)
		end
	end
end

local function sendNoParty(player: Player)
	if _partyRemote then
		_partyRemote:FireClient(player, { Action = "PartyState", Party = nil })
	end
end

function LobbyPartyService.GetPartyForPlayer(player: Player): Party?
	local pid = _playerPartyId[player.UserId]
	return if pid then _parties[pid] else nil
end

function LobbyPartyService.GetPartyPlayers(party: Party): { Player }
	local out = {}
	for _, uid in ipairs(party.MemberUserIds) do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			table.insert(out, p)
		end
	end
	return out
end

function LobbyPartyService.CreateParty(leader: Player, difficulty: string?): Party
	LobbyPartyService.LeaveParty(leader)
	_nextPartySeq += 1
	local pid = string.format("P_%d_%d", leader.UserId, _nextPartySeq)
	local diff = if isValidDifficulty(difficulty) then difficulty :: string else PlaceConfig.DefaultDifficulty
	local party: Party = {
		Id = pid,
		LeaderUserId = leader.UserId,
		MemberUserIds = { leader.UserId },
		Difficulty = diff,
	}
	_parties[pid] = party
	_playerPartyId[leader.UserId] = pid
	broadcastToParty(party)
	return party
end

function LobbyPartyService.LeaveParty(player: Player)
	local uid = player.UserId
	local pid = _playerPartyId[uid]
	if not pid then
		sendNoParty(player)
		return
	end
	_playerPartyId[uid] = nil
	local party = _parties[pid]
	if not party then
		sendNoParty(player)
		return
	end
	for i, m in ipairs(party.MemberUserIds) do
		if m == uid then
			table.remove(party.MemberUserIds, i)
			break
		end
	end
	sendNoParty(player)

	if #party.MemberUserIds == 0 then
		_parties[pid] = nil
		return
	end
	if party.LeaderUserId == uid then
		party.LeaderUserId = party.MemberUserIds[1]
	end
	broadcastToParty(party)
end

local function joinParty(player: Player, pid: string)
	local party = _parties[pid]
	if not party then return end
	if #party.MemberUserIds >= PlaceConfig.MaxPartySize then
		if _partyRemote then
			_partyRemote:FireClient(player, { Action = "Toast", Text = "Party is full (max 6)!" })
		end
		return
	end
	LobbyPartyService.LeaveParty(player)
	table.insert(party.MemberUserIds, player.UserId)
	_playerPartyId[player.UserId] = pid
	broadcastToParty(party)
end

function LobbyPartyService.Init(remotesFolder: Folder)
	local existing = remotesFolder:FindFirstChild("VS09_PartyAction")
	local re: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		re = existing
	else
		re = Instance.new("RemoteEvent")
		re.Name = "VS09_PartyAction"
		re.Parent = remotesFolder
	end
	_partyRemote = re

	re.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local now = os.clock()
		if now - (_cooldown[player] or 0) < 0.25 then return end
		_cooldown[player] = now

		local act = payload.Action
		if act == "Create" then
			LobbyPartyService.CreateParty(player, payload.Difficulty)
		elseif act == "Leave" then
			LobbyPartyService.LeaveParty(player)
		elseif act == "SetDifficulty" then
			local party = LobbyPartyService.GetPartyForPlayer(player)
			if party and party.LeaderUserId == player.UserId and isValidDifficulty(payload.Difficulty) then
				party.Difficulty = payload.Difficulty
				broadcastToParty(party)
			end
		elseif act == "InvitePlayer" and typeof(payload.TargetUserId) == "number" then
			local target = Players:GetPlayerByUserId(payload.TargetUserId)
			if not target or target == player then return end
			local party = LobbyPartyService.GetPartyForPlayer(player) or LobbyPartyService.CreateParty(player)
			if party.LeaderUserId ~= player.UserId then return end
			_pendingInvites[target.UserId] = party.Id
			re:FireClient(target, {
				Action = "InviteReceived",
				PartyId = party.Id,
				FromName = player.DisplayName,
			})
		elseif act == "AcceptInvite" and type(payload.PartyId) == "string" then
			if _pendingInvites[player.UserId] == payload.PartyId then
				_pendingInvites[player.UserId] = nil
				joinParty(player, payload.PartyId)
			end
		elseif act == "DeclineInvite" then
			_pendingInvites[player.UserId] = nil
		elseif act == "KickPlayer" and typeof(payload.TargetUserId) == "number" then
			local party = LobbyPartyService.GetPartyForPlayer(player)
			if party and party.LeaderUserId == player.UserId and payload.TargetUserId ~= player.UserId then
				local target = Players:GetPlayerByUserId(payload.TargetUserId)
				if target then
					LobbyPartyService.LeaveParty(target)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_cooldown[player] = nil
		_pendingInvites[player.UserId] = nil
		LobbyPartyService.LeaveParty(player)
	end)
end

return LobbyPartyService
