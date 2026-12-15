--!strict
-- VS02RouteHUD: Compact top-center route progress bar, lane badge, Autopilot Trim timer,
-- Floating Salvage counter, Reef hits, and Harbor Arrival banner (mobile-safe).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local stateRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS02_RouteHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.fromOffset(360, 56)
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 12)
topBar.BackgroundColor3 = Color3.fromRGB(16, 24, 38)
topBar.BackgroundTransparency = 0.18
topBar.Parent = screenGui
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", topBar)
stroke.Color = Color3.fromRGB(70, 140, 210)
stroke.Thickness = 1.2

local infoLabel = Instance.new("TextLabel")
infoLabel.Size = UDim2.new(1, -16, 0, 24)
infoLabel.Position = UDim2.fromOffset(8, 4)
infoLabel.BackgroundTransparency = 1
infoLabel.TextColor3 = Color3.fromRGB(238, 246, 255)
infoLabel.Font = Enum.Font.GothamBold
infoLabel.TextSize = 13
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.Text = "BAY  |  0%  |  Salvage: 0  |  Reefs: 0"
infoLabel.Parent = topBar

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -16, 0, 14)
barBg.Position = UDim2.fromOffset(8, 33)
barBg.BackgroundColor3 = Color3.fromRGB(36, 48, 70)
barBg.BorderSizePixel = 0
barBg.Parent = topBar
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 7)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(64, 196, 142)
barFill.BorderSizePixel = 0
barFill.Parent = barBg
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 7)

local autoBadge = Instance.new("TextLabel")
autoBadge.Name = "AutopilotBadge"
autoBadge.Size = UDim2.fromOffset(140, 24)
autoBadge.AnchorPoint = Vector2.new(0.5, 0)
autoBadge.Position = UDim2.new(0.5, 0, 0, 74)
autoBadge.BackgroundColor3 = Color3.fromRGB(36, 152, 118)
autoBadge.TextColor3 = Color3.new(1, 1, 1)
autoBadge.Font = Enum.Font.GothamBold
autoBadge.TextSize = 12
autoBadge.Text = "AUTO TRIM 13s"
autoBadge.Visible = false
autoBadge.Parent = screenGui
Instance.new("UICorner", autoBadge).CornerRadius = UDim.new(0, 8)

local arrivalBanner = Instance.new("TextLabel")
arrivalBanner.Name = "ArrivalBanner"
arrivalBanner.Size = UDim2.fromOffset(420, 58)
arrivalBanner.AnchorPoint = Vector2.new(0.5, 0)
arrivalBanner.Position = UDim2.new(0.5, 0, 0, 108)
arrivalBanner.BackgroundColor3 = Color3.fromRGB(28, 138, 86)
arrivalBanner.BackgroundTransparency = 0.08
arrivalBanner.TextColor3 = Color3.new(1, 1, 1)
arrivalBanner.Font = Enum.Font.GothamBold
arrivalBanner.TextSize = 18
arrivalBanner.Text = "HARBOR REACHED!"
arrivalBanner.Visible = false
arrivalBanner.Parent = screenGui
Instance.new("UICorner", arrivalBanner).CornerRadius = UDim.new(0, 12)

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	local pct = math.clamp(snap.ProgressPct or 0, 0, 100)
	local lane = tostring(snap.LaneName or "BAY")
	local salvageCount = snap.SalvageCount or 0
	local salvageScore = snap.SalvageScore or 0
	local reefHits = snap.ReefHits or 0
	local autoLeft = snap.AutopilotLeft or 0

	infoLabel.Text = string.format(
		"%s  |  %d%%  |  Salvage: %d (%d)  |  Reefs: %d",
		lane, pct, salvageCount, salvageScore, reefHits
	)
	barFill.Size = UDim2.fromScale(pct / 100, 1)

	if autoLeft > 0.1 then
		autoBadge.Visible = true
		autoBadge.Text = string.format("AUTO TRIM %.0fs", math.ceil(autoLeft))
	else
		autoBadge.Visible = false
	end

	if snap.Phase == "ARRIVED" or snap.Arrived == true then
		arrivalBanner.Visible = true
		arrivalBanner.Text = string.format("HARBOR REACHED!  |  Salvage: %d (%d pts)", salvageCount, salvageScore)
	else
		arrivalBanner.Visible = false
	end
end)
