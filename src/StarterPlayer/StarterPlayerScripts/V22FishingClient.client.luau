--!strict
-- V22FishingClient (V2.2): Gameplay-only Moving-Ship Fishing client.
-- Handles Slot [3] ("Rod"), CoreGui Backpack disable, toolnone stop, Mode "Bar" + 3D Fight/Hooked,
-- deltaShipHorizCF advection, Mobile CAST/REEL button (667x375 safe), & VoyageCatchBag Release UI.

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
local Bar = require(FishingShared:WaitForChild("Bar"))
local Bobber = require(FishingShared:WaitForChild("Bobber"))
local CastBar = require(FishingShared:WaitForChild("CastBar"))
local CastCamera = require(FishingShared:WaitForChild("CastCamera"))
local CatchShow = require(FishingShared:WaitForChild("CatchShow"))
local Fight = require(FishingShared:WaitForChild("Fight"))
local FishLook = require(FishingShared:WaitForChild("FishLook"))
local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
local Hooked = require(FishingShared:WaitForChild("Hooked"))
local Line = require(FishingShared:WaitForChild("Line"))
local RodFlex = require(FishingShared:WaitForChild("RodFlex"))
local RodPose = require(FishingShared:WaitForChild("RodPose"))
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
CatchShow.start(fxFolder)
CastCamera.start()

local fishingMeter = playerGui:FindFirstChild("FishingMeter") :: BillboardGui?
local fishingVignette = playerGui:FindFirstChild("FishingVignette") :: ScreenGui?
local fishingAlert = playerGui:FindFirstChild("FishingAlert") :: BillboardGui?

-- Local minigame & visual state
local _phase: "Idle" | "Charging" | "Wait" | "Reel" = "Idle"
local _chargeAt = 0
local _holding = false
local _bar = Bar.new()
local _activeSpeciesId: string? = nil
local _activeFishSpeed = 1.0
local _activeReelSpeed = 1.0
local _landLocal = Vector3.new(0, 0, -24)
local _castFlightStart = 0
local _castFlightDur = 0
local _castOriginLocal = Vector3.zero
local _castVelLocal = Vector3.zero
local _castLanded = false
local _alertHideToken = 0
local _prevShipHorizCF: CFrame? = nil
local _prevShipYaw: number? = nil

