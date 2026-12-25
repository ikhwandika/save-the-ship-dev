--!strict
-- LobbyClientBootstrap (AR-6B): Single deterministic Lobby client entry point via Shared/Core/Loader.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")

local Loader = require(Core:WaitForChild("Loader"))
local CameraInputController = require(Core:WaitForChild("CameraInputController"))
local HUDModeController = require(Core:WaitForChild("HUDModeController"))

CameraInputController.Init()
HUDModeController.Init(true)

local Controllers = script.Parent:WaitForChild("Controllers")

Loader.Bootstrap({
	{ Name = "CameraInputController", Module = CameraInputController },
	{ Name = "HUDModeController", Module = HUDModeController },
	{ Name = "LobbyClient", Module = require(Controllers:WaitForChild("LobbyClient")) },
	{ Name = "LobbyFishingClient", Module = require(Controllers:WaitForChild("LobbyFishingClient")) },
})

task.delay(1.5, function()
	local snap = Loader.GetStatus()
	local total, inited, started, failed = 0, 0, 0, 0
	for _, st in pairs(snap) do
		total += 1
		if st.initialized then inited += 1 end
		if st.started then started += 1 end
		if st.failed then failed += 1 end
	end
	print(string.format("[LobbyClientBootstrap] Loader status: %d/%d initialized, %d/%d started, %d failed", inited, total, started, total, failed))
end)
