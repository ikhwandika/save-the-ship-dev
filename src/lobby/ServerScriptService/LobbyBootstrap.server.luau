--!strict
-- LobbyBootstrap (VS-10B / AR-6A): Thin entry point for Start Place "Selamatkan Kapal" (Social Dock Lobby).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")

local Net = require(Core:WaitForChild("Net"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local CosmeticEquipService = require(ServerShared:WaitForChild("CosmeticEquipService"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))

local Services = ServerScriptService:WaitForChild("Services")
local DockMatchmakingService = require(Services:WaitForChild("DockMatchmakingService"))
local GroupAndCodeService = require(Services:WaitForChild("GroupAndCodeService"))
local LobbyFishingService = require(Services:WaitForChild("LobbyFishingService"))
local LobbyShopService = require(Services:WaitForChild("LobbyShopService"))

local remotes = Net.GetRemotesFolder()

PlayerLifecycle.Init()
DataStoreProfileService.Init()
CosmeticEquipService.Init()
MonetizationService.Init(remotes)
LobbyShopService.Init()

PlayerLifecycle.OnPlayerAdded(function(player: Player)
	OnboardingFunnel.LogStep(player, 1, "LobbyLoaded")
end)

DockMatchmakingService.Init(remotes, nil)
GroupAndCodeService.Init(remotes)
LobbyFishingService.Init(remotes)
