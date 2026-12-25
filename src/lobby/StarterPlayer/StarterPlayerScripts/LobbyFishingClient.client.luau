--!strict
-- LobbyFishingClient (MP-5): Lobby 10-second tutorial fishing pond (Vanta Mode "Tap") +
-- Merchant, SellToss, HeldTag, FishBody, BagUI, and Leviathan Monster Guard (uses Hooked in Lobby).

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))
local UIManager = require(Shared:WaitForChild("UIManager"))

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
local FishingSfx = require(FishingShared:WaitForChild("Sfx"))
local HeldTag = require(FishingShared:WaitForChild("HeldTag"))
local Hooked = require(FishingShared:WaitForChild("Hooked"))
local Line = require(FishingShared:WaitForChild("Line"))
local Merchant = require(FishingShared:WaitForChild("Merchant"))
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

local fxFolder = Workspace:FindFirstChild("LobbyFishingFX")
if not fxFolder then
	local f = Instance.new("Folder")
	f.Name = "LobbyFishingFX"
	f.Parent = Workspace
	fxFolder = f
end

FishingSfx.start(fxFolder :: Instance)
WaterFx.start(fxFolder :: Instance)
CastCamera.start()
HeldTag.start()
Merchant.start()
SellToss.start(fxFolder :: Instance)
BagUI.start({ IsLobby = true })

local lobbyHudInst = playerGui:WaitForChild("STS_LobbyFishingHUD", 15)
if not (lobbyHudInst and lobbyHudInst:IsA("ScreenGui")) then
	warn("[LobbyFishingClient] Missing STS_LobbyFishingHUD in StarterGui; aborting.")
	return
end
local lobbyHud = lobbyHudInst
UIManager.RegisterScreenGui(lobbyHud)
UIManager.OnModalStateChanged(function(isOpen: boolean)
	lobbyHud.Enabled = not isOpen
end)

local rodBtn = lobbyHud:WaitForChild("Btn_LobbyRod") :: TextButton
local bagBtn = lobbyHud:WaitForChild("Btn_LobbyFishBag") :: TextButton
local rodsBtn = lobbyHud:WaitForChild("Btn_LobbyRods") :: TextButton
local simpanBtn = lobbyHud:WaitForChild("Btn_LobbySimpan") :: TextButton
local castBtn = lobbyHud:WaitForChild("Btn_LobbyCast") :: TextButton
simpanBtn.Visible = false
castBtn.Visible = false

