--!strict
-- V22FishingClient (V2.2): Authentic VantaFishing Client (Mode "Tap" — Click Fast!) adapted for S.S. Mayday.
-- Uses real Vanta modules (CastBar, CatchShow, CatchTag, FishPuff, PlainIdle, RodPose, RodFlex, Line, Bobber, Fight, Hooked, Monster)
-- with ShipHorizCF + deltaShipHorizCF advection, Slot [3] ("Rod"), CoreGui Backpack disable, and VoyageCatchBag UI.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local Arc = require(FishingShared:WaitForChild("Arc"))
local Bobber = require(FishingShared:WaitForChild("Bobber"))
local CastBar = require(FishingShared:WaitForChild("CastBar"))
local CastCamera = require(FishingShared:WaitForChild("CastCamera"))
local CatchShow = require(FishingShared:WaitForChild("CatchShow"))
local Device = require(FishingShared:WaitForChild("Device"))
local Fight = require(FishingShared:WaitForChild("Fight"))
local FishBody = require(FishingShared:WaitForChild("FishBody"))
local FishLook = require(FishingShared:WaitForChild("FishLook"))
local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
local FishPuff = require(FishingShared:WaitForChild("FishPuff"))
local HeldTag = require(FishingShared:WaitForChild("HeldTag"))
local Hooked = require(FishingShared:WaitForChild("Hooked"))
local Line = require(FishingShared:WaitForChild("Line"))
local Merchant = require(FishingShared:WaitForChild("Merchant"))
local PlainIdle = require(FishingShared:WaitForChild("PlainIdle"))
local RodFlex = require(FishingShared:WaitForChild("RodFlex"))
local RodPose = require(FishingShared:WaitForChild("RodPose"))
local SellToss = require(FishingShared:WaitForChild("SellToss"))
local Sfx = require(FishingShared:WaitForChild("Sfx"))
local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))
local Water = require(FishingShared:WaitForChild("Water"))
local WaterFx = require(FishingShared:WaitForChild("WaterFx"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local slotRemote = remotes:WaitForChild("VS06_SetSlot") :: RemoteEvent
local actionRemote = remotes:WaitForChild("STS_FishingAction") :: RemoteEvent
local fxRemote = remotes:WaitForChild("STS_FishingFX") :: RemoteEvent
local bagSyncRemote = remotes:WaitForChild("STS_VoyageBagSync") :: RemoteEvent

local fxFolder = Workspace:FindFirstChild("FishingFX")
if not fxFolder then
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "FishingFX"
	fxFolder.Parent = Workspace
end

Sfx.start(fxFolder)
WaterFx.start(fxFolder)
CastCamera.start()
CatchShow.start(fxFolder :: Folder)
FishPuff.start()
HeldTag.start()
Merchant.start()
SellToss.start(fxFolder)

type Rod = {
	tool: Tool,
	press: () -> (),
	lift: () -> (),
	handle: BasePart,
	tip: Bone?,
	bones: { Bone },
	weights: { number },
	bob: Bobber.State,
	fight: Fight.State,
	hook: Hooked.State,
	line: Line.State,
	linePts: { Bone },
	linePos: { Vector3 },
	lineOn: boolean,
	castOff: Vector3,
	bobPos: Vector3,
	pose: RodPose.State,
	flex: RodFlex.State,
	pullDir: Vector3,
	phase: string,
	phaseAt: number,
	nibbleAt: number,
	nibbleNext: number,
	spool: Bone?,
	crank: Bone?,
	spin: number,
	spinVel: number,
	lastProg: number,
	splashed: boolean,
	fxProg: number,
	thrashAt: number,
	reelAt: Vector3?,
	reelDry: boolean,
	buoyOn: boolean,
	buoyY: number,
	buoyV: number,
	buoyN: Vector3,
	conns: { RBXScriptConnection },
}

local rods: { [Tool]: Rod } = {}
local rng = Random.new()

local charging, chargeAt = false, 0
local holding = false
local pressedDown = false
local finger: InputObject? = nil
local fingerAt: Vector2? = nil
local fingerFrom: Vector2? = nil
local tapCount = 0
local tapBump = 0
local tapsOut: { number } = {}
local tapOwed = 0
local TAP_LOST = 0.6
local seenProg = 0

local _prevShipHorizCF: CFrame? = nil
local _voyageBag: { { Uid: string, SpeciesId: string, WeightKg: number, ValueCoins: number, IsGiant: boolean? } } = {}
local _storageFish: { { Uid: string, SpeciesId: string, WeightKg: number, ValueCoins: number, IsGiant: boolean? } } = {}
local _ownedRods: { [string]: boolean } = { DriftwoodRod = true }
local _equippedRod = tostring(localPlayer:GetAttribute("STS_EquippedRod") or "DriftwoodRod")
local _storageCap = 300
local _coins = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0
local _bagCap = 15
local econFunc = remotes:WaitForChild("STS_PortEconomyAction", 10) :: RemoteFunction?

local function gui(name: string): Instance?
	return playerGui:FindFirstChild(name)
end

local function overWater(pos: Vector3): boolean
	local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
	local lp = shipHorizCF:PointToObjectSpace(pos)
	return not ShipFrame.IsInsideHull2D(lp, 4.0)
end

local function chainZ(bone: Bone): number
	local cf = bone.CFrame
	local p = bone.Parent
	while p and p:IsA("Bone") do
		cf = p.CFrame * cf
		p = p.Parent
	end
	return -cf.Position.Z
end

local function blankBones(handle: BasePart): ({ Bone }, { number })
	local list: { Bone } = {}
	for _, d in ipairs(handle:GetDescendants()) do
		local n = d:IsA("Bone") and tonumber(string.match(d.Name, "^Blank(%d+)$"))
		if n then
			list[n] = d :: Bone
		end
	end
	local n = #list
	local ws, sum = {}, 0
	if n < 2 then
		return list, ws
	end
	local zs = {}
	for i, b in ipairs(list) do
		zs[i] = chainZ(b)
	end
	local tip = zs[n] + (zs[n] - zs[n - 1])
	for i = 1, n do
		local z1 = if i < n then zs[i + 1] else tip
		local mid = ((zs[i] + z1) / 2 - zs[1]) / (tip - zs[1])
		ws[i] = (z1 - zs[i]) * mid ^ 1.6
		sum += ws[i]
	end
	for i = 1, n do
		ws[i] /= sum
	end
	return list, ws
end

local function aimPoint(): Vector3
	local cam = Workspace.CurrentCamera
	local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = -shipHorizCF.RightVector
	if cam then
		local look = cam.CFrame.LookVector
		local dev = Device.now()
		if dev == "Touch" and fingerAt then
			look = cam:ScreenPointToRay(fingerAt.X, fingerAt.Y).Direction
		elseif dev == "Mouse" and UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
			local m = UserInputService:GetMouseLocation()
			look = cam:ViewportPointToRay(m.X, m.Y).Direction
		end
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			dir = flat.Unit
		end
	elseif hrp then
		local flat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		if flat.Magnitude > 0.05 then
			dir = flat.Unit
		end
	end
	local origin = if hrp then hrp.Position else shipHorizCF.Position
	local power = Arc.meter(os.clock() - chargeAt, FishingConfig.Cast.FillTime)
	local dist = FishingConfig.Cast.MinDistance + (FishingConfig.Cast.MaxDistance - FishingConfig.Cast.MinDistance) * power
	local candidateWorld = Vector3.new(origin.X + dir.X * dist, Water.seaLevel(), origin.Z + dir.Z * dist)
	local lp = shipHorizCF:PointToObjectSpace(candidateWorld)
	if ShipFrame.IsInsideHull2D(lp, 4.5) then
		lp = ShipFrame.ClampOutsideHull2D(lp, 4.5)
	end
	return shipHorizCF:PointToWorldSpace(lp)
end

local function mine(r: Rod): boolean
	return r.tool.Parent ~= nil and r.tool.Parent == localPlayer.Character
end

local function stopDefaultToolNone(char: Model?)
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
	if not anim then
		return
	end
	for _, tr in ipairs(anim:GetPlayingAnimationTracks()) do
		local name = string.lower(tr.Name)
		local animId = if tr.Animation then string.lower(tr.Animation.AnimationId) else ""
		if string.find(name, "toolnone", 1, true) or string.find(animId, "507768375", 1, true) or string.find(animId, "182393478", 1, true) then
			tr:Stop(0.05)
		end
	end
end

local function untrack(tool: Instance)
	local r = rods[tool :: Tool]
	if r then
		rods[tool :: Tool] = nil
		for _, c in ipairs(r.conns) do
			c:Disconnect()
		end
		Bobber.destroy(r.bob)
		Line.destroy(r.line)
		Hooked.destroy(r.hook)
		RodPose.release(r.pose)
		PlainIdle.stop(tool :: Tool)
	end
end

local function track(tool: Instance)
	if not tool:IsA("Tool") or string.sub(tool.Name, 1, 11) ~= "FishingRod_" or rods[tool] then
		return
	end
	local handle = tool:WaitForChild("Handle", 10)
	if not handle or not handle:IsA("BasePart") or rods[tool] then
		return
	end
	local tip = handle:FindFirstChild("TipRing", true)
	local spool = handle:FindFirstChild("Spool", true)
	local crank = handle:FindFirstChild("Crank", true)
	local rodId = tostring(tool:GetAttribute("RodId") or localPlayer:GetAttribute("STS_EquippedRod") or "DriftwoodRod")
	local rodDef = RodCatalog.Get(rodId)
	local bobberName = tostring(tool:GetAttribute("BobberName") or rodDef.Bobber or "VantaFloat")
	local bobberSpin = tonumber(tool:GetAttribute("BobberSpin")) or rodDef.BobberSpin or 0
	local bones, weights = blankBones(handle)
	local linePts: { Bone } = {}
	for _, name in ipairs({ "LineOut", "Guide1", "Guide2", "Guide3", "Guide4", "Guide5", "Guide6", "Guide7", "Guide8" }) do
		local b = handle:FindFirstChild(name, true)
		if b and b:IsA("Bone") then
			table.insert(linePts, b)
		end
	end

	local r: Rod = {
		tool = tool,
		handle = handle,
		tip = if tip and tip:IsA("Bone") then tip else nil,
		bones = bones,
		weights = weights,
		bob = Bobber.new(FishLook.getAssetsFolder(), bobberName, bobberSpin),
		fight = Fight.new(),
		hook = Hooked.new(),
		line = Line.new(fxFolder, #linePts),
		linePts = linePts,
		linePos = table.create(#linePts, Vector3.zero),
		lineOn = true,
		castOff = Vector3.new(0, -1.4, 0),
		bobPos = handle.Position,
		pose = RodPose.new(tool, rodDef),
		flex = RodFlex.new(handle, bones, rodDef.Flex),
		pullDir = Vector3.new(0, -1, 0),
		phase = "Idle",
		phaseAt = os.clock(),
		nibbleAt = -1,
		nibbleNext = 0,
		splashed = false,
		fxProg = 0,
		thrashAt = 0,
		reelAt = nil,
		reelDry = false,
		buoyOn = false,
		buoyY = 0,
		buoyV = 0,
		buoyN = Vector3.yAxis,
		spool = if spool and spool:IsA("Bone") then spool else nil,
		crank = if crank and crank:IsA("Bone") then crank else nil,
		spin = 0,
		spinVel = 0,
		lastProg = 0,
		press = function() end,
		lift = function() end,
		conns = {},
	}
	rods[tool] = r

	function r.press()
		if localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
			return
		end
		if localPlayer:GetAttribute("VS02_IsHelmsman") == true or localPlayer:GetAttribute("VS07_InLifeboat") == true then
			return
		end
		if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then
			return
		end
		local phase = tool:GetAttribute("Phase") or "Idle"
		if phase == "Idle" then
			local char = localPlayer.Character
			if char and (CatchShow.flying(char) or Hooked.showing(r.hook)) then
				return
			end
			charging, chargeAt = true, os.clock()
			actionRemote:FireServer("Charge")
		elseif phase == "Reel" then
			table.insert(tapsOut, os.clock())
			tapBump = #tapsOut * ((tool:GetAttribute("PerTap") :: number?) or 0.1)
			tapCount += 1
			Fight.click(r.fight)
			Sfx.play("Reel")
			Hooked.click(r.hook)
			RodFlex.kick(r.flex, r.pullDir * 4)
			Line.pluck(r.line, 0.45)
			RodFlex.spin(r.flex, if tapCount % 2 == 0 then 1.2 else -1.2, 40)
			RodPose.tug(r.pose, -70)
			actionRemote:FireServer("Tap")
		end
	end

	function r.lift()
		holding = false
		if charging then
			charging = false
			local power = Arc.meter(os.clock() - chargeAt, FishingConfig.Cast.FillTime)
			CastBar.release(power)
			CastCamera.cast(power >= FishingConfig.Cast.Ratings[1].Min)
			RodPose.cast(r.pose)
			local aim = aimPoint()
			local char = localPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local to = Vector3.new(aim.X - hrp.Position.X, 0, aim.Z - hrp.Position.Z)
				if to.Magnitude > 1 then
					hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + to)
				end
			end
			actionRemote:FireServer("Cast", power, aim)
		end
	end

	table.insert(r.conns, tool.Activated:Connect(function()
		if Device.now() ~= "Touch" and not pressedDown then
			pressedDown = true
			r.press()
		end
	end))
	table.insert(r.conns, tool.Deactivated:Connect(function()
		if Device.now() ~= "Touch" then
			pressedDown = false
			r.lift()
		end
	end))
	table.insert(r.conns, tool.Unequipped:Connect(function()
		charging, holding, pressedDown = false, false, false
		actionRemote:FireServer("Stop")
	end))
	table.insert(r.conns, tool.Destroying:Connect(function()
		untrack(tool)
	end))
end

local _playerConns: { [Player]: { RBXScriptConnection } } = {}

local function cleanupPlayerFishing(p: Player)
	local conns = _playerConns[p]
	if conns then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		_playerConns[p] = nil
	end
	local toRemove: { Tool } = {}
	for tool, _ in pairs(rods) do
		if p.Character and tool.Parent == p.Character then
			table.insert(toRemove, tool)
		end
	end
	for _, tool in ipairs(toRemove) do
		untrack(tool)
	end
end

local function watchCharacter(p: Player, char: Model)
	for _, ch in ipairs(char:GetChildren()) do
		track(ch)
	end
	local c = char.ChildAdded:Connect(track)
	_playerConns[p] = _playerConns[p] or {}
	table.insert(_playerConns[p], c)
end

local function bindPlayer(p: Player)
	cleanupPlayerFishing(p)
	_playerConns[p] = {}
	if p.Character then
		watchCharacter(p, p.Character)
	end
	table.insert(_playerConns[p], p.CharacterAdded:Connect(function(char)
		watchCharacter(p, char)
	end))
end

for _, p in ipairs(Players:GetPlayers()) do
	bindPlayer(p)
end
Players.PlayerAdded:Connect(bindPlayer)
Players.PlayerRemoving:Connect(cleanupPlayerFishing)

local function inHand(): Rod?
	for _, r in pairs(rods) do
		if mine(r) then
			return r
		end
	end
	return nil
end

local function onPhase(r: Rod, phase: string)
	r.phase, r.phaseAt = phase, os.clock()
	if phase == "Cast" then
		RodPose.cast(r.pose)
		Sfx.play("Cast", r.handle.Position)
		RodFlex.spin(r.flex, if rng:NextNumber() < 0.5 then 5 else -5, 260)
		r.splashed = false
		local tip = if r.tip then r.tip.TransformedWorldCFrame.Position else r.handle.Position
		r.castOff = r.bobPos - tip
	elseif phase == "Wait" then
		r.nibbleNext = r.phaseAt + rng:NextNumber(0.6, 1.3)
	elseif phase == "Reel" then
		r.lastProg = (r.tool:GetAttribute("Progress") :: number?) or 0
		r.fxProg = r.lastProg
		local name = r.tool:GetAttribute("Fish")
		local kind = if typeof(name) == "string" then FishCatalog.Get(name) else nil
		local fury = if kind then FishingConfig.GetFury(kind.Rarity) else 1.0
		Fight.start(r.fight, (r.tool:GetAttribute("FishSpeed") :: number?) or 1, fury)
	end
	if phase == "Bite" then
		RodFlex.kick(r.flex, r.pullDir * 9)
		RodFlex.spin(r.flex, 4, 120)
		Line.pluck(r.line, 1.2)
		if mine(r) then
			Sfx.play("Bite")
		end
		local landLocal = r.tool:GetAttribute("LandLocal")
		if typeof(landLocal) == "Vector3" then
			local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
			WaterFx.bite(shipHorizCF:PointToWorldSpace(landLocal))
		end
	elseif phase == "Reel" and mine(r) then
		tapBump, tapCount, tapOwed = 0, 0, 0
		table.clear(tapsOut)
		seenProg = (r.tool:GetAttribute("Progress") :: number?) or 0
		holding = false
	end
end

local function setVisible(ui: Instance?, name: string, on: boolean): Instance?
	local g = ui and ui:FindFirstChild(name)
	if g and g:IsA("GuiObject") then
		g.Visible = on
	end
	return g
end

local function showLostMsg(text: string)
	local ui = gui("FishingUI")
	local msg = ui and ui:FindFirstChild("Lost") :: TextLabel?
	if msg then
		msg.Text = text
		msg.Visible = true
		task.delay(1.8, function()
			if msg and msg.Text == text then
				msg.Visible = false
			end
		end)
	end
end

local function drawUI(r: Rod?, dt: number)
	local ui = gui("FishingUI")
	local meter = gui("FishingMeter")
	local alert = gui("FishingAlert")
	local phase = if r then r.phase else "Idle"
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local dev = Device.now()

	if meter and meter:IsA("BillboardGui") then
		local reeling = r ~= nil and phase == "Reel"
		if reeling and r then
			local prog = (r.tool:GetAttribute("Progress") :: number?) or 0
			local perTap = math.max((r.tool:GetAttribute("PerTap") :: number?) or 0.1, 0.001)
			tapOwed += math.max(prog - seenProg, 0)
			seenProg = prog
			while #tapsOut > 0 and tapOwed >= perTap * 0.5 do
				table.remove(tapsOut, 1)
				tapOwed = math.max(tapOwed - perTap, 0)
			end
			local now = os.clock()
			while #tapsOut > 0 and now - tapsOut[1] > TAP_LOST do
				table.remove(tapsOut, 1)
			end
			if #tapsOut == 0 then
				tapOwed = 0
			end
			tapBump = #tapsOut * perTap
		end
		local reel = if reeling and r then math.clamp(((r.tool:GetAttribute("Progress") :: number?) or 0) + tapBump, 0, 1) else nil
		local held = if charging and r ~= nil then chargeAt else nil
		local vg = gui("FishingVignette")
		local hint, left = nil, nil
		if reel and r then
			hint = if dev == "Touch" then "Tap Fast!" elseif dev == "Pad" then "Mash R2!" else "Click Fast!"
			local clicks = (1 - reel) / math.max((r.tool:GetAttribute("PerTap") :: number?) or 0.1, 0.001)
			left = if clicks <= 0 then 0 else math.ceil(clicks + 0.02)
		end
		CastBar.draw(meter, hrp, dt, held, reel, if vg and vg:IsA("ScreenGui") then vg else nil, hint, left)
		CastCamera.charge(if held then Arc.meter(os.clock() - held, FishingConfig.Cast.FillTime) else 0)
	end

	if alert and alert:IsA("BillboardGui") then
		alert.Adornee = head
		alert.Enabled = phase == "Bite"
		local mark = alert:FindFirstChild("Mark") :: TextLabel?
		if mark and r and phase == "Bite" then
			local tease = r.tool:GetAttribute("BiteRarity") :: string?
			local meta = if tease then (FishCatalog.RarityMeta :: any)[tease] else nil
			mark.TextColor3 = if meta then meta.Color else FishingConfig.Colors.Alert
		end
	end

	if not ui then
		return
	end
	local prompt = setVisible(ui, "Prompt", r ~= nil and phase == "Idle" and not Hooked.showing(r.hook)) :: TextLabel?
	if prompt then
		prompt.Text = if dev == "Touch" then "Hold To Cast" elseif dev == "Pad" then "Hold R2 To Cast" else "Hold Click To Cast"
	end
	setVisible(ui, "Shake", false)
	setVisible(ui, "Reel", false)
	setVisible(ui, "Tap", false)
end

-- Compact VS05_ToolHUD Slot [3] Rod Card + Mobile CAST/TAP button + VoyageBag Release UI
local toolGui = playerGui:WaitForChild("VS05_ToolHUD", 15) :: ScreenGui?
local rodSlotBtn: TextButton? = nil
local rodSlotStroke: UIStroke? = nil
local mobileCastBtn: TextButton? = nil
local mobileCastLbl: TextLabel? = nil
local secretBanner: TextLabel? = nil
local trawlToast: TextLabel? = nil
local _trawlToastToken = 0
local bagModal: Frame? = nil
local storeFishBtn: TextButton? = nil
local _activeDrawerTab = "VOYAGE"

local function isDockedPhase(): boolean
	local ph = tostring(Workspace:GetAttribute("VS08_VoyagePhase") or "")
	return ph == "PORT_PITSTOP" or ph == "ARRIVED"
end

local function refreshBagModal()
	if not bagModal then
		return
	end
	local list = bagModal:FindFirstChild("List") :: ScrollingFrame?
	local subHeader = bagModal:FindFirstChild("SubHeader") :: TextLabel?
	local title = bagModal:FindFirstChild("Title") :: TextLabel?
	local tabBar = bagModal:FindFirstChild("TabBar")
	if tabBar then
		for _, tName in ipairs({ "VOYAGE", "STORAGE", "RODS" }) do
			local tb = tabBar:FindFirstChild("Tab_" .. tName)
			if tb and tb:IsA("TextButton") then
				tb.BackgroundColor3 = if _activeDrawerTab == tName then UITheme.Colors.GlossGreenBot else UITheme.Colors.TrackNavy
			end
		end
	end

	if not list then
		return
	end
	for _, ch in ipairs(list:GetChildren()) do
		if ch:IsA("TextButton") or ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local function sortFishList(src: { any })
		local sorted = table.clone(src)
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
		return sorted
	end

	if _activeDrawerTab == "VOYAGE" then
		if title then
			title.Text = string.format("FISH INVENTORY (%d)", #_voyageBag)
		end
		local totalEst = 0
		for _, rec in ipairs(_voyageBag) do
			totalEst += tonumber(rec.ValueCoins) or 0
		end
		if subHeader then
			if isDockedPhase() then
				subHeader.TextColor3 = UITheme.Colors.GlossGreen
				subHeader.Text = string.format("BANKED AT PORT — %d Fish (Est. +%d Coins)", #_voyageBag, totalEst)
			else
				subHeader.TextColor3 = Color3.fromRGB(255, 198, 72)
				subHeader.Text = string.format("UNSECURED — DOCK TO KEEP (Est. +%d Coins)", totalEst)
			end
		end
		for idx, rec in ipairs(sortFishList(_voyageBag)) do
			local def = FishCatalog.Get(rec.SpeciesId)
			local rarityColor = if def then (FishCatalog.RarityMeta[def.Rarity] :: any).Color else Color3.new(1, 1, 1)
			local row = Instance.new("TextButton")
			row.Size = UDim2.new(1, -8, 0, 40)
			row.BackgroundColor3 = UITheme.Colors.TrackNavy
			row.Text = ""
			row.AutoButtonColor = true
			row.LayoutOrder = idx
			row.Parent = list
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
			local rStroke = Instance.new("UIStroke", row)
			rStroke.Color = UITheme.Colors.OutlineBlack
			rStroke.Thickness = 1.5
			local accent = Instance.new("Frame")
			accent.Name = "RarityAccent"
			accent.Size = UDim2.new(0, 5, 1, -8)
			accent.Position = UDim2.fromOffset(4, 4)
			accent.BackgroundColor3 = rarityColor
			accent.BorderSizePixel = 0
			accent.Parent = row
			Instance.new("UICorner", accent).CornerRadius = UDim.new(0, 3)
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Position = UDim2.fromOffset(15, 0)
			lbl.Size = UDim2.new(1, -86, 1, 0)
			lbl.Font = UITheme.Fonts.Body
			lbl.TextSize = 13
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = rarityColor
			local giantTag = if rec.IsGiant then "GIANT " else ""
			lbl.Text = string.format("%s%s (%.1f kg) — %d c", giantTag, if def then def.DisplayName else rec.SpeciesId, rec.WeightKg, rec.ValueCoins)
			lbl.Parent = row
			local holdPill = Instance.new("Frame")
			holdPill.AnchorPoint = Vector2.new(1, 0.5)
			holdPill.Position = UDim2.new(1, -8, 0.5, 0)
			holdPill.Size = UDim2.fromOffset(56, 24)
			holdPill.BackgroundColor3 = UITheme.Colors.PanelBody
			holdPill.Parent = row
			Instance.new("UICorner", holdPill).CornerRadius = UDim.new(0, 6)
			local hpStroke = Instance.new("UIStroke", holdPill)
			hpStroke.Color = UITheme.Colors.GoldTrim
			hpStroke.Thickness = 1.5
			local holdHint = Instance.new("TextLabel")
			holdHint.BackgroundTransparency = 1
			holdHint.Size = UDim2.fromScale(1, 1)
			holdHint.Font = UITheme.Fonts.Display
			holdHint.TextSize = 11
			holdHint.TextColor3 = UITheme.Colors.GoldTrim
			holdHint.Text = "HOLD"
			holdHint.Parent = holdPill
			row.MouseButton1Click:Connect(function()
				bagModal.Visible = false
				actionRemote:FireServer("HoldFish", rec.Uid)
			end)
		end
	elseif _activeDrawerTab == "STORAGE" then
		if title then
			title.Text = string.format("PERMANENT STORAGE (%d/%d)", #_storageFish, _storageCap)
		end
		local totalEst = 0
		for _, rec in ipairs(_storageFish) do
			totalEst += tonumber(rec.ValueCoins) or 0
		end
		if subHeader then
			subHeader.TextColor3 = if #_storageFish > _storageCap then UITheme.Colors.GlossRed else Color3.fromRGB(162, 224, 255)
			subHeader.Text = string.format("STORAGE: %d / %d (Est. +%d Coins)", #_storageFish, _storageCap, totalEst)
		end
		for idx, rec in ipairs(sortFishList(_storageFish)) do
			local def = FishCatalog.Get(rec.SpeciesId)
			local rarityColor = if def then (FishCatalog.RarityMeta[def.Rarity] :: any).Color else Color3.new(1, 1, 1)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 38)
			row.BackgroundColor3 = UITheme.Colors.TrackNavy
			row.LayoutOrder = idx
			row.Parent = list
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
			local accent = Instance.new("Frame")
			accent.Size = UDim2.new(0, 5, 1, -8)
			accent.Position = UDim2.fromOffset(4, 4)
			accent.BackgroundColor3 = rarityColor
			accent.BorderSizePixel = 0
			accent.Parent = row
			Instance.new("UICorner", accent).CornerRadius = UDim.new(0, 3)
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Position = UDim2.fromOffset(15, 0)
			lbl.Size = UDim2.new(1, -24, 1, 0)
			lbl.Font = UITheme.Fonts.Body
			lbl.TextSize = 13
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = rarityColor
			local giantTag = if rec.IsGiant then "GIANT " else ""
			lbl.Text = string.format("%s%s (%.1f kg) — %d c", giantTag, if def then def.DisplayName else rec.SpeciesId, rec.WeightKg, rec.ValueCoins)
			lbl.Parent = row
		end
	elseif _activeDrawerTab == "RODS" then
		if title then
			title.Text = "OWNED FISHING RODS"
		end
		if subHeader then
			local eqDef = RodCatalog.Get(_equippedRod)
			subHeader.TextColor3 = UITheme.Colors.GoldTrim
			subHeader.Text = string.format("EQUIPPED: %s (Luck x%.2f • Max %dkg)", eqDef.DisplayName, eqDef.LuckMult, eqDef.MaxWeightKg)
		end
		for idx, rod in ipairs(RodCatalog.GetAll()) do
			if _ownedRods[rod.Id] then
				local isEq = (_equippedRod == rod.Id)
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 42)
				row.BackgroundColor3 = UITheme.Colors.TrackNavy
				row.LayoutOrder = idx
				row.Parent = list
				Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.Size = UDim2.new(1, -98, 1, 0)
				lbl.Font = UITheme.Fonts.Body
				lbl.TextSize = 12
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = if isEq then UITheme.Colors.GlossGreen else UITheme.Colors.White
				lbl.Text = string.format("T%d %s • Luck x%.2f • %dkg", rod.Tier, rod.DisplayName, rod.LuckMult, rod.MaxWeightKg)
				lbl.Parent = row
				local eqBtn = Instance.new("TextButton")
				eqBtn.AnchorPoint = Vector2.new(1, 0.5)
				eqBtn.Position = UDim2.new(1, -8, 0.5, 0)
				eqBtn.Size = UDim2.fromOffset(78, 26)
				eqBtn.BackgroundColor3 = if isEq then UITheme.Colors.GlossGreenBot else UITheme.Colors.GlossOrangeBot
				eqBtn.Font = UITheme.Fonts.Display
				eqBtn.TextSize = 11
				eqBtn.TextColor3 = Color3.new(1, 1, 1)
				eqBtn.Text = if isEq then "EQUIPPED" else "EQUIP"
				eqBtn.AutoButtonColor = not isEq
				eqBtn.Parent = row
				Instance.new("UICorner", eqBtn).CornerRadius = UDim.new(0, 6)
				if not isEq then
					eqBtn.MouseButton1Click:Connect(function()
						if econFunc then
							Sfx.play("ui_click", nil, 0.08)
							econFunc:InvokeServer("EquipRod", rod.Id)
						end
					end)
				end
			end
		end
	end
end

local function buildOrBindHUD()
	if not toolGui then
		return
	end
	local activeBar = toolGui:FindFirstChild("ActiveToolBar")
	local slot2Card = toolGui:FindFirstChild("WeaponSlotCard")
	local existingBag = toolGui:FindFirstChild("FishBagCard") :: TextButton?

	local function applyHotbarLayout()
		local cam = Workspace.CurrentCamera
		local vpX = if cam then cam.ViewportSize.X else 1280
		local isCompact = vpX <= 760
		local rodCard = rodSlotBtn or toolGui:FindFirstChild("RodSlotCard")
		local bagCard = existingBag or toolGui:FindFirstChild("FishBagCard")
		if isCompact then
			-- 667x375 safe compact strip (total width ~341px, right edge well clear of MobileCastButton at {1,-175})
			if activeBar and activeBar:IsA("GuiObject") then
				activeBar.Size = UDim2.fromOffset(102, 46)
				activeBar.Position = UDim2.new(0.34, -120, 1, -10)
			end
			if slot2Card and slot2Card:IsA("GuiObject") then
				slot2Card.Size = UDim2.fromOffset(80, 46)
				slot2Card.Position = UDim2.new(0.34, -24, 1, -10)
			end
			if rodCard and rodCard:IsA("GuiObject") then
				rodCard.Size = UDim2.fromOffset(74, 46)
				rodCard.Position = UDim2.new(0.34, 59, 1, -10)
			end
			if bagCard and bagCard:IsA("GuiObject") then
				bagCard.Size = UDim2.fromOffset(70, 46)
				bagCard.Position = UDim2.new(0.34, 136, 1, -10)
			end
		else
			if activeBar and activeBar:IsA("GuiObject") then
				activeBar.Size = UDim2.fromOffset(160, 54)
				activeBar.Position = UDim2.new(0.5, -184, 1, -10)
			end
			if slot2Card and slot2Card:IsA("GuiObject") then
				slot2Card.Size = UDim2.fromOffset(130, 54)
				slot2Card.Position = UDim2.new(0.5, -34, 1, -10)
			end
			if rodCard and rodCard:IsA("GuiObject") then
				rodCard.Size = UDim2.fromOffset(122, 54)
				rodCard.Position = UDim2.new(0.5, 98, 1, -10)
			end
			if bagCard and bagCard:IsA("GuiObject") then
				bagCard.Size = UDim2.fromOffset(106, 54)
				bagCard.Position = UDim2.new(0.5, 218, 1, -10)
			end
		end
	end

	local vpConn: RBXScriptConnection? = nil
	local function hookViewport()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyHotbarLayout)
		end
		applyHotbarLayout()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookViewport)
	hookViewport()

	local existingRod = toolGui:FindFirstChild("RodSlotCard")
	if existingRod and existingRod:IsA("TextButton") then
		rodSlotBtn = existingRod
	else
		local btn = Instance.new("TextButton")
		btn.Name = "RodSlotCard"
		btn.AnchorPoint = Vector2.new(0.5, 1)
		btn.Position = UDim2.new(0.5, 98, 1, -10)
		btn.Size = UDim2.fromOffset(122, 54)
		btn.BackgroundColor3 = UITheme.Colors.PanelBody
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = toolGui
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 12)
		local st = Instance.new("UIStroke", btn)
		st.Color = UITheme.Colors.OutlineBlack
		st.Thickness = 3
		rodSlotStroke = st

		local face = Instance.new("Frame")
		face.Name = "Face"
		face.Size = UDim2.new(1, -6, 1, -6)
		face.Position = UDim2.fromOffset(3, 3)
		face.BackgroundColor3 = UITheme.Colors.TrackNavy
		face.BorderSizePixel = 0
		face.Parent = btn
		Instance.new("UICorner", face).CornerRadius = UDim.new(0, 9)

		local keyPill = Instance.new("Frame")
		keyPill.Name = "KeyPill"
		keyPill.Position = UDim2.fromOffset(6, 5)
		keyPill.Size = UDim2.fromOffset(22, 16)
		keyPill.BackgroundColor3 = UITheme.Colors.GoldTrim
		keyPill.BorderSizePixel = 0
		keyPill.Parent = face
		Instance.new("UICorner", keyPill).CornerRadius = UDim.new(0, 4)

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Name = "KeyBadge"
		keyLbl.BackgroundTransparency = 1
		keyLbl.Size = UDim2.fromScale(1, 1)
		keyLbl.Font = UITheme.Fonts.Display
		keyLbl.TextSize = 11
		keyLbl.TextColor3 = UITheme.Colors.OutlineBlack
		keyLbl.Text = "3"
		keyLbl.Parent = keyPill

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "SlotName"
		nameLbl.BackgroundTransparency = 1
		nameLbl.Position = UDim2.fromOffset(6, 22)
		nameLbl.Size = UDim2.new(1, -12, 0, 24)
		nameLbl.Font = UITheme.Fonts.Display
		nameLbl.TextSize = 14
		nameLbl.TextColor3 = UITheme.Colors.White
		nameLbl.Text = "ROD"
		nameLbl.Parent = face
		rodSlotBtn = btn
	end
	if rodSlotBtn then
		rodSlotBtn.MouseButton1Click:Connect(function()
			local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
			slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
		end)
	end

	-- Unified Fish Bag Slot inside VS05_ToolHUD right beside Slot [3] Rod
	local bagBtn = toolGui:FindFirstChild("FishBagCard") :: TextButton?
	if not bagBtn then
		local btn = Instance.new("TextButton")
		btn.Name = "FishBagCard"
		btn.AnchorPoint = Vector2.new(0.5, 1)
		btn.Position = UDim2.new(0.5, 218, 1, -10)
		btn.Size = UDim2.fromOffset(106, 54)
		btn.BackgroundColor3 = UITheme.Colors.PanelBody
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = toolGui
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 12)
		local st = Instance.new("UIStroke", btn)
		st.Name = "Stroke"
		st.Color = Color3.fromRGB(255, 190, 48)
		st.Thickness = 3

		local face = Instance.new("Frame")
		face.Name = "Face"
		face.Size = UDim2.new(1, -6, 1, -6)
		face.Position = UDim2.fromOffset(3, 3)
		face.BackgroundColor3 = Color3.fromRGB(42, 30, 14)
		face.BorderSizePixel = 0
		face.Parent = btn
		Instance.new("UICorner", face).CornerRadius = UDim.new(0, 9)

		local countLbl = Instance.new("TextLabel")
		countLbl.Name = "CountLabel"
		countLbl.BackgroundTransparency = 1
		countLbl.Position = UDim2.fromOffset(4, 5)
		countLbl.Size = UDim2.new(1, -8, 0, 22)
		countLbl.Font = UITheme.Fonts.Display
		countLbl.TextSize = 14
		countLbl.TextColor3 = Color3.fromRGB(255, 214, 86)
		countLbl.Text = "BAG: 0"
		countLbl.Parent = face

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Name = "StatusLabel"
		statusLbl.BackgroundTransparency = 1
		statusLbl.Position = UDim2.fromOffset(4, 27)
		statusLbl.Size = UDim2.new(1, -8, 0, 16)
		statusLbl.Font = UITheme.Fonts.Body
		statusLbl.TextSize = 10
		statusLbl.TextColor3 = Color3.fromRGB(255, 190, 48)
		statusLbl.Text = "UNSECURED"
		statusLbl.Parent = face

		local function refreshFishBagCard()
			local cnt = tonumber(localPlayer:GetAttribute("STS_VoyageFishCount")) or #_voyageBag
			local banked = isDockedPhase()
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
		Workspace:GetAttributeChangedSignal("VS08_VoyagePhase"):Connect(refreshFishBagCard)
		refreshFishBagCard()

		btn.MouseButton1Click:Connect(function()
			if bagModal then
				refreshBagModal()
				bagModal.Visible = not bagModal.Visible
			end
		end)
		bagBtn = btn
		existingBag = btn
	end
	applyHotbarLayout()

	local existingCast = toolGui:FindFirstChild("MobileCastButton")
	if existingCast and existingCast:IsA("TextButton") then
		mobileCastBtn = existingCast
		mobileCastLbl = existingCast:FindFirstChild("Label") :: TextLabel?
	else
		local mBtn = Instance.new("TextButton")
		mBtn.Name = "MobileCastButton"
		mBtn.AnchorPoint = Vector2.new(1, 1)
		mBtn.Position = UITheme.Layout.MobileAction.ToolBtnPos
		mBtn.Size = UDim2.fromOffset(84, 84)
		mBtn.BackgroundColor3 = UITheme.Colors.GlossGreen
		mBtn.Text = ""
		mBtn.Visible = false
		mBtn.Parent = toolGui
		Instance.new("UICorner", mBtn).CornerRadius = UDim.new(1, 0)
		local mStroke = Instance.new("UIStroke", mBtn)
		mStroke.Color = UITheme.Colors.OutlineBlack
		mStroke.Thickness = 3
		local mLbl = Instance.new("TextLabel")
		mLbl.Name = "Label"
		mLbl.BackgroundTransparency = 1
		mLbl.Size = UDim2.fromScale(1, 1)
		mLbl.Font = UITheme.Fonts.Display
		mLbl.TextSize = 15
		mLbl.TextColor3 = Color3.new(1, 1, 1)
		mLbl.Text = "CAST"
		mLbl.Parent = mBtn
		mobileCastBtn = mBtn
		mobileCastLbl = mLbl
	end

	local banner = Instance.new("TextLabel")
	banner.Name = "SecretCatchBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0.12, 0)
	banner.Size = UDim2.new(0.76, 0, 0, 42)
	banner.BackgroundColor3 = Color3.fromRGB(16, 12, 34)
	banner.BackgroundTransparency = 0.15
	banner.Font = UITheme.Fonts.Display
	banner.TextScaled = true
	banner.TextColor3 = Color3.fromRGB(0, 245, 255)
	banner.Visible = false
	banner.Parent = toolGui
	local bSizeCon = Instance.new("UISizeConstraint", banner)
	bSizeCon.MinSize = Vector2.new(260, 34)
	bSizeCon.MaxSize = Vector2.new(540, 48)
	local bPad = Instance.new("UIPadding", banner)
	bPad.PaddingLeft = UDim.new(0, 12)
	bPad.PaddingRight = UDim.new(0, 12)
	local bTextCon = Instance.new("UITextSizeConstraint", banner)
	bTextCon.MinTextSize = 11
	bTextCon.MaxTextSize = 18
	Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 12)
	Instance.new("UIStroke", banner).Color = Color3.fromRGB(0, 245, 255)
	secretBanner = banner

	local toast = Instance.new("TextLabel")
	toast.Name = "TrawlToast"
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.Position = UDim2.new(0.5, 0, 1, -118)
	toast.Size = UDim2.new(0.72, 0, 0, 32)
	toast.BackgroundColor3 = UITheme.Colors.PanelBody
	toast.BackgroundTransparency = 0.12
	toast.Font = UITheme.Fonts.Body
	toast.TextScaled = true
	toast.TextColor3 = UITheme.Colors.GoldTrim
	toast.Visible = false
	toast.Parent = toolGui
	local tSizeCon = Instance.new("UISizeConstraint", toast)
	tSizeCon.MaxSize = Vector2.new(400, 34)
	local tPad = Instance.new("UIPadding", toast)
	tPad.PaddingLeft = UDim.new(0, 10)
	tPad.PaddingRight = UDim.new(0, 10)
	local tTextCon = Instance.new("UITextSizeConstraint", toast)
	tTextCon.MinTextSize = 10
	tTextCon.MaxTextSize = 14
	Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 10)
	local tStroke = Instance.new("UIStroke", toast)
	tStroke.Color = UITheme.Colors.OutlineBlack
	tStroke.Thickness = 2
	trawlToast = toast

	local modal = Instance.new("Frame")
	modal.Name = "VoyageBagModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.new(0.86, 0, 0.78, 0)
	modal.BackgroundColor3 = UITheme.Colors.PanelBody
	modal.Visible = false
	modal.Parent = toolGui
	local mSizeCon = Instance.new("UISizeConstraint", modal)
	mSizeCon.MinSize = Vector2.new(300, 220)
	mSizeCon.MaxSize = Vector2.new(420, 310)
	Instance.new("UICorner", modal).CornerRadius = UDim.new(0, 14)
	Instance.new("UIStroke", modal).Thickness = 3
	local mTitle = Instance.new("TextLabel")
	mTitle.Name = "Title"
	mTitle.BackgroundTransparency = 1
	mTitle.Position = UDim2.fromOffset(14, 8)
	mTitle.Size = UDim2.new(1, -60, 0, 22)
	mTitle.Font = UITheme.Fonts.Display
	mTitle.TextSize = 15
	mTitle.TextXAlignment = Enum.TextXAlignment.Left
	mTitle.TextColor3 = UITheme.Colors.GoldTrim
	mTitle.Text = "FISH INVENTORY (0)"
	mTitle.Parent = modal

	-- Modular 3-Tab Bar (VOYAGE / STORAGE / RODS)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.BackgroundTransparency = 1
	tabBar.Position = UDim2.fromOffset(12, 32)
	tabBar.Size = UDim2.new(1, -24, 0, 24)
	tabBar.Parent = modal
	local tabLayout = Instance.new("UIListLayout", tabBar)
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	for _, tabName in ipairs({ "VOYAGE", "STORAGE", "RODS" }) do
		local tb = Instance.new("TextButton")
		tb.Name = "Tab_" .. tabName
		tb.Size = UDim2.fromOffset(88, 22)
		tb.BackgroundColor3 = if tabName == _activeDrawerTab then UITheme.Colors.GlossGreenBot else UITheme.Colors.TrackNavy
		tb.Font = UITheme.Fonts.Display
		tb.TextSize = 12
		tb.TextColor3 = Color3.new(1, 1, 1)
		tb.Text = tabName
		tb.Parent = tabBar
		Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
		tb.MouseButton1Click:Connect(function()
			_activeDrawerTab = tabName
			Sfx.play("ui_click", nil, 0.06)
			refreshBagModal()
		end)
	end

	local subHeader = Instance.new("TextLabel")
	subHeader.Name = "SubHeader"
	subHeader.BackgroundTransparency = 1
	subHeader.Position = UDim2.fromOffset(14, 58)
	subHeader.Size = UDim2.new(1, -28, 0, 18)
	subHeader.Font = UITheme.Fonts.Body
	subHeader.TextSize = 11
	subHeader.TextXAlignment = Enum.TextXAlignment.Left
	subHeader.TextColor3 = Color3.fromRGB(255, 198, 72)
	subHeader.Text = "UNSECURED — DOCK TO KEEP (Est. +0 Coins)"
	subHeader.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -10, 0, 8)
	closeBtn.Size = UDim2.fromOffset(30, 26)
	closeBtn.BackgroundColor3 = UITheme.Colors.GlossRedBot
	closeBtn.Font = UITheme.Fonts.Display
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Text = "X"
	closeBtn.Parent = modal
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)
	closeBtn.MouseButton1Click:Connect(function()
		modal.Visible = false
	end)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(10, 80)
	list.Size = UDim2.new(1, -20, 1, -88)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	list.Parent = modal
	local ll = Instance.new("UIListLayout", list)
	ll.Padding = UDim.new(0, 6)
	bagModal = modal

	local sBtn = Instance.new("TextButton")
	sBtn.Name = "StoreHeldFishButton"
	sBtn.AnchorPoint = Vector2.new(0.5, 1)
	sBtn.Position = UDim2.new(0.5, 0, 1, -72)
	sBtn.Size = UDim2.fromOffset(110, 34)
	sBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
	sBtn.Font = UITheme.Fonts.Display
	sBtn.TextSize = 14
	sBtn.TextColor3 = Color3.new(1, 1, 1)
	sBtn.Text = "SIMPAN"
	sBtn.Visible = localPlayer:GetAttribute("VS06_ActiveSlot") == "Fish"
	sBtn.Parent = toolGui
	Instance.new("UICorner", sBtn).CornerRadius = UDim.new(0, 10)
	local sStroke = Instance.new("UIStroke", sBtn)
	sStroke.Color = UITheme.Colors.OutlineBlack
	sStroke.Thickness = 2.5
	sBtn.MouseButton1Click:Connect(function()
		actionRemote:FireServer("StoreFish")
	end)
	storeFishBtn = sBtn

	localPlayer:GetAttributeChangedSignal("STS_FishDrawerToggle"):Connect(function()
		if bagModal then
			refreshBagModal()
			bagModal.Visible = not bagModal.Visible
		end
	end)
	Workspace:GetAttributeChangedSignal("VS08_VoyagePhase"):Connect(refreshBagModal)
