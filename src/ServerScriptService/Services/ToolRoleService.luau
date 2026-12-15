--!strict
-- ToolRoleService (VS-05): Soft-specialization tool racks with single active tool per player
-- and infinite auto-respawn anti-grief (GDI-L1-Q10, L3-Q07).

local Players = game:GetService("Players")

local ToolRoleService = {}

local _tools: { [Player]: string } = {}

local function setPlayerTool(player: Player, toolName: string)
	_tools[player] = toolName
	player:SetAttribute("VS05_ActiveTool", toolName)
end

local function isPlayerAble(player: Player): boolean
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	return hum ~= nil and hum.Health > 0 and (char :: Model):GetAttribute("VS01_Ragdolled") ~= true
end

function ToolRoleService.Init()
	Players.PlayerRemoving:Connect(function(player: Player)
		_tools[player] = nil
	end)
end

function ToolRoleService.GetPlayerTool(player: Player): string
	return _tools[player] or ""
end

function ToolRoleService.Reset()
	table.clear(_tools)
	for _, player in ipairs(Players:GetPlayers()) do
		player:SetAttribute("VS05_ActiveTool", "")
	end
end

function ToolRoleService.AttachVessel(vessel: Model)
	local hullRoot = vessel.PrimaryPart
	local colliders = vessel:FindFirstChild("Colliders")
	if not (hullRoot and colliders) then
		return
	end

	for _, child in ipairs(colliders:GetChildren()) do
		if child.Name == "Col_ToolRack" and child:IsA("BasePart") then
			for _, old in ipairs(child:GetChildren()) do
				if old:IsA("ProximityPrompt") then
					old:Destroy()
				end
			end

			local localX = hullRoot.CFrame:PointToObjectSpace(child.Position).X
			local specs: { { Name: string, Text: string, Key: Enum.KeyCode, Offset: Vector3 } }
			if localX < 0 then
				specs = {
					{ Name = "Hammer", Text = "Grab Hammer (Patch Leaks)", Key = Enum.KeyCode.E, Offset = Vector3.new(0, 0, -1.5) },
					{ Name = "Wrench", Text = "Grab Wrench (Engine & Power)", Key = Enum.KeyCode.R, Offset = Vector3.new(0, 0, 1.5) },
				}
			else
				specs = {
					{ Name = "Extinguisher", Text = "Grab Extinguisher (Put Out Fire)", Key = Enum.KeyCode.E, Offset = Vector3.new(0, 0, -1.5) },
					{ Name = "Bucket", Text = "Grab Bucket (Bail Water)", Key = Enum.KeyCode.R, Offset = Vector3.new(0, 0, 1.5) },
				}
			end

			for _, spec in ipairs(specs) do
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "ToolPrompt_" .. spec.Name
				prompt.KeyboardKeyCode = spec.Key
				prompt.ActionText = spec.Text
				prompt.ObjectText = "Tool Rack"
				prompt.HoldDuration = 0.2
				prompt.MaxActivationDistance = 12
				prompt.RequiresLineOfSight = false
				prompt.UIOffset = Vector2.new(0, if spec.Key == Enum.KeyCode.E then -18 else 18)
				prompt.Parent = child
				prompt.Triggered:Connect(function(player: Player)
					if isPlayerAble(player) then
						setPlayerTool(player, spec.Name)
					end
				end)
			end
		end
	end
end

return ToolRoleService
