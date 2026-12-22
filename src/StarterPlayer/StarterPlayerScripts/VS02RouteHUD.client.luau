--!strict
-- VS02RouteHUD (CR-07): Thin controller binding directly to physical StarterGui.VS02_RouteHUD
-- (Chunky Stud Style — zero Instance.new("ScreenGui") in script).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconRegistry = require(Shared:WaitForChild("IconRegistry"))
local Localization = require(Shared:WaitForChild("Localization"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

IconRegistry.PreloadAll()

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

local screenGuiInst = playerGui:WaitForChild("VS02_RouteHUD", 15)
if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
	warn("[VS02RouteHUD] Missing VS02_RouteHUD; aborting UI bind.")
	return
end
local screenGui = screenGuiInst
UIManager.RegisterScreenGui(screenGui)

local compass = screenGui:WaitForChild("HUD_VoyageCompass") :: Frame
local zoneLabel = compass:FindFirstChild("ZonePercentLabel", true) :: TextLabel
local track = compass:WaitForChild("ProgressBar") :: Frame
local barFill = track:WaitForChild("Fill") :: Frame
local shipMed = track:WaitForChild("ShipMedallion") :: Frame

local leftCol = screenGui:WaitForChild("HUD_LeftStatusIcons") :: Frame
local waterRow = leftCol:WaitForChild("WaterBadge") :: Frame
local waterVal = waterRow:WaitForChild("ValueLabel") :: TextLabel
local salvRow = leftCol:WaitForChild("SalvageBadge") :: Frame
local salvVal = salvRow:WaitForChild("ValueLabel") :: TextLabel
local fireRow = leftCol:WaitForChild("FireAlertBadge") :: Frame
local fireVal = fireRow:WaitForChild("ValueLabel") :: TextLabel
local leakRow = leftCol:WaitForChild("LeakAlertBadge") :: Frame
local leakVal = leakRow:WaitForChild("ValueLabel") :: TextLabel
local powerRow = leftCol:WaitForChild("PowerAlertBadge") :: Frame
local powerVal = powerRow:WaitForChild("ValueLabel") :: TextLabel

local objPill = screenGui:FindFirstChild("ObjectivePill") :: Frame?
local autoBadge = screenGui:WaitForChild("AutopilotBadge") :: TextLabel
local arrivalBanner = screenGui:WaitForChild("ArrivalBanner") :: Frame
local arrivalLbl = arrivalBanner:FindFirstChild("ArrivalLabel", true) :: TextLabel

local stormPill = screenGui:FindFirstChild("StormTimerPill") :: Frame?
local stormLabel = if stormPill then stormPill:FindFirstChild("TimerLabel") :: TextLabel? else nil
local forecastLabel = if stormPill then stormPill:FindFirstChild("ForecastLabel") :: TextLabel? else nil

-- Apply centralized Chunky Stud layout & responsive size constraints (zero hardcoded HUD offsets!)
local topBannerCfg = UITheme.Layout.TopBanner
local topRightCfg = UITheme.Layout.TopRight
if objPill then
	UITheme.ApplyLayout(objPill, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = topBannerCfg.ObjectivePos,
		Size = UDim2.new(topBannerCfg.WidthScale, 0, 0, topBannerCfg.ObjectiveHeight),
	})
	UITheme.EnsureSizeConstraint(objPill, topBannerCfg.MinWidthPx, topBannerCfg.MaxWidthPx, topBannerCfg.ObjectiveHeight, topBannerCfg.ObjectiveHeight)
	UITheme.ApplyStudSurface(objPill, "Pill")
end
UITheme.ApplyLayout(autoBadge, {
	AnchorPoint = Vector2.new(1, 0),
	Position = topBannerCfg.AnchorBadgePos,
})
UITheme.ApplyStudSurface(autoBadge, "Pill", UITheme.Colors.AlertWarn)
UITheme.ApplyLayout(arrivalBanner, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = topBannerCfg.ArrivalPos,
	Size = UDim2.new(topBannerCfg.WidthScale, 0, 0, 48),
})
UITheme.EnsureSizeConstraint(arrivalBanner, topBannerCfg.MinWidthPx, topBannerCfg.MaxWidthPx)
UITheme.ApplyStudSurface(arrivalBanner, "DarkCard", UITheme.Colors.GlossGold)

if stormPill then
	UITheme.ApplyLayout(stormPill, {
		AnchorPoint = Vector2.new(1, 0),
		Position = topRightCfg.StormPillPos,
		Size = topRightCfg.StormPillSize,
	})
	UITheme.ApplyStudSurface(stormPill, "Pill")
	if stormLabel then stormLabel.TextSize = topRightCfg.StormTextSize end
	if forecastLabel then forecastLabel.TextSize = topRightCfg.ForecastTextSize end
end

if leftCol:GetAttribute("CustomLayout") ~= true then
	leftCol.Size = UDim2.fromOffset(UITheme.Layout.LeftStatus.WidthPx, leftCol.Size.Y.Offset)
