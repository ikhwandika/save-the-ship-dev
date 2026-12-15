--!strict
-- VS05MiniGameClient: Compact 5-type interactive repair mini-game overlay (mobile-safe),
-- auto-cancels cleanly on ragdoll/Esc while server preserves station progress (GDI-L2-Q06).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS05_MiniGameState") :: RemoteEvent
local stepRemote = remotes:WaitForChild("VS05_MiniGameStep") :: RemoteEvent

local activeKind = ""
local progress = 0

-- Per-mode local state
local patchTargetSlot = 1
local engineNeedle = 0.5
local engineDir = 1
local elecNextIdx = 1
local pumpSide = 1 -- 1 = L, 2 = R

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS05_MiniGameHUD"
screenGui.ResetOnSpawn = false
screenGui.Enabled = false
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(350, 188)
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -18)
panel.BackgroundColor3 = Color3.fromRGB(18, 26, 42)
panel.BackgroundTransparency = 0.1
panel.Parent = screenGui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)
local stroke = Instance.new("UIStroke", panel)
stroke.Color = Color3.fromRGB(92, 186, 255)
stroke.Thickness = 1.6

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "TitleLabel"
titleLabel.Size = UDim2.new(1, -56, 0, 26)
titleLabel.Position = UDim2.fromOffset(10, 8)
titleLabel.BackgroundTransparency = 1
titleLabel.TextColor3 = Color3.fromRGB(240, 248, 255)
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 15
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "REPAIR"
titleLabel.Parent = panel

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseButton"
closeBtn.Size = UDim2.fromOffset(34, 28)
closeBtn.Position = UDim2.new(1, -42, 0, 6)
closeBtn.BackgroundColor3 = Color3.fromRGB(180, 64, 64)
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.Text = "X"
closeBtn.Parent = panel
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -20, 0, 16)
barBg.Position = UDim2.fromOffset(10, 38)
barBg.BackgroundColor3 = Color3.fromRGB(36, 48, 70)
barBg.BorderSizePixel = 0
barBg.Parent = panel
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 8)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(68, 210, 146)
barFill.BorderSizePixel = 0
barFill.Parent = barBg
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 8)

local hintLabel = Instance.new("TextLabel")
hintLabel.Size = UDim2.new(1, -20, 0, 20)
hintLabel.Position = UDim2.fromOffset(10, 58)
hintLabel.BackgroundTransparency = 1
hintLabel.TextColor3 = Color3.fromRGB(180, 224, 255)
hintLabel.Font = Enum.Font.GothamMedium
hintLabel.TextSize = 12
hintLabel.TextXAlignment = Enum.TextXAlignment.Left
hintLabel.Text = ""
hintLabel.Parent = panel

local workArea = Instance.new("Frame")
workArea.Name = "WorkArea"
workArea.Size = UDim2.new(1, -20, 0, 96)
workArea.Position = UDim2.fromOffset(10, 82)
workArea.BackgroundTransparency = 1
workArea.Parent = panel

local function clearWorkArea()
	for _, child in ipairs(workArea:GetChildren()) do
		child:Destroy()
	end
end

