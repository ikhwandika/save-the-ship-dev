--!strict
-- LobbyShopService (AR-6A): Server authority for Lobby Mini Coin Shop (VS10_ShopAction).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local Net = require(Core:WaitForChild("Net"))
local ShopCatalog = require(Shared:WaitForChild("Config"):WaitForChild("ShopCatalog"))
local Trove = require(Shared:WaitForChild("Core"):WaitForChild("Trove"))

local LobbyShopService = {}

local _initialized = false
local _trove = Trove.new()
local _shopCooldown: { [Player]: number } = {}

function LobbyShopService.Init()
	if _initialized then
		return
	end
	_initialized = true

	local shopRemote = Net.GetEvent(Net.Events.VS10_ShopAction)

	_trove:Connect(shopRemote.OnServerEvent, function(player: Player, payload: any)
		if type(payload) ~= "table" then
			return
		end
		local now = os.clock()
		if now - (_shopCooldown[player] or 0) < 0.5 then
			return
		end
		_shopCooldown[player] = now

		if not player.Parent or DataStoreProfileService.IsSessionReleased(player) then
			return
		end

		local act = payload.Action
		if act == "BuyOrEquip" and type(payload.ItemId) == "string" then
			local ok, status = DataStoreProfileService.BuyOrEquipItem(player, payload.ItemId)
			if not player.Parent then
				return
			end
			local item = ShopCatalog.Get(payload.ItemId)
			local prof = DataStoreProfileService.GetProfile(player)
			shopRemote:FireClient(player, {
				Action = "ShopResult",
				Ok = ok,
				Status = status,
				ItemId = payload.ItemId,
				ItemName = if item then item.DisplayName else payload.ItemId,
				Coins = prof.Coins,
			})
		elseif act == "GetState" then
			if not player.Parent then
				return
			end
			local prof = DataStoreProfileService.GetProfile(player)
			shopRemote:FireClient(player, {
				Action = "ShopState",
				Coins = prof.Coins,
			})
		end
	end)

	_trove:Add(PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		_shopCooldown[player] = nil
	end))
end

return LobbyShopService
