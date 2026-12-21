--!strict
-- VS05ToolClient (CR-07): Thin controller binding directly to physical StarterGui.VS05_ToolHUD
-- (Chunky Stud Style ActiveToolBar + ToolRackModal — zero Instance.new("ScreenGui") in script).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconRegistry = require(Shared:WaitForChild("IconRegistry"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local rackStateRemote = remotes:WaitForChild("VS05_ToolRackState") :: RemoteEvent
local selectToolRemote = remotes:WaitForChild("VS05_SelectTool") :: RemoteEvent
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
local bailRemote = remotes:WaitForChild("VS03_RequestBucketBail") :: RemoteEvent

local screenGuiInst = playerGui:WaitForChild("VS05_ToolHUD", 15)
if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
	warn("[VS05ToolClient] Missing VS05_ToolHUD; aborting UI bind.")
	return
end
local screenGui = screenGuiInst
UIManager.RegisterScreenGui(screenGui)

local dock = screenGui:WaitForChild("ActiveToolBar") :: Frame
local dockFace = dock:WaitForChild("DockFace") :: Frame
local activeIco = dockFace:WaitForChild("ICON_SLOT_Active") :: ImageLabel
local activeName = dockFace:WaitForChild("NameLabel") :: TextLabel
local actionBtn = dockFace:WaitForChild("ActionBtn") :: TextButton
local actionLbl = actionBtn:FindFirstChild("Label", true) :: TextLabel

local rackRoot = screenGui:WaitForChild("ToolRackModal") :: Frame
local rackClose = rackRoot:WaitForChild("Btn_Close") :: TextButton
local rackBody = rackRoot:FindFirstChild("InnerBody", true) :: Frame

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
bindStudPress(actionBtn)
bindStudPress(rackClose)

local TOOL_BADGES: { [string]: string } = {
	Hammer = "PATCH",
	Wrench = "ENGINE",
	Extinguisher = "FIRE",
	Bucket = "BAIL",
}

local cardStrokes: { [string]: UIStroke } = {}
local cardBadges: { [string]: TextLabel } = {}

local function setModalVisible(open: boolean)
	rackRoot.Visible = open
	if open then
		UIManager.NotifyModalOpened("ToolRack")
	else
		UIManager.NotifyModalClosed("ToolRack")
	end
end

UIManager.RegisterModal("ToolRack", function()
	rackRoot.Visible = false
end)

rackClose.Activated:Connect(function()
	setModalVisible(false)
end)

for toolName, _ in pairs(TOOL_BADGES) do
	local card = rackBody:FindFirstChild("Btn_" .. toolName)
	if card and card:IsA("TextButton") then
		bindStudPress(card)
		local st = card:FindFirstChildOfClass("UIStroke")
		if st then
			cardStrokes[toolName] = st
		end
		local bdg = card:FindFirstChild("BadgeLabel", true)
		if bdg and bdg:IsA("TextLabel") then
			cardBadges[toolName] = bdg
		end
		card.Activated:Connect(function()
			selectToolRemote:FireServer(toolName)
			setModalVisible(false)
		end)
	end
end

local currentWater = 0
local canBail = false
local neededTool = ""

local function computeNeededTool(snap: { [string]: any }): string
	if (tonumber(snap.ActiveFires) or 0) > 0 then
		return "Extinguisher"
	elseif (tonumber(snap.ActiveBreaches) or 0) > 0 then
		return "Hammer"
	elseif snap.EngineFailed == true or snap.PowerOutage == true then
		return "Wrench"
	elseif (tonumber(snap.WaterLevel) or 0) >= 20 then
		return "Bucket"
	end
	return ""
end

local function refreshToolUI()
	local tool = localPlayer:GetAttribute("VS05_ActiveTool")
	local name = if type(tool) == "string" and tool ~= "" then tool else ""
	activeIco.Image = if name ~= "" then IconRegistry.GetToolIcon(name) else ""
	activeName.Text = if name ~= "" then string.upper(name) else "NO TOOL"

	for toolName, defaultBadge in pairs(TOOL_BADGES) do
		local isEq = (toolName == name)
		local isNeeded = (toolName == neededTool and not isEq)
		local st = cardStrokes[toolName]
		local bdg = cardBadges[toolName]
		if st then
			st.Color = if isEq then UITheme.Colors.GlossGreen elseif isNeeded then Color3.fromRGB(255, 214, 56) else UITheme.Colors.OutlineBlack
			st.Thickness = if isEq or isNeeded then 4.5 else 3.5
		end
		if bdg then
			bdg.Text = if isEq then "EQUIPPED" elseif isNeeded then "NEEDED!" else defaultBadge
			bdg.TextColor3 = if isNeeded then Color3.fromRGB(255, 232, 92) else Color3.fromRGB(255, 255, 255)
		end
	end

	local isToolSlot = localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Weapon"
	if (not isToolSlot or name ~= "Extinguisher") and localPlayer:GetAttribute("VS05_Spraying") == true then
		localPlayer:SetAttribute("VS05_Spraying", false)
	end
	local sprayingNow = isToolSlot and name == "Extinguisher" and (localPlayer:GetAttribute("VS05_Spraying") == true)
	canBail = isToolSlot and (name == "Bucket" and currentWater >= 10)
	local isExtinguisher = isToolSlot and (name == "Extinguisher")
	local isBucket = isToolSlot and (name == "Bucket")
	actionBtn.Visible = isToolSlot and (isExtinguisher or isBucket)
	if isExtinguisher then
		actionLbl.Text = if sprayingNow then "STOP SPRAY" else "SPRAY [LMB/F]"
		actionBtn.BackgroundTransparency = 0
	elseif isBucket then
		actionLbl.Text = if canBail then "BAIL [LMB/F]" else "WATER <10%"
		actionBtn.BackgroundTransparency = if canBail then 0 else 0.45
	end

	-- Dedicated chunky right-thumb Mobile/Touch Tool Action Button (UIScale-safe left of JumpButton!)
	local mobileBtn = screenGui:FindFirstChild("Btn_MobileToolAction") :: TextButton?
	if not mobileBtn then
		local mb = Instance.new("TextButton")
		mb.Name = "Btn_MobileToolAction"
		mb.AnchorPoint = Vector2.new(1, 1)
		mb.Position = UDim2.new(1, -155, 1, -24)
		mb.Size = UDim2.fromOffset(124, 124)
		mb.BackgroundColor3 = UITheme.Colors.GlossOrange
		mb.Font = Enum.Font.FredokaOne
		mb.TextSize = 20
		mb.TextColor3 = Color3.new(1, 1, 1)
		mb.TextWrapped = true
		mb.AutoButtonColor = false
		mb.ZIndex = 12
		mb.Parent = screenGui
		Instance.new("UICorner", mb).CornerRadius = UDim.new(0.5, 0)
		local st = Instance.new("UIStroke")
		st.Color = UITheme.Colors.OutlineBlack
		st.Thickness = 4
		st.Parent = mb
		-- Tap-toggle on mobile so player can move freely with left thumb while spraying!
		mb.Activated:Connect(function()
			if localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon" then return end
			local t = localPlayer:GetAttribute("VS05_ActiveTool")
			if t == "Extinguisher" then
				local nextSpray = not (localPlayer:GetAttribute("VS05_Spraying") == true)
				localPlayer:SetAttribute("VS05_Spraying", nextSpray)
			elseif t == "Bucket" and canBail then
				localPlayer:SetAttribute("VS05_ToolPulse", "Bucket|" .. tostring(os.clock()))
				bailRemote:FireServer()
			end
		end)
		mobileBtn = mb
	end
	if mobileBtn then
		local isTouch = UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local inMiniGame = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
		local isHelmsman = localPlayer:GetAttribute("VS02_IsHelmsman") == true
		local showMobile = isTouch and isToolSlot and not inMiniGame and not isHelmsman and (isExtinguisher or isBucket)
		mobileBtn.Visible = showMobile
		if showMobile then
			local uiScale = screenGui:FindFirstChildOfClass("UIScale")
			local scaleVal = if uiScale and uiScale.Scale > 0.05 then uiScale.Scale else 1.0
			local tg = playerGui:FindFirstChild("TouchGui")
			local jb = if tg then tg:FindFirstChild("JumpButton", true) else nil
			local cam = Workspace.CurrentCamera
			local vpX = if cam then cam.ViewportSize.X else 1280
			if jb and jb:IsA("GuiObject") and jb.Visible and jb.AbsoluteSize.X > 10 and jb.AbsolutePosition.X > vpX * 0.55 then
				local guiOrigin = screenGui.AbsolutePosition
				local relRight = ((jb.AbsolutePosition.X - guiOrigin.X) - 14) / scaleVal
				local relBottom = ((jb.AbsolutePosition.Y + jb.AbsoluteSize.Y) - guiOrigin.Y) / scaleVal
				mobileBtn.Position = UDim2.fromOffset(relRight, relBottom)
			else
				mobileBtn.Position = UDim2.new(1, -155, 1, -24)
			end
			if isExtinguisher then
				mobileBtn.Text = if sprayingNow then "STOP\nSPRAY" else "TAP\nSPRAY"
				mobileBtn.BackgroundColor3 = if sprayingNow then Color3.fromRGB(56, 206, 128) else Color3.fromRGB(235, 88, 52)
				mobileBtn.BackgroundTransparency = 0
			elseif isBucket then
				mobileBtn.Text = if canBail then "TAP\nBAIL" else "NO\nWATER"
				mobileBtn.BackgroundColor3 = if canBail then Color3.fromRGB(48, 158, 240) else Color3.fromRGB(92, 108, 128)
				mobileBtn.BackgroundTransparency = if canBail then 0 else 0.35
			end
		end
	end
end

localPlayer:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(refreshToolUI)
localPlayer:GetAttributeChangedSignal("VS05_Spraying"):Connect(refreshToolUI)
localPlayer:GetAttributeChangedSignal("VS06_ActiveSlot"):Connect(refreshToolUI)
localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(refreshToolUI)
localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(refreshToolUI)
stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) == "table" then
		local prevHasWater = currentWater >= 10
		local prevNeeded = neededTool
		currentWater = math.clamp(snap.WaterLevel or 0, 0, 100)
		neededTool = computeNeededTool(snap)
		if (currentWater >= 10) ~= prevHasWater or neededTool ~= prevNeeded then
			refreshToolUI()
		end
	end
end)
refreshToolUI()

