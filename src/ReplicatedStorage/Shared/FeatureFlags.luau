--!strict
-- FeatureFlags: Vertical Slice safety & isolation flags (GDI-L3-Q08, L5-Q05).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local _devAuthCache: { [number]: boolean } = {}

if RunService:IsServer() then
	Players.PlayerRemoving:Connect(function(player: Player)
		_devAuthCache[player.UserId] = nil
	end)
end

local FeatureFlags = {
	DataStoreEnabled = false,
	MonetizationEnabled = false,
	PostVSContentEnabled = false,
	StudioDevStartEnabled = true,
	MovingShipFallbackToAnchored = false,
}

function FeatureFlags.IsDevAuthorized(player: Player?): boolean
	if RunService:IsStudio() then
		return true
	end
	if not player then
		return false
	end
	local cached = _devAuthCache[player.UserId]
	if cached ~= nil then
		return cached
	end
	local allowed = false
	if game.CreatorType == Enum.CreatorType.User then
		allowed = (player.UserId == game.CreatorId)
	elseif game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		allowed = ok and (rank >= 254)
	end
	_devAuthCache[player.UserId] = allowed
	return allowed
end

return table.freeze(FeatureFlags)