local _bob = Bobber.new(ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Fishing"), "VantaFloat", 0)
local _line = Line.new(fxFolder, 4)
local _fight = Fight.new()
local _hook = Hooked.new()
local _pose: RodPose.State? = nil
local _poseTool: Tool? = nil
local _tipBone: Bone? = nil
local _spoolBone: Bone? = nil
local _crankBone: Bone? = nil
local _linePts: { Bone } = {}
local _toolConns: { RBXScriptConnection } = {}
local _spin = 0
local beginPress: () -> ()
local endPress: () -> ()
local _thrashAt = 0
local _nibbleAt = 0
local _flex: RodFlex.State? = nil
local _flexHandle: BasePart? = nil
local _flexBones: { Bone } = {}
local _flexWeights: { number } = {}
local _voyageBag: { { Uid: string, SpeciesId: string, WeightKg: number, ValueCoins: number } } = {}
local _bagCap = 15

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

local function findEquippedRodTool(): (Tool?, BasePart?)
	local char = localPlayer.Character
	if not char then
		return nil, nil
	end
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Tool") and string.sub(ch.Name, 1, 11) == "FishingRod_" then
			local h = ch:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				return ch, h
			end
		end
	end
	return nil, nil
end

local function clearRodRig()
	for _, c in ipairs(_toolConns) do
		c:Disconnect()
	end
	table.clear(_toolConns)
	if _pose then
		RodPose.release(_pose)
		_pose = nil
	end
	_poseTool = nil
	_tipBone = nil
	_spoolBone = nil
	_crankBone = nil
	table.clear(_linePts)
end

local function ensureFlexAndPoseForTool(tool: Tool, handle: BasePart)
	if _poseTool ~= tool then
		clearRodRig()
		_poseTool = tool
		table.insert(_toolConns, tool.Activated:Connect(function()
			beginPress()
		end))
		table.insert(_toolConns, tool.Deactivated:Connect(function()
			endPress()
		end))
		local profRodId = tostring(tool:GetAttribute("RodId") or localPlayer:GetAttribute("STS_EquippedRod") or "WoodRod")
		local rodDef = RodCatalog.Get(profRodId)
		_pose = RodPose.new(tool, rodDef)

		local tip = handle:FindFirstChild("TipRing", true)
		local spool = handle:FindFirstChild("Spool", true)
		local crank = handle:FindFirstChild("Crank", true)
		_tipBone = if tip and tip:IsA("Bone") then tip else nil
		_spoolBone = if spool and spool:IsA("Bone") then spool else nil
		_crankBone = if crank and crank:IsA("Bone") then crank else nil

		table.clear(_linePts)
		for _, name in ipairs({ "LineOut", "Guide1", "Guide2", "Guide3", "Guide4", "Guide5", "Guide6", "Guide7", "Guide8" }) do
			local b = handle:FindFirstChild(name, true)
			if b and b:IsA("Bone") then
				table.insert(_linePts, b)
			end
		end
		if #_linePts ~= #_line.rodAtts then
			Line.destroy(_line)
			_line = Line.new(fxFolder, #_linePts)
		end
	end

	if _flexHandle == handle and _flex then
		return
	end
	_flexHandle = handle
	table.clear(_flexBones)
	table.clear(_flexWeights)
	for _, d in ipairs(handle:GetDescendants()) do
		local n = d:IsA("Bone") and tonumber(string.match(d.Name, "^Blank(%d+)$"))
		if n then
			_flexBones[n] = d :: Bone
		end
	end
	local n = #_flexBones
	for i = 1, n do
		_flexWeights[i] = i / math.max(1, n)
	end
	local profRodId = tostring(localPlayer:GetAttribute("STS_EquippedRod") or "WoodRod")
	local rodDef = RodCatalog.Get(profRodId)
	_flex = RodFlex.new(handle, _flexBones, rodDef.Flex)
end

local function hideFishingAlert()
	_alertHideToken += 1
	local alert = fishingAlert or (playerGui:FindFirstChild("FishingAlert") :: BillboardGui?)
	if alert then
		fishingAlert = alert
		alert.Enabled = false
	end
end

local function showFishingAlert(rarity: string)
	local char = localPlayer.Character
	local head = char and char:FindFirstChild("Head")
	local alert = fishingAlert or (playerGui:FindFirstChild("FishingAlert") :: BillboardGui?)
	if not alert or not head or not head:IsA("BasePart") then
		return
	end
	fishingAlert = alert
	_alertHideToken += 1
	local tok = _alertHideToken
	alert.Adornee = head
	local lbl = alert:FindFirstChildWhichIsA("TextLabel", true)
	if lbl then
		local order = FishCatalog.RarityOrder[rarity] or 1
		local meta = FishCatalog.RarityMeta[rarity]
		lbl.TextColor3 = if order >= 5 and meta then meta.Color else Color3.new(1, 1, 1)
	end
	alert.Enabled = true
	task.delay(math.max(0.1, FishingConfig.Bite.Alert or 0.6), function()
		if _alertHideToken == tok and fishingAlert then
			fishingAlert.Enabled = false
		end
	end)
end

local function teardownFishingVisuals()
	_phase = "Idle"
	_holding = false
	_castLanded = false
	_activeSpeciesId = nil
	hideFishingAlert()
	CastCamera.reset()
	Bobber.show(_bob, nil)
	Line.show(_line, false)
	Hooked.destroy(_hook)
end

-- Compact VS05_ToolHUD + Slot [3] Rod Card + Mobile CAST/REEL button + Bar Minigame UI
local toolGui = playerGui:WaitForChild("VS05_ToolHUD", 15) :: ScreenGui?
local rodSlotBtn: TextButton? = nil
local rodSlotStroke: UIStroke? = nil
local mobileCastBtn: TextButton? = nil
local mobileCastLbl: TextLabel? = nil
local barFrame: Frame? = nil
local barWhiteBox: Frame? = nil
local barFishPip: Frame? = nil
local barProgFill: Frame? = nil
local secretBanner: TextLabel? = nil
local bagModal: Frame? = nil

local function buildOrBindHUD()
	if not toolGui then
		return
	end

	-- Clean 3-slot centered hotbar layout (667x375 safe, 0 overlap)
	local activeBar = toolGui:FindFirstChild("ActiveToolBar")
	local slot2Card = toolGui:FindFirstChild("WeaponSlotCard")
	if activeBar and activeBar:IsA("GuiObject") then
		activeBar.Size = UDim2.fromOffset(170, 54)
		activeBar.Position = UDim2.new(0.5, -136, 1, -10)
	end
	if slot2Card and slot2Card:IsA("GuiObject") then
		slot2Card.Size = UDim2.fromOffset(136, 54)
		slot2Card.Position = UDim2.new(0.5, 25, 1, -10)
	end

	-- Slot [3] Rod Card next to Slot [2]
	local existingRod = toolGui:FindFirstChild("RodSlotCard")
	if existingRod and existingRod:IsA("TextButton") then
		rodSlotBtn = existingRod
	else
		local btn = Instance.new("TextButton")
		btn.Name = "RodSlotCard"
		btn.AnchorPoint = Vector2.new(0.5, 1)
		btn.Position = UDim2.new(0.5, 161, 1, -10)
		btn.Size = UDim2.fromOffset(120, 54)
		btn.BackgroundColor3 = Color3.fromRGB(26, 44, 72)
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = toolGui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = btn

		local st = Instance.new("UIStroke")
		st.Color = UITheme.Colors.OutlineBlack
		st.Thickness = 3
		st.Parent = btn

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Size = UDim2.fromOffset(20, 18)
		keyLbl.Position = UDim2.fromOffset(6, 4)
		keyLbl.BackgroundTransparency = 1
		keyLbl.Font = Enum.Font.FredokaOne
		keyLbl.Text = "[3]"
		keyLbl.TextSize = 13
		keyLbl.TextColor3 = Color3.fromRGB(255, 224, 96)
		keyLbl.Parent = btn

		local title = Instance.new("TextLabel")
		title.Name = "RodTitle"
		title.Size = UDim2.new(1, -12, 0, 22)
		title.Position = UDim2.fromOffset(6, 20)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.Text = "ROD"
		title.TextSize = 15
		title.TextColor3 = Color3.new(1, 1, 1)
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.Parent = btn

		rodSlotBtn = btn
	end
	if rodSlotBtn then
		rodSlotStroke = rodSlotBtn:FindFirstChildOfClass("UIStroke")
		rodSlotBtn.Activated:Connect(function()
			local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
			slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
		end)
	end

	-- Dedicated Mobile CAST / REEL Button (bottom-right, consistent with Btn_Fire)
	local mob = toolGui:FindFirstChild("Btn_FishCastReel")
	if mob and mob:IsA("TextButton") then
		mobileCastBtn = mob
	else
		local btn = Instance.new("TextButton")
		btn.Name = "Btn_FishCastReel"
		btn.AnchorPoint = Vector2.new(1, 1)
		btn.Size = UDim2.fromOffset(88, 88)
		btn.Position = UDim2.new(1, -118, 1, -30)
		btn.BackgroundColor3 = Color3.fromRGB(36, 152, 235)
		btn.Text = ""
		btn.Visible = false
		btn.Parent = toolGui

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = btn

		local st = Instance.new("UIStroke")
		st.Color = UITheme.Colors.OutlineBlack
		st.Thickness = 4
		st.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.fromScale(0.9, 0.9)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = "CAST"
		lbl.TextSize = 18
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Parent = btn

		mobileCastBtn = btn
	end
	if mobileCastBtn then
		mobileCastLbl = mobileCastBtn:FindFirstChild("Label") :: TextLabel?
	end

	-- Compact Mode "Bar" Minigame Track
	local bf = Instance.new("Frame")
	bf.Name = "V22_ReelBarFrame"
	bf.AnchorPoint = Vector2.new(0.5, 0.5)
	bf.Position = UDim2.new(0.5, 0, 0.74, 0)
	bf.Size = UDim2.fromOffset(300, 44)
	bf.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	bf.Visible = false
	bf.Parent = toolGui
	Instance.new("UICorner", bf).CornerRadius = UDim.new(0, 10)
	local bfStroke = Instance.new("UIStroke", bf)
	bfStroke.Color = UITheme.Colors.OutlineBlack
	bfStroke.Thickness = 3

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, -16, 0, 18)
	track.Position = UDim2.fromOffset(8, 6)
	track.BackgroundColor3 = Color3.fromRGB(34, 46, 68)
	track.BorderSizePixel = 0
	track.Parent = bf
	Instance.new("UICorner", track).CornerRadius = UDim.new(0, 6)

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromScale(FishingConfig.Bar.BoxSize, 1)
	box.BackgroundColor3 = Color3.fromRGB(240, 246, 255)
	box.BackgroundTransparency = 0.25
	box.BorderSizePixel = 0
	box.Parent = track
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

	local pip = Instance.new("Frame")
	pip.Name = "Pip"
	pip.Size = UDim2.fromOffset(10, 22)
	pip.AnchorPoint = Vector2.new(0.5, 0.5)
	pip.Position = UDim2.fromScale(0.5, 0.5)
	pip.BackgroundColor3 = Color3.fromRGB(255, 204, 64)
	pip.BorderSizePixel = 0
	pip.Parent = track
	Instance.new("UICorner", pip).CornerRadius = UDim.new(0, 4)

	local pBg = Instance.new("Frame")
	pBg.Size = UDim2.new(1, -16, 0, 8)
	pBg.Position = UDim2.fromOffset(8, 29)
	pBg.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
	pBg.BorderSizePixel = 0
	pBg.Parent = bf
	Instance.new("UICorner", pBg).CornerRadius = UDim.new(0, 4)

	local pFill = Instance.new("Frame")
	pFill.Size = UDim2.fromScale(FishingConfig.Bar.Start, 1)
	pFill.BackgroundColor3 = Color3.fromRGB(92, 232, 138)
	pFill.BorderSizePixel = 0
	pFill.Parent = pBg
	Instance.new("UICorner", pFill).CornerRadius = UDim.new(0, 4)

	barFrame = bf
	barWhiteBox = box
	barFishPip = pip
	barProgFill = pFill

	-- Secret Announcement Banner
	local sb = Instance.new("TextLabel")
	sb.Name = "V22_SecretBanner"
	sb.AnchorPoint = Vector2.new(0.5, 0)
	sb.Position = UDim2.new(0.5, 0, 0.14, 0)
	sb.Size = UDim2.fromOffset(520, 40)
	sb.BackgroundColor3 = Color3.fromRGB(10, 24, 42)
	sb.BackgroundTransparency = 0.2
	sb.Font = Enum.Font.FredokaOne
	sb.TextSize = 18
	sb.TextColor3 = Color3.fromRGB(0, 245, 255)
	sb.Visible = false
	sb.Parent = toolGui
	Instance.new("UICorner", sb).CornerRadius = UDim.new(0, 10)
	secretBanner = sb

	-- Quick Voyage Bag Release Modal (for full bag management at sea)
	local bm = Instance.new("Frame")
	bm.Name = "V22_VoyageBagModal"
	bm.AnchorPoint = Vector2.new(0.5, 0.5)
	bm.Position = UDim2.fromScale(0.5, 0.5)
	bm.Size = UDim2.fromOffset(360, 260)
	bm.BackgroundColor3 = Color3.fromRGB(22, 32, 52)
	bm.Visible = false
	bm.Parent = toolGui
	Instance.new("UICorner", bm).CornerRadius = UDim.new(0, 12)
	local bmStroke = Instance.new("UIStroke", bm)
	bmStroke.Color = UITheme.Colors.OutlineBlack
	bmStroke.Thickness = 3

	local bmTitle = Instance.new("TextLabel")
	bmTitle.Size = UDim2.new(1, -40, 0, 32)
	bmTitle.Position = UDim2.fromOffset(12, 6)
	bmTitle.BackgroundTransparency = 1
	bmTitle.Font = Enum.Font.FredokaOne
	bmTitle.TextSize = 16
	bmTitle.TextXAlignment = Enum.TextXAlignment.Left
	bmTitle.TextColor3 = Color3.new(1, 1, 1)
	bmTitle.Text = "VOYAGE FISH BAG (TAP TO RELEASE)"
	bmTitle.Parent = bm

	local bmClose = Instance.new("TextButton")
	bmClose.Size = UDim2.fromOffset(28, 28)
	bmClose.Position = UDim2.new(1, -34, 0, 6)
	bmClose.BackgroundColor3 = Color3.fromRGB(210, 64, 64)
	bmClose.Font = Enum.Font.FredokaOne
	bmClose.Text = "X"
	bmClose.TextSize = 14
	bmClose.TextColor3 = Color3.new(1, 1, 1)
	bmClose.Parent = bm
	Instance.new("UICorner", bmClose).CornerRadius = UDim.new(0, 6)
	bmClose.Activated:Connect(function()
		bm.Visible = false
	end)

	local bmScroll = Instance.new("ScrollingFrame")
	bmScroll.Name = "List"
	bmScroll.Size = UDim2.new(1, -20, 1, -46)
	bmScroll.Position = UDim2.fromOffset(10, 40)
	bmScroll.BackgroundTransparency = 1
	bmScroll.CanvasSize = UDim2.fromOffset(0, 0)
	bmScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bmScroll.Parent = bm
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = bmScroll

	bagModal = bm
end

buildOrBindHUD()

local function refreshBagModal()
	if not bagModal then
		return
	end
	local list = bagModal:FindFirstChild("List")
	if not list then
		return
	end
	for _, ch in ipairs(list:GetChildren()) do
		if ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	for _, rec in ipairs(_voyageBag) do
		local def = FishCatalog.Get(rec.SpeciesId)
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, -8, 0, 28)
		row.BackgroundColor3 = Color3.fromRGB(34, 48, 76)
		row.Font = Enum.Font.FredokaOne
		row.TextSize = 13
		row.TextColor3 = Color3.new(1, 1, 1)
		row.Text = string.format("%s (%.1f kg) — %d C  [RELEASE]", if def then def.DisplayName else rec.SpeciesId, rec.WeightKg, rec.ValueCoins)
		row.Parent = list
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
		row.Activated:Connect(function()
			actionRemote:FireServer("BagRelease", rec.Uid)
		end)
	end