end

local function refreshStormTimer()
	if not (stormPill and stormLabel) then
		return
	end
	local secLeft = math.max(0, math.floor((tonumber(workspace:GetAttribute("VS08_StormTimeLeft")) or 600) + 0.5))
	local mins = math.floor(secLeft / 60)
	local secs = secLeft % 60
	stormLabel.Text = Localization.T("STORM_TIMER", mins, secs)
	if secLeft <= 60 then
		stormLabel.TextColor3 = UITheme.Colors.AlertDanger
	elseif secLeft <= 180 then
		stormLabel.TextColor3 = UITheme.Colors.AlertWarn
	else
		stormLabel.TextColor3 = UITheme.Colors.White
	end
	if forecastLabel then
		local fc = tostring(workspace:GetAttribute("VS08_VoyageForecast") or "VOYAGE")
		forecastLabel.Text = Localization.T(fc)
	end
end

workspace:GetAttributeChangedSignal("VS08_StormTimeLeft"):Connect(refreshStormTimer)
workspace:GetAttributeChangedSignal("VS08_VoyageForecast"):Connect(refreshStormTimer)
refreshStormTimer()

local latestSnap: { [string]: any }? = nil

local function renderShipStatus()
	local snap = latestSnap
	if not snap then return end
	local pct = math.clamp(snap.ProgressPct or 0, 0, 100)
	local lane = Localization.TranslateText(tostring(snap.LaneName or "BAY"))
	local salvageCount = snap.SalvageCount or 0
	local salvageScore = snap.SalvageScore or 0

	if snap.Phase == "DOCKED" then
		zoneLabel.Text = Localization.T("DOCKED_READY")
	else
		zoneLabel.Text = string.format("%s  •  %d%%", lane, pct)
	end
	barFill.Size = UDim2.fromScale(1, pct / 100)
	shipMed.Position = UDim2.new(0.5, 0, 1 - (pct / 100), 0)

	local anchorDown = workspace:GetAttribute("VS08_AnchorDropped") == true
	if anchorDown then
		autoBadge.Visible = true
		autoBadge.Text = Localization.T("ANCHOR_DROPPED")
	else
		autoBadge.Visible = false
	end

	if snap.Phase == "ARRIVED" or snap.Arrived == true then
		arrivalBanner.Visible = true
		if objPill then objPill.Visible = false end
		local dockGrade = tostring(workspace:GetAttribute("VS08_DockingGrade") or "")
		local gradeTag = if dockGrade == "SMOOTH"
			then Localization.T("SMOOTH_BERTH")
			elseif dockGrade == "CRASH" then Localization.T("CRASH_DOCKED")
			else Localization.T("HARBOR_REACHED")
		arrivalLbl.Text = Localization.T("SALVAGE_SUMMARY", gradeTag, salvageCount, salvageScore)
	else
		arrivalBanner.Visible = false
	end

	-- Fixed attribute name: VS05_ActiveTool (was typo VS05_EquippedTool!) + clear localized labels
	local myTool = tostring(localPlayer:GetAttribute("VS05_ActiveTool") or "")
	local pumpOn = snap.PumpActive == true
	local water = math.clamp(snap.WaterLevel or 0, 0, 100)
	local leaks = snap.ActiveBreaches or 0
	local critical = snap.FloodCritical == true
	if critical then
		waterVal.Text = Localization.T("WATER_CRIT", water)
	elseif water >= 20 and not pumpOn then
		waterVal.Text = Localization.T("WATER_PUMP", water)
	else
		waterVal.Text = Localization.T("WATER_OK", water)
	end
	waterVal.TextColor3 = if critical then UITheme.Colors.GlossRed else UITheme.Colors.White

	salvVal.Text = Localization.T("LOOT_COUNT", salvageCount)

	local fires = snap.ActiveFires or 0
	fireRow.Visible = fires > 0
	fireVal.Text = if myTool == "Extinguisher"
		then Localization.T("FIRE_HAVE", fires)
		else Localization.T("FIRE_GRAB", fires)

	leakRow.Visible = leaks > 0
	leakVal.Text = if myTool == "Hammer"
		then Localization.T("LEAK_HAVE", leaks)
		else Localization.T("LEAK_GRAB", leaks)

	local elecBad = snap.ElectricalFailed == true
	local engBad = snap.EngineFailed == true
	powerRow.Visible = elecBad or engBad
	if elecBad and engBad then
		powerVal.Text = if myTool == "Wrench" then Localization.T("ENG_PWR_HAVE") else Localization.T("ENG_PWR_GRAB")
	elseif elecBad then
		powerVal.Text = if myTool == "Wrench" then Localization.T("PWR_HAVE") else Localization.T("PWR_GRAB")
	elseif engBad then
		powerVal.Text = if myTool == "Wrench" then Localization.T("ENG_HAVE") else Localization.T("ENG_GRAB")
	end
