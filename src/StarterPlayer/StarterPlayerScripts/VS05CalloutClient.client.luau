--!strict
-- VS05CalloutClient: 1-Tap Quick-Callout Bar (hotkeys 1-4), Active Tool badge,
-- and brief callout toast banner (mobile-safe).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local reqRemote = remotes:WaitForChild("VS05_RequestCallout") :: RemoteEvent
local broadcastRemote = remotes:WaitForChild("VS05_CalloutBroadcast") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS05_CalloutHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local container = Instance.new("Frame")
container.Name = "CalloutPanel"
container.Size = UDim2.fromOffset(180, 126)
container.AnchorPoint = Vector2.new(0, 1)
container.Position = UDim2.new(0, 16, 1, -18)
container.BackgroundColor3 = Color3.fromRGB(18, 26, 40)
container.BackgroundTransparency = 0.18
container.Parent = screenGui
Instance.new("UICorner", container).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", container)
stroke.Color = Color3.fromRGB(70, 140, 210)
stroke.Thickness = 1.2

local toolLabel = Instance.new("TextLabel")
toolLabel.Name = "ToolLabel"
toolLabel.Size = UDim2.new(1, -12, 0, 22)
toolLabel.Position = UDim2.fromOffset(6, 4)
toolLabel.BackgroundTransparency = 1
toolLabel.TextColor3 = Color3.fromRGB(255, 224, 118)
toolLabel.Font = Enum.Font.GothamBold
toolLabel.TextSize = 12
toolLabel.TextXAlignment = Enum.TextXAlignment.Left
toolLabel.Text = "Tool: None"
toolLabel.Parent = container

local defs = {
	{ Code = "LEAK", Text = "BOCOR!", Color = Color3.fromRGB(52, 152, 224), X = 6, Y = 30 },
	{ Code = "FIRE", Text = "API!", Color = Color3.fromRGB(224, 82, 52), X = 93, Y = 30 },
	{ Code = "HELP", Text = "BANTU!", Color = Color3.fromRGB(218, 168, 42), X = 6, Y = 76 },
	{ Code = "BRACE", Text = "BRACE!", Color = Color3.fromRGB(56, 174, 108), X = 93, Y = 76 },
}

for idx, d in ipairs(defs) do
	local btn = Instance.new("TextButton")
	btn.Name = "Call_" .. d.Code
	btn.Size = UDim2.fromOffset(81, 40)
	btn.Position = UDim2.fromOffset(d.X, d.Y)
	btn.BackgroundColor3 = d.Color
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = string.format("%s [%d]", d.Text, idx)
	btn.Parent = container
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	btn.Activated:Connect(function()
		reqRemote:FireServer(d.Code)
	end)
end

local toast = Instance.new("TextLabel")
toast.Name = "CalloutToast"
toast.Size = UDim2.fromOffset(280, 28)
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 148)
toast.BackgroundColor3 = Color3.fromRGB(24, 34, 52)
toast.BackgroundTransparency = 0.12
toast.TextColor3 = Color3.fromRGB(255, 228, 128)
toast.Font = Enum.Font.GothamBold
toast.TextSize = 13
toast.Visible = false
toast.Parent = screenGui
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)

local toastToken = 0
broadcastRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	toastToken += 1
	local myToken = toastToken
	toast.Text = string.format("%s: %s", tostring(payload.Sender or "Crew"), tostring(payload.Text or "!"))
	toast.Visible = true
	task.delay(3.0, function()
		if toastToken == myToken then
			toast.Visible = false
		end
	end)
end)

local function updateToolBadge()
	local tool = localPlayer:GetAttribute("VS05_ActiveTool")
	local name = if type(tool) == "string" and tool ~= "" then tool else "None"
	toolLabel.Text = "Tool: " .. name
end
localPlayer:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(updateToolBadge)
updateToolBadge()

local KEY_MAP = {
	[Enum.KeyCode.One] = "LEAK",
	[Enum.KeyCode.Two] = "FIRE",
	[Enum.KeyCode.Three] = "HELP",
	[Enum.KeyCode.Four] = "BRACE",
}
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	local code = KEY_MAP[input.KeyCode]
	if code then
		reqRemote:FireServer(code)
	end
end)