end

local function computeAimWorld(powerOverride: number?): Vector3
	local shipRoot = ShipFrame.GetShipRoot()
	local shipHorizCF = ShipFrame.GetShipHorizCF(shipRoot)
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return shipHorizCF:PointToWorldSpace(Vector3.new(38, 0, 0))
	end
	local cam = Workspace.CurrentCamera
	local dir: Vector3
	if cam then
		local look = cam.CFrame.LookVector
		if not UserInputService.TouchEnabled and UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
			local m = UserInputService:GetMouseLocation()
			local ray = cam:ViewportPointToRay(m.X, m.Y)
			look = ray.Direction
		end
		local flat = Vector3.new(look.X, 0, look.Z)
		dir = if flat.Magnitude > 0.05 then flat.Unit else -shipHorizCF.RightVector
	else
		local flat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		dir = if flat.Magnitude > 0.05 then flat.Unit else -shipHorizCF.RightVector
	end
	local power = powerOverride or Arc.meter(os.clock() - _chargeAt, FishingConfig.Cast.FillTime)
	local dist = FishingConfig.Cast.MinDistance + (FishingConfig.Cast.MaxDistance - FishingConfig.Cast.MinDistance) * power
	local candidateWorld = Vector3.new(hrp.Position.X + dir.X * dist, Water.seaLevel(), hrp.Position.Z + dir.Z * dist)
	local lp = shipHorizCF:PointToObjectSpace(candidateWorld)
	if ShipFrame.IsInsideHull2D(lp, 4.5) then
		lp = ShipFrame.ClampOutsideHull2D(lp, 4.5)
	end
	return shipHorizCF:PointToWorldSpace(lp)