end

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	latestSnap = snap
	renderShipStatus()
end)

localPlayer:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(renderShipStatus)
Localization.OnChanged(function()
	refreshStormTimer()
	renderShipStatus()
end)

-- Chunky Stud Nautical Heading Ribbon (responsive Scale + UISizeConstraint, zero phone overflow)
local pubgBar = screenGui:FindFirstChild("PubgCompassBar") :: Frame?
local pubgTape = if pubgBar then pubgBar:FindFirstChild("CompassTape") :: Frame? else nil
local compassTicks: { { Deg: number, Label: TextLabel, Tick: Frame } } = {}
local harborPin: TextLabel? = nil
if pubgBar and pubgTape then
	local cmpCfg = UITheme.Layout.Compass
	UITheme.ApplyLayout(pubgBar, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = cmpCfg.Position,
		Size = UDim2.new(cmpCfg.WidthScale, 0, 0, cmpCfg.HeightPx),
	})
	UITheme.EnsureSizeConstraint(pubgBar, cmpCfg.MinWidthPx, cmpCfg.MaxWidthPx, cmpCfg.HeightPx, cmpCfg.HeightPx)
	UITheme.ApplyStudSurface(pubgBar, "Pill")

	local cardinals: { [number]: string } = {
		[0] = "N", [45] = "NE", [90] = "E", [135] = "SE",
		[180] = "S", [225] = "SW", [270] = "W", [315] = "NW",
	}
	for deg = 0, 345, 15 do
		local isCard = cardinals[deg] ~= nil
		local tFrame = Instance.new("Frame")
		tFrame.AnchorPoint = Vector2.new(0.5, 0)
		tFrame.Size = UDim2.fromOffset(if isCard then 2 else 1, if isCard then 8 else 4)
		tFrame.BackgroundColor3 = if isCard then cmpCfg.CardColor else cmpCfg.TickColor
		tFrame.BorderSizePixel = 0
		tFrame.ZIndex = 5
		tFrame.Parent = pubgTape

		local lbl = UITheme.MakeOutlinedText(pubgTape, cardinals[deg] or tostring(deg), if isCard then 12 else 9,
			if isCard then cmpCfg.CardColor else cmpCfg.TickLabelColor, 2)
		lbl.AnchorPoint = Vector2.new(0.5, 0)
		lbl.Size = UDim2.fromOffset(30, 14)
		lbl.ZIndex = 5
		table.insert(compassTicks, { Deg = deg, Label = lbl, Tick = tFrame })
	end

	harborPin = UITheme.MakeOutlinedText(pubgTape, "⚓", 13, cmpCfg.HarborPinColor, 2.2)
	if harborPin then
		harborPin.AnchorPoint = Vector2.new(0.5, 0)
		harborPin.Size = UDim2.fromOffset(20, 16)
		harborPin.ZIndex = 6
	end

	local cachedShipRoot: BasePart? = nil
	local lastCompassHeading = -999
	local lastCompassPosZ = 999999
	RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		if not cachedShipRoot or not cachedShipRoot.Parent then
			local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
			cachedShipRoot = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
		end
		-- Use Ship Heading when helming so camera orbit doesn't spin the navigation compass!
		local look = if (cachedShipRoot and localPlayer:GetAttribute("VS02_IsHelmsman") == true)
			then cachedShipRoot.CFrame.LookVector
			else cam.CFrame.LookVector
		local heading = (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
		local pos = if cachedShipRoot then cachedShipRoot.Position else cam.CFrame.Position
		if math.abs(heading - lastCompassHeading) < 0.15 and math.abs(pos.Z - lastCompassPosZ) < 2 then
			return
		end
		lastCompassHeading = heading
		lastCompassPosZ = pos.Z
		local pxPerDeg = cmpCfg.PxPerDeg

		for _, item in ipairs(compassTicks) do
			local diff = ((item.Deg - heading + 540) % 360) - 180
			local vis = math.abs(diff) <= cmpCfg.MaxVisibleDeg
			item.Tick.Visible = vis
			item.Label.Visible = vis
			if vis then
				local xOff = diff * pxPerDeg
				item.Tick.Position = UDim2.new(0.5, xOff, 0, 2)
				item.Label.Position = UDim2.new(0.5, xOff, 0, 10)
			end
		end

		if harborPin then
			local toHarbor = Vector3.new(0 - pos.X, 0, -ShipConfig.RouteLength - pos.Z)
			local hDeg = (math.deg(math.atan2(toHarbor.X, -toHarbor.Z)) + 360) % 360
			local diff = ((hDeg - heading + 540) % 360) - 180
			local clamped = math.clamp(diff, -cmpCfg.HarborClampDeg, cmpCfg.HarborClampDeg)
			harborPin.Position = UDim2.new(0.5, clamped * pxPerDeg, 0, 12)
		end
	end)
end
