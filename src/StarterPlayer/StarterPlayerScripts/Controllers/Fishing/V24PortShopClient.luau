--!strict
-- V24PortShopClient (V2.4A): Minimal Chunky Stud RunUpgrades & PortDecisionBar
-- bound inside VS05_ToolHUD (mobile-safe 667x375), wired to STS_PortPitstopAction & BagUI.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local GuiService = game:GetService("GuiService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local StateSchema = require(Core:WaitForChild("StateSchema"))
	local BagUI = require(Shared:WaitForChild("Fishing"):WaitForChild("BagUI"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local profSyncRemote = remotes:WaitForChild("STS_ProfileFishingSync", 15) :: RemoteEvent?

	local portHudInst = playerGui:WaitForChild("STS_PortHUD", 15)
	if not (portHudInst and portHudInst:IsA("ScreenGui")) then
		warn("[V24PortShopClient] Missing STS_PortHUD in StarterGui; aborting.")
		return
	end
	local portHud = portHudInst
	UIManager.RegisterScreenGui(portHud)

	local _coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0

	local function showFeedback(lbl: TextLabel, msg: string, ok: boolean)
		lbl.TextColor3 = if ok then UITheme.Colors.GlossGreen else UITheme.Colors.GlossRed
		lbl.Text = msg
	end

	local pitstopEvent = remotes:WaitForChild("STS_PortPitstopEvent", 15) :: RemoteEvent?
	local pitstopFunc = remotes:WaitForChild("STS_PortPitstopAction", 15) :: RemoteFunction?

	local upgradesModal = portHud:WaitForChild("RunUpgradesModal") :: Frame
	local upgSub = upgradesModal:WaitForChild("SubHeader") :: TextLabel
	local upgCloseBtn = upgradesModal:WaitForChild("Btn_Close") :: TextButton
	local upgFeedback = upgradesModal:WaitForChild("Feedback") :: TextLabel
	local upgList = upgradesModal:WaitForChild("List") :: ScrollingFrame
	local upgRowTemplate = upgList:WaitForChild("RowTemplate") :: Frame
	upgRowTemplate.Visible = false

	local _firstUpgradeBtn: TextButton? = nil
	local _portStatusLocked = false
	local _buyingUpgrade = false
	local _overflowUnlockToken = 0

	local function closeUpgradesModal()
		upgradesModal.Visible = false
		UIManager.NotifyModalClosed("RunUpgradesModal")
		UIManager.ClearModalFocus()
	end

	upgCloseBtn.Activated:Connect(function()
		Sfx.play("ui_click", nil, 0.06)
		closeUpgradesModal()
	end)

	local UPGRADE_DEFS = {
		{ Id = "HullRepair", Name = "Hull Repair (+40% HP)", Desc = "Drains 40% floodwater immediately", Cost = 120, Attr = "" },
		{ Id = "ReinforcedHull", Name = "Reinforced Hull (+25% MaxHP)", Desc = "Reduces breach inflow by 25% for this run", Cost = 220, Attr = "STS_RunUpgrade_ReinforcedHull" },
	}

	local function resolvePurchaseErrorText(res: any, fallbackMissing: number?): string
		local status = if type(res) == "table" then res.Status else nil
		local PStatus = StateSchema.PortPurchaseStatus
		if status == PStatus.INSUFFICIENT_FUNDS then
			local missing = math.max(1, math.floor(tonumber(res.MissingCoins) or fallbackMissing or 1))
			return Localization.T("PORT_UPG_NEED_COINS", missing)
		elseif type(res) == "table" and res.Reason == "HULL_ALREADY_DRY" then
			return Localization.T("PORT_UPG_HULL_DRY")
		elseif status == PStatus.ALREADY_OWNED then
			return Localization.T("PORT_UPG_ALREADY_OWNED")
		elseif status == PStatus.MAX_LEVEL then
			return Localization.T("PORT_UPG_MAX_LEVEL")
		elseif status == PStatus.INVALID_PHASE then
			return Localization.T("PORT_UPG_INVALID_PHASE")
		elseif status == PStatus.IN_FLIGHT then
			return Localization.T("PORT_UPG_IN_FLIGHT")
		end
		return Localization.T("PORT_UPG_FAILED")
	end

	local function refreshUpgrades()
		_firstUpgradeBtn = nil
		for _, ch in ipairs(upgList:GetChildren()) do
			if (ch:IsA("Frame") or ch:IsA("TextButton")) and ch ~= upgRowTemplate then
				ch:Destroy()
			end
		end
		local sec = math.max(1, math.floor(tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1))
		local finalSector = (sec >= 3)
		upgSub.Text = string.format("Your Coins: %d • Sector %d • Active until Cash Out / Sink", _coins, sec)
		for idx, u in ipairs(UPGRADE_DEFS) do
			local active = u.Attr ~= "" and Workspace:GetAttribute(u.Attr) == true
			local cost = u.Cost * sec
			local row = upgRowTemplate:Clone()
			row.Name = "UpgradeRow_" .. u.Id
			row.LayoutOrder = idx
			row.Visible = true
			row.Parent = upgList

			local lbl = row:WaitForChild("NameLabel") :: TextLabel
			lbl.TextColor3 = if active then UITheme.Colors.GlossGreen else UITheme.Colors.White
			lbl.Text = u.Name

			local desc = row:WaitForChild("DescLabel") :: TextLabel
			desc.Text = u.Desc

			local btn = row:WaitForChild("BuyBtn") :: TextButton
			if not _firstUpgradeBtn and not finalSector then
				_firstUpgradeBtn = btn
			end
			if active then
				btn.Text = "ACTIVE"
				btn.BackgroundColor3 = UITheme.Colors.GlossGreenBot
				btn.AutoButtonColor = false
				btn.Activated:Connect(function()
					showFeedback(upgFeedback, Localization.T("PORT_UPG_ALREADY_OWNED"), false)
				end)
			elseif finalSector then
				btn.Text = "FINAL SECTOR"
				btn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
				btn.TextColor3 = Color3.fromRGB(165, 172, 186)
				btn.AutoButtonColor = false
				btn.Active = false
				btn.Interactable = false
				btn.Selectable = false
			else
				local canAfford = _coins >= cost
				if canAfford then
					btn.Text = string.format("BUY %dc", cost)
					btn.BackgroundColor3 = UITheme.Colors.GlossGreen
					btn.TextColor3 = UITheme.Colors.White
				else
					btn.Text = string.format("%d c", cost)
					btn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
					btn.TextColor3 = Color3.fromRGB(165, 172, 186)
					btn.AutoButtonColor = false
				end
				btn.Activated:Connect(function()
					if not pitstopFunc or _buyingUpgrade then return end
					if _coins < cost then
						Sfx.play("ui_click", nil, 0.06)
						showFeedback(upgFeedback, Localization.T("PORT_UPG_NEED_COINS", math.max(1, cost - _coins)), false)
						return
					end
					_buyingUpgrade = true
					Sfx.play("ui_click", nil, 0.08)
					local ok, res = pcall(function()
						return pitstopFunc:InvokeServer("BuyUpgrade", u.Id)
					end)
					_buyingUpgrade = false
					if ok and type(res) == "table" and (res.Ok or res.Status == StateSchema.PortPurchaseStatus.OK) then
						showFeedback(upgFeedback, Localization.T("PORT_UPG_PURCHASED", u.Name), true)
						refreshUpgrades()
					else
						showFeedback(upgFeedback, resolvePurchaseErrorText(res, math.max(1, cost - _coins)), false)
					end
				end)
			end
		end
		if upgradesModal.Visible and CameraInputController.IsGamepadInput() then
			local sel = GuiService.SelectedObject
			if sel == nil or not sel:IsDescendantOf(upgradesModal) then
				UIManager.FocusModal(_firstUpgradeBtn or upgCloseBtn)
			end
		end
	end

	-- Compact Port Decision Bar (bound from StarterGui.STS_PortHUD)
	local portBar = portHud:WaitForChild("PortDecisionBar") :: Frame
	portBar.Visible = false
	local pbStatus = portBar:WaitForChild("Status") :: TextLabel
	local sailBtn = portBar:WaitForChild("Btn_SailDeeper") :: TextButton
	local cashBtn = portBar:WaitForChild("Btn_CashOut") :: TextButton

	local _decisionInFlight = false
	sailBtn.Activated:Connect(function()
		if not pitstopFunc or _decisionInFlight then return end
		_decisionInFlight = true
		Sfx.play("ui_click", nil, 0.08)
		local ok, res = pcall(function()
			return pitstopFunc:InvokeServer("ChooseDecision", "SAIL_DEEPER")
		end)
		_decisionInFlight = false
		if ok and type(res) == "table" and res.Ok then
			_overflowUnlockToken += 1
			_portStatusLocked = true
			pbStatus.TextColor3 = UITheme.Colors.GlossGreen
			pbStatus.Text = Localization.T("PORT_CHECKPOINT_READY")
		elseif ok and type(res) == "table" and res.Reason == "OVERFLOW_SELL_FIRST" then
			_overflowUnlockToken += 1
			local tok = _overflowUnlockToken
			_portStatusLocked = true
			pbStatus.TextColor3 = UITheme.Colors.GlossRed
			pbStatus.Text = Localization.T("PORT_OVERFLOW_SELL_FIRST")
			task.delay(2.5, function()
				if _overflowUnlockToken == tok and Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
					_portStatusLocked = false
				end
			end)
		elseif ok and type(res) == "table" and res.Reason == "BANKING_IN_PROGRESS" then
			_overflowUnlockToken += 1
			local tok = _overflowUnlockToken
			_portStatusLocked = true
			pbStatus.TextColor3 = UITheme.Colors.GoldTrim
			pbStatus.Text = Localization.T("PORT_BANKING_WAIT")
			task.delay(2.0, function()
				if _overflowUnlockToken == tok and Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
					_portStatusLocked = false
				end
			end)
		elseif ok and type(res) == "table" and res.Reason == "BANK_FAILED_RETRY" then
			_overflowUnlockToken += 1
			local tok = _overflowUnlockToken
			_portStatusLocked = true
			pbStatus.TextColor3 = UITheme.Colors.GlossRed
			pbStatus.Text = "BANKING FAILED — PLEASE RETRY!"
			task.delay(2.5, function()
				if _overflowUnlockToken == tok and Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
					_portStatusLocked = false
				end
			end)
		end
	end)

	cashBtn.Activated:Connect(function()
		if not pitstopFunc or _decisionInFlight then return end
		_decisionInFlight = true
		Sfx.play("ui_click", nil, 0.08)
		local ok, res = pcall(function()
			return pitstopFunc:InvokeServer("ChooseDecision", "CASH_OUT")
		end)
		_decisionInFlight = false
		if ok and type(res) == "table" and res.Ok then
			_overflowUnlockToken += 1
			_portStatusLocked = true
			pbStatus.TextColor3 = UITheme.Colors.GoldTrim
			pbStatus.Text = Localization.T("PORT_CASHING_OUT")
		end
	end)

	UIManager.RegisterModal("RunUpgradesModal", function()
		upgradesModal.Visible = false
		UIManager.ClearModalFocus()
	end)

	local function openFishMerchant()
		if upgradesModal.Visible then
			closeUpgradesModal()
		end
		BagUI.openMerchantTalk()
	end

	local function openRodShop()
		if upgradesModal.Visible then
			closeUpgradesModal()
		end
		BagUI.openRods()
	end

	local function openUpgrades()
		if not UIManager.NotifyModalOpened("RunUpgradesModal") then
			return
		end
		BagUI.closeAll()
		refreshUpgrades()
		upgradesModal.Visible = true
		UIManager.FocusModal(_firstUpgradeBtn or upgCloseBtn)
	end

	if pitstopEvent then
		pitstopEvent.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then return end
			if payload.Action == "OpenMerchant" then
				openFishMerchant()
			elseif payload.Action == "OpenRodShop" then
				openRodShop()
			elseif payload.Action == "OpenUpgrades" then
				openUpgrades()
			elseif payload.Action == "PortOpened" or payload.Action == "OpenDecision" then
				if payload.Action == "PortOpened" then
					_portStatusLocked = false
				end
				local sec = tonumber(payload.Sector) or 1
				local canDeep = (sec < 3) and (payload.CanSailDeeper ~= false)
				sailBtn.Visible = canDeep
				cashBtn.Visible = true
				if not canDeep then
					cashBtn.Size = UDim2.new(1, -20, 0, 34)
					cashBtn.Position = UDim2.fromOffset(10, 30)
				else
					cashBtn.Size = UDim2.new(0.5, -14, 0, 34)
					cashBtn.Position = UDim2.new(0.5, 4, 0, 30)
					sailBtn.Text = string.format("SAIL DEEPER (S%d)", sec + 1)
				end
				portBar.Visible = true
				if not UIManager.IsAnyModalOpen() then
					UIManager.FocusModal(if canDeep then sailBtn else cashBtn)
				end
			elseif payload.Action == "PortTimer" then
				local secLeft = tonumber(payload.SecondsLeft) or 0
				if not _portStatusLocked then
					pbStatus.TextColor3 = UITheme.Colors.GoldTrim
					pbStatus.Text = Localization.T("PORT_CHECKPOINT_TIMER", secLeft)
				end
			elseif payload.Action == "CashOutConfirmed" then
				_overflowUnlockToken += 1
				_portStatusLocked = true
				pbStatus.TextColor3 = UITheme.Colors.GlossGreen
				pbStatus.Text = Localization.T("PORT_CASHOUT_CONFIRMED")
			elseif payload.Action == "CashOutFailed" then
				_overflowUnlockToken += 1
				local tok = _overflowUnlockToken
				_portStatusLocked = false
				pbStatus.TextColor3 = UITheme.Colors.GlossRed
				pbStatus.Text = "CASH-OUT FAILED — RETURNED TO DECK!"
				sailBtn.Visible = false
				cashBtn.Visible = false
				if GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(portBar) then
					UIManager.ClearModalFocus()
				end
				portBar.Visible = true
				task.delay(3.5, function()
					if _overflowUnlockToken ~= tok then
						return
					end
					local sec = tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1
					if Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
						sailBtn.Visible = (sec < 3)
						cashBtn.Visible = true
					else
						portBar.Visible = false
						sailBtn.Visible = true
						cashBtn.Visible = true
					end
				end)
			end
		end)
	end

	Workspace:GetAttributeChangedSignal("VS08_VoyagePhase"):Connect(function()
		if Workspace:GetAttribute("VS08_VoyagePhase") ~= "PORT_PITSTOP" then
			_overflowUnlockToken += 1
			_portStatusLocked = false
			local hadFocus = upgradesModal.Visible or (GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(portBar))
			portBar.Visible = false
			if upgradesModal.Visible then
				closeUpgradesModal()
			elseif hadFocus then
				UIManager.ClearModalFocus()
			end
			BagUI.closeAll()
		end
	end)

	localPlayer:GetAttributeChangedSignal("STS_OpenFishMerchant"):Connect(openFishMerchant)
	localPlayer:GetAttributeChangedSignal("STS_OpenRodShop"):Connect(openRodShop)

	localPlayer:GetAttributeChangedSignal("STS_Coins"):Connect(function()
		_coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or _coins
		if upgradesModal.Visible then refreshUpgrades() end
	end)

	if profSyncRemote then
		profSyncRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then return end
			if type(payload.Coins) == "number" then _coins = payload.Coins end
			if upgradesModal.Visible then refreshUpgrades() end
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.Escape then
			if upgradesModal.Visible then
				closeUpgradesModal()
			end
		end
	end)

end

return Controller
