--!strict
-- FishingClientCore (AR-8): Shared cross-place VantaFishing client orchestration (Gameplay Sea & Lobby Pond 2A).
-- Preserves all Wave 1-3B guardrails: mine(r) guard, ButtonR2 gamepad cast/reel, TextChatService SecretAnnounce,
-- UIManager modal cancel, and Trove character connection cleanup.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FishingShared = script.Parent
local Shared = FishingShared.Parent
local Config = Shared:WaitForChild("Config")
local Core = Shared:WaitForChild("Core")
local UI = Shared:WaitForChild("UI")

local FishCatalog = require(Config:WaitForChild("FishCatalog"))
local RodCatalog = require(Config:WaitForChild("RodCatalog"))
local Net = require(Core:WaitForChild("Net"))
local Trove = require(Core:WaitForChild("Trove"))
local UIManager = require(UI:WaitForChild("UIManager"))

local Arc = require(FishingShared:WaitForChild("Arc"))
local BagUI = require(FishingShared:WaitForChild("BagUI"))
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
local FishingSfx = require(FishingShared:WaitForChild("Sfx"))
local HeldTag = require(FishingShared:WaitForChild("HeldTag"))
local Hooked = require(FishingShared:WaitForChild("Hooked"))
local Line = require(FishingShared:WaitForChild("Line"))
local Merchant = require(FishingShared:WaitForChild("Merchant"))
local PlainIdle = require(FishingShared:WaitForChild("PlainIdle"))
local RodFlex = require(FishingShared:WaitForChild("RodFlex"))
local RodPose = require(FishingShared:WaitForChild("RodPose"))
local SellToss = require(FishingShared:WaitForChild("SellToss"))
local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))
local WaterFx = require(FishingShared:WaitForChild("WaterFx"))

export type ClientProfile = {
	IsLobby: boolean,
	ActionRemoteName: string,
	FXFolderName: string,
	UseShipSpace: boolean,
	EnableTouchDragCast: boolean,
	OverWater: (worldPos: Vector3) -> boolean,
	FindAimWaterPos: (power: number?) -> Vector3?,
	CanAcceptInput: () -> boolean,
	OnRenderFrame: ((myRod: any?, isCharging: boolean, dt: number) -> ())?,
}

export type CoreHandle = {
	CancelLocal: (fireServer: boolean?) -> (),
	GetInHand: () -> any?,
	IsCharging: () -> boolean,
	BindCastButton: (btn: TextButton) -> (),
	StopDefaultToolNone: (char: Model?) -> (),
}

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
	trove: Trove.Trove,
}

local FishingClientCore = {}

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

