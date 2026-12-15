--!strict
-- VS02RouteHUD (CR-05): Clean Floating-Icon Arcade HUD:
-- Top-Center slim glossy voyage bar + moving ship medallion,
-- Left-Center bare floating status medallions (Water, Salvage, conditional Fire/Leak/Power),
-- keeping Bottom-Left & Bottom-Right 100% clear.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconRegistry = require(Shared:WaitForChild("IconRegistry"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

IconRegistry.PreloadAll()

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS02_RouteHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui
UIManager.RegisterScreenGui(screenGui)

-- 1. Top-Center Floating Voyage Bar (HUD_VoyageCompass)
local compass = Instance.new("Frame")
compass.Name = "HUD_VoyageCompass"
compass.Size = UDim2.fromOffset(440, 74)
compass.AnchorPoint = Vector2.new(0.5, 0)
compass.Position = UDim2.new(0.5, 0, 0, 14)
compass.BackgroundTransparency = 1
compass.Parent = screenGui

local plaque = Instance.new("Frame")
plaque.Name = "ZonePlaque"
plaque.Size = UDim2.fromOffset(210, 30)
plaque.AnchorPoint = Vector2.new(0.5, 0)
plaque.Position = UDim2.new(0.5, 0, 0, 0)
plaque.BackgroundColor3 = UITheme.Colors.White
plaque.BorderSizePixel = 0
plaque.Parent = compass
Instance.new("UICorner", plaque).CornerRadius = UDim.new(0, 12)
UITheme.AddGradient(plaque, Color3.fromRGB(30, 87, 148), Color3.fromRGB(14, 45, 82), 90)
UITheme.AddStroke(plaque, UITheme.Colors.GoldTrim, 2.2)

local zoneLabel = UITheme.MakeOutlinedText(plaque, "BAY  •  0%", 13, UITheme.Colors.White)
zoneLabel.Name = "ZonePercentLabel"
zoneLabel.Size = UDim2.fromScale(1, 1)

local track = Instance.new("Frame")
track.Name = "ProgressBar"
track.Size = UDim2.fromOffset(392, 16)
track.AnchorPoint = Vector2.new(0.5, 0)
track.Position = UDim2.new(0.5, 0, 0, 38)
track.BackgroundColor3 = UITheme.Colors.TrackNavy
track.BorderSizePixel = 0
track.Parent = compass
Instance.new("UICorner", track).CornerRadius = UDim.new(0, 8)
UITheme.AddStroke(track, UITheme.Colors.White, 2.5)

local barFill = Instance.new("Frame")
barFill.Name = "Fill"
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = UITheme.Colors.White
barFill.BorderSizePixel = 0
barFill.Parent = track
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 8)
UITheme.AddGradient(barFill, Color3.fromRGB(91, 240, 255), UITheme.Colors.SkyFillBot, 90)

local shipMed = Instance.new("Frame")
shipMed.Name = "ShipMedallion"
shipMed.Size = UDim2.fromOffset(36, 36)
shipMed.AnchorPoint = Vector2.new(0.5, 0.5)
shipMed.Position = UDim2.new(0, 0, 0.5, 0)
shipMed.BackgroundColor3 = UITheme.Colors.White
shipMed.BorderSizePixel = 0
shipMed.ZIndex = 4
shipMed.Parent = track
Instance.new("UICorner", shipMed).CornerRadius = UDim.new(0, 18)
UITheme.AddGradient(shipMed, Color3.fromRGB(255, 230, 109), UITheme.Colors.GoldDark, 90)
UITheme.AddStroke(shipMed, UITheme.Colors.White, 2.2)

local shipIco = Instance.new("ImageLabel")
shipIco.Name = "ICON_SLOT_Ship"
shipIco.Size = UDim2.new(1, -6, 1, -6)
shipIco.Position = UDim2.fromOffset(3, 3)
shipIco.BackgroundTransparency = 1
shipIco.ScaleType = Enum.ScaleType.Fit
shipIco.Image = IconRegistry.ico_hud_ship
shipIco.ZIndex = 5
shipIco.Parent = shipMed

-- 2. Left-Center Bare Floating Status Medallions (HUD_LeftStatusIcons — Zero Box!)
local leftCol = Instance.new("Frame")
leftCol.Name = "HUD_LeftStatusIcons"
leftCol.Size = UDim2.fromOffset(180, 270)
leftCol.AnchorPoint = Vector2.new(0, 0.5)
leftCol.Position = UDim2.new(0, 22, 0.5, -24)
leftCol.BackgroundTransparency = 1
leftCol.Parent = screenGui

local listLayout = Instance.new("UIListLayout")
listLayout.FillDirection = Enum.FillDirection.Vertical
listLayout.Padding = UDim.new(0, 12)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = leftCol

local waterRow, waterVal = UITheme.MakeFloatingMedallion(
	"WaterBadge",
	IconRegistry.ico_hud_water,
	Color3.fromRGB(76, 235, 255),
	Color3.fromRGB(12, 140, 224),
	UITheme.Colors.White,
	50
)
waterRow.LayoutOrder = 1
waterRow.Parent = leftCol
waterVal.Text = "0%"

local salvRow, salvVal = UITheme.MakeFloatingMedallion(
	"SalvageBadge",
	IconRegistry.ico_hud_salvage,
	Color3.fromRGB(255, 230, 109),
	Color3.fromRGB(245, 158, 11),
	Color3.fromRGB(255, 230, 109),
	50
)
salvRow.LayoutOrder = 2
salvRow.Parent = leftCol
salvVal.Text = "0"

local fireRow, fireVal = UITheme.MakeFloatingMedallion(
	"FireAlertBadge",
	IconRegistry.ico_hud_fire,
	Color3.fromRGB(255, 112, 82),
	Color3.fromRGB(220, 38, 38),
	Color3.fromRGB(255, 133, 133),
	50
)
fireRow.LayoutOrder = 3
fireRow.Visible = false
fireRow.Parent = leftCol

local leakRow, leakVal = UITheme.MakeFloatingMedallion(
	"LeakAlertBadge",
	IconRegistry.ico_hud_leak,
	Color3.fromRGB(255, 186, 66),
	Color3.fromRGB(234, 88, 12),
	Color3.fromRGB(255, 192, 105),
	50
)
leakRow.LayoutOrder = 4
leakRow.Visible = false
leakRow.Parent = leftCol

local powerRow, powerVal = UITheme.MakeFloatingMedallion(
	"PowerAlertBadge",
	IconRegistry.ico_hud_power,
	Color3.fromRGB(168, 85, 247),
	Color3.fromRGB(109, 40, 217),
	Color3.fromRGB(233, 213, 255),
	50
)
powerRow.LayoutOrder = 5
powerRow.Visible = false
powerRow.Parent = leftCol
powerVal.Text = "PWR OFF"

-- 3. Autopilot & Harbor Arrival Banners
local autoBadge = UITheme.MakeOutlinedText(screenGui, "AUTO TRIM 13s", 14, Color3.fromRGB(110, 255, 196))
autoBadge.Name = "AutopilotBadge"
autoBadge.Size = UDim2.fromOffset(180, 26)
autoBadge.AnchorPoint = Vector2.new(0.5, 0)
autoBadge.Position = UDim2.new(0.5, 0, 0, 92)
autoBadge.Visible = false

local arrivalBanner = Instance.new("Frame")
arrivalBanner.Name = "ArrivalBanner"
arrivalBanner.Size = UDim2.fromOffset(420, 54)
arrivalBanner.AnchorPoint = Vector2.new(0.5, 0)
arrivalBanner.Position = UDim2.new(0.5, 0, 0, 96)
arrivalBanner.BackgroundColor3 = UITheme.Colors.White
arrivalBanner.Visible = false
arrivalBanner.Parent = screenGui
Instance.new("UICorner", arrivalBanner).CornerRadius = UDim.new(0, 16)
UITheme.AddGradient(arrivalBanner, UITheme.Colors.GlossGreen, UITheme.Colors.GlossGreenBot, 90)
UITheme.AddStroke(arrivalBanner, UITheme.Colors.White, 2.5)
local arrivalLbl = UITheme.MakeOutlinedText(arrivalBanner, "HARBOR REACHED!", 17, UITheme.Colors.White)
arrivalLbl.Size = UDim2.fromScale(1, 1)

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	local pct = math.clamp(snap.ProgressPct or 0, 0, 100)
	local lane = tostring(snap.LaneName or "BAY")
	local salvageCount = snap.SalvageCount or 0
	local salvageScore = snap.SalvageScore or 0
	local autoLeft = snap.AutopilotLeft or 0

	zoneLabel.Text = string.format("%s  •  %d%%", lane, pct)
	barFill.Size = UDim2.fromScale(pct / 100, 1)
	shipMed.Position = UDim2.new(pct / 100, 0, 0.5, 0)

	if autoLeft > 0.1 then
		autoBadge.Visible = true
		autoBadge.Text = string.format("AUTO TRIM %.0fs", math.ceil(autoLeft))
	else
		autoBadge.Visible = false
	end

	if snap.Phase == "ARRIVED" or snap.Arrived == true then
		arrivalBanner.Visible = true
		arrivalLbl.Text = string.format("HARBOR REACHED!  •  Salvage: %d (%d)", salvageCount, salvageScore)
	else
		arrivalBanner.Visible = false
	end

	local water = math.clamp(snap.WaterLevel or 0, 0, 100)
	local leaks = snap.ActiveBreaches or 0
	local critical = snap.FloodCritical == true
	waterVal.Text = string.format("%d%%%s", water, if critical then " !" else "")
	waterVal.TextColor3 = if critical then Color3.fromRGB(255, 133, 133) else UITheme.Colors.White

	salvVal.Text = tostring(salvageCount)

	local fires = snap.ActiveFires or 0
	fireRow.Visible = fires > 0
	fireVal.Text = string.format("%d FIRE!", fires)

	leakRow.Visible = leaks > 0
	leakVal.Text = string.format("%d LEAK", leaks)

	local elecBad = snap.ElectricalFailed == true
	local engBad = snap.EngineFailed == true
	powerRow.Visible = elecBad or engBad
	if elecBad and engBad then
		powerVal.Text = "ENG+PWR!"
	elseif elecBad then
		powerVal.Text = "PWR OFF"
	elseif engBad then
		powerVal.Text = "ENG FAIL"
	end
end)
