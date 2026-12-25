--!strict
-- LobbyFishingClient (MP-5): Lobby 10-second tutorial fishing pond using real Vanta Mode "Tap" APIs
-- (Arc, Bobber, CastBar, CastCamera, CatchShow, Fight, FishPuff, Hooked, Line, PlainIdle, RodFlex, RodPose, WaterFx)
-- plus Merchant, SellToss, HeldTag, BagUI, and Leviathan Monster Guard (uses Hooked in Lobby ÃƒÂ¢Ã¢â€šÂ¬Ã¢â‚¬Â NO Monster.luau).

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local CollectionService = game:GetService("CollectionService")
	local ContextActionService = game:GetService("ContextActionService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local StarterGui = game:GetService("StarterGui")
	local TextChatService = game:GetService("TextChatService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local FishingShared = Shared:WaitForChild("Fishing")

	local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
	local RodCatalog = require(Shared:WaitForChild("Config"):WaitForChild("RodCatalog"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))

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
	local Water = require(FishingShared:WaitForChild("Water"))
	local WaterFx = require(FishingShared:WaitForChild("WaterFx"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local fxRemote = remotes:WaitForChild("STS_FishingFX", 15) :: RemoteEvent?
	local fishActRemote = remotes:WaitForChild("STS_LobbyFishAction", 15) :: RemoteEvent?
	local shopEvent = remotes:WaitForChild("STS_LobbyShopEvent", 15) :: RemoteEvent?
	local profSyncRemote = remotes:WaitForChild("STS_ProfileFishingSync", 15) :: RemoteEvent?

	local fxFolderInst = Workspace:FindFirstChild("LobbyFishingFX")
	if not fxFolderInst then
		local f = Instance.new("Folder")
		f.Name = "LobbyFishingFX"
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
	BagUI.start({ IsLobby = true })

	local lobbyHudInst = playerGui:WaitForChild("STS_LobbyFishingHUD", 15)
	if not (lobbyHudInst and lobbyHudInst:IsA("ScreenGui")) then
		warn("[LobbyFishingClient] Missing STS_LobbyFishingHUD in StarterGui; aborting.")
		return
	end
	local lobbyHud = lobbyHudInst
	UIManager.RegisterScreenGui(lobbyHud)
	UIManager.OnModalStateChanged(function(isOpen: boolean)
		if isOpen and charging then
			charging = false
			pressedDown = false
			if fishActRemote then
				fishActRemote:FireServer("Cancel")
			end
		end
	end)

	local rodBtn = lobbyHud:WaitForChild("Btn_LobbyRod") :: TextButton
	local bagBtn = lobbyHud:WaitForChild("Btn_LobbyFishBag") :: TextButton
	local rodsBtn = lobbyHud:WaitForChild("Btn_LobbyRods") :: TextButton
	local simpanBtn = lobbyHud:WaitForChild("Btn_LobbySimpan") :: TextButton
	local castBtn = lobbyHud:WaitForChild("Btn_LobbyCast") :: TextButton
	simpanBtn.Visible = false
	castBtn.Visible = false

	rodBtn.Activated:Connect(function()
		if fishActRemote then
			fishActRemote:FireServer("ToggleRod")
		end
	end)
	bagBtn.Activated:Connect(function()
		BagUI.openBag()
	end)
	rodsBtn.Activated:Connect(function()
		BagUI.openRods()
	end)
	simpanBtn.Activated:Connect(function()
		if fishActRemote then
			fishActRemote:FireServer("StoreFish")
		end
	end)

	ContextActionService:BindAction("LobbyToggleRod", function(_, state)
		if state == Enum.UserInputState.Begin and not UIManager.IsAnyModalOpen() and not UserInputService:GetFocusedTextBox() then
			if fishActRemote then
				fishActRemote:FireServer("ToggleRod")
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Three)

	if shopEvent then
		shopEvent.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then return end
			if payload.Action == "OpenMerchant" then
				BagUI.openMerchantTalk()
			elseif payload.Action == "OpenRodShop" then
				BagUI.openRods()
			end
		end)
	end

	if profSyncRemote then
		profSyncRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) == "table" and type(payload.FishInventory) == "table" then
				bagBtn.Text = string.format("BAG (%d)", #payload.FishInventory)
			end
		end)
	end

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
	local pressedDown = false
	local tapCount = 0
	local tapBump = 0
	local tapsOut: { number } = {}
	local tapOwed = 0
	local TAP_LOST = 0.6
	local seenProg = 0

	local function gui(name: string): Instance?
		return playerGui:FindFirstChild(name)
	end

	local function overPondWater(pos: Vector3): boolean
		for _, inst in ipairs(CollectionService:GetTagged("FishingWater")) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
				local lp = inst.CFrame:PointToObjectSpace(pos)
				if math.abs(lp.X) <= (inst.Size.X * 0.5 + 3.0) and math.abs(lp.Z) <= (inst.Size.Z * 0.5 + 3.0) then
					return true
				end
			end
		end
		return false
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

	local function findAimWaterPos(power: number?): Vector3?
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return nil end

		local pondParts = {}
		for _, inst in ipairs(CollectionService:GetTagged("FishingWater")) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
				table.insert(pondParts, inst)
			end
		end
		if #pondParts == 0 then return nil end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = pondParts

		local cam = Workspace.CurrentCamera
		if cam and Device.now() ~= "Touch" then
			local mouseLoc = UserInputService:GetMouseLocation()
			local unit = cam:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
			local hit = Workspace:Raycast(unit.Origin, unit.Direction * 120, params)
			if hit and (hit.Position - hrp.Position).Magnitude <= FishingConfig.Cast.MaxDistance + 12 then
				return hit.Position
			end
		end

		local pwr = math.clamp(power or 0.5, 0, 1)
		local targetDist = FishingConfig.Cast.MinDistance + (FishingConfig.Cast.MaxDistance - FishingConfig.Cast.MinDistance) * pwr
		local fwd = hrp.CFrame.LookVector
		local flatFwd = Vector3.new(fwd.X, 0, fwd.Z)
		flatFwd = if flatFwd.Magnitude > 1e-3 then flatFwd.Unit else -Vector3.zAxis
		for _, distTry in ipairs({ targetDist, targetDist * 0.65, 16 }) do
			local probe = hrp.Position + flatFwd * distTry + Vector3.new(0, 8, 0)
			local hit = Workspace:Raycast(probe, Vector3.new(0, -20, 0), params)
			if hit then
				return hit.Position
			end
		end

		local pond = pondParts[1]
		if (pond.Position - hrp.Position).Magnitude <= FishingConfig.Cast.MaxDistance + 18 then
			return pond.Position
		end
		return nil
	end

	local function mine(r: Rod): boolean
		return r.tool.Parent ~= nil and r.tool.Parent == localPlayer.Character
	end

	local function stopDefaultToolNone(char: Model?)
		if not char then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
		if not anim then return end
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
			if r.tool.Parent == localPlayer.Character then
				charging = false
				pressedDown = false
				table.clear(tapsOut)
				tapOwed = 0
				seenProg = 0
				CastCamera.reset()
				local meter = gui("FishingMeter")
				if meter and meter:IsA("BillboardGui") then
					meter.Enabled = false
				end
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
			buoyOn = false,
			buoyY = 0,
			buoyV = 0,
			buoyN = Vector3.yAxis,
			spool = spool,
			crank = crank,
			spin = 0,
			spinVel = 0,
			lastProg = 0,
			press = function() end,
			lift = function() end,
			conns = {},
		}
		rods[tool] = r

		local rebindQueued = false
		table.insert(r.conns, handle.DescendantAdded:Connect(function(desc)
			if not desc:IsA("Bone") or rebindQueued then return end
			rebindQueued = true
			task.defer(function()
				rebindQueued = false
				if rods[tool] ~= r or not handle.Parent then return end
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
		end))

		function r.press()
			if UIManager.IsAnyModalOpen() then return end
			local phase = tostring(tool:GetAttribute("Phase") or "Idle")
			if phase == "Idle" then
				local char = localPlayer.Character
				if char and (CatchShow.flying(char) or Hooked.showing(r.hook)) then
					return
				end
				charging, chargeAt = true, os.clock()
				if fishActRemote then
					fishActRemote:FireServer("Charge")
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
				if fishActRemote then
					fishActRemote:FireServer("Tap")
				end
			end
		end

		function r.lift()
			if not charging then return end
			charging = false
			local power = Arc.meter(os.clock() - chargeAt, FishingConfig.Cast.FillTime)
			local aim = findAimWaterPos(power)
			if not aim then
				if fishActRemote then
					fishActRemote:FireServer("Cancel")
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
			if fishActRemote then
				fishActRemote:FireServer("Cast", power, aim)
			end
		end

		table.insert(r.conns, tool.Activated:Connect(function()
			if Device.now() == "Pad" then
				r.press()
			end
		end))
		table.insert(r.conns, tool.Deactivated:Connect(function()
			if Device.now() == "Pad" then
				r.lift()
			end
		end))
		table.insert(r.conns, tool.Unequipped:Connect(function()
			charging, pressedDown = false, false
			if fishActRemote then
				fishActRemote:FireServer("Cancel")
			end
		end))
		table.insert(r.conns, tool.Destroying:Connect(function()
			untrack(tool)
		end))
	end

	local _playerConns: { [Player]: { RBXScriptConnection } } = {}
	local _charConns: { [Player]: { RBXScriptConnection } } = {}

	local function clearCharConns(p: Player)
		local cc = _charConns[p]
		if cc then
			for _, c in ipairs(cc) do
				c:Disconnect()
			end
			_charConns[p] = nil
		end
	end

	local function cleanupPlayerFishing(p: Player)
		clearCharConns(p)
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
		clearCharConns(p)
		local cc: { RBXScriptConnection } = {}
		_charConns[p] = cc
		for _, ch in ipairs(char:GetChildren()) do
			track(ch)
		end
		table.insert(cc, char.ChildAdded:Connect(track))
		table.insert(cc, char.ChildRemoved:Connect(function(ch)
			if rods[ch :: Tool] then
				untrack(ch)
			end
		end))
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
				WaterFx.bite(land)
			end
		elseif phase == "Reel" and mine(r) then
			tapBump, tapCount, tapOwed = 0, 0, 0
			table.clear(tapsOut)
			seenProg = (r.tool:GetAttribute("Progress") :: number?) or 0
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or Device.now() == "Touch" then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local r = inHand()
			if r and not pressedDown then
				pressedDown = true
				r.press()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and pressedDown then
			pressedDown = false
			local r = inHand()
			if r then r.lift() end
		end
	end)

	castBtn.MouseButton1Down:Connect(function()
		local r = inHand()
		if r then r.press() end
	end)
	castBtn.MouseButton1Up:Connect(function()
		local r = inHand()
		if r then
			r.lift()
		else
			charging, pressedDown = false, false
		end
	end)
	castBtn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if charging then
				local r = inHand()
				if r then
					r.lift()
				else
					charging, pressedDown = false, false
				end
			end
		end
	end)

	if fxRemote then
		fxRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then return end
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
					local from = if typeof(payload.LandWorld) == "Vector3" then payload.LandWorld else Vector3.zero
					local dry = false
					if rod and rod.reelAt then
						from, dry = rod.reelAt, rod.reelDry
					end
					if rod and Hooked.giant(rod.hook) then
						local caught = rod
						local show = CatchShow.later(a, fishInfo)
						local started = Hooked.caught(caught.hook, function()
							show()
							if a == localPlayer then
								FishingSfx.play(FishingConfig.GetCatchSfxSlot(rarity))
								BagUI.showCatch(fishInfo)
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
							FishingSfx.play(FishingConfig.GetCatchSfxSlot(rarity))
							BagUI.showCatch(fishInfo)
						end
						return
					end

					local air, heft = CatchShow.play(a, fishInfo, if FishingConfig.Catch.Heave then from else nil, dry and FishingConfig.Catch.Heave)
					if a == localPlayer then
						FishingSfx.play(FishingConfig.GetCatchSfxSlot(rarity))
						BagUI.showCatch(fishInfo)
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
			elseif action == "SecretAnnounce" then
				local msg = string.format("%s caught a SECRET %s (%g kg)!", tostring(payload.PlayerName or "Someone"), tostring(payload.SpeciesName or "Fish"), tonumber(payload.WeightKg) or 0)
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
				charging, pressedDown = false, false
				CastCamera.reset()
			end
		end)
	end

	-- Held fish alive wiggle in Lobby
	local heldRigs: { [Tool]: { handle: BasePart, rig: FishBody.Rig } } = {}
	local function trackHeld(inst: Instance)
		if not inst:IsA("Tool") or heldRigs[inst] then return end
		local function tryBind()
			local h = inst:FindFirstChild("Handle")
			if heldRigs[inst] or not (h and h:IsA("BasePart")) then return end
			local rarity = tostring(inst:GetAttribute("Rarity") or "Common")
			local order = (FishCatalog.RarityOrder :: any)[rarity] or 1
			local rig = FishBody.new(h, order, 1)
			if rig then
				heldRigs[inst] = { handle = h, rig = rig }
			end
		end
		inst.ChildAdded:Connect(function(ch)
			if ch.Name == "Handle" then tryBind() end
		end)
		inst.Destroying:Connect(function()
			heldRigs[inst] = nil
		end)
		tryBind()
	end
	for _, inst in ipairs(CollectionService:GetTagged("VantaFishHeld")) do
		trackHeld(inst)
	end
	CollectionService:GetInstanceAddedSignal("VantaFishHeld"):Connect(trackHeld)
	CollectionService:GetInstanceRemovedSignal("VantaFishHeld"):Connect(function(inst: Instance)
		if inst:IsA("Tool") then
			heldRigs[inst] = nil
		end
	end)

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
				if #tapsOut == 0 then tapOwed = 0 end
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

		if ui then
			local prompt = ui:FindFirstChild("Prompt") :: TextLabel?
			if prompt then
				prompt.Visible = r ~= nil and phase == "Idle" and not Hooked.showing(r.hook) and not UIManager.IsAnyModalOpen()
				prompt.Text = if dev == "Touch" then "Hold CAST" elseif dev == "Pad" then "Hold R2 To Cast" else "Hold Click To Cast"
			end
			for _, hideName in ipairs({ "Shake", "Reel", "Tap" }) do
				local g = ui:FindFirstChild(hideName)
				if g and g:IsA("GuiObject") then
					g.Visible = false
				end
			end
		end
	end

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

		local now = Workspace:GetServerTimeNow()
		local clock = os.clock()
		local myRod: Rod? = nil

		for tool, r in pairs(rods) do
			local tChar = tool.Parent
			local equipped = tChar ~= nil and tChar:FindFirstChildOfClass("Humanoid") ~= nil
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
				stopDefaultToolNone(tChar :: Model)
				PlainIdle.step(tool, tChar :: Model)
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
			local land = landAttr or tipPos
			local wet = tool:GetAttribute("LandOk") == true
			local pos: Vector3? = nil
			local out, rate, floats = 1, 7, true

			if phase == "Cast" then
				local t = now - ((tool:GetAttribute("CastT0") :: number?) or now)
				local landT = (tool:GetAttribute("LandT") :: number?) or 0
				local o = tool:GetAttribute("CastOriginLocal") :: Vector3?
				local v = tool:GetAttribute("CastVelLocal") :: Vector3?
				if o and v and t < landT then
					local arc = Arc.at(o, v, FishingConfig.Cast.Gravity, t)
					local leave = math.clamp(t / 0.2, 0, 1)
					pos = (tipPos + r.castOff):Lerp(arc, leave * leave * (3 - 2 * leave))
				else
					pos = land
					if not r.splashed then
						r.splashed = true
						if wet then WaterFx.land(land) end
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
				local fish = Fight.step(f, land, shore, p, dt, overPondWater)
				r.reelAt = fish
				local at = fish - Vector3.new(0, 0.12 + 0.16 * math.min(f.speed / 10, 1) + 0.14 * f.strain, 0)
				local inAir = Hooked.quiet(r.hook)
				if f.ran then
					local hard = 0.6 + 0.4 * f.fury
					if not inAir then WaterFx.thrash(Vector3.new(fish.X, land.Y, fish.Z)) end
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
					if not Hooked.quiet(r.hook) then WaterFx.thrash(Vector3.new(at.X, land.Y, at.Z)) end
					if myRod ~= r then Line.pluck(r.line, 0.45) end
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
				if wet then WaterFx.land(land) end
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
					Hooked.step(h, foot, land.Y, outDir, Fight.swim(r.fight, land), r.fight.strain, r.fight.tired, false, dt, nil)
				else
					Hooked.step(h, foot, land.Y, outDir, Vector3.zero, 0.4, 1, true, dt, nil)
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
				Hooked.step(h, nil, land.Y, outDir, Vector3.zero, 0, 1, false, dt, nil)
			else
				if (h.body or h.leader) and (clock - r.phaseAt) >= 0.35 then
					Hooked.destroy(h)
					h.tried = false
				elseif not (h.body or h.leader) then
					h.tried = false
				end
			end

			local bobTarget: Vector3? = nil
			if pos and phase ~= "Idle" then
				bobTarget = pos
			end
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

		rodBtn.BackgroundColor3 = if myRod then Color3.fromRGB(38, 168, 118) else Color3.fromRGB(28, 86, 128)
		if Device.now() == "Touch" and myRod and not UIManager.IsAnyModalOpen() then
			castBtn.Visible = true
			castBtn.Text = if myRod.phase == "Reel" then "TAP!" elseif charging then "RELEASE" else "CAST"
		else
			castBtn.Visible = false
		end

		for tool, entry in pairs(heldRigs) do
			if not tool.Parent or not entry.handle.Parent then
				heldRigs[tool] = nil
			elseif tool.Parent:FindFirstChildOfClass("Humanoid") then
				local pitch, yaw, roll = entry.handle.CFrame:ToEulerAnglesYXZ()
				FishBody.swim(entry.rig, dt, clock * 4.2, 0.35, true)
				FishBody.pose(entry.rig, dt, yaw, pitch, roll)
			end
		end
	end)

	RunService.PreSimulation:Connect(function()
		for tool, r in pairs(rods) do
			local tChar = tool.Parent
			if tChar and tChar:IsA("Model") and tChar:FindFirstChildOfClass("Humanoid") then
				RodPose.lean(r.pose, tChar)
			end
		end
	end)

end

return Controller
