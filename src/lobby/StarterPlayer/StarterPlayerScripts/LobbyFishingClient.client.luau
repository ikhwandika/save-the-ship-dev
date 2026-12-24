--!strict
-- LobbyFishingClient (V2.4C): Lightweight Lobby-only (No-Cast Total) fishing showcase & economy UI.
-- Drives Merchant, SellToss, FishBody alive wiggle on VantaFishHeld, compact FISH BAG drawer
-- (STORAGE + HOLD + RODS), SIMPAN button, and FishMerchantModal / RodShopModal.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local FishBody = require(FishingShared:WaitForChild("FishBody"))
local FishingSfx = require(FishingShared:WaitForChild("Sfx"))
local HeldTag = require(FishingShared:WaitForChild("HeldTag"))
local Merchant = require(FishingShared:WaitForChild("Merchant"))
local SellToss = require(FishingShared:WaitForChild("SellToss"))
local WaterFx = require(FishingShared:WaitForChild("WaterFx"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local econFunc = remotes:WaitForChild("STS_PortEconomyAction", 15) :: RemoteFunction?
local fxRemote = remotes:WaitForChild("STS_FishingFX", 15) :: RemoteEvent?
local fishActRemote = remotes:WaitForChild("STS_LobbyFishAction", 15) :: RemoteEvent?
local shopEvent = remotes:WaitForChild("STS_LobbyShopEvent", 15) :: RemoteEvent?
local profSyncRemote = remotes:WaitForChild("STS_ProfileFishingSync", 15) :: RemoteEvent?

local fxFolder = Workspace:FindFirstChild("LobbyFishingFX")
if not fxFolder then
	local f = Instance.new("Folder")
	f.Name = "LobbyFishingFX"
	f.Parent = Workspace
	fxFolder = f
end

FishingSfx.start(fxFolder :: Instance)
WaterFx.start(fxFolder :: Instance)
HeldTag.start()
Merchant.start()
SellToss.start(fxFolder :: Instance)

local _storageFish: { { Uid: string, SpeciesId: string, WeightKg: number, ValueCoins: number, IsGiant: boolean? } } = {}
local _ownedRods: { [string]: boolean } = { DriftwoodRod = true }
local _equippedRod = tostring(localPlayer:GetAttribute("STS_EquippedRod") or "DriftwoodRod")
local _storageCap = 300
local _coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0
local _activeTab = "STORAGE"

-- Dedicated lightweight ScreenGui for Lobby Fishing UI (667x375 safe)
local lobbyHud = Instance.new("ScreenGui")
lobbyHud.Name = "STS_LobbyFishingHUD"
lobbyHud.ResetOnSpawn = false
lobbyHud.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
lobbyHud.Parent = playerGui

local bagBtn = Instance.new("TextButton")
bagBtn.Name = "Btn_LobbyFishBag"
bagBtn.AnchorPoint = Vector2.new(0.5, 1)
bagBtn.Position = UDim2.new(0.5, 0, 1, -12)
bagBtn.Size = UDim2.fromOffset(132, 42)
bagBtn.BackgroundColor3 = UITheme.Colors.PanelBody
bagBtn.Font = UITheme.Fonts.Display
bagBtn.TextSize = 14
bagBtn.TextColor3 = UITheme.Colors.GoldTrim
bagBtn.Text = "FISH BAG (0)"
bagBtn.Parent = lobbyHud
Instance.new("UICorner", bagBtn).CornerRadius = UDim.new(0, 10)
local bStroke = Instance.new("UIStroke", bagBtn)
bStroke.Color = UITheme.Colors.GoldTrim
bStroke.Thickness = 2.5

local simpanBtn = Instance.new("TextButton")
simpanBtn.Name = "Btn_LobbySimpan"
simpanBtn.AnchorPoint = Vector2.new(0.5, 1)
simpanBtn.Position = UDim2.new(0.5, 0, 1, -60)
simpanBtn.Size = UDim2.fromOffset(110, 32)
simpanBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
simpanBtn.Font = UITheme.Fonts.Display
simpanBtn.TextSize = 13
simpanBtn.TextColor3 = Color3.new(1, 1, 1)
simpanBtn.Text = "SIMPAN"
simpanBtn.Visible = false
simpanBtn.Parent = lobbyHud
Instance.new("UICorner", simpanBtn).CornerRadius = UDim.new(0, 8)
simpanBtn.MouseButton1Click:Connect(function()
	if fishActRemote then
		fishActRemote:FireServer("StoreFish")
	end
end)

local function makeModal(name: string, titleText: string): (Frame, TextLabel, TextLabel, ScrollingFrame)
	local m = Instance.new("Frame")
	m.Name = name
	m.AnchorPoint = Vector2.new(0.5, 0.5)
	m.Position = UDim2.fromScale(0.5, 0.5)
	m.Size = UDim2.new(0.86, 0, 0.78, 0)
	m.BackgroundColor3 = UITheme.Colors.PanelBody
	m.Visible = false
	m.ZIndex = 10
	m.Parent = lobbyHud
	local sc = Instance.new("UISizeConstraint", m)
	sc.MinSize = Vector2.new(300, 220)
	sc.MaxSize = Vector2.new(430, 310)
	Instance.new("UICorner", m).CornerRadius = UDim.new(0, 14)
	Instance.new("UIStroke", m).Thickness = 3

	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(14, 8)
	t.Size = UDim2.new(1, -60, 0, 22)
	t.Font = UITheme.Fonts.Display
	t.TextSize = 15
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = UITheme.Colors.GoldTrim
	t.Text = titleText
	t.ZIndex = 11
	t.Parent = m

	local sub = Instance.new("TextLabel")
	sub.Name = "SubHeader"
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromOffset(14, 56)
	sub.Size = UDim2.new(1, -28, 0, 18)
	sub.Font = UITheme.Fonts.Body
	sub.TextSize = 11
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = Color3.fromRGB(190, 220, 250)
	sub.ZIndex = 11
	sub.Parent = m

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.Size = UDim2.fromOffset(30, 26)
	close.BackgroundColor3 = UITheme.Colors.GlossRedBot
	close.Font = UITheme.Fonts.Display
	close.TextSize = 14
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Text = "X"
	close.ZIndex = 12
	close.Parent = m
	Instance.new("UICorner", close).CornerRadius = UDim.new(0, 8)
	close.MouseButton1Click:Connect(function()
		m.Visible = false
	end)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(10, 78)
	list.Size = UDim2.new(1, -20, 1, -86)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	list.ZIndex = 11
	list.Parent = m
	local ll = Instance.new("UIListLayout", list)
	ll.Padding = UDim.new(0, 6)

	return m, t, sub, list
end

local drawerModal, drawerTitle, drawerSub, drawerList = makeModal("LobbyStorageModal", "FISH STORAGE")
local tabBar = Instance.new("Frame")
tabBar.BackgroundTransparency = 1
tabBar.Position = UDim2.fromOffset(12, 32)
tabBar.Size = UDim2.new(1, -24, 0, 22)
tabBar.ZIndex = 11
tabBar.Parent = drawerModal
local tl = Instance.new("UIListLayout", tabBar)
tl.FillDirection = Enum.FillDirection.Horizontal
tl.Padding = UDim.new(0, 6)

local tabBtns: { [string]: TextButton } = {}
local refreshDrawer: () -> ()
for _, tName in ipairs({ "STORAGE", "RODS" }) do
	local tb = Instance.new("TextButton")
	tb.Size = UDim2.fromOffset(88, 22)
	tb.BackgroundColor3 = if tName == _activeTab then UITheme.Colors.GlossGreenBot else UITheme.Colors.TrackNavy
	tb.Font = UITheme.Fonts.Display
	tb.TextSize = 12
	tb.TextColor3 = Color3.new(1, 1, 1)
	tb.Text = tName
	tb.ZIndex = 12
	tb.Parent = tabBar
	Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
	tb.MouseButton1Click:Connect(function()
		_activeTab = tName
		refreshDrawer()
	end)
	tabBtns[tName] = tb
end

refreshDrawer = function()
	for tName, tb in pairs(tabBtns) do
		tb.BackgroundColor3 = if _activeTab == tName then UITheme.Colors.GlossGreenBot else UITheme.Colors.TrackNavy
	end
	for _, ch in ipairs(drawerList:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextButton") then ch:Destroy() end
	end
	bagBtn.Text = string.format("FISH BAG (%d)", #_storageFish)
	if _activeTab == "STORAGE" then
		drawerTitle.Text = string.format("STORAGE (%d/%d)", #_storageFish, _storageCap)
		drawerSub.Text = "Tap HOLD to show off your catch on the Lobby dock!"
		local sorted = table.clone(_storageFish)
		table.sort(sorted, function(a, b) return (a.ValueCoins or 0) > (b.ValueCoins or 0) end)
		for idx, rec in ipairs(sorted) do
			local def = FishCatalog.Get(rec.SpeciesId)
			local col = if def then (FishCatalog.RarityMeta[def.Rarity] :: any).Color else Color3.new(1, 1, 1)
			local row = Instance.new("TextButton")
			row.Size = UDim2.new(1, -8, 0, 38)
			row.BackgroundColor3 = UITheme.Colors.TrackNavy
			row.Text = ""
			row.LayoutOrder = idx
			row.ZIndex = 11
			row.Parent = drawerList
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(1, -76, 1, 0)
			lbl.Font = UITheme.Fonts.Body
			lbl.TextSize = 12
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = col
			lbl.Text = string.format("%s (%.1fkg) • %dc", if def then def.DisplayName else rec.SpeciesId, rec.WeightKg, rec.ValueCoins)
			lbl.ZIndex = 12
			lbl.Parent = row
			local holdLbl = Instance.new("TextLabel")
			holdLbl.BackgroundTransparency = 1
			holdLbl.AnchorPoint = Vector2.new(1, 0.5)
			holdLbl.Position = UDim2.new(1, -8, 0.5, 0)
			holdLbl.Size = UDim2.fromOffset(52, 22)
			holdLbl.Font = UITheme.Fonts.Display
			holdLbl.TextSize = 11
			holdLbl.TextColor3 = UITheme.Colors.GoldTrim
			holdLbl.Text = "HOLD"
			holdLbl.ZIndex = 12
			holdLbl.Parent = row
			row.MouseButton1Click:Connect(function()
				drawerModal.Visible = false
				if fishActRemote then fishActRemote:FireServer("HoldFish", rec.Uid) end
			end)
		end
	else
		drawerTitle.Text = "OWNED RODS"
		drawerSub.Text = "Equipped: " .. RodCatalog.Get(_equippedRod).DisplayName
		for idx, rod in ipairs(RodCatalog.GetAll()) do
			if _ownedRods[rod.Id] then
				local isEq = (_equippedRod == rod.Id)
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 40)
				row.BackgroundColor3 = UITheme.Colors.TrackNavy
				row.LayoutOrder = idx
				row.ZIndex = 11
				row.Parent = drawerList
				Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.Size = UDim2.new(1, -92, 1, 0)
				lbl.Font = UITheme.Fonts.Body
				lbl.TextSize = 12
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = if isEq then UITheme.Colors.GlossGreen else UITheme.Colors.White
				lbl.Text = string.format("T%d %s • Luck x%.2f", rod.Tier, rod.DisplayName, rod.LuckMult)
				lbl.ZIndex = 12
				lbl.Parent = row
				local eqBtn = Instance.new("TextButton")
				eqBtn.AnchorPoint = Vector2.new(1, 0.5)
				eqBtn.Position = UDim2.new(1, -8, 0.5, 0)
				eqBtn.Size = UDim2.fromOffset(74, 24)
				eqBtn.BackgroundColor3 = if isEq then UITheme.Colors.GlossGreenBot else UITheme.Colors.GlossOrangeBot
				eqBtn.Font = UITheme.Fonts.Display
				eqBtn.TextSize = 11
				eqBtn.TextColor3 = Color3.new(1, 1, 1)
				eqBtn.Text = if isEq then "EQUIPPED" else "EQUIP"
				eqBtn.ZIndex = 12
				eqBtn.Parent = row
				Instance.new("UICorner", eqBtn).CornerRadius = UDim.new(0, 6)
				if not isEq then
					eqBtn.MouseButton1Click:Connect(function()
						if econFunc then econFunc:InvokeServer("EquipRod", rod.Id) end
					end)
				end
			end
		end
	end
end

local merchModal, _, merchSub, merchList = makeModal("LobbyMerchantModal", "FISH MERCHANT")
merchSub.Position = UDim2.fromOffset(14, 32)
merchList.Position = UDim2.fromOffset(10, 86)
merchList.Size = UDim2.new(1, -20, 1, -94)
local sellAllBtn = Instance.new("TextButton")
sellAllBtn.Position = UDim2.fromOffset(12, 54)
sellAllBtn.Size = UDim2.new(1, -24, 0, 26)
sellAllBtn.BackgroundColor3 = UITheme.Colors.GlossGreenBot
sellAllBtn.Font = UITheme.Fonts.Display
sellAllBtn.TextSize = 12
sellAllBtn.TextColor3 = Color3.new(1, 1, 1)
sellAllBtn.Text = "SELL ALL"
sellAllBtn.ZIndex = 12
sellAllBtn.Parent = merchModal
Instance.new("UICorner", sellAllBtn).CornerRadius = UDim.new(0, 8)
sellAllBtn.MouseButton1Click:Connect(function()
	if econFunc and #_storageFish > 0 then econFunc:InvokeServer("SellAllFish") end
end)

local function refreshMerch()
	for _, ch in ipairs(merchList:GetChildren()) do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	local tot = 0
	for _, r in ipairs(_storageFish) do tot += tonumber(r.ValueCoins) or 0 end
	merchSub.Text = string.format("Storage: %d/%d • Coins: %d", #_storageFish, _storageCap, _coins)
	sellAllBtn.Text = string.format("SELL ALL (+%d Coins)", tot)
	for idx, rec in ipairs(_storageFish) do
		local def = FishCatalog.Get(rec.SpeciesId)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 36)
		row.BackgroundColor3 = UITheme.Colors.TrackNavy
		row.LayoutOrder = idx
		row.ZIndex = 11
		row.Parent = merchList
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.Size = UDim2.new(1, -80, 1, 0)
		lbl.Font = UITheme.Fonts.Body
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = if def then (FishCatalog.RarityMeta[def.Rarity] :: any).Color else Color3.new(1, 1, 1)
		lbl.Text = string.format("%s (%.1fkg) • %dc", if def then def.DisplayName else rec.SpeciesId, rec.WeightKg, rec.ValueCoins)
		lbl.ZIndex = 12
		lbl.Parent = row
		local sb = Instance.new("TextButton")
		sb.AnchorPoint = Vector2.new(1, 0.5)
		sb.Position = UDim2.new(1, -6, 0.5, 0)
		sb.Size = UDim2.fromOffset(60, 24)
		sb.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
		sb.Font = UITheme.Fonts.Display
		sb.TextSize = 11
		sb.TextColor3 = Color3.new(1, 1, 1)
		sb.Text = "SELL"
		sb.ZIndex = 12
		sb.Parent = row
		Instance.new("UICorner", sb).CornerRadius = UDim.new(0, 6)
		sb.MouseButton1Click:Connect(function()
			if econFunc then econFunc:InvokeServer("SellFish", rec.Uid) end
		end)
	end
end

local rodModal, _, rodSub, rodList = makeModal("LobbyRodShopModal", "FISHING ROD SHOP")
rodSub.Position = UDim2.fromOffset(14, 32)
rodList.Position = UDim2.fromOffset(10, 56)
rodList.Size = UDim2.new(1, -20, 1, -64)

local function refreshRods()
	for _, ch in ipairs(rodList:GetChildren()) do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	rodSub.Text = string.format("Coins: %d • Equipped: %s", _coins, RodCatalog.Get(_equippedRod).DisplayName)
	for idx, rod in ipairs(RodCatalog.GetAll()) do
		local owned = _ownedRods[rod.Id] == true
		local eq = (_equippedRod == rod.Id)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 42)
		row.BackgroundColor3 = UITheme.Colors.TrackNavy
		row.LayoutOrder = idx
		row.ZIndex = 11
		row.Parent = rodList
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.Size = UDim2.new(1, -98, 1, 0)
		lbl.Font = UITheme.Fonts.Body
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = if eq then UITheme.Colors.GlossGreen else UITheme.Colors.White
		lbl.Text = string.format("T%d %s • %dc", rod.Tier, rod.DisplayName, rod.Price)
		lbl.ZIndex = 12
		lbl.Parent = row
		local ab = Instance.new("TextButton")
		ab.AnchorPoint = Vector2.new(1, 0.5)
		ab.Position = UDim2.new(1, -8, 0.5, 0)
		ab.Size = UDim2.fromOffset(78, 26)
		ab.Font = UITheme.Fonts.Display
		ab.TextSize = 11
		ab.TextColor3 = Color3.new(1, 1, 1)
		ab.Text = if eq then "EQUIPPED" elseif owned then "EQUIP" elseif _coins >= rod.Price then ("BUY " .. rod.Price) else tostring(rod.Price) .. "c"
		ab.BackgroundColor3 = if eq then UITheme.Colors.GlossGreenBot elseif owned then UITheme.Colors.GlossOrangeBot elseif _coins >= rod.Price then UITheme.Colors.GlossGreen else Color3.fromRGB(74, 80, 94)
		ab.ZIndex = 12
		ab.Parent = row
		Instance.new("UICorner", ab).CornerRadius = UDim.new(0, 6)
		ab.MouseButton1Click:Connect(function()
			if not econFunc then return end
			if owned and not eq then econFunc:InvokeServer("EquipRod", rod.Id)
			elseif not owned and _coins >= rod.Price then econFunc:InvokeServer("BuyRod", rod.Id) end
		end)
	end
end

bagBtn.MouseButton1Click:Connect(function()
	merchModal.Visible = false
	rodModal.Visible = false
	refreshDrawer()
	drawerModal.Visible = not drawerModal.Visible
end)

if shopEvent then
	shopEvent.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then return end
		if payload.Action == "OpenMerchant" then
			drawerModal.Visible = false
			rodModal.Visible = false
			refreshMerch()
			merchModal.Visible = true
		elseif payload.Action == "OpenRodShop" then
			drawerModal.Visible = false
			merchModal.Visible = false
			refreshRods()
			rodModal.Visible = true
		end
	end)
end

if profSyncRemote then
	profSyncRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then return end
		if type(payload.FishInventory) == "table" then _storageFish = payload.FishInventory end
		if type(payload.OwnedRods) == "table" then _ownedRods = payload.OwnedRods end
		if type(payload.EquippedRod) == "string" then _equippedRod = payload.EquippedRod end
		if type(payload.StorageCap) == "number" then _storageCap = payload.StorageCap end
		if type(payload.Coins) == "number" then _coins = payload.Coins end
		refreshDrawer()
		if merchModal.Visible then refreshMerch() end
		if rodModal.Visible then refreshRods() end
	end)
end

if fxRemote then
	fxRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and payload.Action == "SellToss" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			SellToss.play(payload.Player, payload.Fish)
		end
	end)