end

buildOrBindHUD()

if mobileCastBtn then
	mobileCastBtn.MouseButton1Down:Connect(function()
		local r = inHand()
		if r then
			r.press()
		end
	end)
	mobileCastBtn.MouseButton1Up:Connect(function()
		local r = inHand()
		if r then
			r.lift()
		else
			charging, holding = false, false
		end
	end)
end

UserInputService.TouchStarted:Connect(function(touch, onGui)
	local r = if onGui or Device.read(touch) ~= "Touch" then nil else inHand()
	if not r then
		return
	end
	local p, view = touch.Position, Workspace.CurrentCamera.ViewportSize
	if p.X < view.X * 0.4 and p.Y > view.Y * 0.35 then
		return
	end
	if finger then
		if r.tool:GetAttribute("Phase") == "Reel" then
			r.press()
		end
		return
	end
	finger, fingerAt = touch, Vector2.new(p.X, p.Y)
	fingerFrom = fingerAt
	r.press()
end)

UserInputService.TouchMoved:Connect(function(touch)
	if touch ~= finger then
		return
	end
	local at = Vector2.new(touch.Position.X, touch.Position.Y)
	if charging and fingerFrom then
		local slip = (FishingConfig.Cast.FingerSlip or 0.08) * Workspace.CurrentCamera.ViewportSize.Y
		if (at - fingerFrom).Magnitude > slip then
			charging = false
			actionRemote:FireServer("Stop")
		end
	else
		fingerAt = at
	end
end)

