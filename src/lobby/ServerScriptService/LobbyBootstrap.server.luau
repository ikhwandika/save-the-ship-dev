--!strict
-- LobbyBootstrap (VS-09): Entry point for Start Place "Selamatkan Kapal" (Social Dock Lobby).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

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

DockMatchmakingService.Init(remotes :: Folder, nil)
GroupAndCodeService.Init(remotes :: Folder)