end

beginPress = function()
	if localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
		return
	end
	if localPlayer:GetAttribute("VS02_IsHelmsman") == true or localPlayer:GetAttribute("VS07_InLifeboat") == true then
		return
	end
	if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then
		return
	end
	if _phase == "Idle" then
		_phase = "Charging"
		_chargeAt = os.clock()
	elseif _phase == "Reel" then
		_holding = true
	end
end

endPress = function()
	if _phase == "Charging" then
		local power = Arc.meter(os.clock() - _chargeAt, FishingConfig.Cast.FillTime)
		local aimWorld = computeAimWorld(power)
		local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
		_landLocal = shipHorizCF:PointToObjectSpace(aimWorld)
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local to = Vector3.new(aimWorld.X - hrp.Position.X, 0, aimWorld.Z - hrp.Position.Z)
			if to.Magnitude > 1 then
				hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + to.Unit)
			end
		end
		_phase = "Wait"
		CastBar.release(power)
		CastCamera.cast(power >= FishingConfig.Cast.Ratings[1].Min)
		if _pose then
			RodPose.cast(_pose)
		end
		Sfx.play("Cast", aimWorld)
		local tipWorld = if _tipBone then _tipBone.TransformedWorldCFrame.Position elseif hrp then (hrp.Position + hrp.CFrame.LookVector * 3 + Vector3.new(0, 3, 0)) else aimWorld
		local tipLocal = shipHorizCF:PointToObjectSpace(tipWorld)
		local velLocal = Arc.launchAt(tipLocal, _landLocal, FishingConfig.Cast)
		local g = FishingConfig.Cast.Gravity
		local disc = velLocal.Y * velLocal.Y - 2 * g * (_landLocal.Y - tipLocal.Y)
		local tFlight = if disc > 0 then (velLocal.Y + math.sqrt(disc)) / g else 0.45
		_castOriginLocal = tipLocal
		_castVelLocal = velLocal
		_castFlightStart = os.clock()
		_castFlightDur = math.clamp(tFlight, 0.25, 1.4)
		_castLanded = false
		Bobber.show(_bob, fxFolder)
		Line.show(_line, true)
		actionRemote:FireServer("Cast", power, aimWorld)
	end
	_holding = false