UserInputService.TouchEnded:Connect(function(touch)
	if touch ~= finger then
		return
	end
	finger = nil
	local r = inHand()
	if r then
		r.lift()
	else
		charging, holding = false, false
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.Escape and bagModal and bagModal.Visible then
		bagModal.Visible = false
		return
	end
	if not processed and localPlayer:GetAttribute("VS06_ActiveSlot") == "Fish" then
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
	if input.KeyCode == Enum.KeyCode.Three and not processed then
		local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
		slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
		return
	end
	if localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local guiHits = playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
		for _, g in ipairs(guiHits) do
			if g:IsA("GuiButton") and g.Visible then
				return
			end
		end
		if not pressedDown then
			local r = inHand()
			if r then
				pressedDown = true
				r.press()
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if pressedDown then
			pressedDown = false
			local r = inHand()
			if r then
				r.lift()
			else
				charging, holding = false, false
			end
		end
	end
end)

local _wasRodSlot = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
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
		charging, holding, pressedDown = false, false, false
		if _wasRodSlot then
			actionRemote:FireServer("Cancel")
		end
	else
		stopDefaultToolNone(localPlayer.Character)
	end
	_wasRodSlot = isRod
end)

localPlayer:GetAttributeChangedSignal("VS06_Bracing"):Connect(function()
	if localPlayer:GetAttribute("VS06_Bracing") == true then
		charging, holding, pressedDown = false, false, false
		actionRemote:FireServer("Cancel")
	end
end)

