--!strict
-- FeatureFlags: Vertical Slice safety & isolation flags (GDI-L3-Q08, L5-Q05).

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local _devAuthCache: { [number]: boolean } = {}

if RunService:IsServer() then
	Players.PlayerRemoving:Connect(function(player: Player)
		_devAuthCache[player.UserId] = nil
	end)
end

local FeatureFlags = {
	DataStoreEnabled = true,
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
		local ok, groups = pcall(function()
			return GroupService:GetGroupsAsync(player.UserId)
		end)
		if ok and type(groups) == "table" then
			for _, g in ipairs(groups) do
				if g.Id == game.CreatorId and (tonumber(g.Rank) or 0) >= 254 then
					allowed = true
					break
				end
			end
		end
	end
	_devAuthCache[player.UserId] = allowed
	return allowed
end

return table.freeze(FeatureFlags)
