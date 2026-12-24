--!strict
-- V24PortShopClient (V2.4A): Minimal Chunky Stud FishMerchant & RodShop Modals
-- bound inside VS05_ToolHUD (mobile-safe 667x375), wired to STS_PortEconomyAction & STS_ProfileFishingSync.
-- Exposes _G.OpenFishMerchant / _G.OpenRodShop + player attributes for V2.4B ProximityPrompts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local econFunc = remotes:WaitForChild("STS_PortEconomyAction", 15) :: RemoteFunction?
local profSyncRemote = remotes:WaitForChild("STS_ProfileFishingSync", 15) :: RemoteEvent?

local toolGui = playerGui:WaitForChild("VS05_ToolHUD", 15) :: ScreenGui?
if not toolGui then
	return
end

local _storageFish: { { Uid: string, SpeciesId: string, WeightKg: number, ValueCoins: number, IsGiant: boolean? } } = {}
local _ownedRods: { [string]: boolean } = { DriftwoodRod = true }
local _equippedRod = tostring(localPlayer:GetAttribute("STS_EquippedRod") or "DriftwoodRod")
local _storageCap = 300
local _coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0

local function makeModal(name: string, titleText: string): (Frame, TextLabel, TextLabel, ScrollingFrame, TextLabel)
	local modal = Instance.new("Frame")
	modal.Name = name
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.new(0.88, 0, 0.80, 0)
	modal.BackgroundColor3 = UITheme.Colors.PanelBody
	modal.Visible = false
	modal.ZIndex = 20
	modal.Parent = toolGui
	local sc = Instance.new("UISizeConstraint", modal)
	sc.MinSize = Vector2.new(300, 220)
	sc.MaxSize = Vector2.new(440, 320)
	Instance.new("UICorner", modal).CornerRadius = UDim.new(0, 14)
	local st = Instance.new("UIStroke", modal)
	st.Color = UITheme.Colors.OutlineBlack
	st.Thickness = 3

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(1, -60, 0, 22)
	title.Font = UITheme.Fonts.Display
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = UITheme.Colors.GoldTrim
	title.Text = titleText
	title.ZIndex = 21
	title.Parent = modal

	local sub = Instance.new("TextLabel")
	sub.Name = "SubHeader"
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromOffset(14, 32)
	sub.Size = UDim2.new(1, -28, 0, 18)
	sub.Font = UITheme.Fonts.Body
	sub.TextSize = 12
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = Color3.fromRGB(205, 228, 255)
	sub.Text = ""
	sub.ZIndex = 21
	sub.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "Btn_Close"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -10, 0, 8)
	closeBtn.Size = UDim2.fromOffset(30, 26)
	closeBtn.BackgroundColor3 = UITheme.Colors.GlossRedBot
	closeBtn.Font = UITheme.Fonts.Display
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Text = "X"
	closeBtn.ZIndex = 22
	closeBtn.Parent = modal
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)
	closeBtn.MouseButton1Click:Connect(function()
		Sfx.play("ui_click", nil, 0.06)
		modal.Visible = false
		UIManager.NotifyModalClosed(name)
	end)

	local toast = Instance.new("TextLabel")
	toast.Name = "Feedback"
	toast.BackgroundTransparency = 1
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.Position = UDim2.new(0.5, 0, 1, -6)
	toast.Size = UDim2.new(1, -24, 0, 16)
	toast.Font = UITheme.Fonts.Body
	toast.TextSize = 11
	toast.TextColor3 = UITheme.Colors.GlossGreen
	toast.Text = ""
	toast.ZIndex = 21
	toast.Parent = modal

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(10, 56)
	list.Size = UDim2.new(1, -20, 1, -80)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	list.ZIndex = 21
	list.Parent = modal
	local ll = Instance.new("UIListLayout", list)
	ll.Padding = UDim.new(0, 6)

	return modal, title, sub, list, toast
end

local merchantModal, _, merchantSub, merchantList, merchantFeedback = makeModal("FishMerchantModal", "FISH MERCHANT")
merchantList.Position = UDim2.fromOffset(10, 88)
merchantList.Size = UDim2.new(1, -20, 1, -112)

