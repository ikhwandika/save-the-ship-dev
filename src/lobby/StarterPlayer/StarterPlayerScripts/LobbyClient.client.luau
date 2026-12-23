--!strict
-- LobbyClient (VS-10B Soft Launch):
--   * Registers VS09_LobbyHUD with UIManager (DeviceSafeInsets + 1920x1080 UIScale).
--   * Full EN/ID localization via Localization.luau.
--   * 6-Item Mini Coin Shop Modal (Buy & Equip via VS10_ShopAction) + Stand_Shop prompt.
--   * Persistent CodeModal with zero leaked promo codes.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local ShopCatalog = require(Shared:WaitForChild("ShopCatalog"))
local UIManager = require(Shared:WaitForChild("UIManager"))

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

local coinsBadge = hud:WaitForChild("CoinsBadge") :: Frame
local coinsBadgeLbl = coinsBadge:WaitForChild("CoinsLabel") :: TextLabel

local roomPanel = hud:WaitForChild("RoomPanel") :: Frame
local roomScale = roomPanel:FindFirstChildOfClass("UIScale") :: UIScale?
local roomTitle = roomPanel:WaitForChild("RoomTitle") :: TextLabel
local membersLbl = roomPanel:WaitForChild("MembersList") :: TextLabel
local lockBtn = roomPanel:WaitForChild("Btn_LockParty") :: TextButton
local diffBtn = roomPanel:WaitForChild("Btn_Difficulty") :: TextButton
local maxBtn = roomPanel:WaitForChild("Btn_MaxPlayers") :: TextButton
local inviteBtn = roomPanel:WaitForChild("Btn_Invite") :: TextButton
local departBtn = roomPanel:WaitForChild("Btn_DepartNow") :: TextButton
local leaveBtn = roomPanel:WaitForChild("Btn_Leave") :: TextButton

local shortcuts = hud:WaitForChild("LobbyShortcuts") :: Frame
local quickPlayBtn = shortcuts:WaitForChild("Btn_QuickPlay") :: TextButton
local soloShortcutBtn = shortcuts:WaitForChild("Btn_SoloChallenge") :: TextButton
local shopShortcutBtn = shortcuts:WaitForChild("Btn_Shop") :: TextButton

local soloModal = hud:WaitForChild("SoloConfirmModal") :: Frame
local soloTitleLbl = soloModal:WaitForChild("Title") :: TextLabel
local soloDescLbl = soloModal:WaitForChild("Desc") :: TextLabel
local confirmSoloBtn = soloModal:WaitForChild("Btn_ConfirmSolo") :: TextButton
local cancelSoloBtn = soloModal:WaitForChild("Btn_CancelSolo") :: TextButton

local shopModal = hud:WaitForChild("MiniShopModal") :: Frame
local shopTitleLbl = shopModal:WaitForChild("ShopTitle") :: TextLabel
local shopCoinsLbl = shopModal:WaitForChild("CoinsLabel") :: TextLabel
local shopCloseBtn = shopModal:WaitForChild("Btn_CloseShop") :: TextButton
local shopItemList = shopModal:WaitForChild("ItemList") :: ScrollingFrame
local tabItemsBtn = shopModal:FindFirstChild("Btn_TabItems") :: TextButton?
local tabPassesBtn = shopModal:FindFirstChild("Btn_TabPasses") :: TextButton?
local shopTab: "Items" | "Passes" = "Items"

local statusToast = hud:WaitForChild("StatusToast") :: Frame
local statusText = statusToast:WaitForChild("StatusText") :: TextLabel

local invToast = hud:WaitForChild("InviteToast") :: Frame
local invText = invToast:WaitForChild("InviteText") :: TextLabel
local invAccept = invToast:WaitForChild("Btn_Accept") :: TextButton
local invDecline = invToast:WaitForChild("Btn_Decline") :: TextButton

local rejoinBanner = hud:WaitForChild("RejoinBanner") :: Frame
local rejoinBtn = rejoinBanner:WaitForChild("Btn_Rejoin") :: TextButton
local dismissRejoinBtn = rejoinBanner:WaitForChild("Btn_Dismiss") :: TextButton