rodBtn.MouseButton1Click:Connect(function()
	if fishActRemote then
		fishActRemote:FireServer("ToggleRod")
	end
end)
bagBtn.MouseButton1Click:Connect(function()
	BagUI.openBag()
end)
rodsBtn.MouseButton1Click:Connect(function()
	BagUI.openRods()
end)
simpanBtn.MouseButton1Click:Connect(function()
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

-- Rod & Fishing Loop State (Mode "Tap", Leviathan uses Hooked in Lobby — NO Monster.luau!)
type RodState = {
	player: Player,
	tool: Tool,
	rodDef: RodCatalog.RodDef,
	bob: Bobber.State,
	hook: Hooked.State,
	line: Line.State,
	flex: RodFlex.State,
	pose: RodPose.State,
	fight: Fight.State,
	phase: string,
	castPos: Vector3?,
	castStartAt: number,
	castFlightT: number,
	lastTapAt: number,
	lastSeenProg: number,
}

local rods: { [Player]: RodState } = {}
local charging = false
local chargeAt = 0
local tapsOut: { number } = {}
local tapOwed = 0
local seenProg = 0
local TAP_LOST = 0.6

local function gui(name: string): Instance?
	return playerGui:FindFirstChild(name)
end

local function isPondWaterPart(inst: Instance?): boolean
	return inst ~= nil and inst:IsA("BasePart") and inst:HasTag("FishingWater")
end

local function findAimWaterPos(): Vector3?
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return nil end

	local cam = Workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local pondParts = {}
	for _, inst in ipairs(CollectionService:GetTagged("FishingWater")) do
		if inst:IsA("BasePart") then
			table.insert(pondParts, inst)
		end
	end
	if #pondParts == 0 then return nil end
	params.FilterDescendantsInstances = pondParts

	if cam and not UserInputService.TouchEnabled then
		local mouseLoc = UserInputService:GetMouseLocation()
		local unit = cam:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
		local hit = Workspace:Raycast(unit.Origin, unit.Direction * 120, params)
		if hit and isPondWaterPart(hit.Instance) then
			if (hit.Position - hrp.Position).Magnitude <= FishingConfig.Cast.MaxRange + 12 then
				return hit.Position
			end
		end
	end

	-- Fallback: cast forward from player onto nearest FishingWater
	local fwd = hrp.CFrame.LookVector
	local probe = hrp.Position + Vector3.new(fwd.X, 0, fwd.Z) * 16 + Vector3.new(0, 8, 0)
	local hit = Workspace:Raycast(probe, Vector3.new(0, -20, 0), params)
	if hit and isPondWaterPart(hit.Instance) then
		return hit.Position
	end

	local pond = pondParts[1]
	if (pond.Position - hrp.Position).Magnitude <= FishingConfig.Cast.MaxRange + 18 then
		return pond.Position
	end
	return nil
end

local function cleanupRod(p: Player)
	local r = rods[p]
	if not r then return end
	rods[p] = nil
	Bobber.destroy(r.bob)
	Line.destroy(r.line)
	Hooked.destroy(r.hook)
	RodFlex.reset(r.flex)
	RodPose.release(r.pose)
	Fight.reset(r.fight)
	if p == localPlayer then
		charging = false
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

local function trackRodTool(p: Player, tool: Tool)
	cleanupRod(p)
	local rodId = tostring(tool:GetAttribute("RodId") or "DriftwoodRod")
	local rodDef = RodCatalog.Get(rodId)
	local bobberName = tostring(tool:GetAttribute("BobberName") or rodDef.Bobber or "VantaFloat")
	local bobberSpin = tonumber(tool:GetAttribute("BobberSpin")) or rodDef.BobberSpin or 0

	local linePts = { Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero }
	local st: RodState = {
		player = p,
		tool = tool,
		rodDef = rodDef,
		bob = Bobber.new(FishLook.getAssetsFolder(), bobberName, bobberSpin),
		hook = Hooked.new(),
		line = Line.new(fxFolder :: Instance, #linePts),
		flex = RodFlex.new(tool),
		pose = RodPose.new(tool, rodDef),
		fight = Fight.new(p.Character or p, rodDef.Pull or 1),
		phase = tostring(tool:GetAttribute("Phase") or "Idle"),
		castPos = nil,
		castStartAt = 0,
		castFlightT = 0.5,
		lastTapAt = 0,
		lastSeenProg = 0,
	}
	rods[p] = st

	tool:GetAttributeChangedSignal("Phase"):Connect(function()
		if rods[p] ~= st then return end
		local nextPhase = tostring(tool:GetAttribute("Phase") or "Idle")
		st.phase = nextPhase
		if nextPhase == "Idle" then
			st.castPos = nil
			Bobber.hide(st.bob)
			Line.hide(st.line)
			Fight.reset(st.fight)
			RodFlex.reset(st.flex)
			if p == localPlayer then
				charging = false
				table.clear(tapsOut)
				tapOwed = 0
				seenProg = 0
				CastCamera.reset()
			end
		elseif nextPhase == "Reel" then
			seenProg = tonumber(tool:GetAttribute("Progress")) or 0
			st.lastSeenProg = seenProg
			table.clear(tapsOut)
			tapOwed = 0
			local sp = tostring(tool:GetAttribute("Fish") or "")
			local wt = tonumber(tool:GetAttribute("FishWeight")) or 1
			if sp ~= "" and st.castPos then
				Hooked.show(st.hook, sp, wt, st.castPos)
			end
		end
	end)

	tool.AncestryChanged:Connect(function(_, parent)
		if parent ~= p.Character then
			cleanupRod(p)
		end
	end)
end

local function watchPlayer(p: Player)
	local function onChar(char: Model)
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 11) == "FishingRod_" then
				trackRodTool(p, ch)
			end
		end
		char.ChildAdded:Connect(function(ch)
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 11) == "FishingRod_" then
				trackRodTool(p, ch)
			end
		end)
		char.ChildRemoved:Connect(function(ch)
			local r = rods[p]
			if r and r.tool == ch then
				cleanupRod(p)
			end
		end)
	end
	if p.Character then onChar(p.Character) end
	p.CharacterAdded:Connect(onChar)
