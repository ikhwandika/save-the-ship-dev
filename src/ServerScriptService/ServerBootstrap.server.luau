--!strict
-- ServerBootstrap: Entry point for SaveTheShip_Gameplay (VS-01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataStoreProfileService = require(Shared:WaitForChild("DataStoreProfileService"))
local FeatureFlags = require(Shared:WaitForChild("FeatureFlags"))
local MonetizationService = require(Shared:WaitForChild("MonetizationService"))
local Services = ServerScriptService:WaitForChild("Services")
local VoyageSessionService = require(Services:WaitForChild("VoyageSessionService"))
local MatchSessionService = require(Services:WaitForChild("MatchSessionService"))

DataStoreProfileService.Init()
VoyageSessionService.Init()
MonetizationService.Init(ReplicatedStorage:WaitForChild("Remotes") :: Folder)

if (not RunService:IsStudio()) or FeatureFlags.StudioDevStartEnabled then
	MatchSessionService.WaitForExpectedCrew(15)
	VoyageSessionService.StartRound()
end