localPlayer:GetAttributeChangedSignal("STS_FloodMoveMode"):Connect(function()
	if localPlayer:GetAttribute("STS_FloodMoveMode") == "SWIM" then
		charging, holding, pressedDown = false, false, false
		actionRemote:FireServer("Cancel")
	end
end)

localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(function()
	if localPlayer:GetAttribute("VS02_IsHelmsman") == true then
		charging, holding, pressedDown = false, false, false
		CastCamera.reset()
	end
end)

-- Diegetic Stern Trawl Net Assembly (twin cylindrical floats, spreader bar, net body, 2 tow Beams, wake Trail & rarity burst)
local trawlRig: Model? = nil
local trawlFloatL: Part? = nil
local trawlFloatR: Part? = nil
local trawlSpreader: Part? = nil
local trawlNetBody: Part? = nil
local trawlBurst: ParticleEmitter? = nil
local trawlWakeL: Trail? = nil
local trawlWakeR: Trail? = nil
local trawlRopeHolder: Part? = nil
local trawlShipAttL: Attachment? = nil
local trawlShipAttR: Attachment? = nil

local function ensureSternTrawlVisuals(shipRoot: BasePart, shipHorizCF: CFrame)
	local speed = math.abs(tonumber(Workspace:GetAttribute("VS08_ShipSpeed")) or 0)
	local sway = math.sin(os.clock() * 2.2) * (if speed > 4 then 0.35 else 0.12)
	local bob = math.sin(os.clock() * 3.1) * 0.12
	if trawlRig and trawlRig.Parent and trawlFloatL and trawlFloatR and trawlSpreader and trawlNetBody then
		local lookFwd = shipHorizCF:PointToWorldSpace(Vector3.new(0, Water.seaLevel() + 0.2, 20))
		local fLPos = shipHorizCF:PointToWorldSpace(Vector3.new(-3.8 + sway, Water.seaLevel() + 0.2 + bob, 44))
		local fRPos = shipHorizCF:PointToWorldSpace(Vector3.new(3.8 + sway, Water.seaLevel() + 0.2 - bob, 44))
		local midPos = shipHorizCF:PointToWorldSpace(Vector3.new(sway, Water.seaLevel() + 0.28, 44))
		local netPos = shipHorizCF:PointToWorldSpace(Vector3.new(sway * 1.15, Water.seaLevel() - 0.15, 47.6))
		trawlFloatL.CFrame = CFrame.lookAt(fLPos, lookFwd) * CFrame.Angles(0, math.pi * 0.5, 0)
		trawlFloatR.CFrame = CFrame.lookAt(fRPos, lookFwd) * CFrame.Angles(0, math.pi * 0.5, 0)
		trawlSpreader.CFrame = CFrame.lookAt(midPos, lookFwd)
		trawlNetBody.CFrame = CFrame.lookAt(netPos, midPos)
		if trawlShipAttL and trawlShipAttR then
			trawlShipAttL.WorldPosition = shipRoot.CFrame:PointToWorldSpace(Vector3.new(-8, 14, 34))
			trawlShipAttR.WorldPosition = shipRoot.CFrame:PointToWorldSpace(Vector3.new(8, 14, 34))
		end
		local wakeOn = speed > 4
		if trawlWakeL then trawlWakeL.Enabled = wakeOn end
		if trawlWakeR then trawlWakeR.Enabled = wakeOn end
		return
	end

	local rig = Instance.new("Model")
	rig.Name = "SternTrawlRig"
	rig.Parent = fxFolder
	trawlRig = rig

	local holder = Instance.new("Part")
	holder.Name = "SternTrawlAnchors"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = true, false, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.identity
	holder.Parent = rig
	local aL = Instance.new("Attachment", holder)
	local aR = Instance.new("Attachment", holder)
	trawlRopeHolder = holder
	trawlShipAttL = aL
	trawlShipAttR = aR

	local function makeFloat(name: string, xOff: number): (Part, Attachment, Trail)
		local fl = Instance.new("Part")
		fl.Name = name
		fl.Shape = Enum.PartType.Cylinder
		fl.Size = Vector3.new(3.4, 1.1, 1.1)
		fl.Color = Color3.fromRGB(238, 128, 34)
		fl.Material = Enum.Material.SmoothPlastic
		fl.Anchored, fl.CanCollide, fl.CanQuery, fl.CanTouch, fl.CastShadow = true, false, false, false, false
		fl.CFrame = CFrame.new(shipHorizCF:PointToWorldSpace(Vector3.new(xOff, Water.seaLevel() + 0.2, 44)))
		fl.Parent = rig

		local towAtt = Instance.new("Attachment", fl)
		towAtt.Position = Vector3.new(-1.4, 0.2, 0)
		local w0 = Instance.new("Attachment", fl)
		w0.Position = Vector3.new(1.6, 0, -0.45)
		local w1 = Instance.new("Attachment", fl)
		w1.Position = Vector3.new(1.6, 0, 0.45)

		local wake = Instance.new("Trail")
		wake.Attachment0 = w0
		wake.Attachment1 = w1
		wake.Lifetime = 1.3
		wake.MinLength = 0.2
		wake.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
		wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		wake.Enabled = false
		wake.Parent = fl
		return fl, towAtt, wake
	end

	local flL, attL, wkL = makeFloat("FloatL", -3.8)
	local flR, attR, wkR = makeFloat("FloatR", 3.8)
	trawlFloatL = flL
	trawlFloatR = flR
	trawlWakeL = wkL
	trawlWakeR = wkR

	local spreader = Instance.new("Part")
	spreader.Name = "Spreader"
	spreader.Size = Vector3.new(7.8, 0.35, 0.45)
	spreader.Color = Color3.fromRGB(148, 102, 58)
	spreader.Material = Enum.Material.WoodPlanks
	spreader.Anchored, spreader.CanCollide, spreader.CanQuery, spreader.CanTouch, spreader.CastShadow = true, false, false, false, false
	spreader.CFrame = CFrame.new(shipHorizCF:PointToWorldSpace(Vector3.new(0, Water.seaLevel() + 0.28, 44)))
	spreader.Parent = rig
	trawlSpreader = spreader

	local netBody = Instance.new("Part")
	netBody.Name = "NetBody"
	netBody.Size = Vector3.new(6.8, 1.4, 6.2)
	netBody.Color = Color3.fromRGB(48, 86, 72)
	netBody.Material = Enum.Material.Fabric
	netBody.Transparency = 0.28
	netBody.Anchored, netBody.CanCollide, netBody.CanQuery, netBody.CanTouch, netBody.CastShadow = true, false, false, false, false
	netBody.CFrame = CFrame.new(shipHorizCF:PointToWorldSpace(Vector3.new(0, Water.seaLevel() - 0.15, 47.6)))
	netBody.Parent = rig
	trawlNetBody = netBody

	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.Speed = NumberRange.new(12, 20)
	pe.SpreadAngle = Vector2.new(65, 65)
	pe.Lifetime = NumberRange.new(0.45, 0.85)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	pe.Parent = netBody
	trawlBurst = pe

	for _, pair in ipairs({ { aL, attL }, { aR, attR } }) do
		local beam = Instance.new("Beam")
		beam.Attachment0 = pair[1]
		beam.Attachment1 = pair[2]
		beam.Width0 = 0.16
		beam.Width1 = 0.16
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(Color3.fromRGB(204, 182, 138))
		beam.Segments = 6
		beam.CurveSize0 = -4
		beam.CurveSize1 = 2
		beam.Parent = holder
	end