local function makeActionBtn(text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Text = text
	b.Parent = workArea
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	return b
end

local engineNeedleBar: Frame? = nil

local function buildModeUI(kind: string)
	clearWorkArea()
	engineNeedleBar = nil

	if kind == "Patch" then
		patchTargetSlot = math.random(1, 3)
		local buttons: { TextButton } = {}
		local function refreshPatch()
			for i, b in ipairs(buttons) do
				local active = i == patchTargetSlot
				b.BackgroundColor3 = if active then Color3.fromRGB(238, 148, 42) else Color3.fromRGB(48, 62, 86)
				b.Text = if active then "NAIL!" else "-"
			end
		end
		for i = 1, 3 do
			local b = makeActionBtn("-", UDim2.fromOffset(102, 74), UDim2.fromOffset((i - 1) * 114, 10), Color3.fromRGB(48, 62, 86))
			b.Activated:Connect(function()
				if i == patchTargetSlot then
					patchTargetSlot = (patchTargetSlot % 3) + 1
					refreshPatch()
					stepRemote:FireServer("Hit", "Good")
				end
			end)
			table.insert(buttons, b)
		end
		refreshPatch()
	elseif kind == "Engine" then
		engineNeedle = 0.2
		engineDir = 1
		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, 0, 0, 26)
		track.Position = UDim2.fromOffset(0, 6)
		track.BackgroundColor3 = Color3.fromRGB(34, 46, 68)
		track.BorderSizePixel = 0
		track.Parent = workArea
		Instance.new("UICorner", track).CornerRadius = UDim.new(0, 6)

		local sweet = Instance.new("Frame")
		sweet.Size = UDim2.fromScale(0.28, 1)
		sweet.Position = UDim2.fromScale(0.36, 0)
		sweet.BackgroundColor3 = Color3.fromRGB(56, 186, 118)
		sweet.BorderSizePixel = 0
		sweet.Parent = track

		local needle = Instance.new("Frame")
		needle.Size = UDim2.new(0, 8, 1, 4)
		needle.Position = UDim2.new(0.5, -4, 0, -2)
		needle.BackgroundColor3 = Color3.fromRGB(255, 232, 92)
		needle.BorderSizePixel = 0
		needle.Parent = track
		engineNeedleBar = needle

		local btn = makeActionBtn("WRENCH!", UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, 42), Color3.fromRGB(52, 138, 224))
		btn.Activated:Connect(function()
			local q = if engineNeedle >= 0.36 and engineNeedle <= 0.64 then "Good" else "Normal"
			stepRemote:FireServer("Hit", q)
		end)
	elseif kind == "Electrical" then
		elecNextIdx = 1
		local buttons: { TextButton } = {}
		local function refreshElec()
			for i, b in ipairs(buttons) do
				b.BackgroundColor3 = if i == elecNextIdx then Color3.fromRGB(224, 178, 42) else Color3.fromRGB(48, 62, 86)
			end
		end
		for i = 1, 4 do
			local b = makeActionBtn(tostring(i), UDim2.fromOffset(74, 74), UDim2.fromOffset((i - 1) * 85, 10), Color3.fromRGB(48, 62, 86))
			b.Activated:Connect(function()
				if i == elecNextIdx then
					elecNextIdx = (elecNextIdx % 4) + 1
					refreshElec()
					stepRemote:FireServer("Hit", "Good")
				end
			end)
			table.insert(buttons, b)
		end
		refreshElec()
	elseif kind == "Fire" then
		local btn = makeActionBtn("SPRAY FOAM!", UDim2.new(1, 0, 0, 74), UDim2.fromOffset(0, 10), Color3.fromRGB(218, 78, 52))
		btn.Activated:Connect(function()
			stepRemote:FireServer("Hit", "Good")
		end)
	elseif kind == "Pump" then
		pumpSide = 1
		local btnL: TextButton
		local btnR: TextButton
		local function refreshPump()
			btnL.BackgroundColor3 = if pumpSide == 1 then Color3.fromRGB(52, 152, 224) else Color3.fromRGB(48, 62, 86)
			btnR.BackgroundColor3 = if pumpSide == 2 then Color3.fromRGB(52, 152, 224) else Color3.fromRGB(48, 62, 86)
		end
		btnL = makeActionBtn("CRANK L", UDim2.fromOffset(158, 74), UDim2.fromOffset(0, 10), Color3.fromRGB(52, 152, 224))
		btnR = makeActionBtn("CRANK R", UDim2.fromOffset(158, 74), UDim2.fromOffset(172, 10), Color3.fromRGB(48, 62, 86))
		btnL.Activated:Connect(function()
			if pumpSide == 1 then
				pumpSide = 2
				refreshPump()
				stepRemote:FireServer("Hit", "Good")
			end
		end)
		btnR.Activated:Connect(function()
			if pumpSide == 2 then
				pumpSide = 1
				refreshPump()
				stepRemote:FireServer("Hit", "Good")
			end
		end)
		refreshPump()
	end
