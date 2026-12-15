--!strict
-- VS02RouteHUD: Compact top-center route progress bar, lane badge, Autopilot Trim timer,
-- Floating Salvage counter, Reef hits, and Harbor Arrival banner (mobile-safe).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
local bailRemote = remotes:WaitForChild("VS03_RequestBucketBail") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS02_RouteHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.fromOffset(380, 102)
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

local floodLabel = Instance.new("TextLabel")
floodLabel.Name = "FloodLabel"
floodLabel.Size = UDim2.new(1, -16, 0, 18)
floodLabel.Position = UDim2.fromOffset(8, 50)
floodLabel.BackgroundTransparency = 1
floodLabel.TextColor3 = Color3.fromRGB(168, 224, 255)
floodLabel.Font = Enum.Font.GothamMedium
floodLabel.TextSize = 12
floodLabel.TextXAlignment = Enum.TextXAlignment.Left
floodLabel.Text = "Water: 0%  |  Leaks: 0  |  Pump: OFF"
floodLabel.Parent = topBar

local floodBg = Instance.new("Frame")
floodBg.Size = UDim2.new(1, -16, 0, 7)
floodBg.Position = UDim2.fromOffset(8, 69)
floodBg.BackgroundColor3 = Color3.fromRGB(36, 48, 70)
floodBg.BorderSizePixel = 0
floodBg.Parent = topBar
Instance.new("UICorner", floodBg).CornerRadius = UDim.new(0, 4)

local floodFill = Instance.new("Frame")
floodFill.Size = UDim2.fromScale(0, 1)
floodFill.BackgroundColor3 = Color3.fromRGB(56, 168, 238)
floodFill.BorderSizePixel = 0
floodFill.Parent = floodBg
Instance.new("UICorner", floodFill).CornerRadius = UDim.new(0, 4)

local crisisLabel = Instance.new("TextLabel")
crisisLabel.Name = "CrisisLabel"
crisisLabel.Size = UDim2.new(1, -16, 0, 18)
crisisLabel.Position = UDim2.fromOffset(8, 80)
crisisLabel.BackgroundTransparency = 1
crisisLabel.TextColor3 = Color3.fromRGB(168, 232, 186)
crisisLabel.Font = Enum.Font.GothamMedium
crisisLabel.TextSize = 12
crisisLabel.TextXAlignment = Enum.TextXAlignment.Left
crisisLabel.Text = "Engine: OK  |  Power: ON  |  Fires: 0"
crisisLabel.Parent = topBar

local bailBtn = Instance.new("TextButton")
bailBtn.Name = "BailButton"
bailBtn.Size = UDim2.fromOffset(156, 46)
bailBtn.AnchorPoint = Vector2.new(1, 1)
bailBtn.Position = UDim2.new(1, -16, 1, -18)
bailBtn.BackgroundColor3 = Color3.fromRGB(36, 148, 214)
bailBtn.TextColor3 = Color3.new(1, 1, 1)
bailBtn.Font = Enum.Font.GothamBold
bailBtn.TextSize = 14
bailBtn.Text = "BAIL WATER [F]"
bailBtn.Visible = false
bailBtn.Parent = screenGui
Instance.new("UICorner", bailBtn).CornerRadius = UDim.new(0, 10)

local canBail = false
local function hasBucket(): boolean
	return localPlayer:GetAttribute("VS05_ActiveTool") == "Bucket"
end
local function refreshBailButton(water: number)
	if water < 10 then
		canBail = false
		bailBtn.Visible = false
		return
	end
	bailBtn.Visible = true
	if hasBucket() then
		canBail = true
		bailBtn.BackgroundColor3 = Color3.fromRGB(36, 148, 214)
		bailBtn.Text = "BAIL WATER [F]"
	else
		canBail = false
		bailBtn.BackgroundColor3 = Color3.fromRGB(72, 82, 98)
		bailBtn.Text = "NEED BUCKET (Rack)"
	end
end
bailBtn.Activated:Connect(function()
	if canBail then
		bailRemote:FireServer()
	end
end)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and canBail and input.KeyCode == Enum.KeyCode.F then
		bailRemote:FireServer()
	end
end)

local autoBadge = Instance.new("TextLabel")
autoBadge.Name = "AutopilotBadge"
autoBadge.Size = UDim2.fromOffset(140, 24)
autoBadge.AnchorPoint = Vector2.new(0.5, 0)
autoBadge.Position = UDim2.new(0.5, 0, 0, 120)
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

	local water = math.clamp(snap.WaterLevel or 0, 0, 100)
	local leaks = snap.ActiveBreaches or 0
	local pumpActive = snap.PumpActive == true
	local pumpLeft = snap.PumpTimeLeft or 0
	local pumpText = if pumpActive then string.format("ON (%.0fs)", math.ceil(pumpLeft)) else "OFF"
	local critical = snap.FloodCritical == true
	floodLabel.TextColor3 = if critical then Color3.fromRGB(255, 118, 96) else Color3.fromRGB(168, 224, 255)
	floodLabel.Text = string.format("Water: %d%%  |  Leaks: %d  |  Pump: %s%s", water, leaks, pumpText, if critical then "  !" else "")
	floodFill.Size = UDim2.fromScale(water / 100, 1)
	floodFill.BackgroundColor3 = if critical then Color3.fromRGB(238, 86, 72) else Color3.fromRGB(56, 168, 238)
	refreshBailButton(water)

	local engBad = snap.EngineFailed == true
	local elecBad = snap.ElectricalFailed == true
	local fires = snap.ActiveFires or 0
	local anyCrisis = engBad or elecBad or fires > 0
	crisisLabel.TextColor3 = if anyCrisis then Color3.fromRGB(255, 168, 92) else Color3.fromRGB(168, 232, 186)
	crisisLabel.Text = string.format(
		"Engine: %s  |  Power: %s  |  Fires: %d",
		if engBad then "FAIL" else "OK",
		if elecBad then "OFF" else "ON",
		fires
	)
end)
