--!strict
-- VS05ToolClient (CR-07): Thin controller binding directly to physical StarterGui.VS05_ToolHUD
-- (Chunky Stud Style ActiveToolBar + ToolRackModal Ã¢â‚¬â€ zero Instance.new("ScreenGui") in script).

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local HUDModeController = require(Core:WaitForChild("HUDModeController"))
	local IconRegistry = require(Shared:WaitForChild("UI"):WaitForChild("IconRegistry"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIButtonFX = require(Shared:WaitForChild("UI"):WaitForChild("UIButtonFX"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local rackStateRemote = remotes:WaitForChild("VS05_ToolRackState") :: RemoteEvent
	local selectToolRemote = remotes:WaitForChild("VS05_SelectTool") :: RemoteEvent
	local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
	local bailRemote = remotes:WaitForChild("VS03_RequestBucketBail") :: RemoteEvent
	local monetRemote = remotes:FindFirstChild("VS10_MonetizationAction") :: RemoteEvent?

	local screenGuiInst = playerGui:WaitForChild("VS05_ToolHUD", 15)
	if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
		warn("[VS05ToolClient] Missing VS05_ToolHUD; aborting UI bind.")
		return
	end
	local screenGui = screenGuiInst
	UIManager.RegisterScreenGui(screenGui)
	HUDModeController.RegisterScreenGui("VS05_ToolHUD", screenGui)

	local dock = screenGui:WaitForChild("ActiveToolBar") :: Frame
	local dockFace = dock:WaitForChild("DockFace") :: Frame
	local activeIco = dockFace:WaitForChild("ICON_SLOT_Active") :: ImageLabel
	local activeName = dockFace:WaitForChild("NameLabel") :: TextLabel
	local actionBtn = dockFace:WaitForChild("ActionBtn") :: TextButton
	local actionLbl = actionBtn:FindFirstChild("Label", true) :: TextLabel

	local rackRoot = screenGui:WaitForChild("ToolRackModal") :: Frame
	local rackClose = rackRoot:WaitForChild("Btn_Close") :: TextButton
	local rackBody = rackRoot:FindFirstChild("InnerBody", true) :: Frame
	local shipWideBoostBtn = screenGui:FindFirstChild("Btn_ShipWideBoost") :: TextButton?

	local function applyToolRackPromptReach()
		local hasBelt = localPlayer:GetAttribute("GP_MasterToolbelt") == true
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		local cols = if vessel then vessel:FindFirstChild("Colliders") else nil
		if not cols then return end
		for _, d in ipairs(cols:GetDescendants()) do
			if d:IsA("ProximityPrompt") and (d.Name == "OpenToolRackPrompt" or (d.Parent and d.Parent.Name == "Col_ToolRack")) then
				d.MaxActivationDistance = if hasBelt then 30 else 14
				d.HoldDuration = if hasBelt then 0 else 0.2
			end
		end
	end

	localPlayer:GetAttributeChangedSignal("GP_MasterToolbelt"):Connect(applyToolRackPromptReach)
	task.defer(applyToolRackPromptReach)
	Workspace.ChildAdded:Connect(function(ch)
		if ch.Name == "SaveTheShip_Vessel" then
			task.delay(0.3, applyToolRackPromptReach)
		end
	end)

	if shipWideBoostBtn then
		shipWideBoostBtn.AnchorPoint = Vector2.new(0, 0)
		shipWideBoostBtn.Position = UDim2.new(0, 14, 0, 168)
		shipWideBoostBtn.Size = UDim2.fromOffset(178, 32)
		shipWideBoostBtn.TextXAlignment = Enum.TextXAlignment.Center
		shipWideBoostBtn.Activated:Connect(function()
			local r = monetRemote or remotes:FindFirstChild("VS10_MonetizationAction")
			if r and r:IsA("RemoteEvent") then
				r:FireServer({ Action = "PromptProduct", ProductKey = "ShipWide2xBoost" })
			end
		end)
	end

	local function bindStudPress(btn: TextButton)
		UIButtonFX.BindStudPress(btn, { LipPx = 4, PlaySfx = true, SfxVolume = 0.08 })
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
		elseif snap.EngineFailed == true or snap.ElectricalFailed == true then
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
		activeName.Text = if name ~= "" then Localization.T("TOOL_" .. string.upper(name)) else Localization.T("NO_TOOL")

		local rackHdr = rackRoot:FindFirstChild("HeaderTitle", true)
		if rackHdr and rackHdr:IsA("TextLabel") then
			rackHdr.Text = Localization.T("HDR_TOOL_RACK")
		end
		for toolName, defaultBadge in pairs(TOOL_BADGES) do
			local isEq = (toolName == name)
			local isNeeded = (toolName == neededTool and not isEq)
			local st = cardStrokes[toolName]
			local bdg = cardBadges[toolName]
			local card = rackBody:FindFirstChild("Btn_" .. toolName)
			local titleLbl = if card then card:FindFirstChild("Title", true) else nil
			if titleLbl and titleLbl:IsA("TextLabel") then
				titleLbl.Text = Localization.T("TOOL_" .. string.upper(toolName))
			end
			if st then
				st.Color = if isEq then UITheme.Colors.GlossGreen elseif isNeeded then Color3.fromRGB(255, 214, 56) else UITheme.Colors.OutlineBlack
				st.Thickness = if isEq or isNeeded then 4.5 else 3.5
			end
			if bdg then
				bdg.Text = if isEq then Localization.T("BADGE_EQUIPPED") elseif isNeeded then Localization.T("BADGE_NEEDED") else Localization.T("BADGE_" .. defaultBadge)
				bdg.TextColor3 = if isNeeded then Color3.fromRGB(255, 232, 92) else Color3.fromRGB(255, 255, 255)
			end
		end

		local oldDrop = dockFace:FindFirstChild("Btn_DropTool")
		if oldDrop then
			oldDrop:Destroy()
		end

		local isTouch = CameraInputController.IsTouchInput()
		local isToolSlot = (localPlayer:GetAttribute("VS06_ActiveSlot") or "Tool") == "Tool"
		if (not isToolSlot or name ~= "Extinguisher") and localPlayer:GetAttribute("VS05_Spraying") == true then
			localPlayer:SetAttribute("VS05_Spraying", false)
		end
		local sprayingNow = isToolSlot and name == "Extinguisher" and (localPlayer:GetAttribute("VS05_Spraying") == true)
		canBail = isToolSlot and (name == "Bucket" and currentWater >= 10)
		local isExtinguisher = isToolSlot and (name == "Extinguisher")
		local isBucket = isToolSlot and (name == "Bucket")
		local hotbarCfg = UITheme.Layout.Hotbar
		local showInlineAction = isToolSlot and (isExtinguisher or isBucket) and (not isTouch or hotbarCfg.ShowInlineActionOnTouch)
		actionBtn.Visible = showInlineAction
		activeName.TextTruncate = Enum.TextTruncate.AtEnd
		if isExtinguisher then
			actionLbl.Text = if sprayingNow then Localization.T("BTN_STOP") else Localization.T("BTN_SPRAY")
			actionBtn.BackgroundTransparency = 0
		elseif isBucket then
			actionLbl.Text = if canBail then Localization.T("BTN_BAIL") else Localization.T("BTN_LOW_WATER")
			actionBtn.BackgroundTransparency = if canBail then 0 else 0.45
		end

		-- Dedicated Chunky Stud circular Mobile/Touch Tool Action Button (bound from StarterGui.VS05_ToolHUD)
		local mobileBtn = screenGui:FindFirstChild("Btn_MobileToolAction") :: TextButton?
		if mobileBtn and not mobileBtn:GetAttribute("BoundAction") then
			mobileBtn:SetAttribute("BoundAction", true)
			mobileBtn.Activated:Connect(function()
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
		end
		if mobileBtn then
			local inMiniGame = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
			local isHelmsman = localPlayer:GetAttribute("VS02_IsHelmsman") == true
			local showMobile = isTouch and isToolSlot and not inMiniGame and not isHelmsman and (isExtinguisher or isBucket)
			mobileBtn.Visible = showMobile
			if showMobile then
				local mbLbl = mobileBtn:FindFirstChild("Label", true) :: TextLabel?
				if isExtinguisher then
					if mbLbl then mbLbl.Text = if sprayingNow then Localization.T("MOB_STOP_SPRAY") else Localization.T("MOB_TAP_SPRAY") end
					UITheme.ApplyButtonPalette(mobileBtn, if sprayingNow then "Green" else "Orange")
					mobileBtn.BackgroundTransparency = 0
				elseif isBucket then
					if mbLbl then mbLbl.Text = if canBail then Localization.T("MOB_TAP_BAIL") else Localization.T("MOB_NO_WATER") end
					UITheme.ApplyButtonPalette(mobileBtn, if canBail then "Blue" else "Slate")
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
	Localization.OnChanged(refreshToolUI)
	CameraInputController.OnInputModeChanged:Connect(refreshToolUI)
	playerGui.ChildAdded:Connect(function(ch)
		if ch.Name == "TouchGui" then
			refreshToolUI()
		end
	end)
	stateRemote.OnClientEvent:Connect(function(snap)
		if type(snap) == "table" then
			local prevHasWater = currentWater >= 10
			local prevNeeded = neededTool
			currentWater = math.clamp(snap.WaterLevel or 0, 0, 100)
			neededTool = computeNeededTool(snap)
			if (currentWater >= 10) ~= prevHasWater or neededTool ~= prevNeeded then
				refreshToolUI()
			end
			if shipWideBoostBtn then
				local isDocked = (snap.Phase == "DOCKED")
				local alreadyActive = Workspace:GetAttribute("STS_ShipWide2xBoost") == true
				shipWideBoostBtn.Visible = isDocked and not alreadyActive
			end
		end
	end)
	refreshToolUI()

	local function isToolActionBlocked(): boolean
		return UIManager.IsAnyModalOpen()
			or tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
			or localPlayer:GetAttribute("VS07_InLifeboat") == true
			or localPlayer:GetAttribute("VS07_CutsceneActive") == true
	end

	actionBtn.MouseButton1Down:Connect(function()
		if isToolActionBlocked() then return end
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
		if isToolActionBlocked() then return end
		if localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon" then return end
		local t = localPlayer:GetAttribute("VS05_ActiveTool")
		if t == "Extinguisher" and CameraInputController.IsTouchInput() then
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
		if not processed and canBail and not isToolActionBlocked() and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true and (input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton1) then
			localPlayer:SetAttribute("VS05_ToolPulse", "Bucket|" .. tostring(os.clock()))
			bailRemote:FireServer()
		end
	end)

end

return Controller
