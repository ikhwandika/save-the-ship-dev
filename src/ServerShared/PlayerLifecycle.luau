--!strict
-- PlayerLifecycle (AR-7): Single authoritative cross-place server owner for PlayerAdded / PlayerRemoving
-- and CharacterAdded / CharacterRemoving hooks, with per-player Trove cleanup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")
local Signal = require(Core:WaitForChild("Signal"))
local Trove = require(Core:WaitForChild("Trove"))

local PlayerLifecycle = {}

local _initialized = false
local _rootTrove = Trove.new()
local _playerTroves: { [Player]: Trove.Trove } = {}
local _boundPlayers: { [Player]: boolean } = {}

local _playerAddedSig = Signal.new() :: Signal.Signal<Player>
local _playerRemovingSig = Signal.new() :: Signal.Signal<Player>
local _charAddedSig = Signal.new() :: Signal.Signal<Player, Model>
local _charRemovingSig = Signal.new() :: Signal.Signal<Player, Model>

local function ensurePlayerTrove(player: Player): Trove.Trove
	local t = _playerTroves[player]
	if not t then
		t = Trove.new()
		_playerTroves[player] = t
	end
	return t
end

local function handlePlayerAdded(player: Player)
	if _boundPlayers[player] then
		return
	end
	_boundPlayers[player] = true

	local pTrove = ensurePlayerTrove(player)
	pTrove:Connect(player.CharacterAdded, function(character: Model)
		_charAddedSig:Fire(player, character)
	end)
	pTrove:Connect(player.CharacterRemoving, function(character: Model)
		_charRemovingSig:Fire(player, character)
	end)

	_playerAddedSig:Fire(player)
	if player.Character then
		_charAddedSig:Fire(player, player.Character)
	end
end

local _removingPlayers: { [Player]: boolean } = {}

local function handlePlayerRemoving(player: Player)
	_removingPlayers[player] = true
	_playerRemovingSig:Fire(player)
	_boundPlayers[player] = nil
	local pTrove = _playerTroves[player]
	if pTrove then
		_playerTroves[player] = nil
		pTrove:Clean()
	end
	_removingPlayers[player] = nil
end

function PlayerLifecycle.Init()
	if _initialized then
		return
	end
	_initialized = true

	_rootTrove:Connect(Players.PlayerAdded, handlePlayerAdded)
	_rootTrove:Connect(Players.PlayerRemoving, handlePlayerRemoving)

	for _, player in ipairs(Players:GetPlayers()) do
		handlePlayerAdded(player)
	end
end

function PlayerLifecycle.OnPlayerAdded(fn: (Player) -> (), replayExisting: boolean?): Signal.Connection
	if not _initialized then
		PlayerLifecycle.Init()
	end
	local conn = _playerAddedSig:Connect(fn)
	if replayExisting ~= false then
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(function()
				local ok, err = pcall(fn, player)
				if not ok then
					warn("[PlayerLifecycle] OnPlayerAdded replay error:", tostring(err))
				end
			end)
		end
	end
	return conn
end

function PlayerLifecycle.OnPlayerRemoving(fn: (Player) -> ()): Signal.Connection
	if not _initialized then
		PlayerLifecycle.Init()
	end
	return _playerRemovingSig:Connect(fn)
end

function PlayerLifecycle.OnCharacterAdded(fn: (Player, Model) -> (), replayExisting: boolean?): Signal.Connection
	if not _initialized then
		PlayerLifecycle.Init()
	end
	local conn = _charAddedSig:Connect(fn)
	if replayExisting ~= false then
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			if char then
				task.spawn(function()
					local ok, err = pcall(fn, player, char)
					if not ok then
						warn("[PlayerLifecycle] OnCharacterAdded replay error:", tostring(err))
					end
				end)
			end
		end
	end
	return conn
end

function PlayerLifecycle.OnCharacterRemoving(fn: (Player, Model) -> ()): Signal.Connection
	if not _initialized then
		PlayerLifecycle.Init()
	end
	return _charRemovingSig:Connect(fn)
end

function PlayerLifecycle.GetPlayerTrove(player: Player): Trove.Trove
	if not _initialized then
		PlayerLifecycle.Init()
	end
	if _removingPlayers[player] or player.Parent == nil then
		return Trove.new()
	end
	return ensurePlayerTrove(player)
end

return PlayerLifecycle