local sellAllBtn = Instance.new("TextButton")
sellAllBtn.Name = "Btn_SellAll"
sellAllBtn.Position = UDim2.fromOffset(12, 54)
sellAllBtn.Size = UDim2.new(1, -24, 0, 28)
sellAllBtn.BackgroundColor3 = UITheme.Colors.GlossGreenBot
sellAllBtn.Font = UITheme.Fonts.Display
sellAllBtn.TextSize = 13
sellAllBtn.TextColor3 = Color3.new(1, 1, 1)
sellAllBtn.Text = "SELL ALL (+0 Coins)"
sellAllBtn.ZIndex = 22
sellAllBtn.Parent = merchantModal
Instance.new("UICorner", sellAllBtn).CornerRadius = UDim.new(0, 8)
local saStroke = Instance.new("UIStroke", sellAllBtn)
saStroke.Color = UITheme.Colors.OutlineBlack
saStroke.Thickness = 2

local rodShopModal, _, rodSub, rodList, rodFeedback = makeModal("RodShopModal", "FISHING ROD SHOP")

local function showFeedback(lbl: TextLabel, msg: string, ok: boolean)
	lbl.TextColor3 = if ok then UITheme.Colors.GlossGreen else UITheme.Colors.GlossRed
	lbl.Text = msg
end

