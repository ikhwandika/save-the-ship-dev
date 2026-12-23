--!strict
-- LobbyBootstrap (VS-10B Soft Launch): Entry point for Start Place "Selamatkan Kapal" (Social Dock Lobby).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataStoreProfileService = require(Shared:WaitForChild("DataStoreProfileService"))
local MonetizationService = require(Shared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(Shared:WaitForChild("OnboardingFunnel"))
local ShopCatalog = require(Shared:WaitForChild("ShopCatalog"))

local Services = ServerScriptService:WaitForChild("Services")
local DockMatchmakingService = require(Services:WaitForChild("DockMatchmakingService"))
local GroupAndCodeService = require(Services:WaitForChild("GroupAndCodeService"))

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	local f = Instance.new("Folder")
	f.Name = "Remotes"
	f.Parent = ReplicatedStorage
	remotes = f
end

DataStoreProfileService.Init()
MonetizationService.Init(remotes :: Folder)

local shopRemote = remotes:FindFirstChild("VS10_ShopAction") :: RemoteEvent?
if not shopRemote then
	local r = Instance.new("RemoteEvent")
	r.Name = "VS10_ShopAction"
	r.Parent = remotes
	shopRemote = r
end

(shopRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) ~= "table" then return end
	local act = payload.Action
	if act == "BuyOrEquip" and type(payload.ItemId) == "string" then
		local ok, status = DataStoreProfileService.BuyOrEquipItem(player, payload.ItemId)
		local item = ShopCatalog.Get(payload.ItemId)
		local prof = DataStoreProfileService.GetProfile(player)
		;(shopRemote :: RemoteEvent):FireClient(player, {
			Action = "ShopResult",
			Ok = ok,
			Status = status,
			ItemId = payload.ItemId,
			ItemName = if item then item.DisplayName else payload.ItemId,
			Coins = prof.Coins,
		})
	elseif act == "GetState" then
		local prof = DataStoreProfileService.GetProfile(player)
		;(shopRemote :: RemoteEvent):FireClient(player, {
			Action = "ShopState",
			Coins = prof.Coins,
		})
	end
end)

Players.PlayerAdded:Connect(function(player: Player)
	OnboardingFunnel.LogStep(player, 1, "LobbyLoaded")
end)
for _, p in ipairs(Players:GetPlayers()) do
	OnboardingFunnel.LogStep(p, 1, "LobbyLoaded")
end

DockMatchmakingService.Init(remotes :: Folder, nil)
GroupAndCodeService.Init(remotes :: Folder)