end

local function triggerTrawlVisualBurst(rarity: string)
	if trawlBurst and trawlNetBody then
		local meta = (FishCatalog.RarityMeta :: any)[rarity]
		local col = if meta then meta.Color else Color3.fromRGB(110, 235, 160)
		trawlBurst.Color = ColorSequence.new(col)
		trawlBurst:Emit(16)
		Sfx.play("Cast", trawlNetBody.Position)
	end
end

bagSyncRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	_voyageBag = if type(payload.Bag) == "table" then payload.Bag else {}
	refreshBagModal()
end)

task.spawn(function()
	local profSync = remotes:WaitForChild("STS_ProfileFishingSync", 15)
	if profSync and profSync:IsA("RemoteEvent") then
		profSync.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			if type(payload.FishInventory) == "table" then
				_storageFish = payload.FishInventory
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
			refreshBagModal()
		end)
	end
end)

fxRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local action = payload.Action
	if action == "Caught" then
		local a = payload.Player
		local fishInfo = payload.Fish
		if typeof(a) == "Instance" and a:IsA("Player") and type(fishInfo) == "table" then
			local from: Vector3? = nil
			local rod: Rod? = nil
			local dry = false
			for tool, r in pairs(rods) do
				if tool.Parent ~= nil and tool.Parent == a.Character then
					from, rod, dry = r.reelAt, r, r.reelDry
					r.reelAt, r.reelDry = nil, false
				end
			end
			local rarity = tostring(fishInfo.Rarity or "Common")
			if rod and Hooked.giant(rod.hook) then
				local caught = rod
				local show = CatchShow.later(a, fishInfo)
				local started = Hooked.caught(caught.hook, function()
					show()
					if a == localPlayer then
						Sfx.play(FishingConfig.GetCatchSfxSlot(rarity))
					end
					if rods[caught.tool] == caught then
						RodPose.jolt(caught.pose, 1.6)
						RodFlex.kick(caught.flex, Vector3.new(0, -8, 0))
						if a == localPlayer then
							CastCamera.pulse("Catch")
						end
					end
				end, function()
					if rods[caught.tool] == caught then
						RodFlex.kick(caught.flex, Vector3.new(0, 14, 0))
						Line.pluck(caught.line, 1)
					end
				end)
				if started then
					local leap = FishingConfig.Monster.Leap
					if FishingConfig.Catch.Heave then
						RodPose.heave(caught.pose, (leap.Wait or 0.45) + (leap.Air or 1) + 0.3, leap.Pull or 1.6)
					end
					RodFlex.kick(caught.flex, Vector3.new(0, -18, 0))
					Line.pluck(caught.line, 1)
					if a == localPlayer then
						CastCamera.pulse("Heave")
					end
					return
				end
				show()
				if a == localPlayer then
					Sfx.play(FishingConfig.GetCatchSfxSlot(rarity))
				end
				return
			end

			local air, heft = CatchShow.play(a, fishInfo, if FishingConfig.Catch.Heave then from else nil, dry and FishingConfig.Catch.Heave)
			if a == localPlayer then
				Sfx.play(FishingConfig.GetCatchSfxSlot(rarity))
			end
			if rod then
				if FishingConfig.Catch.Heave then
					RodPose.heave(rod.pose, air, heft)
				end
				RodFlex.kick(rod.flex, Vector3.new(0, -14 * heft, 0))
				Line.pluck(rod.line, 0.9)
				if a == localPlayer then
					CastCamera.pulse("Heave")
				end
				task.delay(air, function()
					if rods[rod.tool] == rod then
						RodPose.jolt(rod.pose, heft)
						RodFlex.kick(rod.flex, Vector3.new(0, 5 * heft, 0))
						if a == localPlayer then
							CastCamera.pulse("Catch")
						end
					end
				end)
			end
		end
	elseif action == "Lost" and payload.Player == localPlayer then
		showLostMsg("The Fish Got Away!")
	elseif action == "SellToss" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
		SellToss.play(payload.Player, payload.Fish)
	elseif action == "TrawlCatch" and trawlToast then
		_trawlToastToken += 1
		local tok = _trawlToastToken
		local rarity = tostring(payload.Rarity or "Common")
		local meta = (FishCatalog.RarityMeta :: any)[rarity]
		trawlToast.TextColor3 = if meta then meta.Color else UITheme.Colors.GoldTrim
		local suffix = if payload.Boosted then " (+50% LUCK)" else ""
		trawlToast.Text = string.format("STERN TRAWL CAUGHT: %s (%.1f kg)%s", tostring(payload.DisplayName or "Fish"), tonumber(payload.WeightKg) or 0, suffix)
		trawlToast.Visible = true
		triggerTrawlVisualBurst(rarity)
		task.delay(3.2, function()
			if _trawlToastToken == tok and trawlToast then
				trawlToast.Visible = false
			end
		end)
	elseif action == "TrawlCrewAssist" and trawlToast then
		_trawlToastToken += 1
		local tok = _trawlToastToken
		trawlToast.TextColor3 = UITheme.Colors.GlossGreen
		trawlToast.Text = string.format("HELM TRAWL ASSIST: +%d COINS", tonumber(payload.Coins) or 15)
		trawlToast.Visible = true
		task.delay(3.0, function()
			if _trawlToastToken == tok and trawlToast then
				trawlToast.Visible = false
			end
		end)
	elseif action == "Cancel" and payload.Player == localPlayer then
		charging, holding, pressedDown = false, false, false
		if type(payload.Reason) == "string" then
			showLostMsg(payload.Reason)
		end
	elseif action == "SecretAnnounce" and secretBanner then
		secretBanner.Text = string.format("SECRET CATCH! %s reeled in %s (%.1f kg)!", tostring(payload.PlayerName or "Angler"), tostring(payload.SpeciesName or "Leviathan"), tonumber(payload.WeightKg) or 0)
		secretBanner.Visible = true
		task.delay(4.5, function()
			if secretBanner then
				secretBanner.Visible = false
			end
		end)
	end