local function refreshMerchant()
	for _, ch in ipairs(merchantList:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	local totalVal = 0
	for _, rec in ipairs(_storageFish) do
		totalVal += tonumber(rec.ValueCoins) or 0
	end
	merchantSub.Text = string.format("Storage: %d/%d • Coins: %d", #_storageFish, _storageCap, _coins)
	sellAllBtn.Text = string.format("SELL ALL (+%d Coins)", totalVal)
	sellAllBtn.BackgroundColor3 = if #_storageFish > 0 then UITheme.Colors.GlossGreenBot else UITheme.Colors.TrackNavy
	sellAllBtn.AutoButtonColor = #_storageFish > 0

	local sorted = table.clone(_storageFish)
	table.sort(sorted, function(a, b)
		local da = FishCatalog.Get(a.SpeciesId)
		local db = FishCatalog.Get(b.SpeciesId)
		local oa = if da then (FishCatalog.RarityOrder[da.Rarity] or 1) else 1
		local ob = if db then (FishCatalog.RarityOrder[db.Rarity] or 1) else 1
		if oa ~= ob then
			return oa > ob
		end
		return (a.ValueCoins or 0) > (b.ValueCoins or 0)
	end)

	for idx, rec in ipairs(sorted) do
		local def = FishCatalog.Get(rec.SpeciesId)
		local rarityColor = if def then (FishCatalog.RarityMeta[def.Rarity] :: any).Color else Color3.new(1, 1, 1)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 38)
		row.BackgroundColor3 = UITheme.Colors.TrackNavy
		row.LayoutOrder = idx
		row.ZIndex = 21
		row.Parent = merchantList
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
		local accent = Instance.new("Frame")
		accent.Size = UDim2.new(0, 5, 1, -8)
		accent.Position = UDim2.fromOffset(4, 4)
		accent.BackgroundColor3 = rarityColor
		accent.BorderSizePixel = 0
		accent.ZIndex = 22
		accent.Parent = row
		Instance.new("UICorner", accent).CornerRadius = UDim.new(0, 3)

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(14, 0)
		lbl.Size = UDim2.new(1, -86, 1, 0)
		lbl.Font = UITheme.Fonts.Body
		lbl.TextSize = 12
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = rarityColor
		local giantTag = if rec.IsGiant then "GIANT " else ""
		lbl.Text = string.format("%s%s (%.1fkg) • %dc", giantTag, if def then def.DisplayName else rec.SpeciesId, rec.WeightKg, rec.ValueCoins)
		lbl.ZIndex = 22
		lbl.Parent = row

		local sellBtn = Instance.new("TextButton")
		sellBtn.AnchorPoint = Vector2.new(1, 0.5)
		sellBtn.Position = UDim2.new(1, -6, 0.5, 0)
		sellBtn.Size = UDim2.fromOffset(62, 24)
		sellBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
		sellBtn.Font = UITheme.Fonts.Display
		sellBtn.TextSize = 11
		sellBtn.TextColor3 = Color3.new(1, 1, 1)
		sellBtn.Text = "SELL"
		sellBtn.ZIndex = 22
		sellBtn.Parent = row
		Instance.new("UICorner", sellBtn).CornerRadius = UDim.new(0, 6)
		sellBtn.MouseButton1Click:Connect(function()
			if not econFunc then return end
			Sfx.play("ui_click", nil, 0.08)
			local res = econFunc:InvokeServer("SellFish", rec.Uid)
			if type(res) == "table" and res.Ok then
				showFeedback(merchantFeedback, string.format("Sold for +%d Coins!", tonumber(res.CoinsEarned) or 0), true)
			else
				showFeedback(merchantFeedback, "Could not sell fish.", false)
			end
		end)
	end
end

sellAllBtn.MouseButton1Click:Connect(function()
	if not econFunc or #_storageFish == 0 then return end
	Sfx.play("ui_click", nil, 0.08)
	local res = econFunc:InvokeServer("SellAllFish")
	if type(res) == "table" and res.Ok then
		showFeedback(merchantFeedback, string.format("Sold %d fish for +%d Coins!", tonumber(res.SoldCount) or 0, tonumber(res.CoinsEarned) or 0), true)
	else
		showFeedback(merchantFeedback, "No fish available to sell.", false)
	end
end)

local function refreshRodShop()
	for _, ch in ipairs(rodList:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	rodSub.Text = string.format("Your Coins: %d • Equipped: %s", _coins, RodCatalog.Get(_equippedRod).DisplayName)

	for idx, rod in ipairs(RodCatalog.GetAll()) do
		local owned = _ownedRods[rod.Id] == true
		local equipped = (_equippedRod == rod.Id)
		local canAfford = _coins >= rod.Price

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 44)
		row.BackgroundColor3 = UITheme.Colors.TrackNavy
		row.LayoutOrder = idx
		row.ZIndex = 21
		row.Parent = rodList
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(10, 4)
		lbl.Size = UDim2.new(1, -104, 0, 18)
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 13
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = if equipped then UITheme.Colors.GlossGreen else UITheme.Colors.White
		lbl.Text = string.format("T%d %s", rod.Tier, rod.DisplayName)
		lbl.ZIndex = 22
		lbl.Parent = row

		local statsLbl = Instance.new("TextLabel")
		statsLbl.BackgroundTransparency = 1
		statsLbl.Position = UDim2.fromOffset(10, 22)
		statsLbl.Size = UDim2.new(1, -104, 0, 16)
		statsLbl.Font = UITheme.Fonts.Body
		statsLbl.TextSize = 11
		statsLbl.TextTruncate = Enum.TextTruncate.AtEnd
		statsLbl.TextXAlignment = Enum.TextXAlignment.Left
		statsLbl.TextColor3 = Color3.fromRGB(186, 212, 240)
		statsLbl.Text = string.format("Luck x%.2f • Max %dkg • %d c", rod.LuckMult, rod.MaxWeightKg, rod.Price)
		statsLbl.ZIndex = 22
		statsLbl.Parent = row

		local actBtn = Instance.new("TextButton")
		actBtn.AnchorPoint = Vector2.new(1, 0.5)
		actBtn.Position = UDim2.new(1, -8, 0.5, 0)
		actBtn.Size = UDim2.fromOffset(82, 28)
		actBtn.Font = UITheme.Fonts.Display
		actBtn.TextSize = 11
		actBtn.TextColor3 = Color3.new(1, 1, 1)
		actBtn.ZIndex = 22
		actBtn.Parent = row
		Instance.new("UICorner", actBtn).CornerRadius = UDim.new(0, 6)

		if equipped then
			actBtn.Text = "EQUIPPED"
			actBtn.BackgroundColor3 = UITheme.Colors.GlossGreenBot
			actBtn.AutoButtonColor = false
		elseif owned then
			actBtn.Text = "EQUIP"
			actBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
			actBtn.MouseButton1Click:Connect(function()
				if not econFunc then return end
				Sfx.play("ui_click", nil, 0.08)
				local res = econFunc:InvokeServer("EquipRod", rod.Id)
				if type(res) == "table" and res.Ok then
					showFeedback(rodFeedback, "Equipped " .. rod.DisplayName .. "!", true)
				end
			end)
		elseif canAfford then
			actBtn.Text = string.format("BUY %dc", rod.Price)
			actBtn.BackgroundColor3 = UITheme.Colors.GlossGreen
			actBtn.MouseButton1Click:Connect(function()
				if not econFunc then return end
				Sfx.play("ui_click", nil, 0.08)
				local res = econFunc:InvokeServer("BuyRod", rod.Id)
				if type(res) == "table" and res.Ok then
					showFeedback(rodFeedback, "Bought & equipped " .. rod.DisplayName .. "!", true)
				else
					showFeedback(rodFeedback, "Purchase failed!", false)
				end
			end)
		else
			actBtn.Text = string.format("%d c", rod.Price)
			actBtn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
			actBtn.TextColor3 = Color3.fromRGB(165, 172, 186)
			actBtn.AutoButtonColor = false
		end
	end
end

UIManager.RegisterModal("FishMerchantModal", function()
	merchantModal.Visible = false
end)
UIManager.RegisterModal("RodShopModal", function()
	rodShopModal.Visible = false
end)

local pitstopEvent = remotes:WaitForChild("STS_PortPitstopEvent", 15) :: RemoteEvent?
local pitstopFunc = remotes:WaitForChild("STS_PortPitstopAction", 15) :: RemoteFunction?

local upgradesModal, _, upgSub, upgList, upgFeedback = makeModal("RunUpgradesModal", "SHIP RUN UPGRADES")

local UPGRADE_DEFS = {
	{ Id = "HullRepair", Name = "Hull Repair (+40% HP)", Desc = "Drains 40% floodwater immediately", Cost = 120, Attr = "" },
	{ Id = "ReinforcedHull", Name = "Reinforced Hull (+25% MaxHP)", Desc = "Reduces breach inflow by 25% for this run", Cost = 220, Attr = "STS_RunUpgrade_ReinforcedHull" },
	{ Id = "TrawlLuckCharm", Name = "Trawl Luck Charm (+25% Luck)", Desc = "Boosts Stern Trawl luck by +25% for this run", Cost = 180, Attr = "STS_RunUpgrade_TrawlLuck" },
}

local function refreshUpgrades()
	for _, ch in ipairs(upgList:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextButton") then ch:Destroy() end
	end
	upgSub.Text = string.format("Your Coins: %d • Active until Cash Out / Sink", _coins)
	for idx, u in ipairs(UPGRADE_DEFS) do
		local active = u.Attr ~= "" and Workspace:GetAttribute(u.Attr) == true
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 48)
		row.BackgroundColor3 = UITheme.Colors.TrackNavy
		row.LayoutOrder = idx
		row.ZIndex = 21
		row.Parent = upgList
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(10, 4)
		lbl.Size = UDim2.new(1, -104, 0, 18)
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = if active then UITheme.Colors.GlossGreen else UITheme.Colors.White
		lbl.Text = u.Name
		lbl.ZIndex = 22
		lbl.Parent = row
		local desc = Instance.new("TextLabel")
		desc.BackgroundTransparency = 1
		desc.Position = UDim2.fromOffset(10, 24)
		desc.Size = UDim2.new(1, -104, 0, 16)
		desc.Font = UITheme.Fonts.Body
		desc.TextSize = 11
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextColor3 = Color3.fromRGB(186, 212, 240)
		desc.Text = u.Desc
		desc.ZIndex = 22
		desc.Parent = row
		local btn = Instance.new("TextButton")
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -8, 0.5, 0)
		btn.Size = UDim2.fromOffset(82, 28)
		btn.Font = UITheme.Fonts.Display
		btn.TextSize = 11
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.ZIndex = 22
		btn.Parent = row
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		if active then
			btn.Text = "ACTIVE"
			btn.BackgroundColor3 = UITheme.Colors.GlossGreenBot
			btn.AutoButtonColor = false
		elseif _coins >= u.Cost then
			btn.Text = string.format("BUY %dc", u.Cost)
			btn.BackgroundColor3 = UITheme.Colors.GlossGreen
			btn.MouseButton1Click:Connect(function()
				if not pitstopFunc then return end
				Sfx.play("ui_click", nil, 0.08)
				local res = pitstopFunc:InvokeServer("BuyUpgrade", u.Id)
				if type(res) == "table" and res.Ok then
					showFeedback(upgFeedback, "Purchased " .. u.Name .. "!", true)
					refreshUpgrades()
				else
					showFeedback(upgFeedback, "Could not buy upgrade.", false)
				end
			end)
		else
			btn.Text = string.format("%d c", u.Cost)
			btn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
			btn.TextColor3 = Color3.fromRGB(165, 172, 186)
			btn.AutoButtonColor = false
		end
	end
