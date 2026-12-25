--!strict
-- ServerBootstrap: Entry point for SaveTheShip_Gameplay (VS-01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local CosmeticEquipService = require(ServerShared:WaitForChild("CosmeticEquipService"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local Services = ServerScriptService:WaitForChild("Services")
local VoyageSessionService = require(Services:WaitForChild("Core"):WaitForChild("VoyageSessionService"))
local MatchSessionService = require(Services:WaitForChild("Core"):WaitForChild("MatchSessionService"))

local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))

PlayerLifecycle.Init()
MatchSessionService.Init(Net.GetRemotesFolder())
DataStoreProfileService.Init()
CosmeticEquipService.Init()
VoyageSessionService.Init()
MonetizationService.Init(Net.GetRemotesFolder())

if (not RunService:IsStudio()) or FeatureFlags.StudioDevStartEnabled then
	MatchSessionService.WaitForExpectedCrew(15)
	VoyageSessionService.StartRound()
end