end

for _, p in ipairs(Players:GetPlayers()) do
	watchPlayer(p)
end
Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(cleanupRod)

local function beginChargeOrTap()
	local r = rods[localPlayer]
	if not r or UIManager.IsAnyModalOpen() then return end
	if r.phase == "Idle" then
		charging = true
		chargeAt = os.clock()
		if fishActRemote then
			fishActRemote:FireServer("Charge")
		end
	elseif r.phase == "Reel" then
		local now = os.clock()
		if (now - r.lastTapAt) < (1 / FishingConfig.Tap.MaxPerSecond) then return end
		r.lastTapAt = now
		table.insert(tapsOut, now)
		Hooked.click(r.hook)
		Line.pluck(r.line, 0.45)
		RodPose.tug(r.pose, -70)
		if fishActRemote then
			fishActRemote:FireServer("Tap")
		end
	end
end

local function releaseCharge()
	if not charging then return end
	charging = false
	local r = rods[localPlayer]
	if not r or r.phase ~= "Idle" and r.phase ~= "Charge" then
		return
	end
	local power = Arc.meter(os.clock() - chargeAt, FishingConfig.Cast.FillTime)
	local landPos = findAimWaterPos()
	if not landPos then
		if fishActRemote then fishActRemote:FireServer("Cancel") end
		return
	end
	CastCamera.cast(power >= FishingConfig.Cast.Ratings[1].Min)
	RodPose.cast(r.pose)
	if fishActRemote then
		fishActRemote:FireServer("Cast", power, landPos)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService.TouchEnabled then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		beginChargeOrTap()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseCharge()
	end
end)

castBtn.MouseButton1Down:Connect(beginChargeOrTap)
castBtn.MouseButton1Up:Connect(releaseCharge)

