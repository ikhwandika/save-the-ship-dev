--!strict
-- ClientBootstrap (AR-6B): Single deterministic Gameplay client entry point via Shared/Core/Loader.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")

local Loader = require(Core:WaitForChild("Loader"))
local CharacterStateController = require(Core:WaitForChild("CharacterStateController"))
local CameraInputController = require(Core:WaitForChild("CameraInputController"))
local HUDModeController = require(Core:WaitForChild("HUDModeController"))

local Controllers = script.Parent:WaitForChild("Controllers")
local CoreControllers = Controllers:WaitForChild("Core")
local HUDControllers = Controllers:WaitForChild("HUD")
local ShipControllers = Controllers:WaitForChild("Ship")
local FishingControllers = Controllers:WaitForChild("Fishing")
local CombatControllers = Controllers:WaitForChild("Combat")

Loader.Bootstrap({
	-- 1. Core Arbiters (synchronous Init)
	{ Name = "CharacterStateController", Module = CharacterStateController },
	{ Name = "CameraInputController", Module = CameraInputController },
	{ Name = "HUDModeController", Module = HUDModeController },

	-- 2. Controllers/Core
	{ Name = "VS01ClientController", Module = require(CoreControllers:WaitForChild("VS01ClientController")) },
	{ Name = "VS08CharacterPhysicsClient", Module = require(CoreControllers:WaitForChild("VS08CharacterPhysicsClient")) },
	{ Name = "CustomPromptClient", Module = require(CoreControllers:WaitForChild("CustomPromptClient")) },

	-- 3. Controllers/HUD
	{ Name = "VS02RouteHUD", Module = require(HUDControllers:WaitForChild("VS02RouteHUD")) },
	{ Name = "SignpostingClient", Module = require(HUDControllers:WaitForChild("SignpostingClient")) },
	{ Name = "VS07EvacNewspaperClient", Module = require(HUDControllers:WaitForChild("VS07EvacNewspaperClient")) },
	{ Name = "VS08WorldMapClient", Module = require(HUDControllers:WaitForChild("VS08WorldMapClient")) },
	{ Name = "VS08SettingsClient", Module = require(HUDControllers:WaitForChild("VS08SettingsClient")) },

	-- 4. Controllers/Ship
	{ Name = "VS02HelmClient", Module = require(ShipControllers:WaitForChild("VS02HelmClient")) },
	{ Name = "VS05ToolClient", Module = require(ShipControllers:WaitForChild("VS05ToolClient")) },
	{ Name = "VS05ToolActionClient", Module = require(ShipControllers:WaitForChild("VS05ToolActionClient")) },
	{ Name = "VS05MiniGameClient", Module = require(ShipControllers:WaitForChild("VS05MiniGameClient")) },

	-- 5. Controllers/Fishing
	{ Name = "V22FishingClient", Module = require(FishingControllers:WaitForChild("V22FishingClient")) },
	{ Name = "V24PortShopClient", Module = require(FishingControllers:WaitForChild("V24PortShopClient")) },

	-- 6. Controllers/Combat
	{ Name = "VS06DisasterClient", Module = require(CombatControllers:WaitForChild("VS06DisasterClient")) },
	{ Name = "VS06WeaponClient", Module = require(CombatControllers:WaitForChild("VS06WeaponClient")) },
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
	print(string.format("[ClientBootstrap] Loader status: %d/%d initialized, %d/%d started, %d failed", inited, total, started, total, failed))
end)
