--!strict
--[[
	VANTA SYSTEMS (Adapted for Save The Ship! V2.4.2B)
	Drives PlayerGui.FishingKit (Bag, Talk, Rods, Catch, Settings, Alert, Dim)
	wired 100% to Save The Ship! backend (FishCatalog, RodCatalog, STS_PortEconomyAction,
	STS_ProfileFishingSync, STS_FishingAction / STS_LobbyFishAction, UIManager).
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("Config"):WaitForChild("RodCatalog"))
local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))

local Config = require(script.Parent:WaitForChild("FishingConfig"))
local Assets = require(script.Parent:WaitForChild("UiAssets"))
local Motion = require(script.Parent:WaitForChild("Motion"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Device = require(script.Parent:WaitForChild("Device"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local plr = Players.LocalPlayer

export type BagEntry = {
	uid: string,
	speciesId: string,
	n: string,
	w: number,
	v: number,
	r: string,
	f: boolean?,
	isGiant: boolean?,
	isVoyage: boolean?,
}

local WINDOWS = { "Bag", "Rods", "Settings" }
local SIZES = { 0, 0.5, 1 }
local TILE_BUDGET = 0.003
local WAVE_TILES = 30

local BagUI = {}

local _isLobby = (game.PlaceId == 138030655940625)
local _econFunc: RemoteFunction? = nil
local _fishActRemote: RemoteEvent? = nil
local _profSyncRemote: RemoteEvent? = nil

local _coins = tonumber(plr:GetAttribute("STS_Coins")) or 0
local _storageCap = 300
local _ownedRods: { [string]: boolean } = { DriftwoodRod = true }
local _equippedRod = tostring(plr:GetAttribute("STS_EquippedRod") or "DriftwoodRod")
local _storageFish: { BagEntry } = {}
local _voyageFish: { BagEntry } = {}
local _caughtSpecies: { [string]: boolean } = {}

local kit: ScreenGui? = nil
local openWin: GuiObject? = nil
local selected: string? = nil
local shownSel = ""
local cards: { [string]: GuiObject } = {}
local rodCards: { [string]: GuiObject } = {}
local syncRun, arrangeRun = 0, 0
local sortBy = "Rarity"
local onlyFavs = false
local search = ""
local _started = false
local _catchSeq = 0
local _econBusy = false
local _syncBusy = false

local function safeInvoke(action: string, arg1: any): any
	if not _econFunc then
		return nil
	end
	if action == "SyncProfile" then
		if _syncBusy then
			return nil
		end
		_syncBusy = true
		local ok, res = pcall(function()
			return (_econFunc :: RemoteFunction):InvokeServer(action, arg1)
		end)
		_syncBusy = false
		return if ok then res else nil
	end
	if _econBusy then
		return nil
	end
	_econBusy = true
	local ok, res = pcall(function()
		return (_econFunc :: RemoteFunction):InvokeServer(action, arg1)
	end)
	_econBusy = false
	if not ok then
		return nil
	end
	return res
end

local caps: { string } = {}
for name in pairs(Config.Rarities) do
	table.insert(caps, name)
end
table.sort(caps, function(a, b)
	return (FishCatalog.RarityOrder[a :: any] or 1) > (FishCatalog.RarityOrder[b :: any] or 1)
end)
local cap = 1

local set = { UiSize = 0.5, CatchCard = true, BarSide = "Right" }

-- ---------- helpers ----------
local function find(parent: Instance?, path: string): Instance?
	local at = parent
	for _, name in ipairs(string.split(path, ".")) do
		at = at and at:FindFirstChild(name)
	end
	return at
end

local function label(parent: Instance?, path: string, text: string)
	local l = find(parent, path)
	if l and l:IsA("TextLabel") and l.Text ~= text then
		l.Text = text
	end
end

local function tint(parent: Instance?, path: string, color: Color3)
	local l = find(parent, path)
	if l and l:IsA("TextLabel") then
		l.TextColor3 = color
	end
end

local function visible(parent: Instance?, path: string, on: boolean)
	local o = find(parent, path)
	if o and o:IsA("GuiObject") then
		o.Visible = on
	end
end

local function press(parent: Instance?, path: string, fn: () -> ())
	local b = find(parent, path)
	if b and b:IsA("GuiButton") then
		b.Activated:Connect(fn)
	end
end

local function plain(s: string): string
	return (string.gsub(s, "<[^>]+>", ""))
end

local function fill(parent: Instance?, path: string, ...: any)
	local l = find(parent, path)
	if not l or not l:IsA("TextLabel") then
		return
	end
	local fmt = l:GetAttribute("Format")
	if typeof(fmt) ~= "string" then
		fmt = plain(l.Text)
		if string.find(fmt, "%%") then
			l:SetAttribute("Format", fmt)
		else
			fmt = nil
		end
	end
	local text = if typeof(fmt) == "string" then string.format(fmt, ...) else tostring((...))
	if l.Text ~= text then
		l.Text = text
	end
end

local function wear(key: Instance?, on: boolean)
	if not key or not key:IsA("GuiObject") then
		return
	end
	local color = key:GetAttribute(if on then "On" else "Off")
	local shade = key:FindFirstChild("Shade")
	if typeof(color) == "Color3" then
		key.BackgroundColor3 = color
		if shade and shade:IsA("GuiObject") then
			shade.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.35)
		end
	end
	local text = key:GetAttribute(if on then "TextOn" else "TextOff")
	if typeof(text) == "string" then
		label(key, "Label", text)
	end
end

local function commas(n: number): string
	local s = tostring(math.floor(n + 0.5))
	while true do
		local nextStr, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextStr
		if k == 0 then
			break
		end
	end
	return s
end

local function money(n: number): string
	local s = commas(n)
	return if n > 0 and s == "0" then "<1" else s
end

local function worth(n: number): string
	return money(n) .. " " .. (Config.Coins.Name or "Coins")
end

local function onPad(): boolean
	return Device.now() == "Pad"
end

local function focus(o: Instance?)
	if onPad() and o and o:IsA("GuiObject") then
		GuiService.SelectedObject = o
	end
end

local function getKit(): ScreenGui?
	if kit and kit.Parent then
		return kit
	end
	local pg = plr:FindFirstChildOfClass("PlayerGui")
	local g = pg and pg:FindFirstChild("FishingKit")
	if g and g:IsA("ScreenGui") then
		kit = g
		return g
	end
	return nil
end

local function window(name: string): GuiObject?
	local g = getKit()
	local w = g and g:FindFirstChild(name)
	return if w and w:IsA("GuiObject") then w else nil
end

local function dim(): GuiObject?
	local d = find(getKit(), "Dim")
	return if d and d:IsA("GuiObject") then d else nil
end

local function canSellNow(): boolean
	if _isLobby then
		return true
	end
	local phase = Workspace:GetAttribute("VS08_VoyagePhase")
	return phase == "PORT_PITSTOP" or phase == "ARRIVED"
end

local function activeList(): { BagEntry }
	if canSellNow() then
		-- At Port Pitstop or Lobby: show Storage (plus any unbanked voyage fish if present)
		if #_voyageFish == 0 then
			return _storageFish
		end
		local merged = table.clone(_storageFish)
		for _, v in ipairs(_voyageFish) do
			table.insert(merged, v)
		end
		return merged
	else
		-- At sea: show Voyage Catch first, then Storage preview
		local merged = table.clone(_voyageFish)
		for _, s in ipairs(_storageFish) do
			table.insert(merged, s)
		end
		return merged
	end
end

local function closeInternal(skipNotify: boolean?)
	if not openWin then
		return
	end
	local w = openWin
	openWin = nil
	Motion.close(w, dim())
	if onPad() then
		GuiService.SelectedObject = nil
	end
	if not skipNotify then
		UIManager.NotifyModalClosed("FishingKit")
	end
end

local function show(name: string): GuiObject?
	local w = window(name)
	if not w then
		return nil
	end
	if not UIManager.NotifyModalOpened("FishingKit") then
		return nil
	end
	local bar = window("Talk")
	if bar and bar.Visible then
		Motion.talk(bar, false)
	end
	if openWin and openWin ~= w then
		closeInternal(true)
	end
	openWin = w
	Motion.open(w, dim())
	return w
end

local function thumb(list: Instance?, bar: Instance?)
	if not list or not list:IsA("ScrollingFrame") or not bar or not bar:IsA("GuiObject") then
		return
	end
	local nub = bar:FindFirstChild("Thumb")
	if not nub or not nub:IsA("GuiObject") then
		return
	end
	local function update()
		local totalH = list.AbsoluteCanvasSize.Y
		local viewH = list.AbsoluteWindowSize.Y
		if totalH <= viewH + 1 then
			bar.Visible = false
			return
		end
		bar.Visible = true
		local frac = math.clamp(viewH / totalH, 0.12, 1)
		local yFrac = math.clamp(list.CanvasPosition.Y / math.max(totalH - viewH, 1), 0, 1)
		nub.Size = UDim2.fromScale(1, frac)
		nub.Position = UDim2.fromScale(0, yFrac * (1 - frac))
	end
	list:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(update)
	list:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(update)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(update)
	task.defer(update)
end

-- ---------- Fish Bag ----------
local function rarity(e: BagEntry): string
	return e.r
end

local function rank(e: BagEntry): number
	return (FishCatalog.RarityOrder[e.r :: any] or 1)
end

local sorts: { [string]: (BagEntry, BagEntry) -> boolean } = {
	Rarity = function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then
			return ra > rb
		end
		if a.v ~= b.v then
			return a.v > b.v
		end
		return a.w > b.w
	end,
	Value = function(a, b)
		if a.v ~= b.v then
			return a.v > b.v
		end
		return rank(a) > rank(b)
	end,
	Weight = function(a, b)
		if a.w ~= b.w then
			return a.w > b.w
		end
		return a.v > b.v
	end,
}

local function matches(e: BagEntry, words: string): boolean
	return string.find(string.lower(e.n), words, 1, true) ~= nil
		or string.find(string.lower(e.r), words, 1, true) ~= nil
end

local function entry(uid: string?): BagEntry?
	if not uid then
		return nil
	end
	for _, e in ipairs(_voyageFish) do
		if e.uid == uid then
			return e
		end
	end
	for _, e in ipairs(_storageFish) do
		if e.uid == uid then
			return e
		end
	end
	return nil
end

local function isHeldUid(uid: string?): boolean
	if not uid then
		return false
	end
	local char = plr.Character
	if not char then
		return false
	end
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Tool") and ch:GetAttribute("FishUid") == uid then
			return true
		end
	end
	return false
end

local function ringTo(snap: boolean?)
	local w = window("Bag")
	local ring = find(w, "RingClip.Ring")
	if not ring or not ring:IsA("GuiObject") then
		return
	end
	local c = if selected then cards[selected] else nil
	if not c or not c.Visible then
		ring.Visible = false
		return
	end
	ring.Visible = true
	Motion.glide(ring, c, snap)
end

local function detail(fresh: boolean)
	local w = window("Bag")
	local d = find(w, "Detail")
	local e = entry(selected)
	visible(w, "Detail", e ~= nil)
	if not d or not e then
		return
	end
	local def = FishCatalog.Get(e.speciesId)
	local rMeta = (FishCatalog.RarityMeta :: any)[e.r]
	local color = if rMeta then rMeta.Color else Color3.fromRGB(205, 210, 220)
	local oddsVal = if def and def.Chance and def.Chance > 0 then math.max(1, math.floor(1 / math.max(def.Chance / 100, 0.0001) + 0.5)) else 1

	fill(d, "Stage.Name", e.n .. (if e.isGiant then " [GIANT]" else ""))
	label(d, "Stage.Rarity", e.r .. (if e.isVoyage then " • UNSECURED" else ""))
	tint(d, "Stage.Rarity", color)
	local pic = find(d, "Stage.Fish")
	if pic and pic:IsA("ImageLabel") then
		pic.Image = Assets.fish(e.n)
		if fresh then
			Motion.swimIn(pic)
		end
	end
	fill(d, "Weight.Line", string.format("%gkg", e.w))
	fill(d, "Odds.Line", color:ToHex(), "1 in " .. commas(oddsVal))
	fill(d, "Sells.Line", worth(e.v))
	wear(find(d, "Favorite"), e.f == true)
	fill(d, "Sell.Label", money(e.v))
	local sellable = canSellNow() and (not e.isVoyage or _isLobby) and (not e.f)
	visible(d, "Sell", sellable)
	local holdLbl = find(d, "Hold.Label")
	if holdLbl and holdLbl:IsA("TextLabel") then
		holdLbl.Text = if isHeldUid(e.uid) then "Store" else "Hold"
	end
end

local function choose(uid: string?, snap: boolean?)
	local fresh = uid ~= shownSel
	selected = uid
	shownSel = uid or ""
	detail(fresh)
	ringTo(snap)
	if uid and not snap then
		Motion.hop(cards[uid])
	end
end

local function footer()
	local w = window("Bag")
	local foot = find(w, "Footer")
	if not w or not foot then
		return
	end
	local list = activeList()
	local total, upTo = 0, (FishCatalog.RarityOrder[caps[cap] :: any] or 7)
	for _, e in ipairs(_storageFish) do
		if not e.f and rank(e) <= upTo then
			total += e.v
		end
	end
	local selling = canSellNow()
	if selling then
		fill(w, "Header.Count", #_storageFish, _storageCap)
	else
		label(w, "Header.Count", string.format("%d / ∞", #_voyageFish))
	end
	visible(foot, "Note", not selling)
	visible(foot, "NoteSell", selling)
	if selling then
		label(foot, "NoteSell", string.format("Storage: %d/%d", #_storageFish, _storageCap))
		tint(foot, "NoteSell", Color3.fromRGB(176, 208, 228))
	else
		label(foot, "Note", string.format("Voyage: %d UNSECURED • Jual di Port Pitstop", #_voyageFish))
		tint(foot, "Note", Color3.fromRGB(255, 200, 90))
	end
	visible(foot, "Cap", selling)
	visible(foot, "SellAll", selling)
	fill(foot, "Cap.Label", caps[cap])
	local rMeta = (FishCatalog.RarityMeta :: any)[caps[cap]]
	if rMeta then
		tint(foot, "Cap.Label", rMeta.Color)
	end
	fill(foot, "SellAll.Label", money(total))
	local _ = list
end

local lastShown: { string } = {}

local function arrange(opened: boolean?, wave: boolean?)
	local w = window("Bag")
	if not w or not w.Visible then
		return
	end
	local words = string.lower(search)
	local list = table.clone(activeList())
	table.sort(list, sorts[sortBy])
	local shown: { string } = {}
	local kept = false
	for i, e in ipairs(list) do
		local on = (not onlyFavs or e.f == true) and (words == "" or matches(e, words))
		local c = cards[e.uid]
		if c then
			c.LayoutOrder = i
			c.Visible = on
			local star = c:FindFirstChild("Star")
			if star and star:IsA("GuiObject") and star.Visible ~= (e.f == true) then
				star.Visible = e.f == true
				if star.Visible and not opened then
					Motion.pop(star)
				end
			end
			label(c, "Sub", string.format("%gkg%s", e.w, if e.isVoyage then " • NEW" else ""))
		end
		if on then
			table.insert(shown, e.uid)
			kept = kept or (e.uid == selected)
		end
	end
	visible(w, "Empty", #list == 0)
	visible(w, "NoMatch", #list > 0 and #shown == 0)
	local now = selected
	if not kept then
		local at = if entry(selected) then 1 else table.find(lastShown, selected :: any) or 1
		now = shown[math.min(at, #shown)]
	end
	lastShown = shown
	choose(now, true)
	if wave then
		local sf = find(w, "List")
		if sf and sf:IsA("ScrollingFrame") then
			sf.CanvasPosition = Vector2.zero
			Motion.ripple(sf, WAVE_TILES)
		end
	end
	arrangeRun += 1
	local me = arrangeRun
	task.defer(function()
		RunService.Heartbeat:Wait()
		if me ~= arrangeRun then
			return
		end
		ringTo(true)
		if opened and selected and cards[selected] then
			focus(cards[selected]:FindFirstChild("Hit"))
		elseif opened then
			focus(find(window("Bag"), "Header.All"))
		end
	end)
end

local function tile(template: GuiObject, list: Instance, e: BagEntry, order: number): GuiObject
	local c = template:Clone()
	c.Name = "FishCard"
	c.LayoutOrder = order
	local rMeta = (FishCatalog.RarityMeta :: any)[e.r]
	local rCol = if rMeta then rMeta.Color else Color3.fromRGB(205, 210, 220)
	label(c, "Title", e.n)
	tint(c, "Title", rCol)
	label(c, "Sub", string.format("%gkg%s", e.w, if e.isVoyage then " • NEW" else ""))
	local pic = c:FindFirstChild("Fish")
	if pic and pic:IsA("ImageLabel") then
		pic.Image = Assets.fish(e.n)
	end
	visible(c, "Star", e.f == true)
	local uid = e.uid
	press(c, "Hit", function()
		choose(uid)
	end)
	c.Visible = true
	c.Parent = list
	Motion.tile(c)
	return c
end

local function sync(opened: boolean?)
	local w = window("Bag")
	if not w or not w.Visible then
		return
	end
	local list, template = find(w, "List"), find(w, "CardTemplate")
	if not list or not template or not template:IsA("GuiObject") then
		return
	end
	syncRun += 1
	local me = syncRun
	local cur = activeList()
	local live: { [string]: boolean } = {}
	for _, e in ipairs(cur) do
		live[e.uid] = true
	end
	for uid, c in pairs(cards) do
		if not live[uid] then
			c:Destroy()
			cards[uid] = nil
		end
	end
	footer()
	task.spawn(function()
		local order = table.clone(cur)
		table.sort(order, sorts[sortBy])
		local t0 = os.clock()
		for i, e in ipairs(order) do
			if not cards[e.uid] then
				cards[e.uid] = tile(template, list, e, i)
				if os.clock() - t0 > TILE_BUDGET then
					RunService.Heartbeat:Wait()
					if me ~= syncRun then
						return
					end
					t0 = os.clock()
				end
			end
		end
		arrange(opened)
	end)
end

local function headerKeys()
	local head = find(window("Bag"), "Header")
	wear(find(head, "All"), not onlyFavs)
	wear(find(head, "Favorites"), onlyFavs)
	for name in pairs(sorts) do
		wear(find(head, "Sort" .. name), sortBy == name)
	end
end

-- ---------- Rods (10-Tier RodCatalog) ----------
local function stat(c: Instance, name: string, value: string, good: boolean)
	local l = c:FindFirstChild(name)
	local color = l and l:GetAttribute(if good then "Good" else "Plain")
	fill(c, name, if typeof(color) == "Color3" then color:ToHex() else "ffffff", value)
end

local function showRods()
	local w = window("Rods")
	if not w then
		return
	end
	local allRods = RodCatalog.GetAll()
	local eqDef = RodCatalog.Get(_equippedRod)
	fill(w, "Header.Count", eqDef.DisplayName)

	local portOrLobby = canSellNow()
	local highestSector = tonumber(plr:GetAttribute("STS_HighestSector")) or 1
	for _, rod in ipairs(allRods) do
		local c = rodCards[rod.Id]
		if not c then
			continue
		end
		local owned = _ownedRods[rod.Id] == true
		local equipped = owned and (_equippedRod == rod.Id)
		local unlocked = RodCatalog.CanUnlock(rod.Id, highestSector)
		local equipBtn = c:FindFirstChild("Equip")
		if equipBtn and equipBtn:IsA("GuiButton") then
			equipBtn.Visible = true
			local lbl = equipBtn:FindFirstChild("Label")
			if equipped then
				equipBtn.BackgroundColor3 = Color3.fromRGB(64, 72, 86)
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = "EQUIPPED"
				end
			elseif owned then
				equipBtn.BackgroundColor3 = Color3.fromRGB(46, 152, 92)
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = "EQUIP"
				end
			elseif not unlocked then
				equipBtn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = string.format("SECTOR %d", rod.RequiredSector)
				end
			elseif not portOrLobby then
				equipBtn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = string.format("%dc (PORT)", rod.Price)
				end
			elseif _coins >= rod.Price then
				equipBtn.BackgroundColor3 = Color3.fromRGB(224, 156, 36)
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = string.format("BUY %dc", rod.Price)
				end
			else
				equipBtn.BackgroundColor3 = Color3.fromRGB(74, 80, 94)
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = string.format("BUY %dc", rod.Price)
				end
			end
			local shade = equipBtn:FindFirstChild("Shade")
			if shade and shade:IsA("GuiObject") then
				shade.BackgroundColor3 = equipBtn.BackgroundColor3:Lerp(Color3.new(0, 0, 0), 0.35)
			end
		end
	end
end

local function rodList(w: GuiObject)
	local list, template = find(w, "List"), find(w, "RodTemplate")
	if next(rodCards) ~= nil or not list or not template or not template:IsA("GuiObject") then
		return
	end
	local allRods = RodCatalog.GetAll()
	for idx, rod in ipairs(allRods) do
		local c = template:Clone()
		c.Name = "RodCard_" .. rod.Id
		c.LayoutOrder = idx
		fill(c, "Name", rod.DisplayName)
		label(c, "Desc", string.format("Tier %d • Max %s kg", rod.Tier, commas(rod.MaxWeightKg)))
		stat(c, "Stat1", string.format("x%g", rod.LuckMult), rod.LuckMult > 1.0)
		stat(c, "Stat2", string.format("%skg", commas(rod.MaxWeightKg)), rod.MaxWeightKg > 15)
		stat(c, "Stat3", string.format("x%g", rod.ReelSpeed), rod.ReelSpeed > 1.0)

		local pic = c:FindFirstChild("Rod")
		if pic and pic:IsA("ImageLabel") then
			local img = Assets.Rod[rod.DisplayName] or Assets.Rod["Vanta Rod"]
			pic.Visible = img ~= nil
			pic.Image = img or ""
		end
		local edge = c:FindFirstChild("Edge")
		if edge and edge:IsA("UIStroke") then
			edge.Color = if rod.Tier >= 9 then Color3.fromRGB(0, 240, 255) elseif rod.Tier >= 7 then Color3.fromRGB(255, 196, 60) else Color3.fromRGB(160, 210, 255)
		end
		local equip = c:FindFirstChild("Equip")
		if equip and equip:IsA("GuiButton") then
			Motion.key(equip)
			equip.Activated:Connect(function()
				if not _econFunc then
					return
				end
				if _ownedRods[rod.Id] then
					if _equippedRod == rod.Id then
						return
					end
					local res = safeInvoke("EquipRod", rod.Id)
					if type(res) == "table" and res.Ok then
						_equippedRod = tostring(res.EquippedRod or rod.Id)
						showRods()
					end
				elseif canSellNow() and RodCatalog.CanUnlock(rod.Id, tonumber(plr:GetAttribute("STS_HighestSector")) or 1) and _coins >= rod.Price then
					local res = safeInvoke("BuyRod", rod.Id)
					if type(res) == "table" and res.Ok then
						_ownedRods[rod.Id] = true
						_equippedRod = tostring(res.EquippedRod or rod.Id)
						_coins = tonumber(res.NewCoins) or _coins
						showRods()
					elseif type(res) == "table" and res.Reason == "TOO_FAR" then
						local lbl = equip:FindFirstChild("Label")
						if lbl and lbl:IsA("TextLabel") then
							local prev = lbl.Text
							lbl.Text = "GO TO ROD SHOP"
							task.delay(1.4, function()
								if lbl.Parent and lbl.Text == "GO TO ROD SHOP" then
									lbl.Text = prev
								end
							end)
						end
					end
				end
			end)
		end
		c.Visible = true
		c.Parent = list
		rodCards[rod.Id] = c
	end
end

-- ---------- Settings ----------
local function applyScale()
	local g = kit
	if not g then
		return
	end
	local s = math.clamp(0.88 + set.UiSize * 0.24, 0.85, 1.12)
	for _, n in ipairs({ "Bag", "Rods", "Settings", "Talk", "Alert" }) do
		local w = window(n)
		if w then
			local sc = w:FindFirstChild("UiScale") :: UIScale?
			if not sc then
				sc = Instance.new("UIScale")
				sc.Name = "UiScale"
				sc.Parent = w
			end
			sc.Scale = s
		end
	end
end

local function applySettings()
	local w = window("Settings")
	if not w then
		return
	end
	for i, v in ipairs(SIZES) do
		wear(find(w, "UiSize.Pick" .. i), math.abs(set.UiSize - v) < 0.05)
	end
	wear(find(w, "CatchCard.Pick1"), set.CatchCard == true)
	wear(find(w, "CatchCard.Pick2"), set.CatchCard == false)
	wear(find(w, "BarSide.Pick1"), set.BarSide == "Left")
	wear(find(w, "BarSide.Pick2"), set.BarSide == "Right")
	applyScale()
end

local function wireSettings()
	local w = window("Settings")
	if not w then
		return
	end
	for i, v in ipairs(SIZES) do
		press(w, "UiSize.Pick" .. i, function()
			set.UiSize = v
			applySettings()
		end)
	end
	press(w, "CatchCard.Pick1", function()
		set.CatchCard = true
		applySettings()
	end)
	press(w, "CatchCard.Pick2", function()
		set.CatchCard = false
		applySettings()
	end)
	visible(w, "BarSide", false)
end

-- ---------- Merchant Talk ----------
local function totalSellableCoins(): number
	local t = 0
	for _, e in ipairs(_storageFish) do
		if not e.f then
			t += e.v
		end
	end
	return t
end

local function gain(bar: GuiObject)
	local coins = totalSellableCoins()
	local words, sum = find(bar, "Answer1.Line"), find(bar, "Answer1.Gain")
	local look = if coins > 0 then "On" else "Off"
	if words and words:IsA("TextLabel") and typeof(words:GetAttribute(look)) == "Color3" then
		words.TextColor3 = words:GetAttribute(look) :: Color3
	end
	if sum and sum:IsA("TextLabel") then
		if typeof(sum:GetAttribute(look)) == "Color3" then
			sum.TextColor3 = sum:GetAttribute(look) :: Color3
		end
		local none = sum:GetAttribute("TextOff")
		if coins > 0 or typeof(none) ~= "string" then
			fill(bar, "Answer1.Gain", worth(coins))
		else
			sum.Text = none
		end
	end
end

local function talk(on: boolean, picked: number?)
	local bar = window("Talk")
	if not bar then
		return
	end
	if on then
		if not UIManager.NotifyModalOpened("FishingKit") then
			return
		end
		closeInternal(true)
		gain(bar)
		Motion.talk(bar, true)
		focus(find(bar, "Answer1"))
	elseif bar.Visible then
		Motion.talk(bar, false, picked)
		UIManager.NotifyModalClosed("FishingKit")
		if onPad() then
			GuiService.SelectedObject = nil
		end
	end
end

local function answer(n: number)
	local bar = window("Talk")
	if not bar or not bar.Visible then
		return
	end
	talk(false, n)
	if n == 1 then
		if _econFunc and canSellNow() then
			task.spawn(function()
				local res = safeInvoke("SellAllFish")
				if type(res) == "table" and res.Ok then
					BagUI.sold(tonumber(res.SoldCount) or 0, tonumber(res.CoinsEarned) or 0)
				elseif type(res) == "table" and res.Reason == "TOO_FAR" then
					BagUI.note("Far")
				elseif type(res) == "table" and res.Reason == "EMPTY" then
					BagUI.note("Empty")
				end
			end)
		else
			BagUI.note("Far")
		end
	elseif n == 2 then
		BagUI.openBag()
	end
end

-- ---------- Public API ----------
function BagUI.openBag()
	local w = show("Bag")
	if not w then
		return
	end
	onlyFavs, search = false, ""
	local box = find(w, "Search.Box")
	if box and box:IsA("TextBox") then
		box.Text = ""
	end
	headerKeys()
	sync(true)
end

function BagUI.openMerchantTalk()
	talk(true)
end

function BagUI.openRods()
	local w = show("Rods")
	if w then
		rodList(w)
		showRods()
		local first = RodCatalog.GetAll()[1]
		local c = if first then rodCards[first.Id] else nil
		focus(if c then c:FindFirstChild("Equip") else find(w, "Close"))
	end
end

function BagUI.openSettings()
	show("Settings")
	applySettings()
end

function BagUI.closeAll()
	local bar = window("Talk")
	if bar and bar.Visible then
		talk(false)
	end
	closeInternal(false)
end

function BagUI.note(name: string)
	local alert = find(kit, "Alert")
	if alert and alert:IsA("GuiObject") then
		alert.Visible = true
	end
	for _, line in if alert then alert:GetChildren() else {} do
		if line:IsA("GuiObject") then
			if line.Name == name then
				Motion.note(line, 1.8, 0.5)
			else
				Motion.noteOff(line)
			end
		end
	end
end

function BagUI.sold(_count: number, coins: number)
	if _count > 0 or coins > 0 then
		Sfx.play("Sell")
	end
	local layer = find(getKit(), "Fly")
	local pg = plr:FindFirstChildOfClass("PlayerGui")
	local into: Instance? = nil
	if pg then
		local toolHud = pg:FindFirstChild("VS05_ToolHUD")
		local lobbyHud = pg:FindFirstChild("STS_LobbyFishingHUD")
		into = (toolHud and toolHud:FindFirstChild("FishBagCard")) or (lobbyHud and lobbyHud:FindFirstChild("Btn_LobbyFishBag"))
	end
	if Config.Sell.Glints and layer and layer:IsA("GuiObject") and into and into:IsA("GuiObject") and into.Visible then
		layer.Visible = true
		local from = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		Motion.fly(layer, from, into, math.clamp(4 + math.floor(math.log10(math.max(coins, 1)) * 2.5), 5, 12))
	end
end

function BagUI.showCatch(fishData: { SpeciesId: string?, DisplayName: string?, Rarity: string?, WeightKg: number?, ValueCoins: number?, IsGiant: boolean?, IsNew: boolean? })
	if not set.CatchCard or UIManager.IsAnyModalOpen() then
		return
	end
	local cFrame = window("Catch")
	if not cFrame then
		return
	end
	local speciesId = fishData.SpeciesId or (fishData :: any).Id
	local def = if speciesId then FishCatalog.Get(speciesId) else nil
	local dName = fishData.DisplayName or (fishData :: any).Name or (if def then def.DisplayName else "Fish")
	local rName = fishData.Rarity or (if def then def.Rarity else "Common")
	local rMeta = (FishCatalog.RarityMeta :: any)[rName]
	local rCol = if rMeta then rMeta.Color else Color3.fromRGB(205, 210, 220)
	local wKg = tonumber(fishData.WeightKg) or tonumber((fishData :: any).Weight) or 1
	local rawVal = if fishData.ValueCoins ~= nil then fishData.ValueCoins else (fishData :: any).Value
	local val = if rawVal ~= nil then tonumber(rawVal) else nil

	_catchSeq += 1
	local mySeq = _catchSeq

	local fishImg = find(cFrame, "Fish")
	if fishImg and fishImg:IsA("ImageLabel") then
		fishImg.Image = Assets.fish(dName)
	end
	local glow = find(cFrame, "Glow")
	if glow and glow:IsA("ImageLabel") then
		glow.ImageColor3 = rCol
	end
	local rays = find(cFrame, "Rays")
	if rays and rays:IsA("ImageLabel") then
		rays.ImageColor3 = rCol
		rays.Rotation = 0
	end
	local isNew = fishData.IsNew == true or (fishData :: any).New == true or (speciesId ~= nil and not _caughtSpecies[speciesId])
	if speciesId then
		_caughtSpecies[speciesId] = true
	end
	visible(cFrame, "New", isNew)
	local giantTag = if fishData.IsGiant then " [GIANT]" else ""
	local valPart = if val ~= nil then string.format(" • +%dc", val) else ""
	label(cFrame, "Line", string.format("%s%s • %g kg%s", dName, giantTag, wKg, valPart))
	tint(cFrame, "Line", rCol)

	cFrame.Visible = true
	local strayScale = cFrame:FindFirstChild("UiScale")
	if strayScale then
		strayScale:Destroy()
	end
	local sc = cFrame:FindFirstChild("CatchScale") :: UIScale?
	if not sc then
		sc = Instance.new("UIScale")
		sc.Name = "CatchScale"
		sc.Parent = cFrame
	end
	sc.Scale = 0.72
	TweenService:Create(sc, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	task.spawn(function()
		local t0 = os.clock()
		while _catchSeq == mySeq and cFrame.Visible and (os.clock() - t0) < 2.6 do
			local dt = RunService.RenderStepped:Wait()
			if rays and rays:IsA("ImageLabel") then
				rays.Rotation += dt * 32
			end
		end
		if _catchSeq == mySeq and cFrame.Visible then
			TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.85 }):Play()
			task.delay(0.18, function()
				if _catchSeq == mySeq then
					cFrame.Visible = false
				end
			end)
		end
	end)
end

local function convertRecords(rawList: any, isVoyage: boolean): { BagEntry }
	local out: { BagEntry } = {}
	if type(rawList) ~= "table" then
		return out
	end
	for _, rec in ipairs(rawList) do
		if type(rec) == "table" and type(rec.Uid) == "string" and type(rec.SpeciesId) == "string" then
			local def = FishCatalog.Get(rec.SpeciesId)
			local dName = if def then def.DisplayName else rec.SpeciesId
			local rName = if def then def.Rarity else tostring(rec.Rarity or "Common")
			table.insert(out, {
				uid = rec.Uid,
				speciesId = rec.SpeciesId,
				n = dName,
				w = tonumber(rec.WeightKg) or 0.5,
				v = tonumber(rec.ValueCoins) or (if def then def.BaseValue else 20),
				r = rName,
				f = rec.Locked == true,
				isGiant = rec.IsGiant == true,
				isVoyage = isVoyage,
			})
		end
	end
	return out
end

function BagUI.updateVoyageBag(rawList: any)
	_voyageFish = convertRecords(rawList, true)
	if openWin == window("Bag") then
		sync(false)
	end
end

function BagUI.start(opts: { IsLobby: boolean? }?)
	if _started then
		return
	end
	_started = true
	if opts and opts.IsLobby ~= nil then
		_isLobby = opts.IsLobby == true
	end

	local remotes = ReplicatedStorage:WaitForChild("Remotes", 15)
	if remotes then
		_econFunc = remotes:WaitForChild("STS_PortEconomyAction", 15) :: RemoteFunction?
		_profSyncRemote = remotes:WaitForChild("STS_ProfileFishingSync", 15) :: RemoteEvent?
		if _isLobby then
			_fishActRemote = remotes:WaitForChild("STS_LobbyFishAction", 15) :: RemoteEvent?
		else
			_fishActRemote = remotes:WaitForChild("STS_FishingAction", 15) :: RemoteEvent?
		end
	end

	if _profSyncRemote then
		_profSyncRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			if type(payload.FishInventory) == "table" then
				_storageFish = convertRecords(payload.FishInventory, false)
			end
			if type(payload.OwnedRods) == "table" then
				_ownedRods = payload.OwnedRods
			end
			if type(payload.EquippedRod) == "string" then
				_equippedRod = payload.EquippedRod
			end
			if type(payload.StorageCap) == "number" then
				_storageCap = payload.StorageCap
			end
			if type(payload.Coins) == "number" then
				_coins = payload.Coins
			end
			if type(payload.FishBestiary) == "table" then
				for spId in pairs(payload.FishBestiary) do
					_caughtSpecies[spId] = true
				end
			end
			if openWin == window("Bag") then
				sync(false)
			elseif openWin == window("Rods") then
				showRods()
			end
			local talkBar = window("Talk")
			if talkBar and talkBar.Visible then
				gain(talkBar)
			end
		end)
	end

	if _econFunc then
		task.spawn(function()
			safeInvoke("SyncProfile")
		end)
	end

	plr:GetAttributeChangedSignal("STS_Coins"):Connect(function()
		_coins = tonumber(plr:GetAttribute("STS_Coins")) or _coins
		if openWin == window("Rods") then
			showRods()
		end
	end)

	plr:GetAttributeChangedSignal("STS_EquippedRod"):Connect(function()
		_equippedRod = tostring(plr:GetAttribute("STS_EquippedRod") or _equippedRod)
		if openWin == window("Rods") then
			showRods()
		end
	end)

	Workspace:GetAttributeChangedSignal("VS08_VoyagePhase"):Connect(function()
		if openWin == window("Bag") then
			sync(false)
		elseif openWin == window("Rods") then
			showRods()
		end
	end)

	UIManager.RegisterModal("FishingKit", function()
		BagUI.closeAll()
	end)

	task.spawn(function()
		local pg = plr:WaitForChild("PlayerGui", 15)
		local g = if pg then pg:WaitForChild("FishingKit", 30) else nil
		if not g or not g:IsA("ScreenGui") then
			warn("[Fishing] no FishingKit in PlayerGui")
			return
		end
		kit = g
		UIManager.RegisterScreenGui(g)
		Theme.paint(g, "DeepSea")

		task.spawn(function()
			local preloadIds: { string } = { Assets.Rays, Assets.Flare, Assets.Glow }
			for _, id in pairs(Assets.Fish) do
				table.insert(preloadIds, id)
			end
			pcall(function()
				ContentProvider:PreloadAsync(preloadIds)
			end)
		end)

		-- Always hide Vanta demo Hud & Admin so Save The Ship! HUD stays clean
		visible(g, "Hud", false)
		visible(g, "Admin", false)
		visible(g, "Catch", false)
		visible(g, "Talk", false)
		visible(g, "Dim", false)
		visible(g, "Fly", false)
		visible(g, "Alert", false)
		for _, n in ipairs(WINDOWS) do
			visible(g, n, false)
		end

		Motion.keys(g)
		for _, n in ipairs(WINDOWS) do
			press(g, n .. ".Close", function()
				closeInternal(false)
			end)
			local x = find(g, n .. ".Close")
			if x and x:IsA("GuiButton") then
				Motion.cross(x)
			end
		end

		local bag = window("Bag")
		local head = find(bag, "Header")
		press(head, "All", function()
			onlyFavs = false
			headerKeys()
			arrange(false, true)
		end)
		press(head, "Favorites", function()
			onlyFavs = true
			headerKeys()
			arrange(false, true)
		end)
		for name in pairs(sorts) do
			press(head, "Sort" .. name, function()
				sortBy = name
				headerKeys()
				arrange(false, true)
			end)
		end
		local box = find(bag, "Search.Box")
		if box and box:IsA("TextBox") then
			box:GetPropertyChangedSignal("Text"):Connect(function()
				if search ~= box.Text then
					search = box.Text
					arrange()
				end
			end)
		end

		press(bag, "Detail.Hold", function()
			if not selected or not _fishActRemote then
				return
			end
			if isHeldUid(selected) then
				_fishActRemote:FireServer("StoreFish")
			else
				_fishActRemote:FireServer("HoldFish", selected)
			end
			closeInternal(false)
		end)

		press(bag, "Detail.Favorite", function()
			if not selected or not _econFunc then
				return
			end
			local uid = selected
			task.spawn(function()
				local res = safeInvoke("ToggleFavorite", uid)
				if type(res) == "table" and res.Ok then
					local e = entry(uid)
					if e then
						e.f = res.Locked == true
					end
					detail(false)
					arrange(false, false)
					footer()
				end
			end)
		end)

		press(bag, "Detail.Sell", function()
			if not selected or not _econFunc or not canSellNow() then
				return
			end
			local uid = selected
			task.spawn(function()
				local res = safeInvoke("SellFish", uid)
				if type(res) == "table" and res.Ok then
					BagUI.sold(tonumber(res.SoldCount) or 1, tonumber(res.CoinsEarned) or 0)
					for i, rec in ipairs(_storageFish) do
						if rec.uid == uid then
							table.remove(_storageFish, i)
							break
						end
					end
					sync(false)
				elseif type(res) == "table" and res.Reason == "TOO_FAR" then
					local btn = find(bag, "Detail.Sell")
					local lbl = if btn then btn:FindFirstChild("Label") else nil
					if lbl and lbl:IsA("TextLabel") then
						local prev = lbl.Text
						lbl.Text = "GO TO MERCHANT"
						task.delay(1.4, function()
							if lbl.Parent and lbl.Text == "GO TO MERCHANT" then
								lbl.Text = prev
							end
						end)
					end
				end
			end)
		end)

		press(bag, "Footer.SellAll", function()
			if not _econFunc or not canSellNow() then
				return
			end
			local maxOrder = (FishCatalog.RarityOrder :: any)[caps[cap]] or 7
			task.spawn(function()
				local res = safeInvoke("SellAllFish", maxOrder)
				if type(res) == "table" and res.Ok then
					BagUI.sold(tonumber(res.SoldCount) or 0, tonumber(res.CoinsEarned) or 0)
					local kept: { BagEntry } = {}
					for _, rec in ipairs(_storageFish) do
						if rec.f or rank(rec) > maxOrder then
							table.insert(kept, rec)
						end
					end
					_storageFish = kept
					sync(false)
				elseif type(res) == "table" and res.Reason == "TOO_FAR" then
					local btn = find(bag, "Footer.SellAll")
					local lbl = if btn then btn:FindFirstChild("Label") else nil
					if lbl and lbl:IsA("TextLabel") then
						local prev = lbl.Text
						lbl.Text = "GO TO MERCHANT"
						task.delay(1.4, function()
							if lbl.Parent and lbl.Text == "GO TO MERCHANT" then
								lbl.Text = prev
							end
						end)
					end
				end
			end)
		end)

		press(bag, "Footer.Cap", function()
			cap = cap % #caps + 1
			footer()
		end)

		local list = find(bag, "List")
		if list and list:IsA("ScrollingFrame") then
			list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				ringTo(true)
			end)
		end
		thumb(list, find(bag, "ScrollBar"))
		local rods = window("Rods")
		thumb(find(rods, "List"), find(rods, "ScrollBar"))

		local merchantName = if Config.Merchant.Name ~= "" then Config.Merchant.Name else "Fish Merchant"
		fill(g, "Talk.Who", merchantName)
		for i = 1, 3 do
			press(g, "Talk.Answer" .. i, function()
				answer(i)
			end)
			local row = find(g, "Talk.Answer" .. i)
			if row and row:IsA("GuiButton") then
				Motion.row(row)
			end
		end

		wireSettings()
		applySettings()
		local vpConn: RBXScriptConnection? = nil
		local function bindCam(cam: Camera?)
			if vpConn then
				vpConn:Disconnect()
				vpConn = nil
			end
			if cam then
				vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyScale)
				applyScale()
			end
		end
		bindCam(Workspace.CurrentCamera)
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			bindCam(Workspace.CurrentCamera)
		end)

		UserInputService.InputBegan:Connect(function(i, processed)
			if processed then
				return
			end
			if i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.ButtonB then
				local bar = window("Talk")
				if bar and bar.Visible then
					answer(3)
				elseif openWin then
					closeInternal(false)
				end
			end
		end)
	end)
end

return BagUI