if fxRemote then
	fxRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then return end
		if payload.Action == "SellToss" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			SellToss.play(payload.Player, payload.Fish)
		elseif payload.Action == "Cast" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			local r = rods[payload.Player]
			if r and typeof(payload.LandWorld) == "Vector3" then
				r.castPos = payload.LandWorld
				r.castStartAt = os.clock()
				local fromPos = if typeof(payload.FromPos) == "Vector3" then payload.FromPos else payload.LandWorld
				r.castFlightT = math.clamp(Arc.flightTime(fromPos, payload.LandWorld, FishingConfig.Cast.ArcHeight), 0.15, 2.5)
				RodPose.cast(r.pose)
				WaterFx.cast(payload.LandWorld)
			end
		elseif payload.Action == "BiteAlert" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			local r = rods[payload.Player]
			if r and r.castPos then
				WaterFx.bite(r.castPos)
				Line.pluck(r.line, 1.2)
			end
		elseif payload.Action == "Caught" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			local r = rods[payload.Player]
			if r then
				Hooked.caught(r.hook, function()
					RodPose.jolt(r.pose, 1.6)
					if payload.Player == localPlayer then
						CastCamera.pulse("Catch")
					end
				end)
			end
			if payload.Player == localPlayer and type(payload.Fish) == "table" then
				BagUI.showCatch(payload.Fish)
			end
		elseif payload.Action == "Full" and payload.Player == localPlayer then
			BagUI.alert("Full")
		elseif payload.Action == "Lost" and payload.Player == localPlayer then
			BagUI.alert("Lost")
		elseif payload.Action == "Cancel" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			local r = rods[payload.Player]
			if r then
				r.castPos = nil
				Bobber.hide(r.bob)
				Line.hide(r.line)
				Hooked.hide(r.hook)
				Fight.reset(r.fight)
			end
			if payload.Player == localPlayer then
				charging = false
				CastCamera.reset()
			end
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

	local myRod = rods[localPlayer]
	rodBtn.BackgroundColor3 = if myRod then Color3.fromRGB(38, 168, 118) else Color3.fromRGB(28, 86, 128)
	if UserInputService.TouchEnabled and myRod and not UIManager.IsAnyModalOpen() then
		castBtn.Visible = true
		castBtn.Text = if myRod.phase == "Reel" then "TAP!" else "CAST"
	else
		castBtn.Visible = false
	end

	-- Draw CastBar meter & CastCamera for local player
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local meter = gui("FishingMeter")
	if meter and meter:IsA("BillboardGui") then
		local reeling = myRod ~= nil and myRod.phase == "Reel"
		local reel: number? = nil
		if reeling and myRod then
			local prog = tonumber(myRod.tool:GetAttribute("Progress")) or 0
			local perTap = math.max(tonumber(myRod.tool:GetAttribute("PerTap")) or 0.1, 0.001)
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
			reel = math.clamp(prog + #tapsOut * perTap, 0, 1)
		end
		local held = if charging and myRod ~= nil then chargeAt else nil
		local vg = gui("FishingVignette")
		local dev = Device.now()
		local hint, left = nil, nil
		if reel and myRod then
			hint = if dev == "Touch" then "Tap Fast!" else "Click Fast!"
			local clicks = (1 - reel) / math.max(tonumber(myRod.tool:GetAttribute("PerTap")) or 0.1, 0.001)
			left = if clicks <= 0 then 0 else math.ceil(clicks + 0.02)
		end
		CastBar.draw(meter, hrp, dt, held, reel, if vg and vg:IsA("ScreenGui") then vg else nil, hint, left)
		CastCamera.charge(if held then Arc.meter(os.clock() - held, FishingConfig.Cast.FillTime) else 0)
	end

	-- Update active rods (Bobber, Line, RodFlex, RodPose, Hooked)
	for _, r in pairs(rods) do
		if not r.tool.Parent then continue end
		RodPose.step(r.pose, dt)
		if r.phase == "Reel" or Hooked.showing(r.hook) then
			Hooked.step(r.hook, dt)
			Fight.step(r.fight, dt, 0.5, 0)
		end
		local tip = r.tool:FindFirstChild("Tip", true) or r.tool:FindFirstChild("Handle")
		local tipPos = if tip and tip:IsA("Attachment") then tip.WorldPosition elseif tip and tip:IsA("BasePart") then tip.Position else nil
		if r.castPos and tipPos then
			local elapsed = os.clock() - r.castStartAt
			local alpha = math.clamp(elapsed / math.max(r.castFlightT, 0.05), 0, 1)
			local bobPos = if alpha < 1 then Arc.point(tipPos, r.castPos, FishingConfig.Cast.ArcHeight, alpha) else r.castPos
			Bobber.show(r.bob, bobPos, dt, alpha >= 1, 0)
			Line.show(r.line, { tipPos, tipPos:Lerp(bobPos, 0.35), tipPos:Lerp(bobPos, 0.7), bobPos }, dt, false)
			RodFlex.step(r.flex, dt, if r.phase == "Reel" then 0.6 else 0.15)
		end
	end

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