end

local function refreshHeader()
	barFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	titleLabel.Text = string.format("%s  (%d%%)", string.upper(activeKind), math.floor(progress + 0.5))
	hintLabel.Text = if activeKind == "Patch"
		then "Tap highlighted NAIL!"
		elseif activeKind == "Engine" then "Tap WRENCH in the green sweet-spot!"
		elseif activeKind == "Electrical" then "Tap highlighted breaker 1 -> 4"
		elseif activeKind == "Fire" then "Tap SPRAY FOAM rapidly!"
		elseif activeKind == "Pump" then "Alternate CRANK L / CRANK R!"
		else ""
end

local needToastGui = Instance.new("ScreenGui")
needToastGui.Name = "VS05_NeedToolToastHUD"
needToastGui.ResetOnSpawn = false
needToastGui.Parent = playerGui

local needToast = Instance.new("TextLabel")
needToast.Name = "NeedToolToast"
needToast.Size = UDim2.fromOffset(360, 36)
needToast.AnchorPoint = Vector2.new(0.5, 1)
needToast.Position = UDim2.new(0.5, 0, 1, -24)
needToast.BackgroundColor3 = Color3.fromRGB(168, 52, 46)
needToast.BackgroundTransparency = 0.08
needToast.TextColor3 = Color3.new(1, 1, 1)
needToast.Font = Enum.Font.GothamBold
needToast.TextSize = 14
needToast.Visible = false
needToast.Parent = needToastGui
Instance.new("UICorner", needToast).CornerRadius = UDim.new(0, 10)
local needToastToken = 0

local function showNeedTool(toolName: string)
	needToastToken += 1
	local myToken = needToastToken
	needToast.Text = string.format("Need %s! Grab at Tool Rack (Lower Bow)", toolName)
	needToast.Visible = true
	task.delay(2.5, function()
		if needToastToken == myToken then
			needToast.Visible = false
		end
	end)
end

local function closeOverlay(notifyServer: boolean)
	if not screenGui.Enabled then
		return
	end
	screenGui.Enabled = false
	activeKind = ""
	clearWorkArea()
	engineNeedleBar = nil
	if notifyServer then
		stepRemote:FireServer("Cancel")
	end
end

closeBtn.Activated:Connect(function()
	closeOverlay(true)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and screenGui.Enabled and input.KeyCode == Enum.KeyCode.Escape then
		closeOverlay(true)
	end
end)

stateRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Action == "NeedTool" then
		showNeedTool(tostring(payload.RequiredTool or "Tool"))
	elseif payload.Action == "Open" then
		activeKind = tostring(payload.Kind or "Patch")
		progress = payload.Progress or 0
		buildModeUI(activeKind)
		refreshHeader()
		screenGui.Enabled = true
	elseif payload.Action == "Update" then
		progress = payload.Progress or progress
		refreshHeader()
	elseif payload.Action == "Complete" or payload.Action == "Close" then
		closeOverlay(false)
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	if not screenGui.Enabled then
		return
	end
	local char = localPlayer.Character
	if char and char:GetAttribute("VS01_Ragdolled") == true then
		closeOverlay(true)
		return
	end
	if activeKind == "Engine" and engineNeedleBar then
		engineNeedle += engineDir * dt * 1.45
		if engineNeedle >= 0.96 then
			engineNeedle = 0.96
			engineDir = -1
		elseif engineNeedle <= 0.04 then
			engineNeedle = 0.04
			engineDir = 1
		end
		engineNeedleBar.Position = UDim2.new(engineNeedle, -4, 0, -2)
	end
end)