end

-- Lightweight alive wiggle on held fish in Lobby
local heldRigs: { [Tool]: { handle: BasePart, rig: FishBody.Rig } } = {}
local function trackHeld(inst: Instance)
	if not inst:IsA("Tool") or heldRigs[inst] then return end
	local function tryBind()
		local h = inst:FindFirstChild("Handle")
		if heldRigs[inst] or not (h and h:IsA("BasePart")) then return end
		local rarity = tostring(inst:GetAttribute("Rarity") or "Common")
		local order = (FishCatalog.RarityOrder :: any)[rarity] or 1
		local rig = FishBody.new(h, order, 1)
		if rig then heldRigs[inst] = { handle = h, rig = rig } end
	end
	inst.ChildAdded:Connect(function(ch) if ch.Name == "Handle" then tryBind() end end)
	inst.Destroying:Connect(function() heldRigs[inst] = nil end)
	tryBind()
end
for _, inst in ipairs(CollectionService:GetTagged("VantaFishHeld")) do trackHeld(inst) end
CollectionService:GetInstanceAddedSignal("VantaFishHeld"):Connect(trackHeld)

RunService.RenderStepped:Connect(function(dt: number)
	local char = localPlayer.Character
	local holdingMyFish = false
	if char then
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and ch:HasTag("VantaFishHeld") then
				holdingMyFish = true
				break
			end
		end
	end
	simpanBtn.Visible = holdingMyFish
	for tool, entry in pairs(heldRigs) do
		if not tool.Parent or not entry.handle.Parent then
			heldRigs[tool] = nil
		elseif tool.Parent:FindFirstChildOfClass("Humanoid") then
			local pitch, yaw, roll = entry.handle.CFrame:ToEulerAnglesYXZ()
			FishBody.swim(entry.rig, dt, os.clock() * 4.2, 0.35, true)
			FishBody.pose(entry.rig, dt, yaw, pitch, roll)
		end
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Escape then
		drawerModal.Visible = false
		merchModal.Visible = false
		rodModal.Visible = false
	end
end)
