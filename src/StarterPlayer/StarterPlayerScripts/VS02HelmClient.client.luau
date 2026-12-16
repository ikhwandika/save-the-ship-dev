--!strict
-- VS02HelmClient (CR-07): Thin controller binding directly to physical StarterGui.VS02_HelmHUD
-- (Chunky Stud Style — zero Instance.new("ScreenGui") in script).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local helmInput = remotes:WaitForChild("VS02_HelmInput") :: RemoteEvent
local autopilotRemote = remotes:WaitForChild("VS02_ToggleAutopilot") :: RemoteEvent
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

local THROTTLE_NAMES = { [0] = "REV", [1] = "STOP", [2] = "SLOW", [3] = "CRUISE", [4] = "FULL" }
local MAX_THROTTLE = 4

local throttle = 3
local keySteer = 0
local buttonSteer = 0
local sendClock = 0
local lastLocalChange = 0

local screenGui = playerGui:WaitForChild("VS02_HelmHUD", 15) :: ScreenGui
UIManager.RegisterScreenGui(screenGui)

local helmRoot = screenGui:WaitForChild("HUD_Helm") :: Frame
local helmBody = helmRoot:FindFirstChild("InnerBody", true) :: Frame
local label = helmBody:WaitForChild("StatusLabel") :: TextLabel
local leftBtn = helmBody:WaitForChild("Btn_Left") :: TextButton
local rightBtn = helmBody:WaitForChild("Btn_Right") :: TextButton
local slowerBtn = helmBody:WaitForChild("Btn_Slower") :: TextButton
local fasterBtn = helmBody:WaitForChild("Btn_Faster") :: TextButton
local autoBtn = helmBody:WaitForChild("AutopilotButton") :: TextButton

local function bindStudPress(btn: TextButton)
	local face = btn:FindFirstChild("Face")
	if not (face and face:IsA("Frame")) then
		return
	end
	btn.MouseButton1Down:Connect(function()
		Sfx.play("ui_click", nil, 0.08)
		TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, 4) }):Play()
	end)
	local function rel()
		TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	btn.MouseButton1Up:Connect(rel)
	btn.MouseLeave:Connect(rel)
end
for _, b in ipairs({ leftBtn, rightBtn, slowerBtn, fasterBtn, autoBtn }) do
	bindStudPress(b)
end

local function isHelmsman(): boolean
	return localPlayer:GetAttribute("VS02_IsHelmsman") == true
end

local function send()
	if not isHelmsman() then
		return
	end
	local steer = math.clamp(keySteer + buttonSteer, -1, 1)
	helmInput:FireServer(steer, throttle)
end

local function setThrottle(level: number)
	throttle = math.clamp(level, 0, MAX_THROTTLE)
	lastLocalChange = os.clock()
	send()
end

local function triggerAutopilot()
	if isHelmsman() then
		autopilotRemote:FireServer()
	end
end

leftBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		buttonSteer = -1
		send()
	end
end)
rightBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		buttonSteer = 1
		send()
	end
end)
local function releaseButtons(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		buttonSteer = 0
		send()
	end
end
leftBtn.InputEnded:Connect(releaseButtons)
rightBtn.InputEnded:Connect(releaseButtons)
slowerBtn.Activated:Connect(function() setThrottle(throttle - 1) end)
fasterBtn.Activated:Connect(function() setThrottle(throttle + 1) end)
autoBtn.Activated:Connect(triggerAutopilot)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not isHelmsman() then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.A or key == Enum.KeyCode.Left then
		keySteer = -1
		send()
	elseif key == Enum.KeyCode.D or key == Enum.KeyCode.Right then
		keySteer = 1
		send()
	elseif key == Enum.KeyCode.W or key == Enum.KeyCode.Up then
		setThrottle(throttle + 1)
	elseif key == Enum.KeyCode.S or key == Enum.KeyCode.Down then
		setThrottle(throttle - 1)
	elseif key == Enum.KeyCode.T then
		triggerAutopilot()
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	local key = input.KeyCode
	if key == Enum.KeyCode.A or key == Enum.KeyCode.Left or key == Enum.KeyCode.D or key == Enum.KeyCode.Right then
		keySteer = 0
		send()
	end
end)

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" or not isHelmsman() then
		return
	end
	local serverThrottle = snap.Throttle
	if type(serverThrottle) == "number" and serverThrottle ~= throttle and os.clock() - lastLocalChange > 0.8 then
		throttle = serverThrottle
	end
	local heading = snap.HeadingDeg or 0
	local side = if heading < -0.5 then "R" elseif heading > 0.5 then "L" else "-"
	local half = math.max(1, snap.CorridorHalf or 120)
	local edgePct = math.floor(math.abs(snap.Lateral or 0) / half * 100)
	local warn = edgePct >= 80
	label.TextColor3 = if warn then UITheme.Colors.GlossRed else UITheme.Colors.White
	label.Text = string.format(
		"HELM  |  %s %d°  |  %s (%d/%d)\nSpeed %.0f st/s  |  Lane %s (%d%%)%s",
		side, math.floor(math.abs(heading) + 0.5), THROTTLE_NAMES[throttle] or "?", throttle, MAX_THROTTLE,
		snap.Speed or 0, tostring(snap.LaneName or "BAY"), edgePct, if warn then "  ! EDGE" else ""
	)
end)

local function refreshVisibility()
	local active = isHelmsman()
	screenGui.Enabled = active
	if active then
		UIManager.NotifyModalOpened("Helm")
		sendClock = 0
		lastLocalChange = 0
	else
		UIManager.NotifyModalClosed("Helm")
		keySteer = 0
		buttonSteer = 0
	end
end
UIManager.RegisterModal("Helm", function()
	screenGui.Enabled = false
	keySteer = 0
	buttonSteer = 0
end)
localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(refreshVisibility)
refreshVisibility()

RunService.Heartbeat:Connect(function(dt: number)
	if not isHelmsman() then
		return
	end
	sendClock += dt
	if sendClock >= 0.1 then
		sendClock = 0
		send()
	end
end)