function FishingClientCore.Start(profile: ClientProfile): CoreHandle
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local actionRemote = Net.TryGetEvent(profile.ActionRemoteName, 15)
	local fxRemote = Net.TryGetEvent(Net.Events.STS_FishingFX, 15)

	local fxFolderInst = Workspace:FindFirstChild(profile.FXFolderName)
	if not fxFolderInst then
		local f = Instance.new("Folder")
		f.Name = profile.FXFolderName
		f.Parent = Workspace
		fxFolderInst = f
	end
	local fxFolder = fxFolderInst :: Folder

	FishingSfx.start(fxFolder)
	WaterFx.start(fxFolder)
	CastCamera.start()
	CatchShow.start(fxFolder)
	FishPuff.start()
	HeldTag.start()
	Merchant.start()
	SellToss.start(fxFolder)
	BagUI.start({ IsLobby = profile.IsLobby })

	local rods: { [Tool]: Rod } = {}
	local localEquippedTool: Tool? = nil
	local rng = Random.new()
	local charging, chargeAt = false, 0
	local pressedDown = false
	local castBtnInput: InputObject? = nil
	local finger: InputObject? = nil
	local fingerFrom: Vector2? = nil
	local tapCount = 0
	local tapBump = 0
	local tapsOut: { number } = {}
	local tapOwed = 0
	local TAP_LOST = 0.6
	local seenProg = 0
	local prevShipHorizCF: CFrame? = nil
	local rejectNoticeText: string? = nil
	local rejectNoticeUntil = 0

	-- Cached GUI references (refreshed only if Parent == nil)
	local cachedUI: Instance? = nil
	local cachedPrompt: TextLabel? = nil
	local cachedHideObjs: { GuiObject } = {}
	local cachedMeter: BillboardGui? = nil
	local cachedAlert: BillboardGui? = nil
	local cachedAlertMark: TextLabel? = nil
	local cachedVignette: ScreenGui? = nil

	local function getFishingUI(): (Instance?, TextLabel?, { GuiObject })
		if not cachedUI or cachedUI.Parent == nil then
			cachedUI = playerGui:FindFirstChild("FishingUI")
			cachedPrompt = nil
			table.clear(cachedHideObjs)
			if cachedUI then
				local p = cachedUI:FindFirstChild("Prompt")
				if p and p:IsA("TextLabel") then
					cachedPrompt = p
				end
				for _, hideName in ipairs({ "Shake", "Reel", "Tap" }) do
					local g = cachedUI:FindFirstChild(hideName)
					if g and g:IsA("GuiObject") then
						table.insert(cachedHideObjs, g)
					end
				end
			end
		end
		return cachedUI, cachedPrompt, cachedHideObjs
	end

	local function getFishingMeter(): BillboardGui?
		if not cachedMeter or cachedMeter.Parent == nil then
			local m = playerGui:FindFirstChild("FishingMeter")
			cachedMeter = if m and m:IsA("BillboardGui") then m else nil
		end
		return cachedMeter
	end

	local function getFishingAlert(): (BillboardGui?, TextLabel?)
		if not cachedAlert or cachedAlert.Parent == nil then
			local a = playerGui:FindFirstChild("FishingAlert")
			cachedAlert = if a and a:IsA("BillboardGui") then a else nil
			local m = if cachedAlert then cachedAlert:FindFirstChild("Mark") else nil
			cachedAlertMark = if m and m:IsA("TextLabel") then m else nil
		end
		return cachedAlert, cachedAlertMark
	end

	local function getFishingVignette(): ScreenGui?
		if not cachedVignette or cachedVignette.Parent == nil then
			local v = playerGui:FindFirstChild("FishingVignette")
			cachedVignette = if v and v:IsA("ScreenGui") then v else nil
		end
		return cachedVignette
	end

	-- Cached character parts per Model to avoid per-frame FindFirstChildOfClass("Humanoid") / FindFirstChild("HumanoidRootPart")
	local charCache: { [Model]: { hum: Humanoid?, hrp: BasePart?, head: BasePart? } } = setmetatable({}, { __mode = "k" }) :: any
	local function getCharParts(char: Model): (Humanoid?, BasePart?, BasePart?)
		local entry = charCache[char]
		if entry and entry.hum and entry.hum.Parent == char and entry.hrp and entry.hrp.Parent == char and entry.head and entry.head.Parent == char then
			return entry.hum, entry.hrp, entry.head
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local hrpInst = char:FindFirstChild("HumanoidRootPart")
		local headInst = char:FindFirstChild("Head")
		local hrp = if hrpInst and hrpInst:IsA("BasePart") then hrpInst else nil
		local head = if headInst and headInst:IsA("BasePart") then headInst else nil
		charCache[char] = { hum = hum, hrp = hrp, head = head }
		return hum, hrp, head
	end

	local function mine(r: Rod): boolean
		return r.tool.Parent ~= nil and r.tool.Parent == localPlayer.Character
	end

	local function inHand(): Rod?
		for _, r in pairs(rods) do
			if mine(r) then
				return r
			end
		end
		return nil
	end

	local function cancelLocal(fireServer: boolean?)
		charging = false
		pressedDown = false
		castBtnInput = nil
		finger = nil
		fingerFrom = nil
		CastCamera.reset()
		if fireServer and actionRemote then
			actionRemote:FireServer("Cancel")
		end
	end

	UIManager.OnModalStateChanged(function(isOpen: boolean)
		if isOpen and charging then
			cancelLocal(true)
		end
	end)

	local function untrack(tool: Instance)
		local r = rods[tool :: Tool]
		if not r then
			return
		end
		local wasMine = (tool == localEquippedTool) or (r.tool.Parent == localPlayer.Character)
		if tool == localEquippedTool then
			localEquippedTool = nil
		end
		rods[tool :: Tool] = nil
		r.trove:Clean()
		Bobber.destroy(r.bob)
		Line.destroy(r.line)
		Hooked.destroy(r.hook)
		RodPose.release(r.pose)
		PlainIdle.stop(tool :: Tool)
		if wasMine then
			charging = false
			pressedDown = false
			castBtnInput = nil
			table.clear(tapsOut)
			tapOwed = 0
			seenProg = 0
			CastCamera.reset()
			local meter = getFishingMeter()
			if meter then
				meter.Enabled = false
			end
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
		if handle:IsA("MeshPart") then
			local tWait = os.clock()
			while not handle:FindFirstChild("TipRing", true) and os.clock() - tWait < 1.5 and tool.Parent do
				task.wait(0.05)
			end
		end
		if not (tool.Parent and tool.Parent:IsA("Model")) or rods[tool] then
			return
		end

		local function collectRigParts()
			local tipFound = handle:FindFirstChild("TipRing", true)
			local spoolFound = handle:FindFirstChild("Spool", true)
			local crankFound = handle:FindFirstChild("Crank", true)
			local b, w = blankBones(handle)
			local pts: { Bone } = {}
			for _, name in ipairs({ "LineOut", "Guide1", "Guide2", "Guide3", "Guide4", "Guide5", "Guide6", "Guide7", "Guide8" }) do
				local bone = handle:FindFirstChild(name, true)
				if bone and bone:IsA("Bone") then
					table.insert(pts, bone)
				end
			end
			return if tipFound and tipFound:IsA("Bone") then tipFound else nil,
				if spoolFound and spoolFound:IsA("Bone") then spoolFound else nil,
				if crankFound and crankFound:IsA("Bone") then crankFound else nil,
				b,
				w,
				pts
		end

		local tip, spool, crank, bones, weights, linePts = collectRigParts()
		local rodId = tostring(tool:GetAttribute("RodId") or "DriftwoodRod")
		local rodDef = RodCatalog.Get(rodId)
		local bobberName = tostring(tool:GetAttribute("BobberName") or rodDef.Bobber or "VantaFloat")
		local bobberSpin = tonumber(tool:GetAttribute("BobberSpin")) or rodDef.BobberSpin or 0

		local r: Rod = {
			tool = tool,
			handle = handle,
			tip = tip,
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
			spool = spool,
			crank = crank,
			spin = 0,
			spinVel = 0,
			lastProg = 0,
			press = function() end,
			lift = function() end,
			trove = Trove.new(),
		}
		rods[tool] = r

		local rebindQueued = false
		r.trove:Connect(handle.DescendantAdded, function(desc)
			if not desc:IsA("Bone") or rebindQueued then
				return
			end
			rebindQueued = true
			task.defer(function()
				rebindQueued = false
				if rods[tool] ~= r or not handle.Parent then
					return
				end
				local nTip, nSpool, nCrank, nBones, nWeights, nPts = collectRigParts()
				r.tip, r.spool, r.crank = nTip, nSpool, nCrank
				r.bones, r.weights = nBones, nWeights
				r.flex = RodFlex.new(handle, nBones, rodDef.Flex)
				if #nPts ~= #r.linePts then
					Line.destroy(r.line)
					r.linePts = nPts
					r.linePos = table.create(#nPts, Vector3.zero)
					r.line = Line.new(fxFolder, #nPts)
				else
					r.linePts = nPts
				end
			end)
		end)

		function r.press()
			if UIManager.IsAnyModalOpen() then
				return
			end
			local phase = tostring(tool:GetAttribute("Phase") or "Idle")
			if phase == "Idle" then
				local char = localPlayer.Character
				if char and (CatchShow.flying(char) or Hooked.showing(r.hook)) then
					return
				end
				charging, chargeAt = true, os.clock()
				if actionRemote then
					actionRemote:FireServer("Charge")
				end
			elseif phase == "Reel" then
				table.insert(tapsOut, os.clock())
				tapBump = #tapsOut * ((tool:GetAttribute("PerTap") :: number?) or 0.1)
				tapCount += 1
				Fight.click(r.fight)
				FishingSfx.play("Reel")
				Hooked.click(r.hook)
				RodFlex.kick(r.flex, r.pullDir * 4)
				Line.pluck(r.line, 0.45)
				RodFlex.spin(r.flex, if tapCount % 2 == 0 then 1.2 else -1.2, 40)
				RodPose.tug(r.pose, -70)
				if actionRemote then
					actionRemote:FireServer("Tap")
				end
			end
		end

		function r.lift()
			if not charging then
				return
			end
			charging = false
			local power = Arc.meter(os.clock() - chargeAt, FishingConfig.Cast.FillTime)
			local aim = profile.FindAimWaterPos(power)
			if not aim then
				if actionRemote then
					actionRemote:FireServer("Cancel")
				end
				return
			end
			CastBar.release(power)
			CastCamera.cast(power >= FishingConfig.Cast.Ratings[1].Min)
			RodPose.cast(r.pose)
			local char = localPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local to = Vector3.new(aim.X - hrp.Position.X, 0, aim.Z - hrp.Position.Z)
				if to.Magnitude > 1 then
					hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + to)
				end
			end
			if actionRemote then
				actionRemote:FireServer("Cast", power, aim)
			end
		end

		-- Track local equipped rod reliably before Unequipped reparents tool out of Character
		if tool.Parent == localPlayer.Character then
			localEquippedTool = tool
		end
		r.trove:Connect(tool.Equipped, function()
			if tool.Parent == localPlayer.Character then
				localEquippedTool = tool
			end
		end)
		-- Wave 3A guardrail: Unequipped fires after Roblox reparents tool out of Character, so check localEquippedTool
		r.trove:Connect(tool.Unequipped, function()
			if tool ~= localEquippedTool and not mine(r) then
				return
			end
			if tool == localEquippedTool then
				localEquippedTool = nil
			end
			local shouldSendCancel = (tool.Parent ~= nil) and (localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Fish")
			cancelLocal(shouldSendCancel)
		end)
		r.trove:Connect(tool.Destroying, function()
			untrack(tool)
		end)
	end

	-- Trove-managed per-player & per-character tracking (zero leaked _charConns on respawn)
	local _playerTroves: { [Player]: Trove.Trove } = {}
	local _charTroves: { [Player]: Trove.Trove } = {}

	local function cleanupPlayer(p: Player)
		local ct = _charTroves[p]
		if ct then
			ct:Clean()
			_charTroves[p] = nil
		end
		local pt = _playerTroves[p]
		if pt then
			pt:Clean()
			_playerTroves[p] = nil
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
		local oldCt = _charTroves[p]
		if oldCt then
			oldCt:Clean()
		end
		local ct = Trove.new()
		_charTroves[p] = ct
		for _, ch in ipairs(char:GetChildren()) do
			track(ch)
		end
		ct:Connect(char.ChildAdded, function(ch)
			track(ch)
			if p == localPlayer and ch:IsA("Tool") and string.sub(ch.Name, 1, 11) == "FishingRod_" then
				stopDefaultToolNone(char)
			end
		end)
		ct:Connect(char.ChildRemoved, function(ch)
			if rods[ch :: Tool] then
				untrack(ch)
			end
		end)
		if p == localPlayer then
			local hum = char:FindFirstChildOfClass("Humanoid")
			local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
			if anim then
				ct:Connect(anim.AnimationPlayed, function(tr: AnimationTrack)
					if not inHand() then
						return
					end
					local name = string.lower(tr.Name)
					local animId = if tr.Animation then string.lower(tr.Animation.AnimationId) else ""
					if string.find(name, "toolnone", 1, true) or string.find(animId, "507768375", 1, true) or string.find(animId, "182393478", 1, true) then
						tr:Stop(0.05)
					end
				end)
			end
		end
	end

	local function bindPlayer(p: Player)
		cleanupPlayer(p)
		local pt = Trove.new()
		_playerTroves[p] = pt
		if p.Character then
			watchCharacter(p, p.Character)
		end
		pt:Connect(p.CharacterAdded, function(char)
			watchCharacter(p, char)
		end)
	end

	for _, p in ipairs(Players:GetPlayers()) do
		bindPlayer(p)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(cleanupPlayer)

	local function toWorld(pos: Vector3, shipHorizCF: CFrame?): Vector3
		if profile.UseShipSpace and shipHorizCF then
			return shipHorizCF:PointToWorldSpace(pos)
		end
		return pos
	end

	local function onPhase(r: Rod, phase: string)
		r.phase, r.phaseAt = phase, os.clock()
		if phase == "Cast" then
			RodPose.cast(r.pose)
			FishingSfx.play("Cast", r.handle.Position)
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
				FishingSfx.play("Bite")
			end
			local land = r.tool:GetAttribute("LandLocal")
			if typeof(land) == "Vector3" then
				local sh = if profile.UseShipSpace then ShipFrame.GetShipHorizCF(nil) else nil
				WaterFx.bite(toWorld(land, sh))
			end
		elseif phase == "Reel" and mine(r) then
			tapBump, tapCount, tapOwed = 0, 0, 0
			table.clear(tapsOut)
			seenProg = (r.tool:GetAttribute("Progress") :: number?) or 0
		end
	end

	-- Unified Mouse + Gamepad (ButtonR2) input
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not profile.CanAcceptInput() then
			return
		end
		local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1 and Device.now() ~= "Touch"
		local isPadR2 = input.KeyCode == Enum.KeyCode.ButtonR2 and not processed
		if not isMouse and not isPadR2 then
			return
		end
		if isMouse and processed then
			return
		end
		if not FishingConfig.UI.CastBehind and UIManager.IsAnyModalOpen() then
			return
		end
		if isMouse then
			local guiHits = playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
			for _, g in ipairs(guiHits) do
				if g:IsA("GuiButton") and g.Visible then
					return
				end
			end
		end
		if not pressedDown then
			local r = inHand()
			if r then
				pressedDown = true
				r.press()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		local isTouchRelease = input.UserInputType == Enum.UserInputType.Touch and castBtnInput ~= nil and input == castBtnInput
		local isMouseOrPad = input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2
		if (isTouchRelease or isMouseOrPad) and pressedDown then
			pressedDown = false
			castBtnInput = nil
			local r = inHand()
			if r then
				r.lift()
			else
				charging = false
			end
		end
	end)

	if profile.EnableTouchDragCast then
		UserInputService.TouchStarted:Connect(function(touch, onGui)
			if not profile.CanAcceptInput() then
				return
			end
			local r = if onGui or Device.read(touch) ~= "Touch" then nil else inHand()
			if not r then
				return
			end
			local cam = Workspace.CurrentCamera
			if not cam then
				return
			end
			local p, view = touch.Position, cam.ViewportSize
			if p.X < view.X * 0.4 and p.Y > view.Y * 0.35 then
				return
			end
			if finger then
				if r.tool:GetAttribute("Phase") == "Reel" then
					r.press()
				end
				return
			end
			if castBtnInput ~= nil then
				if r.tool:GetAttribute("Phase") == "Reel" then
					r.press()
				end
				return
			end
			finger = touch
			fingerFrom = Vector2.new(p.X, p.Y)
			r.press()
		end)

		UserInputService.TouchMoved:Connect(function(touch)
			if touch ~= finger then
				return
			end
			if charging and fingerFrom then
				local at = Vector2.new(touch.Position.X, touch.Position.Y)
				local cam = Workspace.CurrentCamera
				local viewY = if cam then cam.ViewportSize.Y else 720
				local slip = (FishingConfig.Cast.FingerSlip or 0.08) * viewY
				if (at - fingerFrom).Magnitude > slip then
					charging = false
					if actionRemote then
						actionRemote:FireServer("Stop")
					end
				end
			end
		end)

		UserInputService.TouchEnded:Connect(function(touch)
			if touch ~= finger then
				return
			end
			finger = nil
			fingerFrom = nil
			local r = inHand()
			if r then
				r.lift()
			else
				charging = false
			end
		end)
	end

	-- Shared STS_FishingFX handler (Caught, SellToss, SecretAnnounce via TextChatService, Full, Lost, Cancel)
	if fxRemote then
		fxRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			local action = payload.Action
			if action == "SellToss" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
				SellToss.play(payload.Player, payload.Fish)
			elseif action == "Caught" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
				local a = payload.Player :: Player
				local rod: Rod? = nil
				for _, r in pairs(rods) do
					if r.tool.Parent == a.Character then
						rod = r
						break
					end
				end
				if type(payload.Fish) == "table" then
					local fishInfo = payload.Fish
					local rarity = tostring(fishInfo.Rarity or "Common")
					local sh = if profile.UseShipSpace then ShipFrame.GetShipHorizCF(nil) else nil
					local from = if typeof(payload.LandWorld) == "Vector3"
						then payload.LandWorld
						elseif typeof(payload.LandLocal) == "Vector3" then toWorld(payload.LandLocal, sh)
						else Vector3.zero
					local dry = false
					if rod and rod.reelAt then
						from, dry = rod.reelAt, rod.reelDry
					end

					local function showLocalCatch()
						if a == localPlayer then
							FishingSfx.play(FishingConfig.GetCatchSfxSlot(rarity))
							BagUI.showCatch(fishInfo)
						end
					end

					if rod and Hooked.giant(rod.hook) then
						local caught = rod
						local show = CatchShow.later(a, fishInfo)
						local started = Hooked.caught(caught.hook, function()
							show()
							showLocalCatch()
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
						showLocalCatch()
						return
					end

					local air, heft = CatchShow.play(a, fishInfo, if FishingConfig.Catch.Heave then from else nil, dry and FishingConfig.Catch.Heave)
					showLocalCatch()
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
			elseif action == "SecretAnnounce" then
				local function esc(s: string): string
					return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
				end
				local msg = string.format("%s caught a SECRET %s (%g kg)!", esc(tostring(payload.PlayerName or "Someone")), esc(tostring(payload.SpeciesName or "Fish")), tonumber(payload.WeightKg) or 0)
				pcall(function()
					local channels = TextChatService:FindFirstChild("TextChannels")
					local ch = if channels then channels:FindFirstChild("RBXGeneral") else nil
					if ch and ch:IsA("TextChannel") then
						ch:DisplaySystemMessage(string.format('<font color="#00F5FF">[SECRET CATCH] %s</font>', msg))
					end
				end)
			elseif action == "Full" and payload.Player == localPlayer then
				BagUI.note("Full")
			elseif action == "Lost" and payload.Player == localPlayer then
				BagUI.note("Lost")
			elseif action == "Cancel" and payload.Player == localPlayer then
				cancelLocal(false)
				if type(payload.Reason) == "string" and payload.Reason ~= "" then
					rejectNoticeText = payload.Reason
					rejectNoticeUntil = os.clock() + 2.2
				end
			end
		end)
	end

	-- Held fish alive wiggle (per-tool Trove cleanup on tag removal & Destroying)
	local heldRigs: { [Tool]: { handle: BasePart, rig: FishBody.Rig } } = {}
	local heldTroves: { [Tool]: Trove.Trove } = {}

	local function untrackHeld(tool: Tool)
		heldRigs[tool] = nil
		local t = heldTroves[tool]
		if t then
			heldTroves[tool] = nil
			t:Clean()
		end
	end

	local function trackHeld(inst: Instance)
		if not inst:IsA("Tool") or heldTroves[inst] then
			return
		end
		local t = Trove.new()
		heldTroves[inst] = t
		local function tryBind()
			local h = inst:FindFirstChild("Handle")
			if heldRigs[inst] or not (h and h:IsA("BasePart")) then
				return
			end
			local rarity = tostring(inst:GetAttribute("Rarity") or "Common")
			local order = (FishCatalog.RarityOrder :: any)[rarity] or 1
			local rig = FishBody.new(h, order, 1)
			if rig then
				heldRigs[inst] = { handle = h, rig = rig }
			end
		end
		t:Connect(inst.ChildAdded, function(ch)
			if ch.Name == "Handle" then
				tryBind()
			end
		end)
		t:Connect(inst.Destroying, function()
			untrackHeld(inst)
		end)
		tryBind()
	end
	for _, inst in ipairs(CollectionService:GetTagged("VantaFishHeld")) do
		trackHeld(inst)
	end
	CollectionService:GetInstanceAddedSignal("VantaFishHeld"):Connect(trackHeld)
	CollectionService:GetInstanceRemovedSignal("VantaFishHeld"):Connect(function(inst: Instance)
		if inst:IsA("Tool") then
			untrackHeld(inst)
		end
	end)

	local function drawUI(r: Rod?, dt: number)
		local ui, uiPrompt, uiHideObjs = getFishingUI()
		local meter = getFishingMeter()
		local alert, alertMark = getFishingAlert()
		local phase = if r then r.phase else "Idle"
		local char = localPlayer.Character
		local hrp: BasePart? = nil
		local head: BasePart? = nil
		if char then
			_, hrp, head = getCharParts(char)
		end
		local dev = Device.now()

		if meter then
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
				local nowClock = os.clock()
				while #tapsOut > 0 and nowClock - tapsOut[1] > TAP_LOST do
					table.remove(tapsOut, 1)
				end
				if #tapsOut == 0 then
					tapOwed = 0
				end
				tapBump = #tapsOut * perTap
			end
			local reel = if reeling and r then math.clamp(((r.tool:GetAttribute("Progress") :: number?) or 0) + tapBump, 0, 1) else nil
			local held = if charging and r ~= nil then chargeAt else nil
			local vg = getFishingVignette()
			local hint, left = nil, nil
			if reel and r then
				hint = if dev == "Touch" then "Tap Fast!" elseif dev == "Pad" then "Mash R2!" else "Click Fast!"
				local clicks = (1 - reel) / math.max((r.tool:GetAttribute("PerTap") :: number?) or 0.1, 0.001)
				left = if clicks <= 0 then 0 else math.ceil(clicks + 0.02)
			end
			CastBar.draw(meter, hrp, dt, held, reel, vg, hint, left)
			CastCamera.charge(if held then Arc.meter(os.clock() - held, FishingConfig.Cast.FillTime) else 0)
		end

		if alert then
			alert.Adornee = head
			alert.Enabled = phase == "Bite"
			if alertMark and r and phase == "Bite" then
				local tease = r.tool:GetAttribute("BiteRarity") :: string?
				local meta = if tease then (FishCatalog.RarityMeta :: any)[tease] else nil
				alertMark.TextColor3 = if meta then meta.Color else FishingConfig.Colors.Alert
			end
		end

		if ui then
			if uiPrompt then
				if rejectNoticeText and os.clock() < rejectNoticeUntil then
					uiPrompt.Visible = true
					uiPrompt.Text = rejectNoticeText
				else
					rejectNoticeText = nil
					uiPrompt.Visible = r ~= nil and phase == "Idle" and not Hooked.showing(r.hook) and not UIManager.IsAnyModalOpen()
					uiPrompt.Text = if dev == "Touch" then "Hold CAST" elseif dev == "Pad" then "Hold R2 To Cast" else "Hold Click To Cast"
				end
			end
			for _, g in ipairs(uiHideObjs) do
				if g.Visible then
					g.Visible = false
				end
			end
		end
	end

	RunService.RenderStepped:Connect(function(dt: number)
		local now = Workspace:GetServerTimeNow()
		local clock = os.clock()
		local shipHorizCF: CFrame? = if profile.UseShipSpace then ShipFrame.GetShipHorizCF(nil) else nil
		local deltaShipCF: CFrame? = nil
		if shipHorizCF then
			if prevShipHorizCF then
				deltaShipCF = shipHorizCF * prevShipHorizCF:Inverse()
				CatchShow.advect(deltaShipCF)
			end
			prevShipHorizCF = shipHorizCF
		end

		local myRod: Rod? = nil

		for tool, r in pairs(rods) do
			local tChar = tool.Parent
			local tHum: Humanoid? = if tChar and tChar:IsA("Model") then (getCharParts(tChar)) else nil
			local equipped = tHum ~= nil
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
				localEquippedTool = tool
				myRod = r
				PlainIdle.step(tool, tChar :: Model)
			end
			if deltaShipCF then
				Line.advect(r.line, deltaShipCF)
				Hooked.advect(r.hook, deltaShipCF)
				Fight.advect(r.fight, deltaShipCF)
				RodFlex.advect(r.flex, deltaShipCF)
			end

			local phase = (tool:GetAttribute("Phase") :: string?) or "Idle"
			if phase ~= r.phase then
				onPhase(r, phase)
			end

			local target = 0
			if phase == "Reel" then
				target = 22 + 10 * r.fight.rage + math.min(r.fight.speed / 10, 1) * 8 + 16 * r.fight.strain
			elseif phase == "Idle" and tChar:IsA("Model") and (CatchShow.flying(tChar) or Hooked.showing(r.hook)) then
				target = 30
			elseif phase == "Bite" then
				target = 14
			elseif phase == "Wait" then
				target = 4
			end
			RodFlex.step(r.flex, r.handle, r.bones, r.weights, r.pullDir * RodFlex.pull(r.flex, target), dt)
			local tipPos = if r.tip then r.tip.TransformedWorldCFrame.Position else r.handle.Position

			local landAttr = tool:GetAttribute("LandLocal") :: Vector3?
			local land = if landAttr then toWorld(landAttr, shipHorizCF) else tipPos
			local wet = tool:GetAttribute("LandOk") == true
			local pos: Vector3? = nil
			local out, rate, floats = 1, 7, true

			if phase == "Cast" then
				local t = now - ((tool:GetAttribute("CastT0") :: number?) or now)
				local landT = (tool:GetAttribute("LandT") :: number?) or 0
				local o = tool:GetAttribute("CastOriginLocal") :: Vector3?
				local v = tool:GetAttribute("CastVelLocal") :: Vector3?
				if o and v and t < landT then
					local arcLocal = Arc.at(o, v, FishingConfig.Cast.Gravity, t)
					local arcWorld = toWorld(arcLocal, shipHorizCF)
					local leave = math.clamp(t / 0.2, 0, 1)
					pos = (tipPos + r.castOff):Lerp(arcWorld, leave * leave * (3 - 2 * leave))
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
				local fish = Fight.step(f, land, shore, p, dt, profile.OverWater)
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
			elseif phase == "Idle" and tChar:IsA("Model") then
				local fly = CatchShow.flying(tChar) or Hooked.showing(r.hook)
				if fly then
					pos = fly
					out, rate, floats = 1.01, 40, false
				end
			end

			if not r.splashed and phase ~= "Cast" and phase ~= "Idle" and phase ~= "Charge" then
				r.splashed = true
				if wet then
					WaterFx.land(land)
				end
			end

			local h = r.hook
			if Hooked.giant(h) and tChar:IsA("Model") then
				local hrp = tChar:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					Hooked.angler(h, hrp.Position)
				end
				if tChar == localPlayer.Character then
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
					r.reelAt = pos
					r.reelDry = h.lift ~= nil
				end
			elseif Hooked.showing(h) then
				Hooked.step(h, nil, land.Y, outDir, Vector3.zero, 0, 1, false, dt, shipHorizCF)
			else
				if (h.body or h.leader) and (not Hooked.giant(h) or (clock - r.phaseAt) >= 0.35) then
					Hooked.destroy(h)
					h.tried = false
				elseif not (h.body or h.leader) then
					h.tried = false
				end
			end

			local bobTarget: Vector3? = if pos then pos else nil
			local b = r.bob
			local tie: Vector3? = nil
			local turn = 1
			if bobTarget then
				tie = Bobber.tie(b, bobTarget)
				turn = if phase == "Cast" and not r.splashed then 8 elseif phase == "Reel" then 3.4 else 1
			end
			local want = if tie then (tie - tipPos).Magnitude * out else r.line.c.Hang
			local floor = if bobTarget and floats then land.Y + 0.02 else nil
			for i, pt in ipairs(r.linePts) do
				r.linePos[i] = pt.TransformedWorldCFrame.Position
			end
			if not r.lineOn then
				r.lineOn = true
				Line.show(r.line, true)
			end
			local last = Line.step(r.line, r.linePos, tipPos, tie, want, rate, floor, Workspace.CurrentCamera, dt, nil)
			if not bobTarget then
				local before = r.line.p[r.line.n]
				if before and (before - last).Magnitude > 1e-3 then
					Bobber.aim(b, (before - last).Unit, 18, dt)
				end
			end
			r.bobPos = Bobber.place(b, if bobTarget then nil else last, bobTarget, turn, dt)
			Bobber.show(b, fxFolder)
			if bobTarget and (last - tipPos).Magnitude > 0.05 then
				r.pullDir = (last - tipPos).Unit
			end

			if tChar:IsA("Model") then
				local posePhase, fill = phase, 0
				if myRod == r and charging then
					posePhase, fill = "Charge", Arc.meter(clock - chargeAt, FishingConfig.Cast.FillTime)
				elseif phase == "Charge" then
					if clock - r.pose.castAt < 1 then
						posePhase = "Cast"
					else
						fill = Arc.meter(now - ((tool:GetAttribute("ChargeT0") :: number?) or now), FishingConfig.Cast.FillTime)
					end
				end
				local side = if phase ~= "Reel" then 0 else math.clamp(-r.fight.side / 5, -1, 1)
				local pull = if phase == "Reel" then r.fight.strain else 0
				RodPose.update(r.pose, tChar, {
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

		if profile.OnRenderFrame then
			profile.OnRenderFrame(myRod, charging, dt)
		end

		for tool, entry in pairs(heldRigs) do
			local parent = tool.Parent
			if not parent or not entry.handle.Parent then
				untrackHeld(tool)
			elseif parent:IsA("Model") and (getCharParts(parent)) ~= nil then
				local pitch, yaw, roll = entry.handle.CFrame:ToEulerAnglesYXZ()
				FishBody.swim(entry.rig, dt, clock * 4.2, 0.35, true)
				FishBody.pose(entry.rig, dt, yaw, pitch, roll)
			end
		end
	end)

	RunService.PreSimulation:Connect(function()
		for _, r in pairs(rods) do
			local tChar = r.tool.Parent
			if tChar and tChar:IsA("Model") and (getCharParts(tChar)) ~= nil then
				RodPose.lean(r.pose, tChar)
			end
		end
	end)

	return {
		CancelLocal = cancelLocal,
		GetInHand = inHand,
		IsCharging = function(): boolean
			return charging
		end,
		BindCastButton = function(btn: TextButton)
			btn.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
					return
				end
				if not profile.CanAcceptInput() or UIManager.IsAnyModalOpen() or pressedDown then
					return
				end
				local r = inHand()
				if charging or finger ~= nil then
					if r and r.tool:GetAttribute("Phase") == "Reel" then
						r.press()
					end
					return
				end
				if r then
					pressedDown = true
					castBtnInput = input
					r.press()
				end
			end)
			btn.InputEnded:Connect(function(input: InputObject)
				if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
					return
				end
				if castBtnInput == nil or input ~= castBtnInput then
					return
				end
				if pressedDown or charging then
					pressedDown = false
					castBtnInput = nil
					local r = inHand()
					if r then
						r.lift()
					else
						charging = false
					end
				end
			end)
		end,
		StopDefaultToolNone = stopDefaultToolNone,
	}
end

return FishingClientCore