end)

local heldFishRigs: { [Tool]: { handle: BasePart, rig: FishBody.Rig } } = {}

local function trackHeldFish(inst: Instance)
	if not inst:IsA("Tool") or heldFishRigs[inst] then
		return
	end
	local function tryBind()
		if heldFishRigs[inst] or not inst.Parent then
			return
		end
		local handle = inst:FindFirstChild("Handle")
		if not (handle and handle:IsA("BasePart")) then
			return
		end
		local rarity = tostring(inst:GetAttribute("Rarity") or "Common")
		local order = (FishCatalog.RarityOrder :: any)[rarity] or 1
		local rig = FishBody.new(handle, order, 1)
		if rig then
			heldFishRigs[inst] = { handle = handle, rig = rig }
		end
	end
	inst.ChildAdded:Connect(function(ch)
		if ch.Name == "Handle" then
			tryBind()
		end
	end)
	inst.Destroying:Connect(function()
		heldFishRigs[inst] = nil
	end)
	tryBind()
end

for _, inst in ipairs(CollectionService:GetTagged("VantaFishHeld")) do
	trackHeldFish(inst)
end
CollectionService:GetInstanceAddedSignal("VantaFishHeld"):Connect(trackHeldFish)
CollectionService:GetInstanceRemovedSignal("VantaFishHeld"):Connect(function(inst)
	if inst:IsA("Tool") then
		heldFishRigs[inst] = nil
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local shipRoot = ShipFrame.GetShipRoot()
	local shipHorizCF = ShipFrame.GetShipHorizCF(shipRoot)
	if shipRoot then
		ensureSternTrawlVisuals(shipRoot, shipHorizCF)
	end
	for tool, entry in pairs(heldFishRigs) do
		if not tool.Parent or not entry.handle.Parent then
			heldFishRigs[tool] = nil
		elseif tool.Parent:FindFirstChildOfClass("Humanoid") then
			local pitch, yaw, roll = entry.handle.CFrame:ToEulerAnglesYXZ()
			FishBody.swim(entry.rig, dt, os.clock() * 4.2, 0.35, true)
			FishBody.pose(entry.rig, dt, yaw, pitch, roll)
		end
	end
	if _prevShipHorizCF then
		local deltaHorizCF = shipHorizCF * (_prevShipHorizCF :: CFrame):Inverse()
		CatchShow.advect(deltaHorizCF)
		for _, r in pairs(rods) do
			Line.advect(r.line, deltaHorizCF)
			RodFlex.advect(r.flex, deltaHorizCF)
			Fight.advect(r.fight, deltaHorizCF)
			Hooked.advect(r.hook, deltaHorizCF)
		end
	end
	_prevShipHorizCF = shipHorizCF

	local now = Workspace:GetServerTimeNow()
	local clock = os.clock()
	local myRod: Rod? = nil

	for tool, r in pairs(rods) do
		local char = tool.Parent
		local equipped = char ~= nil and char:FindFirstChildOfClass("Humanoid") ~= nil
		if not equipped then
			Bobber.show(r.bob, nil)
			Hooked.destroy(r.hook)
			if r.lineOn then
				r.lineOn = false
				Line.show(r.line, false)
			end
			RodPose.release(r.pose)
			PlainIdle.stop(tool)
			continue
		end
		if mine(r) then
			myRod = r
			stopDefaultToolNone(char :: Model)
			PlainIdle.step(tool, char :: Model)
		end

		local phase = (tool:GetAttribute("Phase") :: string?) or "Idle"
		if phase ~= r.phase then
			onPhase(r, phase)
		end

		local target = 0
		if phase == "Reel" then
			target = 22 + 10 * r.fight.rage + math.min(r.fight.speed / 10, 1) * 8 + 16 * r.fight.strain
		elseif phase == "Idle" and char:IsA("Model") and (CatchShow.flying(char) or Hooked.showing(r.hook)) then
			target = 30
		elseif phase == "Bite" then
			target = 14
		elseif phase == "Wait" then
			target = 4
		end
		RodFlex.step(r.flex, r.handle, r.bones, r.weights, r.pullDir * RodFlex.pull(r.flex, target), dt)
		local tipPos = if r.tip then r.tip.TransformedWorldCFrame.Position else r.handle.Position

		local landLocal = tool:GetAttribute("LandLocal") :: Vector3?
		local land = if landLocal then shipHorizCF:PointToWorldSpace(landLocal) else tipPos
		local wet = tool:GetAttribute("LandOk") == true
		local pos: Vector3? = nil
		local out, rate, floats = 1, 7, true

		if phase == "Cast" then
			local t = now - ((tool:GetAttribute("CastT0") :: number?) or now)
			local landT = (tool:GetAttribute("LandT") :: number?) or 0
			local oLocal = tool:GetAttribute("CastOriginLocal") :: Vector3?
			local vLocal = tool:GetAttribute("CastVelLocal") :: Vector3?
			if oLocal and vLocal and t < landT then
				local o = shipHorizCF:PointToWorldSpace(oLocal)
				local v = shipHorizCF:VectorToWorldSpace(vLocal)
				local arc = Arc.at(o, v, FishingConfig.Cast.Gravity, t)
				local leave = math.clamp(t / 0.2, 0, 1)
				pos = (tipPos + r.castOff):Lerp(arc, leave * leave * (3 - 2 * leave))
			else
				pos = land
				if not r.splashed then
					r.splashed = true
					if wet then
						WaterFx.land(land)
					end
				end
			end
			out, rate = 1.12, 30
		elseif phase == "Wait" then
			local float = land + Vector3.new(0, math.sin(clock * 2.4) * 0.05, 0)
			pos = float
			out, rate = 1 + r.line.c.Slack, 3
			if FishingConfig.Bite.Nibbles then
				if clock >= r.nibbleNext then
					r.nibbleAt, r.nibbleNext = clock, clock + rng:NextNumber(0.7, 1.8)
					RodFlex.kick(r.flex, r.pullDir * 2)
					WaterFx.ripple(land)
				end
				local n = clock - r.nibbleAt
				if n < 0.28 then
					pos = float - Vector3.new(0, 0.16 * math.sin(math.pi * n / 0.28), 0)
				end
			end
		elseif phase == "Bite" then
			pos = land + Vector3.new(0, -0.3 - 0.08 * math.sin((clock - r.phaseAt) * 32), 0)
			out, rate = 1.004, 18
		elseif phase == "Reel" then
			local p = (tool:GetAttribute("Progress") :: number?) or 0.4
			local shore = Vector3.new(tipPos.X, land.Y, tipPos.Z)
			local prog = (tool:GetAttribute("Progress") :: number?) or 0
			local gained = prog > r.fxProg + 0.002
			local f = r.fight
			if myRod == r then
				p += tapBump
			elseif gained then
				Fight.click(f)
				Hooked.click(r.hook)
			end
			local fish = Fight.step(f, land, shore, p, dt, overWater)
			r.reelAt = fish
			local at = fish - Vector3.new(0, 0.12 + 0.16 * math.min(f.speed / 10, 1) + 0.14 * f.strain, 0)
			local inAir = Hooked.quiet(r.hook)
			if f.ran then
				local hard = 0.6 + 0.4 * f.fury
				if not inAir then
					WaterFx.thrash(Vector3.new(fish.X, land.Y, fish.Z))
				end
				RodFlex.kick(r.flex, f.runDir * ((2 + 3 * f.rage) * hard))
				Line.pluck(r.line, (0.2 + 0.3 * f.rage) * hard, f.runDir)
				Hooked.bolt(r.hook)
			end
			if f.speed > 4 and clock - f.wakeAt > 0.16 and not inAir then
				f.wakeAt = clock
				WaterFx.ripple(Vector3.new(fish.X, land.Y, fish.Z))
			end
			pos = at
			out, rate = 1.003, 18
			if gained and clock - r.thrashAt > 0.14 then
				r.thrashAt = clock
				if not Hooked.quiet(r.hook) then
					WaterFx.thrash(Vector3.new(at.X, land.Y, at.Z))
				end
				if myRod ~= r then
					Line.pluck(r.line, 0.45)
				end
			end
			r.fxProg = prog
		elseif phase == "Idle" and char:IsA("Model") then
			local fly = CatchShow.flying(char) or Hooked.showing(r.hook)
			if fly then
				pos = fly
				out, rate, floats = 1.01, 40, false
			end
		end

		local late = false
		if not r.splashed and phase ~= "Cast" and phase ~= "Idle" and phase ~= "Charge" then
			r.splashed, late = true, true
			if wet then
				WaterFx.land(land)
			end
		end

		local fl = FishingConfig.Sea.Float
		if pos and floats and wet and not (phase == "Cast" and not r.splashed) then
			local water = land.Y
			local deep = pos.Y - land.Y
			if not r.buoyOn then
				r.buoyOn, r.buoyY, r.buoyN = true, water, Vector3.yAxis
				r.buoyV = if phase == "Cast" or late then -fl.Dunk else 0
			end
			local w, z = fl.Follow, fl.Bob
			local steps = math.clamp(math.ceil(dt * 120), 1, 8)
			local step = dt / steps
			for _ = 1, steps do
				r.buoyV += (w * w * (water - r.buoyY) - 2 * z * w * r.buoyV) * step
				r.buoyY += r.buoyV * step
			end
			pos = Vector3.new(pos.X, r.buoyY + deep, pos.Z)
		else
			r.buoyOn = false
		end

		local h = r.hook
		if Hooked.giant(h) then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				Hooked.angler(h, hrp.Position)
			end
			if char == localPlayer.Character then
				CastCamera.look(Hooked.showing(h))
			end
		end
		local outFlat = Vector3.new(land.X - tipPos.X, 0, land.Z - tipPos.Z)
		local outDir = if outFlat.Magnitude > 0.1 then outFlat.Unit else -Vector3.zAxis
		if (phase == "Bite" or phase == "Reel") and pos then
			if not h.tried then
				local name, weight = tool:GetAttribute("Fish"), tool:GetAttribute("FishWeight")
				if typeof(name) == "string" and typeof(weight) == "number" then
					Hooked.start(h, name, weight, FishLook.getAssetsFolder(), fxFolder, land, outDir)
				end
			end
			local foot = Bobber.foot(r.bob, pos)
			if phase == "Reel" then
				Hooked.step(h, foot, land.Y, outDir, Fight.swim(r.fight, land), r.fight.strain, r.fight.tired, false, dt, shipHorizCF)
			else
				Hooked.step(h, foot, land.Y, outDir, Vector3.zero, 0.4, 1, true, dt, shipHorizCF)
			end
			local did = h.event
			if did then
				h.event = nil
				local jSplash = FishingConfig.Hooked.Jump.Splash
				if did == "wind" then
					Fight.leap(r.fight, h.air)
					Line.pluck(r.line, 0.5)
				elseif did == "out" then
					if jSplash then
						WaterFx.breach(h.eventAt, h.heft, true)
					end
					RodFlex.kick(r.flex, Vector3.new(0, 4 + 3 * h.heft, 0) + r.pullDir * (3 * h.heft))
					Line.pluck(r.line, 0.9)
					RodPose.tug(r.pose, 40 + 25 * h.heft)
				elseif did == "in" then
					if jSplash then
						WaterFx.breach(h.eventAt, h.heft, false)
					end
					RodFlex.kick(r.flex, r.pullDir * (4 + 3 * h.heft))
					Line.pluck(r.line, 1.1)
					RodPose.tug(r.pose, -(50 + 30 * h.heft))
				elseif did == "thrash" then
					if clock - r.thrashAt > 0.14 then
						r.thrashAt = clock
						WaterFx.thrash(h.eventAt)
					end
					Line.pluck(r.line, 0.25)
				end
			end
			if h.lift then
				pos = h.lift
				floats = false
			end
			if phase == "Reel" then
				local body = h.body
				r.reelDry = body ~= nil and h.above and Hooked.jumping(h)
				if r.reelDry and body then
					r.reelAt = body.Position
				end
			end
		else
			h.tried = false
			if h.body then
				if Hooked.giant(h) then
					Hooked.step(h, nil, land.Y, outDir, Vector3.zero, 0, 1, false, dt, shipHorizCF)
				elseif char:IsA("Model") and CatchShow.flying(char) then
					Hooked.destroy(h)
				else
					Hooked.step(h, nil, land.Y, outDir, Vector3.zero, 0, 1, false, dt, shipHorizCF)
				end
			end
		end

		for i, b in ipairs(r.linePts) do
			r.linePos[i] = b.TransformedWorldCFrame.Position
		end
		if not r.lineOn then
			r.lineOn = true
			Line.show(r.line, true)
		end

		local b = r.bob
		local tie: Vector3? = nil
		local turn = 0.4
		if pos then
			local toTip = tipPos - pos
			local lean = if (phase == "Cast" and not r.splashed) or phase == "Idle" then 1.3 elseif phase == "Reel" then 0.7 else 0
			local up = if lean > 0 and toTip.Magnitude > 0.1 then Vector3.yAxis + toTip.Unit * lean else Vector3.yAxis
			local swim = if phase == "Reel" then r.fight.vel.Magnitude else 0
			local dragged = swim > 0.5
			if h.tension > 0 then
				up -= h.pull * (0.25 + 0.6 * h.tension)
				dragged = true
			elseif dragged then
				up -= r.fight.vel.Unit * (math.min(swim / 12, 1) * 0.9)
			end
			Bobber.aim(b, up.Unit, if dragged then 14 else 9, dt)
			tie = Bobber.tie(b, pos)
			turn = if phase == "Cast" and not r.splashed then 8 elseif phase == "Reel" then 3 + swim * 0.4 else 1
		end

		local want = if tie then (tie - tipPos).Magnitude * out else r.line.c.Hang
		local floor = if pos and floats then (if r.buoyOn then r.buoyY else land.Y) + 0.02 else nil
		local last = Line.step(r.line, r.linePos, tipPos, tie, want, rate, floor, Workspace.CurrentCamera, dt, nil)
		if not pos then
			local before = r.line.p[r.line.n]
			if before and (before - last).Magnitude > 1e-3 then
				Bobber.aim(b, (before - last).Unit, 18, dt)
			end
		end
		r.bobPos = Bobber.place(b, if pos then nil else last, pos, turn, dt)
		Bobber.show(b, fxFolder)
		if pos and (last - tipPos).Magnitude > 0.05 then
			r.pullDir = (last - tipPos).Unit
		end

		if char:IsA("Model") then
			local posePhase, fill = phase, 0
			if myRod == r and charging then
				posePhase, fill = "Charge", Arc.meter(os.clock() - chargeAt, FishingConfig.Cast.FillTime)
			elseif phase == "Charge" then
				if os.clock() - r.pose.castAt < 1 then
					posePhase = "Cast"
				else
					fill = Arc.meter(now - ((tool:GetAttribute("ChargeT0") :: number?) or now), FishingConfig.Cast.FillTime)
				end
			end
			local side = if phase ~= "Reel" then 0 else math.clamp(-r.fight.side / 5, -1, 1)
			local pull = if phase == "Reel" then r.fight.strain else 0
			RodPose.update(r.pose, char, {
				phase = posePhase,
				fill = fill,
				spin = r.spin + r.spinVel * dt * 2,
				side = side,
				pull = pull,
			}, dt)
		end

		if r.spool then
			if phase == "Reel" then
				local prog = (tool:GetAttribute("Progress") :: number?) or 0
				if prog > r.lastProg then
					r.spinVel = math.min(r.spinVel + (prog - r.lastProg) * 260, 26)
				end
				r.lastProg = prog
			end
			r.spinVel *= math.exp(-3.5 * dt)
			r.spin = (r.spin + r.spinVel * dt) % (math.pi * 2)
			r.spool.Transform = CFrame.Angles(r.spin, 0, 0)
			if r.crank then
				r.crank.Transform = r.spool.Transform
			end
		end
	end

	drawUI(myRod, dt)

	local isTouch = Device.now() == "Touch"
	local inMiniGame = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
	local isRodSlot = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
	if mobileCastBtn then
		mobileCastBtn.Visible = isRodSlot and isTouch and not inMiniGame
		if mobileCastLbl and myRod then
			mobileCastLbl.Text = if myRod.phase == "Reel" then "TAP!" elseif charging then "RELEASE" else "CAST"
		end
	end
end)

RunService.PreSimulation:Connect(function()
	for tool, r in pairs(rods) do
		local char = tool.Parent
		if char and char:IsA("Model") and char:FindFirstChildOfClass("Humanoid") then
			RodPose.lean(r.pose, char)
		end
	end
end)