end

-- Compact Port Decision Bar (667x375 safe)
local portBar = Instance.new("Frame")
portBar.Name = "PortDecisionBar"
portBar.AnchorPoint = Vector2.new(0.5, 0)
portBar.Position = UDim2.new(0.5, 0, 0, 48)
portBar.Size = UDim2.new(0.86, 0, 0, 74)
portBar.BackgroundColor3 = UITheme.Colors.PanelBody
portBar.Visible = false
portBar.ZIndex = 18
portBar.Parent = toolGui
local pbSize = Instance.new("UISizeConstraint", portBar)
pbSize.MinSize = Vector2.new(300, 66)
pbSize.MaxSize = Vector2.new(430, 82)
Instance.new("UICorner", portBar).CornerRadius = UDim.new(0, 12)
local pbStroke = Instance.new("UIStroke", portBar)
pbStroke.Color = UITheme.Colors.GoldTrim
pbStroke.Thickness = 2.5

local pbStatus = Instance.new("TextLabel")
pbStatus.Name = "Status"
pbStatus.BackgroundTransparency = 1
pbStatus.Position = UDim2.fromOffset(10, 4)
pbStatus.Size = UDim2.new(1, -20, 0, 20)
pbStatus.Font = UITheme.Fonts.Display
pbStatus.TextSize = 13
pbStatus.TextColor3 = UITheme.Colors.GoldTrim
pbStatus.Text = "PORT PITSTOP — 45s (AFK = CASH OUT)"
pbStatus.ZIndex = 19
pbStatus.Parent = portBar

