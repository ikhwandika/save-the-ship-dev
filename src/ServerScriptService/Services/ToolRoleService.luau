--!strict
-- ToolRoleService (VS-05): Soft-specialization tool racks with single active tool per player
-- and infinite auto-respawn anti-grief (GDI-L1-Q10, L3-Q07).

local Players = game:GetService("Players")

local ToolRoleService = {}

local _tools: { [Player]: string } = {}
local _lastSelect: { [Player]: number } = {}
local _rackStateRemote: RemoteEvent? = nil
local _vessel: Model? = nil

local VALID_TOOLS: { [string]: boolean } = {
	Hammer = true,
	Wrench = true,
	Extinguisher = true,
	Bucket = true,
}

local function setPlayerTool(player: Player, toolName: string)
	_tools[player] = toolName
	player:SetAttribute("VS05_ActiveTool", toolName)
end

local function isPlayerAble(player: Player): boolean
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	return hum ~= nil and hum.Health > 0 and (char :: Model):GetAttribute("VS01_Ragdolled") ~= true
end

local function isNearAnyToolRack(player: Player): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local vessel = _vessel or workspace:FindFirstChild("SaveTheShip_Vessel")
	local colliders = if vessel then vessel:FindFirstChild("Colliders") else nil
	if not (hrp and colliders) then
		return false
	end
	local maxDist = if player:GetAttribute("GP_MasterToolbelt") == true then 35 else 20
	for _, child in ipairs(colliders:GetChildren()) do
		if child.Name == "Col_ToolRack" and child:IsA("BasePart") then
			if (hrp.Position - child.Position).Magnitude <= maxDist then
				return true
			end
		end
	end
	return false
end

function ToolRoleService.Init(remotesFolder: Folder)
	local rackState = remotesFolder:FindFirstChild("VS05_ToolRackState")
	if not rackState then
		local r = Instance.new("RemoteEvent")
		r.Name = "VS05_ToolRackState"
		r.Parent = remotesFolder
		rackState = r
	end
	_rackStateRemote = rackState :: RemoteEvent

	local selectTool = remotesFolder:FindFirstChild("VS05_SelectTool")
	if not selectTool then
		local r = Instance.new("RemoteEvent")
		r.Name = "VS05_SelectTool"
		r.Parent = remotesFolder
		selectTool = r
	end

	(selectTool :: RemoteEvent).OnServerEvent:Connect(function(player: Player, toolName: unknown)
		if typeof(toolName) ~= "string" then
			return
		end
		local now = os.clock()
		if _lastSelect[player] and (now - _lastSelect[player]) < 0.25 then
			return
		end
		_lastSelect[player] = now
		if toolName == "" or toolName == "None" then
			ToolRoleService.ClearPlayerTool(player)
			player:SetAttribute("VS06_ActiveSlot", "Tool")
			if _rackStateRemote then
				_rackStateRemote:FireClient(player, false)
			end
			return
		end
		if not VALID_TOOLS[toolName] then
			return
		end
		if not isPlayerAble(player) or not isNearAnyToolRack(player) then
			return
		end
		setPlayerTool(player, toolName)
		player:SetAttribute("VS06_ActiveSlot", "Tool")
		if _rackStateRemote then
			_rackStateRemote:FireClient(player, false)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_tools[player] = nil
		_lastSelect[player] = nil
	end)
end

function ToolRoleService.GetPlayerTool(player: Player): string
	return _tools[player] or ""
end

function ToolRoleService.ClearPlayerTool(player: Player): boolean
	local prev = _tools[player] or ""
	_tools[player] = nil
	player:SetAttribute("VS05_ActiveTool", "")
	return prev ~= ""
end

function ToolRoleService.Reset()
	table.clear(_tools)
	for _, player in ipairs(Players:GetPlayers()) do
		player:SetAttribute("VS05_ActiveTool", "")
	end
end

function ToolRoleService.AttachVessel(vessel: Model)
	_vessel = vessel
	local colliders = vessel:FindFirstChild("Colliders")
	if not colliders then
		return
	end

	for _, child in ipairs(colliders:GetChildren()) do
		if child.Name == "Col_ToolRack" and child:IsA("BasePart") then
			for _, old in ipairs(child:GetChildren()) do
				if old:IsA("ProximityPrompt") then
					old:Destroy()
				end
			end

			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "OpenToolRackPrompt"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.ActionText = "Open Tool Rack"
			prompt.ObjectText = "Tool Rack"
			prompt.HoldDuration = 0.15
			prompt.MaxActivationDistance = 15
			prompt.RequiresLineOfSight = false
			prompt.Parent = child
			prompt.Triggered:Connect(function(player: Player)
				if isPlayerAble(player) and _rackStateRemote then
					_rackStateRemote:FireClient(player, true)
				end
			end)
		end
	end
end

return ToolRoleService
