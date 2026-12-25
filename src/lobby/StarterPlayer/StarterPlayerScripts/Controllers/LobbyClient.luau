--!strict
-- LobbyClient (VS-10B Soft Launch):
--   * Registers VS09_LobbyHUD with UIManager (DeviceSafeInsets + 1920x1080 UIScale).
--   * Full EN/ID localization via Localization.luau.
--   * 6-Item Mini Coin Shop Modal (Buy & Equip via VS10_ShopAction) + Stand_Shop prompt.
--   * Persistent CodeModal with zero leaked promo codes.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local GuiService = game:GetService("GuiService")
	local HttpService = game:GetService("HttpService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local SocialService = game:GetService("SocialService")
	local TweenService = game:GetService("TweenService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local CameraInputController = require(Shared:WaitForChild("Core"):WaitForChild("CameraInputController"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local MonetizationConfig = require(Shared:WaitForChild("Config"):WaitForChild("MonetizationConfig"))
	local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local ShopCatalog = require(Shared:WaitForChild("Config"):WaitForChild("ShopCatalog"))
	local UIButtonFX = require(Shared:WaitForChild("UI"):WaitForChild("UIButtonFX"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")

	local partyRemote = remotes:WaitForChild("VS09_PartyAction") :: RemoteEvent
	local queueRemote = remotes:WaitForChild("VS09_BerthQueue") :: RemoteEvent
	local rejoinRemote = remotes:WaitForChild("VS09_RejoinVoyage") :: RemoteEvent
	local codeRemote = remotes:WaitForChild("VS09_RedeemCode") :: RemoteEvent
	local shopRemote = remotes:WaitForChild("VS10_ShopAction") :: RemoteEvent
	local monetRemote = remotes:WaitForChild("VS10_MonetizationAction") :: RemoteEvent

	local hudInst = playerGui:WaitForChild("VS09_LobbyHUD", 15)
	if not (hudInst and hudInst:IsA("ScreenGui")) then
		warn("[LobbyClient] Missing VS09_LobbyHUD; aborting UI bind.")
		return
	end
	local hud = hudInst
	hud.IgnoreGuiInset = false
	UIManager.RegisterScreenGui(hud)

	local function reqChild(parent: Instance, name: string): Instance?
		local found = parent:WaitForChild(name, 10)
		if not found then
			warn(string.format("[LobbyClient] Timed out waiting for %s.%s", parent.Name, name))
		end
		return found
	end

	local coinsBadge = reqChild(hud, "CoinsBadge") :: Frame?
	local coinsBadgeLbl = if coinsBadge then reqChild(coinsBadge, "CoinsLabel") :: TextLabel? else nil

	local roomPanel = reqChild(hud, "RoomPanel") :: Frame?
	local roomScale = if roomPanel then roomPanel:FindFirstChildOfClass("UIScale") :: UIScale? else nil
	local roomTitle = if roomPanel then reqChild(roomPanel, "RoomTitle") :: TextLabel? else nil
	local membersLbl = if roomPanel then reqChild(roomPanel, "MembersList") :: TextLabel? else nil
	local lockBtn = if roomPanel then reqChild(roomPanel, "Btn_LockParty") :: TextButton? else nil
	local diffBtn = if roomPanel then reqChild(roomPanel, "Btn_Difficulty") :: TextButton? else nil
	local maxBtn = if roomPanel then reqChild(roomPanel, "Btn_MaxPlayers") :: TextButton? else nil
	local inviteBtn = if roomPanel then reqChild(roomPanel, "Btn_Invite") :: TextButton? else nil
	local departBtn = if roomPanel then reqChild(roomPanel, "Btn_DepartNow") :: TextButton? else nil
	local leaveBtn = if roomPanel then reqChild(roomPanel, "Btn_Leave") :: TextButton? else nil

	local shortcuts = reqChild(hud, "LobbyShortcuts") :: Frame?
	local quickPlayBtn = if shortcuts then reqChild(shortcuts, "Btn_QuickPlay") :: TextButton? else nil
	local soloShortcutBtn = if shortcuts then reqChild(shortcuts, "Btn_SoloChallenge") :: TextButton? else nil
	local shopShortcutBtn = if shortcuts then reqChild(shortcuts, "Btn_Shop") :: TextButton? else nil

	local soloModal = reqChild(hud, "SoloConfirmModal") :: Frame?
	local soloTitleLbl = if soloModal then reqChild(soloModal, "Title") :: TextLabel? else nil
	local soloDescLbl = if soloModal then reqChild(soloModal, "Desc") :: TextLabel? else nil
	local confirmSoloBtn = if soloModal then reqChild(soloModal, "Btn_ConfirmSolo") :: TextButton? else nil
	local cancelSoloBtn = if soloModal then reqChild(soloModal, "Btn_CancelSolo") :: TextButton? else nil

	local shopModal = reqChild(hud, "MiniShopModal") :: Frame?
	local shopTitleLbl = if shopModal then reqChild(shopModal, "ShopTitle") :: TextLabel? else nil
	local shopCoinsLbl = if shopModal then reqChild(shopModal, "CoinsLabel") :: TextLabel? else nil
	local shopCloseBtn = if shopModal then reqChild(shopModal, "Btn_CloseShop") :: TextButton? else nil
	local shopItemList = if shopModal then reqChild(shopModal, "ItemList") :: ScrollingFrame? else nil
	local tabItemsBtn = if shopModal then shopModal:FindFirstChild("Btn_TabItems") :: TextButton? else nil
	local tabPassesBtn = if shopModal then shopModal:FindFirstChild("Btn_TabPasses") :: TextButton? else nil
	local shopTab: "Items" | "Passes" = "Items"

	local statusToast = reqChild(hud, "StatusToast") :: Frame?
	local statusText = if statusToast then reqChild(statusToast, "StatusText") :: TextLabel? else nil

	local invToast = reqChild(hud, "InviteToast") :: Frame?
	local invText = if invToast then reqChild(invToast, "InviteText") :: TextLabel? else nil
	local invAccept = if invToast then reqChild(invToast, "Btn_Accept") :: TextButton? else nil
	local invDecline = if invToast then reqChild(invToast, "Btn_Decline") :: TextButton? else nil

	local rejoinBanner = reqChild(hud, "RejoinBanner") :: Frame?
	local rejoinBtn = if rejoinBanner then reqChild(rejoinBanner, "Btn_Rejoin") :: TextButton? else nil
	local dismissRejoinBtn = if rejoinBanner then reqChild(rejoinBanner, "Btn_Dismiss") :: TextButton? else nil

	local codeModal = reqChild(hud, "CodeModal") :: Frame?
	local codeInput = if codeModal then reqChild(codeModal, "CodeInput") :: TextBox? else nil
	local codeVerify = if codeModal then reqChild(codeModal, "Btn_VerifyGroup") :: TextButton? else nil
	local codeSubmit = if codeModal then reqChild(codeModal, "Btn_Submit") :: TextButton? else nil
	local codeClose = if codeModal then reqChild(codeModal, "Btn_Close") :: TextButton? else nil
	local codeStatus = if codeModal then reqChild(codeModal, "StatusText") :: TextLabel? else nil

	local invModal = reqChild(hud, "CrewInviteModal") :: Frame?
	local invScroll = if invModal then reqChild(invModal, "PlayerList") :: ScrollingFrame? else nil
	local invFriendsBtn = if invModal then reqChild(invModal, "Btn_RobloxFriends") :: TextButton? else nil
	local invCloseBtn = if invModal then reqChild(invModal, "Btn_CloseInvite") :: TextButton? else nil

	local rolesModal = reqChild(hud, "RolesModal") :: Frame?
	local rolesCloseBtn = if rolesModal then reqChild(rolesModal, "Btn_CloseRoles") :: TextButton? else nil

	if not (
		coinsBadge and coinsBadgeLbl and roomPanel and roomTitle and membersLbl
		and lockBtn and diffBtn and maxBtn and inviteBtn and departBtn and leaveBtn
		and shortcuts and quickPlayBtn and soloShortcutBtn and shopShortcutBtn
		and soloModal and soloTitleLbl and soloDescLbl and confirmSoloBtn and cancelSoloBtn
		and shopModal and shopTitleLbl and shopCoinsLbl and shopCloseBtn and shopItemList
		and statusToast and statusText and invToast and invText and invAccept and invDecline
		and rejoinBanner and rejoinBtn and dismissRejoinBtn
		and codeModal and codeInput and codeVerify and codeSubmit and codeClose and codeStatus
		and invModal and invScroll and invFriendsBtn and invCloseBtn
		and rolesModal and rolesCloseBtn
	) then
		warn("[LobbyClient] Incomplete VS09_LobbyHUD hierarchy; aborting UI bind.")
		return
	end

	local GOLD_COLOR = Color3.fromRGB(240, 170, 20)
	local GREEN_COLOR = Color3.fromRGB(46, 174, 96)
	local BLUE_COLOR = Color3.fromRGB(20, 125, 240)
	local OUTLINE_COLOR = Color3.fromRGB(18, 18, 18)

	local currentDiffIdx = 1
	local currentMaxPlayers = PlaceConfig.MaxPartySize
	local currentKind = "QuickJoin"
	local isLocked = false
	local isCaptain = true
	local pendingInvite = false

	local function bindStudMotion(btn: TextButton)
		UIButtonFX.BindStudMotion(btn, { CheckActive = true })
	end

	for _, b in ipairs({
		lockBtn, diffBtn, maxBtn, inviteBtn, departBtn, leaveBtn,
		quickPlayBtn, soloShortcutBtn, shopShortcutBtn, confirmSoloBtn, cancelSoloBtn,
		shopCloseBtn, invAccept, invDecline, rejoinBtn, dismissRejoinBtn,
		codeVerify, codeSubmit, codeClose, invFriendsBtn, invCloseBtn, rolesCloseBtn,
	}) do
		bindStudMotion(b)
	end

	local function popShow(frame: Frame, sc: UIScale?)
		local wasVisible = frame.Visible
		frame.Visible = true
		if not wasVisible and sc and not GuiService.ReducedMotionEnabled then
			sc.Scale = 0.86
			TweenService:Create(sc, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		elseif sc then
			sc.Scale = 1
		end
	end

	local _roomPanelWanted = false
	local _inviteToastWanted = false

	local function syncLobbyFishingHudVisibility()
		local fishHud = playerGui:FindFirstChild("STS_LobbyFishingHUD")
		if fishHud and fishHud:IsA("ScreenGui") then
			fishHud.Enabled = not roomPanel.Visible and not UIManager.IsAnyModalOpen()
		end
	end
	roomPanel:GetPropertyChangedSignal("Visible"):Connect(syncLobbyFishingHudVisibility)
	local _modalHidingOverlay = false
	UIManager.OnModalStateChanged(function(isOpen: boolean)
		if isOpen then
			if not _modalHidingOverlay then
				_modalHidingOverlay = true
				_roomPanelWanted = roomPanel.Visible
				_inviteToastWanted = invToast.Visible
				roomPanel.Visible = false
				invToast.Visible = false
			end
		else
			_modalHidingOverlay = false
			roomPanel.Visible = _roomPanelWanted
			invToast.Visible = _inviteToastWanted
		end
		syncLobbyFishingHudVisibility()
	end)

	local function isEffectivelyVisible(obj: Instance, rootFrame: Instance): boolean
		local cur: Instance? = obj
		while cur do
			if cur:IsA("GuiObject") and not cur.Visible then
				return false
			end
			if cur == rootFrame then
				return true
			end
			cur = cur.Parent
		end
		return true
	end

	local function findPrimarySelectable(frame: Frame): GuiObject?
		for _, closeName in ipairs({ "Btn_Close", "Btn_CloseShop", "Btn_CloseInvite", "Btn_CloseRoles", "Btn_CancelSolo" }) do
			local closeBtn = frame:FindFirstChild(closeName, true)
			if closeBtn and closeBtn:IsA("GuiButton") and closeBtn.Selectable and closeBtn.Active and closeBtn.Interactable and isEffectivelyVisible(closeBtn, frame) then
				return closeBtn
			end
		end
		for _, desc in ipairs(frame:GetDescendants()) do
			if desc:IsA("GuiButton") and desc.Selectable and desc.Active and desc.Interactable and isEffectivelyVisible(desc, frame) then
				return desc
			end
		end
		return nil
	end

	local function openModal(id: string, frame: Frame)
		local wasOpen = UIManager.IsAnyModalOpen()
		local prevRoom = if not wasOpen and not _modalHidingOverlay then roomPanel.Visible else _roomPanelWanted
		local prevInv = if not wasOpen and not _modalHidingOverlay then invToast.Visible else _inviteToastWanted
		if not UIManager.NotifyModalOpened(id) then
			return
		end
		if not wasOpen then
			_modalHidingOverlay = true
			_roomPanelWanted = prevRoom
			_inviteToastWanted = prevInv
		end
		roomPanel.Visible = false
		invToast.Visible = false
		popShow(frame, frame:FindFirstChildOfClass("UIScale"))
		UIManager.FocusModal(findPrimarySelectable(frame))
	end

	local function closeModal(id: string, frame: Frame)
		frame.Visible = false
		UIManager.NotifyModalClosed(id)
		UIManager.ClearModalFocus()
		if not UIManager.IsAnyModalOpen() then
			_modalHidingOverlay = false
			roomPanel.Visible = _roomPanelWanted
			invToast.Visible = _inviteToastWanted
		end
		syncLobbyFishingHudVisibility()
	end

	UIManager.RegisterModal("CodeModal", function() closeModal("CodeModal", codeModal) end)
	UIManager.RegisterModal("CrewInviteModal", function() closeModal("CrewInviteModal", invModal) end)
	UIManager.RegisterModal("RolesModal", function() closeModal("RolesModal", rolesModal) end)
	UIManager.RegisterModal("SoloConfirmModal", function() closeModal("SoloConfirmModal", soloModal) end)
	UIManager.RegisterModal("MiniShopModal", function() closeModal("MiniShopModal", shopModal) end)

	local function showToast(msg: string, duration: number?)
		UIButtonFX.ShowToast(statusText, msg, nil, duration, statusToast)
	end

	local function getOwnedMap(): { [string]: boolean }
		local raw = localPlayer:GetAttribute("STS_OwnedItems")
		if type(raw) == "string" and raw ~= "" then
			local ok, parsed = pcall(function() return HttpService:JSONDecode(raw) end)
			if ok and type(parsed) == "table" then
				return parsed
			end
		end
		return {}
	end

	local function refreshCoinsDisplay()
		local c = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0
		local txt = Localization.T("LOBBY_COINS_BADGE", c)
		coinsBadgeLbl.Text = txt
		shopCoinsLbl.Text = txt
	end

	local function rebuildShopList()
		for _, c in ipairs(shopItemList:GetChildren()) do
			if c:IsA("Frame") and not string.find(c.Name, "^RowTemplate_") then c:Destroy() end
		end
		if tabItemsBtn and tabPassesBtn then
			tabItemsBtn.BackgroundColor3 = if shopTab == "Items" then BLUE_COLOR else Color3.fromRGB(48, 56, 78)
			tabPassesBtn.BackgroundColor3 = if shopTab == "Passes" then GOLD_COLOR else Color3.fromRGB(48, 56, 78)
			tabPassesBtn.TextColor3 = Color3.new(1, 1, 1)
		end

		local rowPassTpl = shopItemList:WaitForChild("RowTemplate_Pass") :: Frame
		local rowGearTpl = shopItemList:WaitForChild("RowTemplate_Gear") :: Frame
		local rowCosmTpl = shopItemList:WaitForChild("RowTemplate_Cosmetic") :: Frame

		if shopTab == "Passes" then
			local passOrder = { "TwoXCoinsXP", "MasterToolbelt", "VIPCaptain" }
			for idx, key in ipairs(passOrder) do
				local gp = MonetizationConfig.Gamepasses[key]
				local owned = localPlayer:GetAttribute(gp.AttributeName) == true
				local row = rowPassTpl:Clone()
				row.Name = "Pass_" .. key
				row.LayoutOrder = idx
				row.Visible = true
				row.Parent = shopItemList

				local tLbl = row:WaitForChild("TitleLabel") :: TextLabel
				tLbl.TextColor3 = GOLD_COLOR
				tLbl.Text = gp.DisplayName

				local dLbl = row:WaitForChild("DescLabel") :: TextLabel
				dLbl.Text = gp.Description

				local actBtn = row:WaitForChild("ActionBtn") :: TextButton
				if owned then
					actBtn.Text = "OWNED"
					actBtn.BackgroundColor3 = GREEN_COLOR
					actBtn.TextColor3 = Color3.new(1, 1, 1)
					actBtn.Active = false
					actBtn.Interactable = false
				else
					actBtn.Text = string.format("%d R$", gp.PriceRobux)
					actBtn.BackgroundColor3 = GOLD_COLOR
					actBtn.TextColor3 = Color3.new(1, 1, 1)
					actBtn.Activated:Connect(function()
						monetRemote:FireServer({ Action = "PromptGamePass", PassKey = key })
					end)
				end
			end

			local pack = MonetizationConfig.DevProducts.StarterCoinPack
			local row = rowPassTpl:Clone()
			row.Name = "Pack_StarterCoinPack"
			row.LayoutOrder = 10
			row.Visible = true
			row.Parent = shopItemList

			local tLbl = row:WaitForChild("TitleLabel") :: TextLabel
			tLbl.TextColor3 = Color3.new(1, 1, 1)
			tLbl.Text = pack.DisplayName

			local dLbl = row:WaitForChild("DescLabel") :: TextLabel
			dLbl.Text = pack.Description

			local actBtn = row:WaitForChild("ActionBtn") :: TextButton
			actBtn.Text = string.format("%d R$", pack.PriceRobux)
			actBtn.BackgroundColor3 = BLUE_COLOR
			actBtn.TextColor3 = Color3.new(1, 1, 1)
			actBtn.Activated:Connect(function()
				monetRemote:FireServer({ Action = "PromptProduct", ProductKey = "StarterCoinPack" })
			end)
			if shopModal.Visible and CameraInputController.IsGamepadInput() and (GuiService.SelectedObject == nil or not GuiService.SelectedObject:IsDescendantOf(shopModal)) then
				UIManager.FocusModal(findPrimarySelectable(shopModal))
			end
			return
		end
		local coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0
		local owned = getOwnedMap()
		local eqHat = tostring(localPlayer:GetAttribute("STS_EquippedHat") or "")
		local eqWep = tostring(localPlayer:GetAttribute("STS_EquippedWeapon") or "FlintlockPistol")
		local eqHorn = tostring(localPlayer:GetAttribute("STS_EquippedHorn") or "")

		for idx, item in ipairs(ShopCatalog.Items) do
			local isOwned = owned[item.Id] == true
			local isEquipped = (item.Category == "Hat" and eqHat == item.Id)
				or (item.Category == "Weapon" and eqWep == item.Id)
				or (item.Category == "Horn" and eqHorn == item.Id)

			local tpl = if item.Category == "Weapon" then rowGearTpl else rowCosmTpl
			local row = tpl:Clone()
			row.Name = "Item_" .. item.Id
			row.LayoutOrder = idx
			row.Visible = true
			row.Parent = shopItemList

			local titleLbl = row:WaitForChild("TitleLabel") :: TextLabel
			titleLbl.TextColor3 = Color3.new(1, 1, 1)
			titleLbl.Text = string.format("%s [%s]", item.DisplayName, string.upper(item.Category))

			local descLbl = row:WaitForChild("DescLabel") :: TextLabel
			descLbl.Text = item.Description

			local actBtn = row:WaitForChild("ActionBtn") :: TextButton
			if isEquipped then
				actBtn.Text = Localization.T("LOBBY_EQUIPPED")
				actBtn.BackgroundColor3 = GREEN_COLOR
				actBtn.TextColor3 = Color3.new(1, 1, 1)
				actBtn.Active = false
				actBtn.Interactable = false
			elseif isOwned then
				actBtn.Text = Localization.T("LOBBY_EQUIP")
				actBtn.BackgroundColor3 = BLUE_COLOR
				actBtn.TextColor3 = Color3.new(1, 1, 1)
			else
				actBtn.Text = Localization.T("LOBBY_BUY", item.Price)
				local canAfford = coins >= item.Price
				actBtn.BackgroundColor3 = if canAfford then GOLD_COLOR else Color3.fromRGB(76, 82, 98)
				actBtn.TextColor3 = if canAfford then Color3.new(1, 1, 1) else Color3.fromRGB(215, 222, 234)
			end

			if not isEquipped then
				actBtn.Activated:Connect(function()
					shopRemote:FireServer({ Action = "BuyOrEquip", ItemId = item.Id })
				end)
			end
		end
		if shopModal.Visible and CameraInputController.IsGamepadInput() and (GuiService.SelectedObject == nil or not GuiService.SelectedObject:IsDescendantOf(shopModal)) then
			UIManager.FocusModal(findPrimarySelectable(shopModal))
		end
	end

	local function applyLobbyLocalization()
		quickPlayBtn.Text = Localization.T("LOBBY_QUICK_PLAY")
		soloShortcutBtn.Text = Localization.T("LOBBY_SOLO_CHALLENGE")
		shopShortcutBtn.Text = Localization.T("LOBBY_SHOP")
		shopTitleLbl.Text = Localization.T("LOBBY_SHOP")
		soloTitleLbl.Text = Localization.T("LOBBY_SOLO_TITLE")
		soloDescLbl.Text = Localization.T("LOBBY_SOLO_DESC")
		confirmSoloBtn.Text = Localization.T("LOBBY_SET_SAIL_SOLO")
		cancelSoloBtn.Text = Localization.T("LOBBY_CANCEL")
		departBtn.Text = Localization.T("LOBBY_DEPART")
		leaveBtn.Text = Localization.T("LOBBY_LEAVE")
		codeVerify.Text = Localization.T("LOBBY_VERIFY_GROUP")
		codeSubmit.Text = Localization.T("LOBBY_REDEEM")
		codeClose.Text = Localization.T("LOBBY_CLOSE")
		rolesCloseBtn.Text = Localization.T("LOBBY_CLOSE")
		lockBtn.Text = if isLocked then ("🔒 " .. Localization.T("LOBBY_LOCKED")) else ("🔓 " .. Localization.T("LOBBY_LOCK_PARTY"))
		refreshCoinsDisplay()
		if shopModal.Visible then
			rebuildShopList()
		end
	end

	applyLobbyLocalization()
	Localization.OnChanged(applyLobbyLocalization)

	for _, attr in ipairs({
		"STS_Coins", "STS_OwnedItems", "STS_EquippedHat", "STS_EquippedWeapon", "STS_EquippedHorn",
		"GP_TwoXCoinsXP", "GP_MasterToolbelt", "GP_VIPCaptain",
	}) do
		localPlayer:GetAttributeChangedSignal(attr):Connect(function()
			refreshCoinsDisplay()
			if shopModal.Visible then
				rebuildShopList()
			end
		end)
	end

	local lastInviteClickAt = 0
	local function rebuildInviteList()
		for _, c in ipairs(invScroll:GetChildren()) do
			if c:IsA("Frame") and not string.find(c.Name, "^RowTemplate_") then c:Destroy() end
		end
		local rowInviteTpl = invScroll:WaitForChild("RowTemplate_Invite") :: Frame
		local rowEmptyTpl = invScroll:WaitForChild("RowTemplate_Empty") :: Frame
		local others = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= localPlayer then
				others += 1
				local row = rowInviteTpl:Clone()
				row.Name = "Invite_" .. tostring(p.UserId)
				row.Visible = true
				row.Parent = invScroll

				local lbl = row:WaitForChild("NameLabel") :: TextLabel
				lbl.Text = p.DisplayName

				local btn = row:WaitForChild("InviteBtn") :: TextButton
				btn.Text = "INVITE"
				btn.BackgroundColor3 = GREEN_COLOR
				btn.Activated:Connect(function()
					local now = os.clock()
					if (now - lastInviteClickAt) < 2.0 then
						showToast("WAIT 2s BEFORE NEXT INVITE", 1.5)
						return
					end
					lastInviteClickAt = now
					btn.Text = "SENT!"
					btn.BackgroundColor3 = Color3.fromRGB(80, 102, 132)
					partyRemote:FireServer({ Action = "InvitePlayer", TargetUserId = p.UserId })
				end)
			end
		end
		if others == 0 then
			local row = rowEmptyTpl:Clone()
			row.Name = "InviteEmpty"
			row.Visible = true
			row.Parent = invScroll
		end
	end

	local function notifyCaptainOnly()
		Sfx.play("ui_click", nil, 0.06)
		showToast(Localization.T("LOBBY_CAPTAIN_ONLY"), 2.4)
	end

	lockBtn.Activated:Connect(function()
		if not isCaptain then
			notifyCaptainOnly()
			return
		end
		if currentKind == "Solo" then return end
		queueRemote:FireServer({ Action = "ToggleLock" })
	end)

	diffBtn.Activated:Connect(function()
		if not isCaptain then
			notifyCaptainOnly()
			return
		end
		currentDiffIdx = (currentDiffIdx % #PlaceConfig.Difficulties) + 1
		local diff = PlaceConfig.Difficulties[currentDiffIdx]
		queueRemote:FireServer({ Action = "SetDifficulty", Difficulty = diff })
	end)

	maxBtn.Activated:Connect(function()
		if not isCaptain then
			notifyCaptainOnly()
			return
		end
		if not isLocked or currentKind == "Solo" then return end
		local nextMax = currentMaxPlayers + 1
		if nextMax > PlaceConfig.MaxPartySize then nextMax = 2 end
		queueRemote:FireServer({ Action = "SetMaxPlayers", MaxPlayers = nextMax })
	end)

	inviteBtn.Activated:Connect(function()
		if not isCaptain then
			notifyCaptainOnly()
			return
		end
		if not isLocked or currentKind == "Solo" then return end
		rebuildInviteList()
		if invModal.Visible then
			closeModal("CrewInviteModal", invModal)
		else
			openModal("CrewInviteModal", invModal)
		end
	end)

	invFriendsBtn.Activated:Connect(function()
		pcall(function() SocialService:PromptGameInvite(localPlayer) end)
	end)

	invCloseBtn.Activated:Connect(function() closeModal("CrewInviteModal", invModal) end)
	departBtn.Activated:Connect(function()
		if not isCaptain then
			notifyCaptainOnly()
			return
		end
		queueRemote:FireServer({ Action = "DepartNow" })
	end)
	leaveBtn.Activated:Connect(function() queueRemote:FireServer({ Action = "Leave" }) end)
	quickPlayBtn.Activated:Connect(function() queueRemote:FireServer({ Action = "SmartQuickPlay" }) end)
	soloShortcutBtn.Activated:Connect(function() openModal("SoloConfirmModal", soloModal) end)
	confirmSoloBtn.Activated:Connect(function()
		closeModal("SoloConfirmModal", soloModal)
		queueRemote:FireServer({ Action = "StartSolo" })
	end)
	cancelSoloBtn.Activated:Connect(function() closeModal("SoloConfirmModal", soloModal) end)

	shopShortcutBtn.Activated:Connect(function()
		rebuildShopList()
		openModal("MiniShopModal", shopModal)
		shopRemote:FireServer({ Action = "GetState" })
	end)
	shopCloseBtn.Activated:Connect(function() closeModal("MiniShopModal", shopModal) end)
	if tabItemsBtn then
		tabItemsBtn.Activated:Connect(function()
			shopTab = "Items"
			rebuildShopList()
		end)
	end
	if tabPassesBtn then
		tabPassesBtn.Activated:Connect(function()
			shopTab = "Passes"
			rebuildShopList()
		end)
	end
	monetRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "Notice" and type(payload.Message) == "string" then
			showToast(payload.Message, 2.2)
		elseif payload.Action == "PassActivated" then
			showToast(string.format("%s ACTIVATED!", tostring(payload.DisplayName or "PASS")), 2.5)
			if shopModal.Visible then rebuildShopList() end
		end
	end)

	invAccept.Activated:Connect(function()
		if pendingInvite then partyRemote:FireServer({ Action = "AcceptInvite" }) end
		pendingInvite = false
		_inviteToastWanted = false
		invToast.Visible = false
	end)
	invDecline.Activated:Connect(function()
		partyRemote:FireServer({ Action = "DeclineInvite" })
		pendingInvite = false
		_inviteToastWanted = false
		invToast.Visible = false
	end)
	rejoinBtn.Activated:Connect(function() rejoinRemote:FireServer() end)
	dismissRejoinBtn.Activated:Connect(function() rejoinBanner.Visible = false end)
	codeVerify.Activated:Connect(function() codeRemote:FireServer({ Action = "VerifyGroup" }) end)
	codeSubmit.Activated:Connect(function() codeRemote:FireServer({ Action = "Redeem", Code = codeInput.Text }) end)
	codeClose.Activated:Connect(function() closeModal("CodeModal", codeModal) end)
	rolesCloseBtn.Activated:Connect(function() closeModal("RolesModal", rolesModal) end)

	task.spawn(function()
		local stands = Workspace:WaitForChild("LobbyStands", 10)
		if not stands then return end
		local htp = stands:FindFirstChild("Stand_HowToPlay")
		local htpPr = if htp then (htp:FindFirstChildOfClass("ProximityPrompt") or htp:FindFirstChild("StandPrompt", true)) :: ProximityPrompt? else nil
		if htpPr and htpPr:IsA("ProximityPrompt") then
			htpPr.Triggered:Connect(function() openModal("RolesModal", rolesModal) end)
		end
		local shop = stands:FindFirstChild("Stand_Shop")
		local shopPr = if shop then (shop:FindFirstChildOfClass("ProximityPrompt") or shop:FindFirstChild("StandPrompt", true)) :: ProximityPrompt? else nil
		if shopPr and shopPr:IsA("ProximityPrompt") then
			shopPr.Triggered:Connect(function()
				rebuildShopList()
				openModal("MiniShopModal", shopModal)
				shopRemote:FireServer({ Action = "GetState" })
			end)
		end
	end)

	shopRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "ShopResult" then
			if payload.Ok then
				showToast(string.format("%s: %s!", tostring(payload.ItemName), tostring(payload.Status)), 2.0)
			elseif payload.Status == "NOT_ENOUGH_COINS" then
				showToast(Localization.T("LOBBY_SHOP_NEED_COINS"), 2.0)
			end
			refreshCoinsDisplay()
			if shopModal.Visible then
				rebuildShopList()
			end
		elseif payload.Action == "ShopState" then
			refreshCoinsDisplay()
			if shopModal.Visible then
				rebuildShopList()
			end
		end
	end)

	partyRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "InviteReceived" then
			pendingInvite = true
			invText.Text = string.format("CAPTAIN %s INVITED YOU TO %s!", string.upper(tostring(payload.FromName or "CREW")), tostring(payload.BerthId or "BERTH"))
			_inviteToastWanted = true
			if not UIManager.IsAnyModalOpen() then
				invToast.Visible = true
			end
		end
	end)

	queueRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "RoomState" then
			if not payload.Active then
				_roomPanelWanted = false
				roomPanel.Visible = false
				if invModal.Visible then
					closeModal("CrewInviteModal", invModal)
				end
				return
			end
			_roomPanelWanted = true
			if not UIManager.IsAnyModalOpen() then
				popShow(roomPanel, roomScale)
			end
			currentKind = tostring(payload.Kind or "QuickJoin")
			isCaptain = (payload.IsCaptain == true)
			isLocked = (payload.Locked == true)
			currentMaxPlayers = tonumber(payload.MaxPlayers) or 6

			local diff = tostring(payload.Difficulty or "Normal")
			for i, d in ipairs(PlaceConfig.Difficulties) do
				if d == diff then
					currentDiffIdx = i
					break
				end
			end

			local title = tostring(payload.Title or "BERTH")
			local count = tonumber(payload.Count) or 1
			local cd = tonumber(payload.Countdown) or 0
			if payload.Launching then
				roomTitle.Text = string.format("%s • DEPARTING...", title)
			elseif currentKind == "Solo" then
				roomTitle.Text = string.format("SAIL SOLO • DEPARTING IN %ds", cd)
			elseif isLocked then
				roomTitle.Text = string.format("%s • 🔒 %s (%d/%d)", title, Localization.T("LOBBY_LOCKED"), count, currentMaxPlayers)
			elseif cd > 0 then
				roomTitle.Text = string.format("%s • PUBLIC (%d/%d) • %ds", title, count, currentMaxPlayers, cd)
			else
				roomTitle.Text = string.format("%s • PUBLIC (%d/%d) • WAITING", title, count, currentMaxPlayers)
			end

			local lines = {}
			if type(payload.Members) == "table" then
				for _, m in ipairs(payload.Members) do
					table.insert(lines, string.format("%s %s", if m.IsCaptain then "★ [CAPTAIN]" else "•", tostring(m.DisplayName)))
				end
			end
			membersLbl.Text = table.concat(lines, "   ")

			lockBtn.Visible = (currentKind ~= "Solo")
			lockBtn.Active = isCaptain and (isLocked or payload.CanLock == true)
			if isLocked then
				lockBtn.Text = "🔒 " .. Localization.T("LOBBY_LOCKED")
				lockBtn.BackgroundColor3 = GOLD_COLOR
				lockBtn.TextColor3 = Color3.new(1, 1, 1)
			else
				lockBtn.Text = "🔓 " .. Localization.T("LOBBY_LOCK_PARTY")
				lockBtn.BackgroundColor3 = GREEN_COLOR
				lockBtn.TextColor3 = Color3.new(1, 1, 1)
			end

			diffBtn.Text = "MODE: " .. string.upper(diff)
			diffBtn.Active = isCaptain
			maxBtn.Visible = (currentKind ~= "Solo" and isLocked)
			maxBtn.Text = string.format("MAX: %dP", currentMaxPlayers)
			maxBtn.Active = isCaptain
			inviteBtn.Visible = (currentKind ~= "Solo" and isLocked and isCaptain)
			if not inviteBtn.Visible and invModal.Visible then
				closeModal("CrewInviteModal", invModal)
			end
			departBtn.Visible = (isCaptain and payload.Launching ~= true and (currentKind == "Solo" or isLocked or count >= 2))
			leaveBtn.Visible = (payload.Launching ~= true)

		elseif payload.Action == "TeleportStatus" then
			showToast(tostring(payload.Message or "BOARDING..."), if payload.Done then 2.5 else nil)
		end
	end)

	rejoinRemote.OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.Action == "OfferRejoin" then
			rejoinBanner.Visible = true
		end
	end)
	rejoinRemote:FireServer({ Action = "CheckRejoin" })

	codeRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "OpenModal" then
			codeStatus.TextColor3 = Color3.fromRGB(205, 224, 245)
			codeStatus.Text = Localization.T("LOBBY_CODE_PROMPT")
			openModal("CodeModal", codeModal)
		elseif payload.Action == "Result" then
			if type(payload.MessageKey) == "string" then
				codeStatus.Text = Localization.T(payload.MessageKey)
			else
				codeStatus.Text = tostring(payload.Message or "")
			end
			codeStatus.TextColor3 = if payload.Ok then Color3.fromRGB(92, 236, 134) else Color3.fromRGB(255, 110, 110)
		end
	end)

end

return Controller