local codeModal = hud:WaitForChild("CodeModal") :: Frame
local codeInput = codeModal:WaitForChild("CodeInput") :: TextBox
local codeVerify = codeModal:WaitForChild("Btn_VerifyGroup") :: TextButton
local codeSubmit = codeModal:WaitForChild("Btn_Submit") :: TextButton
local codeClose = codeModal:WaitForChild("Btn_Close") :: TextButton
local codeStatus = codeModal:WaitForChild("StatusText") :: TextLabel

local invModal = hud:WaitForChild("CrewInviteModal") :: Frame
local invScroll = invModal:WaitForChild("PlayerList") :: ScrollingFrame
local invFriendsBtn = invModal:WaitForChild("Btn_RobloxFriends") :: TextButton
local invCloseBtn = invModal:WaitForChild("Btn_CloseInvite") :: TextButton

local rolesModal = hud:WaitForChild("RolesModal") :: Frame
local rolesCloseBtn = rolesModal:WaitForChild("Btn_CloseRoles") :: TextButton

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
local toastToken = 0

local function bindStudMotion(btn: TextButton)
	local sc = btn:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", btn)
	btn.MouseEnter:Connect(function()
		if GuiService.ReducedMotionEnabled or not btn.Active then return end
		TweenService:Create(sc, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.04 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		if GuiService.ReducedMotionEnabled or not btn.Active then return end
		TweenService:Create(sc, TweenInfo.new(0.06, Enum.EasingStyle.Quad), { Scale = 0.94 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		if GuiService.ReducedMotionEnabled then
			sc.Scale = 1
			return
		end
		TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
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

UIManager.RegisterModal("CodeModal", function() codeModal.Visible = false end)
UIManager.RegisterModal("CrewInviteModal", function() invModal.Visible = false end)
UIManager.RegisterModal("RolesModal", function() rolesModal.Visible = false end)
UIManager.RegisterModal("SoloConfirmModal", function() soloModal.Visible = false end)
UIManager.RegisterModal("MiniShopModal", function() shopModal.Visible = false end)

local _roomPanelWanted = false
local _inviteToastWanted = false

local function openModal(id: string, frame: Frame)
	if not UIManager.IsAnyModalOpen() then
		_roomPanelWanted = roomPanel.Visible
		_inviteToastWanted = invToast.Visible
	end
	roomPanel.Visible = false
	invToast.Visible = false
	UIManager.NotifyModalOpened(id)
	popShow(frame, frame:FindFirstChildOfClass("UIScale"))
end

local function closeModal(id: string, frame: Frame)
	frame.Visible = false
	UIManager.NotifyModalClosed(id)
	if not UIManager.IsAnyModalOpen() then
		roomPanel.Visible = _roomPanelWanted
		invToast.Visible = _inviteToastWanted
	end
end

local function showToast(msg: string, duration: number?)
	toastToken += 1
	local tok = toastToken
	statusToast.Visible = true
	statusText.Text = msg
	if duration then
		task.delay(duration, function()
			if toastToken == tok then
				statusToast.Visible = false
			end
		end)
	end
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
		if c:IsA("Frame") then c:Destroy() end
	end
	if tabItemsBtn and tabPassesBtn then
		tabItemsBtn.BackgroundColor3 = if shopTab == "Items" then BLUE_COLOR else Color3.fromRGB(48, 56, 78)
		tabPassesBtn.BackgroundColor3 = if shopTab == "Passes" then GOLD_COLOR else Color3.fromRGB(48, 56, 78)
		tabPassesBtn.TextColor3 = Color3.new(1, 1, 1)
	end

	if shopTab == "Passes" then
		local passOrder = { "TwoXCoinsXP", "MasterToolbelt", "VIPCaptain" }
		for idx, key in ipairs(passOrder) do
			local gp = MonetizationConfig.Gamepasses[key]
			local owned = localPlayer:GetAttribute(gp.AttributeName) == true
			local row = Instance.new("Frame")
			row.Name = "Pass_" .. key
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -6, 0, 68)
			row.BackgroundColor3 = Color3.fromRGB(28, 34, 54)
			row.BorderSizePixel = 0
			local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 8); rc.Parent = row
			row.Parent = shopItemList

			local tLbl = Instance.new("TextLabel")
			tLbl.Position = UDim2.fromOffset(10, 4); tLbl.Size = UDim2.new(1, -138, 0, 24)
			tLbl.BackgroundTransparency = 1; tLbl.Font = Enum.Font.FredokaOne; tLbl.TextSize = 19
			tLbl.TextXAlignment = Enum.TextXAlignment.Left; tLbl.TextColor3 = GOLD_COLOR
			tLbl.Text = gp.DisplayName; tLbl.Parent = row

			local dLbl = Instance.new("TextLabel")
			dLbl.Position = UDim2.fromOffset(10, 28); dLbl.Size = UDim2.new(1, -138, 0, 34)
			dLbl.BackgroundTransparency = 1; dLbl.Font = Enum.Font.GothamMedium; dLbl.TextSize = 16
			dLbl.TextWrapped = true
			dLbl.TextXAlignment = Enum.TextXAlignment.Left; dLbl.TextColor3 = Color3.fromRGB(178, 198, 224)
			dLbl.Text = gp.Description; dLbl.Parent = row

			local actBtn = Instance.new("TextButton")
			actBtn.Position = UDim2.new(1, -128, 0, 8); actBtn.Size = UDim2.fromOffset(122, 52)
			actBtn.BorderSizePixel = 0; actBtn.Font = Enum.Font.FredokaOne; actBtn.TextSize = 18
			actBtn.TextStrokeColor3 = OUTLINE_COLOR; actBtn.TextStrokeTransparency = 0
			local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 8); bc.Parent = actBtn
			local bs = Instance.new("UIStroke"); bs.Color = OUTLINE_COLOR; bs.Thickness = 2.5; bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bs.Parent = actBtn
			actBtn.Parent = row

			if owned then
				actBtn.Text = "OWNED"
				actBtn.BackgroundColor3 = GREEN_COLOR
				actBtn.TextColor3 = Color3.new(1, 1, 1)
				actBtn.Active = false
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
		local row = Instance.new("Frame")
		row.Name = "Pack_StarterCoinPack"; row.LayoutOrder = 10
		row.Size = UDim2.new(1, -6, 0, 68); row.BackgroundColor3 = Color3.fromRGB(28, 34, 54); row.BorderSizePixel = 0
		local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 8); rc.Parent = row
		row.Parent = shopItemList
		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(10, 4); tLbl.Size = UDim2.new(1, -138, 0, 24); tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.FredokaOne; tLbl.TextSize = 19; tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextColor3 = Color3.new(1, 1, 1); tLbl.Text = pack.DisplayName; tLbl.Parent = row
		local dLbl = Instance.new("TextLabel")
		dLbl.Position = UDim2.fromOffset(10, 28); dLbl.Size = UDim2.new(1, -138, 0, 34); dLbl.BackgroundTransparency = 1
		dLbl.Font = Enum.Font.GothamMedium; dLbl.TextSize = 16; dLbl.TextWrapped = true; dLbl.TextXAlignment = Enum.TextXAlignment.Left
		dLbl.TextColor3 = Color3.fromRGB(178, 198, 224); dLbl.Text = pack.Description; dLbl.Parent = row
		local actBtn = Instance.new("TextButton")
		actBtn.Position = UDim2.new(1, -128, 0, 8); actBtn.Size = UDim2.fromOffset(122, 52); actBtn.BorderSizePixel = 0
		actBtn.Font = Enum.Font.FredokaOne; actBtn.TextSize = 18; actBtn.Text = string.format("%d R$", pack.PriceRobux)
		actBtn.BackgroundColor3 = BLUE_COLOR; actBtn.TextColor3 = Color3.new(1, 1, 1)
		actBtn.TextStrokeColor3 = OUTLINE_COLOR; actBtn.TextStrokeTransparency = 0
		local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 8); bc.Parent = actBtn
		local bs = Instance.new("UIStroke"); bs.Color = OUTLINE_COLOR; bs.Thickness = 2.5; bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bs.Parent = actBtn
		actBtn.Parent = row
		actBtn.Activated:Connect(function()
			monetRemote:FireServer({ Action = "PromptProduct", ProductKey = "StarterCoinPack" })
		end)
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

		local row = Instance.new("Frame")
		row.Name = "Item_" .. item.Id
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -6, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(28, 34, 54)
		row.BorderSizePixel = 0
		local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 8); rc.Parent = row
		row.Parent = shopItemList

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(10, 4)
		titleLbl.Size = UDim2.new(1, -138, 0, 24)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.FredokaOne
		titleLbl.TextSize = 19
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = Color3.new(1, 1, 1)
		titleLbl.Text = string.format("%s [%s]", item.DisplayName, string.upper(item.Category))
		titleLbl.Parent = row

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(10, 28)
		descLbl.Size = UDim2.new(1, -138, 0, 34)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.GothamMedium
		descLbl.TextSize = 16
		descLbl.TextWrapped = true
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = Color3.fromRGB(178, 198, 224)
		descLbl.Text = item.Description
		descLbl.Parent = row

		local actBtn = Instance.new("TextButton")
		actBtn.Position = UDim2.new(1, -128, 0, 8)
		actBtn.Size = UDim2.fromOffset(122, 52)
		actBtn.BorderSizePixel = 0
		actBtn.Font = Enum.Font.FredokaOne
		actBtn.TextSize = 18
		actBtn.TextStrokeColor3 = OUTLINE_COLOR
		actBtn.TextStrokeTransparency = 0
		local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 8); bc.Parent = actBtn
		local bs = Instance.new("UIStroke"); bs.Color = OUTLINE_COLOR; bs.Thickness = 2.5; bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bs.Parent = actBtn
		actBtn.Parent = row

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