end

if mobileCastBtn then
	mobileCastBtn.MouseButton1Down:Connect(beginPress)
	mobileCastBtn.MouseButton1Up:Connect(endPress)
	mobileCastBtn.MouseLeave:Connect(function()
		_holding = false
	end)
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.Three and not processed then
		local cur = localPlayer:GetAttribute("VS06_ActiveSlot")
		slotRemote:FireServer(if cur == "Rod" then "Tool" else "Rod")
		return
	end
	if localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		-- Tool equips consume MouseButton1 (processed == true); only skip if pointer is over a GuiButton
		local guiHits = playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
		for _, g in ipairs(guiHits) do
			if g:IsA("GuiButton") and g.Visible then
				return
			end
		end
		beginPress()
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		endPress()
	end
end)

-- Auto-cancel triggers on client state transitions
localPlayer:GetAttributeChangedSignal("VS06_ActiveSlot"):Connect(function()
	local isRod = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
	if rodSlotStroke then
		rodSlotStroke.Color = if isRod then UITheme.Colors.GlossGreen else UITheme.Colors.OutlineBlack
		rodSlotStroke.Thickness = if isRod then 4 else 3
	end
	if not isRod then
		teardownFishingVisuals()
		clearRodRig()
		actionRemote:FireServer("Cancel")
	else
		stopDefaultToolNone(localPlayer.Character)
	end
end)

localPlayer:GetAttributeChangedSignal("VS06_Bracing"):Connect(function()
	if localPlayer:GetAttribute("VS06_Bracing") == true and _phase ~= "Idle" then
		teardownFishingVisuals()
		actionRemote:FireServer("Cancel")
	end
end)

localPlayer:GetAttributeChangedSignal("STS_FloodMoveMode"):Connect(function()
	if localPlayer:GetAttribute("STS_FloodMoveMode") == "SWIM" and _phase ~= "Idle" then
		teardownFishingVisuals()
		actionRemote:FireServer("Cancel")
	end
end)

bagSyncRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	_voyageBag = if type(payload.Bag) == "table" then payload.Bag else {}
	_bagCap = tonumber(payload.Cap) or 15
	refreshBagModal()
end)

fxRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local action = payload.Action
	if action == "BiteAlert" and payload.Player == localPlayer then
		local rarity = tostring(payload.Rarity or "Common")
		showFishingAlert(rarity)
		Sfx.play("Bite")
	elseif action == "Bite" and payload.Player == localPlayer then
		hideFishingAlert()
		_phase = "Reel"
		_activeSpeciesId = tostring(payload.SpeciesId or "Minnow")
		_activeFishSpeed = tonumber(payload.FishSpeed) or 1.0
		_activeReelSpeed = tonumber(payload.ReelSpeed) or 1.0
		if typeof(payload.LandLocal) == "Vector3" then
			_landLocal = payload.LandLocal
		end
		local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
		local waterWorld = shipHorizCF:PointToWorldSpace(_landLocal)
		Bar.reset(_bar)
		WaterFx.bite(waterWorld)
		local def = FishCatalog.Get(_activeSpeciesId)
		local fury = FishingConfig.GetFury(if def then def.Rarity else "Common")
		Fight.start(_fight, _activeFishSpeed, fury)
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local awayVec = if hrp then Vector3.new(waterWorld.X - hrp.Position.X, 0, waterWorld.Z - hrp.Position.Z) else -shipHorizCF.RightVector
		local away = if awayVec.Magnitude > 0.05 then awayVec.Unit else -shipHorizCF.RightVector
		local baseWeight = if def then def.WeightMinKg else 2
		Hooked.start(_hook, _activeSpeciesId :: string, baseWeight, FishLook.getAssetsFolder(), fxFolder, waterWorld, away)
	elseif action == "Caught" and payload.Player == localPlayer then
		hideFishingAlert()
		local speciesId = tostring(payload.SpeciesId or "Minnow")
		local rarity = tostring(payload.Rarity or "Common")
		local record = payload.Record
		local weightKg = if type(record) == "table" then tonumber(record.WeightKg) else nil
		local valueCoins = if type(record) == "table" then tonumber(record.ValueCoins) else nil
		local def = FishCatalog.Get(speciesId)
		local isMonster = def ~= nil and def.Monster == true
		Sfx.play(FishingConfig.GetCatchSfxSlot(rarity))
		CastCamera.pulse("Heave")
		local char = localPlayer.Character
		local shipHorizCF = ShipFrame.GetShipHorizCF(nil)
		local waterWorld = shipHorizCF:PointToWorldSpace(_landLocal)
		WaterFx.leap(waterWorld)
		if _pose then
			RodPose.heave(_pose, 0.35, if isMonster then 1.6 else 1.0)
			RodPose.jolt(_pose, if isMonster then 1.4 else 1.0)
		end
		local handledByGiant = Hooked.caught(_hook, function()
			if char then
				CatchShow.spawn(char, speciesId, waterWorld, fxFolder, weightKg, valueCoins)
			end
			teardownFishingVisuals()
		end)
		if not handledByGiant then
			if char then
				CatchShow.spawn(char, speciesId, waterWorld, fxFolder, weightKg, valueCoins)
			end
			teardownFishingVisuals()
		else
			_phase = "Idle"
			_holding = false
			_activeSpeciesId = nil
			Bobber.show(_bob, nil)
			Line.show(_line, false)
		end
	elseif action == "Cancel" and payload.Player == localPlayer then
		teardownFishingVisuals()
		if type(payload.Reason) == "string" and secretBanner then
			secretBanner.TextColor3 = Color3.fromRGB(255, 208, 72)
			secretBanner.Text = payload.Reason
			secretBanner.Visible = true
			task.delay(2.5, function()
				if secretBanner then
					secretBanner.Visible = false
					secretBanner.TextColor3 = Color3.fromRGB(0, 245, 255)
				end
			end)
		end
	elseif action == "BagFull" and payload.Player == nil then
		if bagModal then
			refreshBagModal()
			bagModal.Visible = true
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

