--!strict
-- VS01ClientController: Minimal mobile-friendly VS-01 debug HUD (Ship state, Test Ragdoll, Reset Round).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
local ragdollRemote = remotes:WaitForChild("VS01_RequestTestRagdoll") :: RemoteEvent
local resetRemote = remotes:WaitForChild("VS01_RequestResetRound") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS01_DebugHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(230, 148)
panel.Position = UDim2.new(1, -16, 0, 16)
panel.AnchorPoint = Vector2.new(1, 0)
panel.BackgroundColor3 = Color3.fromRGB(20, 28, 44)
panel.BackgroundTransparency = 0.15
panel.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(82, 160, 235)
stroke.Thickness = 1.5
stroke.Parent = panel

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(1, -16, 0, 82)
statusLabel.Position = UDim2.fromOffset(8, 8)
statusLabel.BackgroundTransparency = 1
statusLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.TextSize = 13
statusLabel.Text = "VS-01 Ship Foundation\nConnecting..."
statusLabel.Parent = panel

local function makeButton(name: string, text: string, posX: number, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(102, 40)
	btn.Position = UDim2.fromOffset(posX, 98)
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = text
	btn.Parent = panel

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = btn
	return btn
end

local ragdollBtn = makeButton("RagdollBtn", "Test Ragdoll", 8, Color3.fromRGB(224, 112, 48))
local resetBtn = makeButton("ResetBtn", "Reset Round", 120, Color3.fromRGB(52, 128, 208))

ragdollBtn.Activated:Connect(function()
	ragdollRemote:FireServer()
end)

resetBtn.Activated:Connect(function()
	resetRemote:FireServer()
end)

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	statusLabel.Text = string.format(
		"VS-01 | Round #%d (%s)\nDist: %.1f st | Spd: %.0f\nRoll: %.1f° | Pitch: %.1f°\nOOB Recoveries: %d",
		snap.RoundId or 0,
		tostring(snap.Phase or "?"),
		snap.DistanceZ or 0,
		snap.Speed or 0,
		snap.RollDeg or 0,
		snap.PitchDeg or 0,
		snap.OOBRecoveries or 0
	)
end)