local sailBtn = Instance.new("TextButton")
sailBtn.Name = "Btn_SailDeeper"
sailBtn.Position = UDim2.fromOffset(10, 30)
sailBtn.Size = UDim2.new(0.5, -14, 0, 34)
sailBtn.BackgroundColor3 = UITheme.Colors.GlossGreenBot
sailBtn.Font = UITheme.Fonts.Display
sailBtn.TextSize = 12
sailBtn.TextColor3 = Color3.new(1, 1, 1)
sailBtn.Text = "SAIL DEEPER"
sailBtn.ZIndex = 19
sailBtn.Parent = portBar
Instance.new("UICorner", sailBtn).CornerRadius = UDim.new(0, 8)

local cashBtn = Instance.new("TextButton")
cashBtn.Name = "Btn_CashOut"
cashBtn.Position = UDim2.new(0.5, 4, 0, 30)
cashBtn.Size = UDim2.new(0.5, -14, 0, 34)
cashBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
cashBtn.Font = UITheme.Fonts.Display
cashBtn.TextSize = 12
cashBtn.TextColor3 = Color3.new(1, 1, 1)
cashBtn.Text = "CASH OUT TO LOBBY"
cashBtn.ZIndex = 19
cashBtn.Parent = portBar
Instance.new("UICorner", cashBtn).CornerRadius = UDim.new(0, 8)

sailBtn.MouseButton1Click:Connect(function()
	if not pitstopFunc then return end
	Sfx.play("ui_click", nil, 0.08)
	local res = pitstopFunc:InvokeServer("ChooseDecision", "SAIL_DEEPER")
	if type(res) == "table" and res.Ok then
		pbStatus.TextColor3 = UITheme.Colors.GlossGreen
		pbStatus.Text = "READY TO SAIL DEEPER!"
	elseif type(res) == "table" and res.Reason == "OVERFLOW_SELL_FIRST" then
		pbStatus.TextColor3 = UITheme.Colors.GlossRed
		pbStatus.Text = "STORAGE FULL! SELL FISH AT MERCHANT FIRST!"
	end
end)

cashBtn.MouseButton1Click:Connect(function()
	if not pitstopFunc then return end
	Sfx.play("ui_click", nil, 0.08)
	local res = pitstopFunc:InvokeServer("ChooseDecision", "CASH_OUT")
	if type(res) == "table" and res.Ok then
		pbStatus.TextColor3 = UITheme.Colors.GoldTrim
		pbStatus.Text = "CASHING OUT TO LOBBY..."
	end
end)

