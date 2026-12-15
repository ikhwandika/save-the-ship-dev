--!strict
-- VS02HelmClient: helm HUD + input (A/D or arrows steer, W/S or arrows change throttle, on-screen buttons for touch).
-- Shown only while this player holds the helm (server sets attribute VS02_IsHelmsman). Server validates everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local helmInput = remotes:WaitForChild("VS02_HelmInput") :: RemoteEvent
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

local THROTTLE_NAMES = { [0] = "STOP", [1] = "SLOW", [2] = "CRUISE", [3] = "FULL" }
local MAX_THROTTLE = 3

local throttle = 2
local keySteer = 0
local buttonSteer = 0
local lastSent = -1
local sendClock = 0
local lastLocalChange = 0

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS02_HelmHUD"
screenGui.ResetOnSpawn = false
screenGui.Enabled = false
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(350, 132)
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -18)
panel.BackgroundColor3 = Color3.fromRGB(20, 28, 44)
panel.BackgroundTransparency = 0.15
panel.Parent = screenGui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", panel)
stroke.Color = Color3.fromRGB(82, 160, 235)
stroke.Thickness = 1.5

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -16, 0, 44)
label.Position = UDim2.fromOffset(8, 6)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.fromRGB(240, 246, 255)
label.Font = Enum.Font.GothamMedium
label.TextSize = 14
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.Text = "HELM"
label.Parent = panel

local function makeButton(text: string, x: number): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(74, 52)
	btn.Position = UDim2.fromOffset(x, 70)
	btn.BackgroundColor3 = Color3.fromRGB(52, 128, 208)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 22
	btn.Text = text
	btn.AutoButtonColor = true
	btn.Parent = panel
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	return btn
end

local leftBtn = makeButton("◀", 8)
local rightBtn = makeButton("▶", 88)
local slowerBtn = makeButton("▼", 188)
local fasterBtn = makeButton("▲", 268)

local function isHelmsman(): boolean
	return localPlayer:GetAttribute("VS02_IsHelmsman") == true
end

local function send()
	if not isHelmsman() then
		return
	end
	local steer = math.clamp(keySteer + buttonSteer, -1, 1)
	helmInput:FireServer(steer, throttle)
	lastSent = steer
end

local function setThrottle(level: number)
	throttle = math.clamp(level, 0, MAX_THROTTLE)
	lastLocalChange = os.clock()
	send()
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
	local half = snap.CorridorHalf or 120
	local edgePct = math.floor(math.abs(snap.Lateral or 0) / half * 100)
	local warn = edgePct >= 80
	label.TextColor3 = if warn then Color3.fromRGB(255, 120, 96) else Color3.fromRGB(240, 246, 255)
	label.Text = string.format(
		"HELM  |  %s %d°  |  %s (%d/%d)\nSpeed %.0f st/s  |  Corridor %d%%%s",
		side, math.floor(math.abs(heading) + 0.5), THROTTLE_NAMES[throttle] or "?", throttle, MAX_THROTTLE,
		snap.Speed or 0, edgePct, if warn then "  ⚠ EDGE" else ""
	)
end)

local function refreshVisibility()
	screenGui.Enabled = isHelmsman()
	if not isHelmsman() then
		keySteer = 0
		buttonSteer = 0
	else
		sendClock = 0
		lastLocalChange = 0
	end
end
localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(refreshVisibility)
refreshVisibility()

-- Heartbeat resend (10 Hz) keeps held steering alive on the server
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
