--!strict
-- VS02RouteHUD (CR-07): Thin controller binding directly to physical StarterGui.VS02_RouteHUD
-- (Chunky Stud Style — zero Instance.new("ScreenGui") in script).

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

local screenGui = playerGui:WaitForChild("VS02_RouteHUD", 15) :: ScreenGui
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

local autoBadge = screenGui:WaitForChild("AutopilotBadge") :: TextLabel
local arrivalBanner = screenGui:WaitForChild("ArrivalBanner") :: Frame
local arrivalLbl = arrivalBanner:FindFirstChild("ArrivalLabel", true) :: TextLabel

local stormPill = screenGui:FindFirstChild("StormTimerPill") :: Frame?
local stormLabel = if stormPill then stormPill:FindFirstChild("TimerLabel") :: TextLabel? else nil
local forecastLabel = if stormPill then stormPill:FindFirstChild("ForecastLabel") :: TextLabel? else nil

local function refreshStormTimer()
	if not (stormPill and stormLabel) then
		return
	end
	local secLeft = math.max(0, math.floor((tonumber(workspace:GetAttribute("VS08_StormTimeLeft")) or 600) + 0.5))
	local mins = math.floor(secLeft / 60)
	local secs = secLeft % 60
	stormLabel.Text = string.format("STORM %02d:%02d", mins, secs)
	if secLeft <= 60 then
		stormLabel.TextColor3 = Color3.fromRGB(255, 86, 86)
	elseif secLeft <= 180 then
		stormLabel.TextColor3 = Color3.fromRGB(255, 206, 72)
	else
		stormLabel.TextColor3 = UITheme.Colors.White
	end
	if forecastLabel then
		local fc = tostring(workspace:GetAttribute("VS08_VoyageForecast") or "VOYAGE")
		forecastLabel.Text = fc
	end
end

workspace:GetAttributeChangedSignal("VS08_StormTimeLeft"):Connect(refreshStormTimer)
workspace:GetAttributeChangedSignal("VS08_VoyageForecast"):Connect(refreshStormTimer)
refreshStormTimer()

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	local pct = math.clamp(snap.ProgressPct or 0, 0, 100)
	local lane = tostring(snap.LaneName or "BAY")
	local salvageCount = snap.SalvageCount or 0
	local salvageScore = snap.SalvageScore or 0
	local autoLeft = snap.AutopilotLeft or 0

	if snap.Phase == "DOCKED" then
		zoneLabel.Text = "DOCKED • READY TO CAST OFF"
	else
		zoneLabel.Text = string.format("%s  •  %d%%", lane, pct)
	end
	barFill.Size = UDim2.fromScale(pct / 100, 1)
	shipMed.Position = UDim2.new(pct / 100, 0, 0.5, 0)

	local anchorDown = workspace:GetAttribute("VS08_AnchorDropped") == true
	if anchorDown then
		autoBadge.Visible = true
		autoBadge.Text = "ANCHOR DROPPED"
	elseif autoLeft > 0.1 then
		autoBadge.Visible = true
		autoBadge.Text = string.format("AUTO TRIM %.0fs", math.ceil(autoLeft))
	else
		autoBadge.Visible = false
	end

	if snap.Phase == "ARRIVED" or snap.Arrived == true then
		arrivalBanner.Visible = true
		local dockGrade = tostring(workspace:GetAttribute("VS08_DockingGrade") or "")
		local gradeTag = if dockGrade == "SMOOTH" then "SMOOTH BERTH! (+200)" elseif dockGrade == "CRASH" then "CRASH DOCKED! (+50)" else "HARBOR REACHED!"
		arrivalLbl.Text = string.format("%s  •  Salvage: %d (%d)", gradeTag, salvageCount, salvageScore)
	else
		arrivalBanner.Visible = false
	end

	local myTool = tostring(localPlayer:GetAttribute("VS05_EquippedTool") or "")
	local pumpOn = snap.PumpActive == true
	local water = math.clamp(snap.WaterLevel or 0, 0, 100)
	local leaks = snap.ActiveBreaches or 0
	local critical = snap.FloodCritical == true
	if critical then
		waterVal.Text = string.format("%d%% ! • BAIL / PUMP!", water)
	elseif water >= 20 and not pumpOn then
		waterVal.Text = string.format("%d%% • START PUMP", water)
	else
		waterVal.Text = string.format("%d%%", water)
	end
	waterVal.TextColor3 = if critical then UITheme.Colors.GlossRed else UITheme.Colors.White

	salvVal.Text = tostring(salvageCount)

	local fires = snap.ActiveFires or 0
	fireRow.Visible = fires > 0
	fireVal.Text = if myTool == "Extinguisher"
		then string.format("%d FIRE! • SPRAY [F]", fires)
		else string.format("%d FIRE! • GRAB EXTINGUISHER", fires)

	leakRow.Visible = leaks > 0
	leakVal.Text = if myTool == "Hammer"
		then string.format("%d LEAK • PATCH BELOW", leaks)
		else string.format("%d LEAK • GRAB HAMMER", leaks)

	local elecBad = snap.ElectricalFailed == true
	local engBad = snap.EngineFailed == true
	powerRow.Visible = elecBad or engBad
	if elecBad and engBad then
		powerVal.Text = if myTool == "Wrench" then "ENG+PWR • FIX BELOW" else "ENG+PWR • GRAB WRENCH"
	elseif elecBad then
		powerVal.Text = if myTool == "Wrench" then "PWR OFF • FIX PANEL" else "PWR OFF • GRAB WRENCH"
	elseif engBad then
		powerVal.Text = if myTool == "Wrench" then "ENG FAIL • FIX BOILER" else "ENG FAIL • GRAB WRENCH"
	end
end)
