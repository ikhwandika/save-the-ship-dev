--!strict
-- V22FishingClient (AR-8): Thin Gameplay Sea HUD & ship-space adapter over Shared/Fishing/FishingClientCore.
-- Preserves VS05_ToolHUD 4-slot hotbar (UITheme.Layout.Hotbar.Slots), FloodMoveMode/Bracing cancel, and ShipFrame aim.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local UI = Shared:WaitForChild("UI")
	local FishingShared = Shared:WaitForChild("Fishing")

	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local ClientState = require(Core:WaitForChild("ClientState"))
	local Net = require(Core:WaitForChild("Net"))
	local UIManager = require(UI:WaitForChild("UIManager"))
	local UITheme = require(UI:WaitForChild("UITheme"))

	local BagUI = require(FishingShared:WaitForChild("BagUI"))
	local Device = require(FishingShared:WaitForChild("Device"))
	local FishingClientCore = require(FishingShared:WaitForChild("FishingClientCore"))
	local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
	local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local slotRemote = Net.GetEvent(Net.Events.VS06_SetSlot)
	local actionRemote = Net.GetEvent(Net.Events.STS_FishingAction)
	local bagSyncRemote = Net.GetEvent(Net.Events.STS_VoyageBagSync)

	local _voyageBag: { any } = {}
	local toolGui = playerGui:WaitForChild("VS05_ToolHUD", 15) :: ScreenGui?
	local rodSlotBtn: TextButton? = nil
	local rodSlotStroke: UIStroke? = nil
	local mobileCastBtn: TextButton? = nil
	local mobileCastLbl: TextLabel? = nil
	local storeFishBtn: TextButton? = nil

	local function overSeaWater(worldPos: Vector3): boolean
		local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
		local lp = shipHorizCF:PointToObjectSpace(worldPos)
		return not ShipFrame.IsInsideHull2D(lp, 4.0)
	end

	local function findSeaAimWaterPos(power: number?): Vector3?
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local shipRoot = ShipFrame.GetShipRoot()
		if not (hrp and shipRoot) then
			return nil
		end
		local shipHorizCF = ShipFrame.GetShipHorizCF(shipRoot)
		local charLocal = shipHorizCF:PointToObjectSpace(hrp.Position)
		local pwr = math.clamp(power or 0.5, 0, 1)
		local targetDist = FishingConfig.Cast.MinDistance + (FishingConfig.Cast.MaxDistance - FishingConfig.Cast.MinDistance) * pwr

		local cam = Workspace.CurrentCamera
		local aimDir = hrp.CFrame.LookVector
		if cam then
			local look = cam.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			if flatLook.Magnitude > 0.05 then
				aimDir = flatLook.Unit
			end
		end
		local dirLocal = shipHorizCF:VectorToObjectSpace(aimDir)
		local flatDir = Vector3.new(dirLocal.X, 0, dirLocal.Z)
		flatDir = if flatDir.Magnitude > 1e-3 then flatDir.Unit else -Vector3.zAxis

		local baseFlat = Vector3.new(charLocal.X, 0, charLocal.Z)
		local cand = baseFlat + flatDir * targetDist
		if ShipFrame.IsInsideHull2D(cand, 4.0) then
			-- Push outward past hull beam so player can cast cleanly over railing
			local sideSign = if math.abs(flatDir.X) > 0.15 then math.sign(flatDir.X) else (if charLocal.X >= 0 then 1 else -1)
			cand = Vector3.new(sideSign * 34, 0, charLocal.Z) + flatDir * math.max(8, targetDist * 0.5)
		end
		return shipHorizCF:PointToWorldSpace(Vector3.new(cand.X, 0, cand.Z))
	end

	local core = FishingClientCore.Start({
		IsLobby = false,
		ActionRemoteName = Net.Events.STS_FishingAction,
		FXFolderName = "FishingFX",
		UseShipSpace = true,
		EnableTouchDragCast = true,
		OverWater = overSeaWater,
		FindAimWaterPos = findSeaAimWaterPos,
		CanAcceptInput = function(): boolean
			return localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
		end,
		OnRenderFrame = function(myRod: any?, isCharging: boolean)
			if mobileCastBtn then
				local showMobile = Device.now() == "Touch" and myRod ~= nil and localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod" and not UIManager.IsAnyModalOpen()
				mobileCastBtn.Visible = showMobile
				if showMobile and mobileCastLbl then
					mobileCastLbl.Text = if myRod.phase == "Reel" then "TAP!" elseif isCharging then "RELEASE" else "CAST"
				end
			end
		end,
	})

	local function isDockedPhase(): boolean
		local ph = tostring(Workspace:GetAttribute("VS08_VoyagePhase") or "")
		return ph == "PORT_PITSTOP" or ph == "ARRIVED"
	end

	if toolGui then
		local activeBar = toolGui:FindFirstChild("ActiveToolBar")
		local slot2Card = toolGui:FindFirstChild("WeaponSlotCard")
		local existingBag = toolGui:FindFirstChild("FishBagCard") :: TextButton?

		local function applyHotbarLayout()
			local rodCard = rodSlotBtn or toolGui:FindFirstChild("RodSlotCard")
			local bagCard = existingBag or toolGui:FindFirstChild("FishBagCard")
			local slotsCfg = UITheme.Layout.Hotbar.Slots
			local preset = if CameraInputController.GetDisplaySize() == "Compact" then slotsCfg.Compact else slotsCfg.Regular
			if activeBar and activeBar:IsA("GuiObject") and activeBar:GetAttribute("CustomLayout") ~= true then
				activeBar.Size = preset.Tool.Size
				activeBar.Position = preset.Tool.Pos
			end
			if slot2Card and slot2Card:IsA("GuiObject") and slot2Card:GetAttribute("CustomLayout") ~= true then
				slot2Card.Size = preset.Weapon.Size
				slot2Card.Position = preset.Weapon.Pos
			end
			if rodCard and rodCard:IsA("GuiObject") and rodCard:GetAttribute("CustomLayout") ~= true then
				rodCard.Size = preset.Rod.Size
				rodCard.Position = preset.Rod.Pos
			end
			if bagCard and bagCard:IsA("GuiObject") and bagCard:GetAttribute("CustomLayout") ~= true then
				bagCard.Size = preset.FishBag.Size
				bagCard.Position = preset.FishBag.Pos
			end
		end

		CameraInputController.OnDisplaySizeChanged:Connect(applyHotbarLayout)
		applyHotbarLayout()

		local existingRod = toolGui:WaitForChild("RodSlotCard", 10) :: TextButton?
		local existingRodStroke = if existingRod then existingRod:WaitForChild("Stroke", 10) :: UIStroke? else nil
		if existingRod and existingRodStroke then
			rodSlotBtn = existingRod
			rodSlotStroke = existingRodStroke
			local isRodInit = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
			existingRodStroke.Color = if isRodInit then UITheme.Colors.GlossGreen else UITheme.Colors.OutlineBlack
			existingRodStroke.Thickness = if isRodInit then 4 else 3
			existingRod.Activated:Connect(function()
				local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
				slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
			end)
		end

		local bagBtn = toolGui:WaitForChild("FishBagCard", 10) :: TextButton?
		local st = if bagBtn then bagBtn:WaitForChild("Stroke", 10) :: UIStroke? else nil
		local face = if bagBtn then bagBtn:WaitForChild("Face", 10) :: Frame? else nil
		local countLbl = if face then face:WaitForChild("CountLabel", 10) :: TextLabel? else nil
		local statusLbl = if face then face:WaitForChild("StatusLabel", 10) :: TextLabel? else nil
		if bagBtn and st and face and countLbl and statusLbl then
			existingBag = bagBtn

			local function refreshFishBagCard()
				local banked = isDockedPhase()
				local cnt = if banked
					then (tonumber(localPlayer:GetAttribute("STS_FishCount")) or 0)
					else (tonumber(localPlayer:GetAttribute("STS_VoyageFishCount")) or #_voyageBag)
				countLbl.Text = string.format("BAG: %d", cnt)
				if banked then
					st.Color = UITheme.Colors.GlossGreen
					face.BackgroundColor3 = Color3.fromRGB(16, 48, 30)
					countLbl.TextColor3 = Color3.fromRGB(142, 250, 178)
					statusLbl.TextColor3 = Color3.fromRGB(110, 238, 150)
					statusLbl.Text = "BANKED"
				else
					st.Color = Color3.fromRGB(255, 190, 48)
					face.BackgroundColor3 = Color3.fromRGB(42, 30, 14)
					countLbl.TextColor3 = Color3.fromRGB(255, 214, 86)
					statusLbl.TextColor3 = Color3.fromRGB(255, 190, 48)
					statusLbl.Text = "UNSECURED"
				end
			end
			localPlayer:GetAttributeChangedSignal("STS_VoyageFishCount"):Connect(refreshFishBagCard)
			localPlayer:GetAttributeChangedSignal("STS_FishCount"):Connect(refreshFishBagCard)
			Workspace:GetAttributeChangedSignal("VS08_VoyagePhase"):Connect(refreshFishBagCard)
			refreshFishBagCard()

			bagBtn.Activated:Connect(function()
				BagUI.openBag()
			end)
		end
		applyHotbarLayout()

		local existingCast = toolGui:WaitForChild("MobileCastButton", 10) :: TextButton?
		if existingCast then
			mobileCastBtn = existingCast
			mobileCastLbl = existingCast:WaitForChild("Label", 10) :: TextLabel?
			core.BindCastButton(existingCast)
		end

		local sBtn = toolGui:WaitForChild("StoreHeldFishButton", 10) :: TextButton?
		if sBtn then
			sBtn.Visible = localPlayer:GetAttribute("VS06_ActiveSlot") == "Fish"
			sBtn.Activated:Connect(function()
				actionRemote:FireServer("StoreFish")
			end)
			storeFishBtn = sBtn
		end

		localPlayer:GetAttributeChangedSignal("STS_FishDrawerToggle"):Connect(function()
			BagUI.openBag()
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then
			return
		end
		if input.KeyCode == Enum.KeyCode.DPadLeft then
			if not UIManager.IsAnyModalOpen()
				and UserInputService:GetFocusedTextBox() == nil
				and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true
				and localPlayer:GetAttribute("VS07_InLifeboat") ~= true
				and localPlayer:GetAttribute("VS07_CutsceneActive") ~= true then
				BagUI.openBag()
			end
			return
		elseif input.KeyCode == Enum.KeyCode.DPadRight then
			if not UIManager.IsAnyModalOpen()
				and UserInputService:GetFocusedTextBox() == nil
				and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true
				and localPlayer:GetAttribute("VS07_InLifeboat") ~= true
				and localPlayer:GetAttribute("VS07_CutsceneActive") ~= true then
				local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
				slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
			end
			return
		elseif input.KeyCode == Enum.KeyCode.DPadUp and localPlayer:GetAttribute("VS06_ActiveSlot") == "Fish" then
			if not UIManager.IsAnyModalOpen()
				and UserInputService:GetFocusedTextBox() == nil
				and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true
				and localPlayer:GetAttribute("VS07_InLifeboat") ~= true
				and localPlayer:GetAttribute("VS07_CutsceneActive") ~= true then
				actionRemote:FireServer("StoreFish")
			end
			return
		end
		if localPlayer:GetAttribute("VS06_ActiveSlot") == "Fish" then
			if UIManager.IsAnyModalOpen()
				or UserInputService:GetFocusedTextBox() ~= nil
				or localPlayer:GetAttribute("VS02_IsHelmsman") == true
				or localPlayer:GetAttribute("VS07_InLifeboat") == true
				or localPlayer:GetAttribute("VS07_CutsceneActive") == true then
				return
			end
			if input.KeyCode == Enum.KeyCode.One then
				slotRemote:FireServer("Tool")
				return
			elseif input.KeyCode == Enum.KeyCode.Two then
				slotRemote:FireServer("Weapon")
				return
			elseif input.KeyCode == Enum.KeyCode.Three then
				slotRemote:FireServer("Rod")
				return
			elseif input.KeyCode == Enum.KeyCode.E then
				actionRemote:FireServer("StoreFish")
				return
			end
		end
		if input.KeyCode == Enum.KeyCode.Three then
			if UIManager.IsAnyModalOpen()
				or UserInputService:GetFocusedTextBox() ~= nil
				or localPlayer:GetAttribute("VS02_IsHelmsman") == true
				or localPlayer:GetAttribute("VS07_InLifeboat") == true
				or localPlayer:GetAttribute("VS07_CutsceneActive") == true then
				return
			end
			local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
			slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
		end
	end)

	local wasRodSlot = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
	localPlayer:GetAttributeChangedSignal("VS06_ActiveSlot"):Connect(function()
		local slot = localPlayer:GetAttribute("VS06_ActiveSlot")
		local isRod = slot == "Rod"
		if storeFishBtn then
			storeFishBtn.Visible = slot == "Fish"
		end
		if rodSlotStroke then
			rodSlotStroke.Color = if isRod then UITheme.Colors.GlossGreen else UITheme.Colors.OutlineBlack
			rodSlotStroke.Thickness = if isRod then 4 else 3
		end
		if not isRod then
			core.CancelLocal(wasRodSlot and slot ~= "Fish")
		else
			core.StopDefaultToolNone(localPlayer.Character)
		end
		wasRodSlot = isRod
	end)

	localPlayer:GetAttributeChangedSignal("VS06_Bracing"):Connect(function()
		if localPlayer:GetAttribute("VS06_Bracing") == true then
			core.CancelLocal(true)
		end
	end)

	ClientState.OnChanged("FloodMoveMode", function(mode: any)
		if mode == "SWIM" then
			core.CancelLocal(true)
		end
	end)

	localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(function()
		if localPlayer:GetAttribute("VS02_IsHelmsman") == true then
			core.CancelLocal(false)
		end
	end)

	bagSyncRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		_voyageBag = if type(payload.Bag) == "table" then payload.Bag else {}
		BagUI.updateVoyageBag(_voyageBag)
	end)
end

return Controller
