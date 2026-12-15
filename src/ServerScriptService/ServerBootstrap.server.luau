--!strict
-- ServerBootstrap: Entry point for SaveTheShip_Gameplay (VS-01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local FeatureFlags = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FeatureFlags"))
local VoyageSessionService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("VoyageSessionService"))

VoyageSessionService.Init()

if FeatureFlags.StudioDevStartEnabled then
	VoyageSessionService.StartRound()
end
