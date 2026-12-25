--!strict
-- VS02RouteHUD (CR-07): Thin controller binding directly to physical StarterGui.VS02_RouteHUD
-- (Chunky Stud Style — zero Instance.new("ScreenGui") in script).

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local HUDModeController = require(Core:WaitForChild("HUDModeController"))
	local IconRegistry = require(Shared:WaitForChild("UI"):WaitForChild("IconRegistry"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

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
	HUDModeController.RegisterScreenGui("VS02_RouteHUD", screenGui)

	local compass = screenGui:WaitForChild("HUD_VoyageCompass") :: Frame
	local zoneLabel = compass:FindFirstChild("ZonePercentLabel", true) :: TextLabel
	local track = compass:WaitForChild("ProgressBar") :: Frame
	local barFill = track:WaitForChild("Fill") :: Frame
	local shipMed = track:WaitForChild("ShipMedallion") :: Frame

	local leftCol = screenGui:WaitForChild("HUD_LeftStatusIcons") :: Frame
	local waterRow = leftCol:WaitForChild("WaterBadge") :: Frame
	local waterVal = waterRow:WaitForChild("ValueLabel") :: TextLabel
	local salvRow = leftCol:FindFirstChild("SalvageBadge") :: Frame?
	if salvRow then salvRow.Visible = false end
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

	local function refreshStormStatus()
		if not (stormPill and stormLabel) then
			return
		end
		local stage = tonumber(workspace:GetAttribute("STS_StormStage")) or 1
		if stage >= 3 then
			stormLabel.Text = Localization.T("STORM_ABYSSAL")
			stormLabel.TextColor3 = UITheme.Colors.AlertDanger
			if forecastLabel then
				forecastLabel.Text = Localization.T("STORM_SECRET_ODDS")
				forecastLabel.TextColor3 = Color3.fromRGB(0, 245, 255)
			end
		elseif stage == 2 then
			stormLabel.Text = Localization.T("STORM_SQUALL")
			stormLabel.TextColor3 = UITheme.Colors.AlertWarn
			if forecastLabel then
				forecastLabel.Text = Localization.T("STORM_FISHING_LUCK")
				forecastLabel.TextColor3 = UITheme.Colors.GoldTrim
			end
		else
			stormLabel.Text = Localization.T("STORM_CALM")
			stormLabel.TextColor3 = UITheme.Colors.White
			if forecastLabel then
				local fc = tostring(workspace:GetAttribute("VS08_VoyageForecast") or "VOYAGE")
				forecastLabel.Text = Localization.T(fc)
				if fc == "SQUALL WATCH" then
					forecastLabel.TextColor3 = UITheme.Colors.AlertInfo
				elseif fc == "CRAB MIGRATION" then
					forecastLabel.TextColor3 = UITheme.Colors.AlertWarn
				elseif fc == "ABYSSAL HUNT" then
					forecastLabel.TextColor3 = UITheme.Colors.AlertDanger
				else
					forecastLabel.TextColor3 = UITheme.Colors.White
				end
			end
		end
	end

	workspace:GetAttributeChangedSignal("STS_StormStage"):Connect(refreshStormStatus)
	workspace:GetAttributeChangedSignal("VS08_VoyageForecast"):Connect(refreshStormStatus)
	Localization.OnChanged(refreshStormStatus)
	refreshStormStatus()

	local latestSnap: { [string]: any }? = nil

	local function renderShipStatus()
		local snap = latestSnap
		if not snap then return end
		local pct = math.clamp(snap.ProgressPct or 0, 0, 100)
		local lane = Localization.TranslateText(tostring(snap.LaneName or "BAY"))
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

		local currentPhase = tostring(workspace:GetAttribute("VS08_VoyagePhase") or snap.Phase or "")
		if (snap.Phase == "ARRIVED" or snap.Arrived == true) and currentPhase ~= "PORT_PITSTOP" then
			arrivalBanner.Visible = true
			if objPill then objPill.Visible = false end
			local dockGrade = tostring(workspace:GetAttribute("VS08_DockingGrade") or "")
			local gradeTag = if dockGrade == "SMOOTH"
				then Localization.T("SMOOTH_BERTH")
				elseif dockGrade == "CRASH" then Localization.T("CRASH_DOCKED")
				else Localization.T("HARBOR_REACHED")
			arrivalLbl.Text = string.format("%s  •  +%d Coins", gradeTag, salvageScore)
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

		-- Hide 0-crisis left status strip during FISHING / HELM so the screen stays clean.
		local hudMode = HUDModeController.GetMode()
		local quietMode = (hudMode == "FISHING" or hudMode == "HELM") and not HUDModeController.HasActiveCrisis()
		local hasAnyLeftStatus = (water >= 5) or (fires > 0) or (leaks > 0) or elecBad or engBad
		leftCol.Visible = (not quietMode) or hasAnyLeftStatus
	end

	stateRemote.OnClientEvent:Connect(function(snap)
		if type(snap) ~= "table" then
			return
		end
		latestSnap = snap
		renderShipStatus()
	end)

	localPlayer:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(renderShipStatus)
	HUDModeController.OnModeChanged:Connect(renderShipStatus)
	HUDModeController.OnCrisisChanged:Connect(renderShipStatus)
	Localization.OnChanged(function()
		refreshStormStatus()
		renderShipStatus()
	end)

	-- Single-compass policy (AR-4): HUD_VoyageCompass is the sole active compass.
	local pubgBar = screenGui:FindFirstChild("PubgCompassBar")
	if pubgBar and pubgBar:IsA("GuiObject") then
		pubgBar.Visible = false
	end

end

return Controller