local function rebuildInviteList()
	for _, c in ipairs(invScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local others = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer then
			others += 1
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.BackgroundColor3 = Color3.fromRGB(28, 40, 58)
			row.BorderSizePixel = 0
			local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 7); rc.Parent = row
			row.Parent = invScroll

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -86, 1, 0); lbl.Position = UDim2.fromOffset(8, 0)
			lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 13
			lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = p.DisplayName; lbl.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(72, 26); btn.Position = UDim2.new(1, -78, 0, 4)
			btn.BackgroundColor3 = GREEN_COLOR; btn.BorderSizePixel = 0
			btn.Font = Enum.Font.FredokaOne; btn.TextSize = 12; btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Text = "INVITE"
			local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 6); bc.Parent = btn
			btn.Parent = row

			btn.Activated:Connect(function()
				btn.Text = "SENT!"
				btn.BackgroundColor3 = Color3.fromRGB(80, 102, 132)
				partyRemote:FireServer({ Action = "InvitePlayer", TargetUserId = p.UserId })
			end)
		end
	end
	if others == 0 then
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 42); row.BackgroundTransparency = 1; row.Parent = invScroll
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.fromScale(1, 1); empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.GothamBold; empty.TextSize = 12; empty.TextWrapped = true
		empty.TextColor3 = Color3.fromRGB(168, 190, 218)
		empty.Text = "No other players in this Lobby server yet.\nUse Invite Roblox Friends below!"
		empty.Parent = row
	end