RunService.RenderStepped:Connect(function(dt: number)
	local shipRoot = ShipFrame.GetShipRoot()
	local shipHorizCF = ShipFrame.GetShipHorizCF(shipRoot)
	local shipYaw = ShipFrame.ExtractYaw(shipHorizCF)
	local yawRate = 0
	if _prevShipHorizCF and _prevShipYaw then
		local deltaHorizCF = shipHorizCF * (_prevShipHorizCF :: CFrame):Inverse()
		local dyaw = (shipYaw - (_prevShipYaw :: number) + math.pi) % (math.pi * 2) - math.pi
		yawRate = dyaw / math.max(dt, 1 / 120)
		Line.advect(_line, deltaHorizCF)
		if _flex then
			RodFlex.advect(_flex, deltaHorizCF)
		end
		Fight.advect(_fight, deltaHorizCF)
		Hooked.advect(_hook, deltaHorizCF)
		CatchShow.advect(deltaHorizCF)
	end
	_prevShipHorizCF = shipHorizCF
	_prevShipYaw = shipYaw

	CatchShow.step(dt)

	local isRodSlot = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
	if isRodSlot then
		stopDefaultToolNone(localPlayer.Character)
	end

	local equippedTool: Tool? = nil
	local handle: BasePart? = nil
	if isRodSlot then
		equippedTool, handle = findEquippedRodTool()
	end
	if equippedTool and handle then
		ensureFlexAndPoseForTool(equippedTool, handle)
	elseif _pose then
		clearRodRig()
	end

	-- Update full 2-hand R15 RodPose springs
	local char = localPlayer.Character
	if _pose and char and isRodSlot then
		local fill = if _phase == "Charging" then Arc.meter(os.clock() - _chargeAt, FishingConfig.Cast.FillTime) else 0
		if _phase == "Reel" and _holding then
			_spin = (_spin + dt * 14) % (math.pi * 2)
		end
		if _spoolBone then
			_spoolBone.Transform = CFrame.Angles(_spin, 0, 0)
		end
		if _crankBone then
			_crankBone.Transform = CFrame.Angles(_spin, 0, 0)
		end
		RodPose.update(_pose, char, {
			phase = if _phase == "Charging" then "Charge" else _phase,
			fill = fill,
			spin = _spin,
			side = math.clamp(_fight.head / 1.5, -1, 1),
			pull = if _phase == "Reel" then math.clamp(_fight.strain, 0, 1) else 0,
		}, dt)
	end

	local isTouch = UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local inMiniGame = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
	if mobileCastBtn then
		mobileCastBtn.Visible = isRodSlot and isTouch and not inMiniGame
		if mobileCastLbl then
			mobileCastLbl.Text = if _phase == "Reel" then "REEL" elseif _phase == "Charging" then "RELEASE" else "CAST"
		end
	end

	local meter = fishingMeter or (playerGui:FindFirstChild("FishingMeter") :: BillboardGui?)
	local vg = fishingVignette or (playerGui:FindFirstChild("FishingVignette") :: ScreenGui?)
	if meter then
		fishingMeter = meter
	end
	if vg then
		fishingVignette = vg
	end
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if _phase == "Charging" and isRodSlot then
		local p = Arc.meter(os.clock() - _chargeAt, FishingConfig.Cast.FillTime)
		CastBar.draw(meter, hrp, dt, _chargeAt, vg)
		CastCamera.charge(p)
	else
		CastBar.draw(meter, hrp, dt, nil, vg)
		CastCamera.charge(0)
	end

	if _phase == "Reel" and isRodSlot then
		Bar.step(_bar, _holding, dt, _activeFishSpeed, _activeReelSpeed)
		if barFrame and barWhiteBox and barFishPip and barProgFill then
			barFrame.Visible = true
			barWhiteBox.Position = UDim2.fromScale(_bar.x, 0)
			barFishPip.Position = UDim2.fromScale(_bar.fish, 0.5)
			barProgFill.Size = UDim2.fromScale(_bar.progress, 1)
		end
		local anchorWorld = Bobber.resolveShipWaterPos(_bob, shipHorizCF, _landLocal, yawRate, dt)
		local shoreWorld = if handle then Vector3.new(handle.Position.X, Water.seaLevel(), handle.Position.Z) else shipHorizCF.Position
		local fightPos = Fight.step(_fight, anchorWorld, shoreWorld, _bar.progress, dt, shipHorizCF)
		local hookTip = Bobber.tie(_bob, fightPos)
		Bobber.place(_bob, nil, fightPos, 1.5, dt)

		local awayVec = Vector3.new(anchorWorld.X - shoreWorld.X, 0, anchorWorld.Z - shoreWorld.Z)
		local away = if awayVec.Magnitude > 0.05 then awayVec.Unit else -shipHorizCF.RightVector
		if Hooked.giant(_hook) and hrp then
			Hooked.angler(_hook, hrp.Position)
		end
		Hooked.step(_hook, hookTip, Water.seaLevel(), away, _fight.vel, _fight.strain, _bar.progress, _bar.inside, dt, shipHorizCF)
		if _hook.event then
			if _hook.event == "out" or _hook.event == "in" then
				WaterFx.breach(_hook.eventAt, _hook.heft, _hook.event == "out")
			elseif _hook.event == "thrash" then
				WaterFx.thrash(_hook.eventAt)
			elseif _hook.event == "wind" and _pose then
				RodPose.tug(_pose, -28)
			end
			_hook.event = nil
		end
		local giantShow = Hooked.showing(_hook)
		if giantShow then
			CastCamera.look(giantShow)
		end
		if handle then
			local tipPos = if _tipBone then _tipBone.TransformedWorldCFrame.Position else (handle.Position + handle.CFrame.LookVector * 3.5)
			local rodWorldPts: { Vector3 } = {}
			for i, b in ipairs(_linePts) do
				rodWorldPts[i] = b.TransformedWorldCFrame.Position
			end
			if #rodWorldPts == 0 then
				rodWorldPts = { handle.Position, tipPos }
			end
			local cam = Workspace.CurrentCamera
			Line.step(_line, tipPos, hookTip, true, rodWorldPts, if cam then cam.CFrame.Position else tipPos, dt)
			if _flex then
				RodFlex.step(_flex, handle, _flexBones, _flexWeights, (fightPos - tipPos).Unit * 0.6, dt)
			end
		end
		local now = os.clock()
		if now - _thrashAt >= 0.45 then
			_thrashAt = now
			WaterFx.thrash(fightPos)
			if _pose and _holding then
				RodPose.tug(_pose, -38)
			end
		end
		if _bar.done then
			_phase = "Wait"
			if barFrame then
				barFrame.Visible = false
			end
			actionRemote:FireServer("ReelDone", {
				holds = _bar.holds,
				holdSec = _bar.holdSec,
			})
		end
	else
		if barFrame then
			barFrame.Visible = false
		end
		if _hook.giant and not _hook.giant.done then
			local away = -shipHorizCF.RightVector
			if hrp then
				Hooked.angler(_hook, hrp.Position)
			end
			Hooked.step(_hook, nil, Water.seaLevel(), away, Vector3.zero, 0, 1, false, dt, shipHorizCF)
			local giantShow = Hooked.showing(_hook)
			if giantShow then
				CastCamera.look(giantShow)
			end
		end
		if _phase == "Wait" and isRodSlot then
			local waterPos: Vector3
			if not _castLanded then
				local elapsed = os.clock() - _castFlightStart
				if elapsed < _castFlightDur then
					local localPos = Arc.at(_castOriginLocal, _castVelLocal, FishingConfig.Cast.Gravity, elapsed)
					local worldPos = shipHorizCF:PointToWorldSpace(localPos)
					Bobber.place(_bob, worldPos, nil, 0.6, dt)
					waterPos = worldPos
				else
					_castLanded = true
					waterPos = Bobber.resolveShipWaterPos(_bob, shipHorizCF, _landLocal, yawRate, dt)
					Bobber.place(_bob, nil, waterPos, 0.4, dt)
					WaterFx.land(waterPos)
				end
			else
				waterPos = Bobber.resolveShipWaterPos(_bob, shipHorizCF, _landLocal, yawRate, dt)
				Bobber.place(_bob, nil, waterPos, 0.4, dt)
				if os.clock() - _nibbleAt >= 1.8 then
					_nibbleAt = os.clock()
					WaterFx.ripple(waterPos)
				end
			end
			if handle then
				local tipPos = if _tipBone then _tipBone.TransformedWorldCFrame.Position else (handle.Position + handle.CFrame.LookVector * 3.5)
				local rodWorldPts: { Vector3 } = {}
				for i, b in ipairs(_linePts) do
					rodWorldPts[i] = b.TransformedWorldCFrame.Position
				end
				if #rodWorldPts == 0 then
					rodWorldPts = { handle.Position, tipPos }
				end
				local cam = Workspace.CurrentCamera
				Line.step(_line, tipPos, Bobber.tie(_bob, waterPos), false, rodWorldPts, if cam then cam.CFrame.Position else tipPos, dt)
				if _flex then
					RodFlex.step(_flex, handle, _flexBones, _flexWeights, Vector3.zero, dt)
				end
			end
		elseif isRodSlot and handle then
			-- Idle / Charging: keep rod flex alive and hang bobber from tip
			Bobber.show(_bob, fxFolder)
			Line.show(_line, true)
			local tipPos = if _tipBone then _tipBone.TransformedWorldCFrame.Position else (handle.Position + handle.CFrame.LookVector * 3.5)
			local rodWorldPts: { Vector3 } = {}
			for i, b in ipairs(_linePts) do
				rodWorldPts[i] = b.TransformedWorldCFrame.Position
			end
			if #rodWorldPts == 0 then
				rodWorldPts = { handle.Position, tipPos }
			end
			local cam = Workspace.CurrentCamera
			Line.step(_line, tipPos, nil, false, rodWorldPts, if cam then cam.CFrame.Position else tipPos, dt)
			local tailPos = _line.p[_line.n + 1] or (tipPos - Vector3.new(0, 1.4, 0))
			Bobber.aim(_bob, Vector3.yAxis, 6, dt)
			Bobber.place(_bob, tailPos, nil, 0.2, dt)
			if _flex then
				RodFlex.step(_flex, handle, _flexBones, _flexWeights, Vector3.zero, dt)
			end
		elseif not isRodSlot then
			Bobber.show(_bob, nil)
			Line.show(_line, false)
		end
	end
end)

RunService.PreSimulation:Connect(function()
	local char = localPlayer.Character
	if _pose and char and localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod" then
		RodPose.lean(_pose, char)
	end
end)