actionBtn.MouseButton1Down:Connect(function()
	if localPlayer:GetAttribute("VS05_ActiveTool") == "Extinguisher" then
		localPlayer:SetAttribute("VS05_Spraying", true)
	end
end)
local function stopSprayBtn()
	if localPlayer:GetAttribute("VS05_Spraying") == true then
		localPlayer:SetAttribute("VS05_Spraying", false)
	end
end
actionBtn.MouseButton1Up:Connect(stopSprayBtn)
actionBtn.MouseLeave:Connect(stopSprayBtn)

actionBtn.Activated:Connect(function()
	if localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon" then return end
	local t = localPlayer:GetAttribute("VS05_ActiveTool")
	if t == "Extinguisher" and (UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch) then
		localPlayer:SetAttribute("VS05_Spraying", not (localPlayer:GetAttribute("VS05_Spraying") == true))
	elseif canBail then
		localPlayer:SetAttribute("VS05_ToolPulse", "Bucket|" .. tostring(os.clock()))
		bailRemote:FireServer()
	end
end)

rackStateRemote.OnClientEvent:Connect(function(isOpen: unknown)
	setModalVisible(isOpen == true)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.Escape and rackRoot.Visible then
		setModalVisible(false)
		return
	end
	if not processed and canBail and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true and (input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton1) then
		localPlayer:SetAttribute("VS05_ToolPulse", "Bucket|" .. tostring(os.clock()))
		bailRemote:FireServer()
	end
end)