end

lockBtn.Activated:Connect(function()
	if not isCaptain or currentKind == "Solo" then return end
	queueRemote:FireServer({ Action = "ToggleLock" })
end)

diffBtn.Activated:Connect(function()
	if not isCaptain then return end
	currentDiffIdx = (currentDiffIdx % #PlaceConfig.Difficulties) + 1
	local diff = PlaceConfig.Difficulties[currentDiffIdx]
	queueRemote:FireServer({ Action = "SetDifficulty", Difficulty = diff })
end)

maxBtn.Activated:Connect(function()
	if not isCaptain or not isLocked or currentKind == "Solo" then return end
	local nextMax = currentMaxPlayers + 1
	if nextMax > PlaceConfig.MaxPartySize then nextMax = 2 end
	queueRemote:FireServer({ Action = "SetMaxPlayers", MaxPlayers = nextMax })
end)

inviteBtn.Activated:Connect(function()
	if not isCaptain or not isLocked or currentKind == "Solo" then return end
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
departBtn.Activated:Connect(function() if isCaptain then queueRemote:FireServer({ Action = "DepartNow" }) end end)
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
			closeModal("CrewInviteModal", invModal)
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
			roomTitle.Text = string.format("SOLO CHALLENGE • DEPARTING IN %ds", cd)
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