UIManager.RegisterModal("RunUpgradesModal", function()
	upgradesModal.Visible = false
end)

local function openFishMerchant()
	rodShopModal.Visible = false
	upgradesModal.Visible = false
	refreshMerchant()
	merchantModal.Visible = true
	UIManager.NotifyModalOpened("FishMerchantModal")
end

local function openRodShop()
	merchantModal.Visible = false
	upgradesModal.Visible = false
	refreshRodShop()
	rodShopModal.Visible = true
	UIManager.NotifyModalOpened("RodShopModal")
end

local function openUpgrades()
	merchantModal.Visible = false
	rodShopModal.Visible = false
	refreshUpgrades()
	upgradesModal.Visible = true
	UIManager.NotifyModalOpened("RunUpgradesModal")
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
			local sec = tonumber(payload.Sector) or 1
			local canDeep = (sec < 3) and (payload.CanSailDeeper ~= false)
			sailBtn.Visible = canDeep
			if not canDeep then
				cashBtn.Size = UDim2.new(1, -20, 0, 34)
				cashBtn.Position = UDim2.fromOffset(10, 30)
			else
				cashBtn.Size = UDim2.new(0.5, -14, 0, 34)
				cashBtn.Position = UDim2.new(0.5, 4, 0, 30)
				sailBtn.Text = string.format("SAIL DEEPER (S%d)", sec + 1)
			end
			portBar.Visible = true
		elseif payload.Action == "PortTimer" then
			local secLeft = tonumber(payload.SecondsLeft) or 0
			if not string.find(pbStatus.Text, "READY", 1, true) and not string.find(pbStatus.Text, "STORAGE FULL", 1, true) and not string.find(pbStatus.Text, "CASHING", 1, true) then
				pbStatus.TextColor3 = UITheme.Colors.GoldTrim
				pbStatus.Text = string.format("PORT PITSTOP — %ds (AFK = CASH OUT)", secLeft)
			end
		elseif payload.Action == "CashOutConfirmed" then
			pbStatus.TextColor3 = UITheme.Colors.GlossGreen
			pbStatus.Text = "SESSION SAVED — RETURNING TO LOBBY!"
		end
	end)
end

Workspace:GetAttributeChangedSignal("VS08_VoyagePhase"):Connect(function()
	if Workspace:GetAttribute("VS08_VoyagePhase") ~= "PORT_PITSTOP" then
		portBar.Visible = false
		merchantModal.Visible = false
		rodShopModal.Visible = false
		upgradesModal.Visible = false
	end
end)

local globalEnv: any = _G
globalEnv.OpenFishMerchant = openFishMerchant
globalEnv.OpenRodShop = openRodShop

localPlayer:GetAttributeChangedSignal("STS_OpenFishMerchant"):Connect(openFishMerchant)
localPlayer:GetAttributeChangedSignal("STS_OpenRodShop"):Connect(openRodShop)

localPlayer:GetAttributeChangedSignal("STS_Coins"):Connect(function()
	_coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or _coins
	if merchantModal.Visible then refreshMerchant() end
	if rodShopModal.Visible then refreshRodShop() end
	if upgradesModal.Visible then refreshUpgrades() end
end)

if profSyncRemote then
	profSyncRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then return end
		if type(payload.FishInventory) == "table" then _storageFish = payload.FishInventory end
		if type(payload.OwnedRods) == "table" then _ownedRods = payload.OwnedRods end
		if type(payload.EquippedRod) == "string" then _equippedRod = payload.EquippedRod end
		if type(payload.StorageCap) == "number" then _storageCap = payload.StorageCap end
		if type(payload.Coins) == "number" then _coins = payload.Coins end
		if merchantModal.Visible then refreshMerchant() end
		if rodShopModal.Visible then refreshRodShop() end
		if upgradesModal.Visible then refreshUpgrades() end
	end)
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Escape then
		if merchantModal.Visible then
			merchantModal.Visible = false
			UIManager.NotifyModalClosed("FishMerchantModal")
		end
		if rodShopModal.Visible then
			rodShopModal.Visible = false
			UIManager.NotifyModalClosed("RodShopModal")
		end
		if upgradesModal.Visible then
			upgradesModal.Visible = false
			UIManager.NotifyModalClosed("RunUpgradesModal")
		end
	end
end)
