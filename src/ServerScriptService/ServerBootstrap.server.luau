--!strict
-- ServerBootstrap: Entry point for SaveTheShip_Gameplay (VS-01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local FeatureFlags = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FeatureFlags"))
local Services = ServerScriptService:WaitForChild("Services")
local VoyageSessionService = require(Services:WaitForChild("VoyageSessionService"))
local MatchSessionService = require(Services:WaitForChild("MatchSessionService"))

VoyageSessionService.Init()

if (not RunService:IsStudio()) or FeatureFlags.StudioDevStartEnabled then
	MatchSessionService.WaitForExpectedCrew(15)
	VoyageSessionService.StartRound()
end
