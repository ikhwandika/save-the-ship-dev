--!strict
-- PortPitstopService (V2.4B): Walkable PORT_PITSTOP greybox dock (Z = -6800, Y = 20.5) + auto gangplank,
-- Vanta FishMerchant NPC ("VantaSell" tag + Bucket), RodShop stand, RunUpgradeBoard, SailDeeperGate,
-- Individual Cash-Out (AFK default CASH OUT, ReleaseSession + Lobby teleport), and 3-Layer Sector Biome Swap.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local RoundAwardTracker = require(script.Parent:WaitForChild("RoundAwardTracker"))
local FishingService = require(script.Parent:WaitForChild("FishingService"))
local HullFloodingService = require(script.Parent:WaitForChild("HullFloodingService"))
local MatchSessionService = require(script.Parent:WaitForChild("MatchSessionService"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local SectorConfig = require(Shared:WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local PORT_COUNTDOWN_SEC = 45

local PortPitstopService = {}

local _eventRemote: RemoteEvent? = nil
local _actionFunc: RemoteFunction? = nil
local _dockFolder: Folder? = nil
local _gangplank: Part? = nil
local _activePropsFolder: Folder? = nil

local _pitstopActive = false
local _pitstopToken = 0
local _decisions: { [Player]: "SAIL_DEEPER" | "CASH_OUT" } = {}
local _bankingInFlight: { [Player]: boolean } = {}
local _cashOutPendingCb: ((Player, boolean) -> ())? = nil
local _activeCrewCb: (() -> number)? = nil
local _phaseCb: ((string) -> ())? = nil

function PortPitstopService.SetPhaseCallback(cb: (string) -> ())
	_phaseCb = cb
end

local UPGRADES = {
	HullRepair = { Id = "HullRepair", Name = "Hull Repair (+40% HP)", Cost = 120 },
	ReinforcedHull = { Id = "ReinforcedHull", Name = "Reinforced Hull (+25% MaxHP)", Cost = 220 },
	TrawlLuckCharm = { Id = "TrawlLuckCharm", Name = "Trawl Luck Charm (+25% Luck)", Cost = 180 },
}

local function getAnchorPos(markerName: string, fallback: Vector3): Vector3
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	local markers = mw and mw:FindFirstChild("Markers")
	local stations = markers and markers:FindFirstChild("PortStations")
	local direct = markers and markers:FindFirstChild(markerName)
	local target = direct or (stations and stations:FindFirstChild(markerName))
	if target then
		if target:IsA("BasePart") then
			return target.Position
		elseif target:IsA("Attachment") then
			return target.WorldPosition
		elseif target:IsA("Model") then
			return target:GetPivot().Position
		end
	end
	return fallback
end

function PortPitstopService.SetCrewCallbacks(markCashOutCb: (Player, boolean) -> (), activeCrewCb: () -> number)
	_cashOutPendingCb = markCashOutCb
	_activeCrewCb = activeCrewCb
end

function PortPitstopService.SetGangplankVisible(visible: boolean)
	if _gangplank and _gangplank.Parent then
		_gangplank.Transparency = if visible then 0 else 1
		_gangplank.CanCollide = visible
		_gangplank.CanQuery = visible
	end
end

function PortPitstopService.ResetRunUpgrades()
	Workspace:SetAttribute("STS_RunUpgrade_ReinforcedHull", false)
	Workspace:SetAttribute("STS_RunUpgrade_TrawlLuck", false)
end

local function makeStationPart(parent: Instance, name: string, pos: Vector3, size: Vector3, color: Color3, promptAction: string, promptObj: string, onTrigger: (Player) -> ())
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Anchored = true
	p.CanCollide = true
	p.Material = Enum.Material.WoodPlanks
	p.Color = color
	p.Parent = parent

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 28)
	bb.StudsOffset = Vector3.new(0, size.Y * 0.5 + 2.4, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 80
	bb.Adornee = p
	bb.Parent = p
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 0.25
	lbl.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(255, 224, 96)
	lbl.Text = promptObj
	lbl.Parent = bb
	Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 6)

	local pr = Instance.new("ProximityPrompt")
	pr.Name = name .. "Prompt"
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.ActionText = promptAction
	pr.ObjectText = promptObj
	pr.HoldDuration = 0.15
	pr.MaxActivationDistance = 14
	pr.RequiresLineOfSight = false
	pr.Parent = p
	pr.Triggered:Connect(onTrigger)
	return p
end

function PortPitstopService.EnsureBuilt()
	if _dockFolder and _dockFolder.Parent then
		return
	end
	local old = Workspace:FindFirstChild("PortPitstopDock")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "PortPitstopDock"
	folder.Parent = Workspace
	_dockFolder = folder

	local dockBasePos = getAnchorPos("PortDockAnchor", Vector3.new(58, 19.5, -RouteCourse.RouteLength))
	local floorY = 20.5 - 1.0 -- Top surface at Y = 20.5 studs (flush with Main Deck)

	local deck = Instance.new("Part")
	deck.Name = "PortDeck"
	deck.Size = Vector3.new(44, 2, 76)
	deck.Position = Vector3.new(dockBasePos.X, floorY, dockBasePos.Z)
	deck.Anchored = true
	deck.CanCollide = true
	deck.Material = Enum.Material.WoodPlanks
	deck.Color = Color3.fromRGB(122, 86, 54)
	deck.Parent = folder

	-- Auto Gangplank bridging ship starboard rail (X ~ 26) to PortDeck (X ~ 36)
	local gp = Instance.new("Part")
	gp.Name = "PortGangplank"
	gp.Size = Vector3.new(18, 0.8, 10)
	gp.Position = Vector3.new(dockBasePos.X - 24, 20.2, dockBasePos.Z)
	gp.Anchored = true
	gp.CanCollide = false
	gp.Transparency = 1
	gp.Material = Enum.Material.WoodPlanks
	gp.Color = Color3.fromRGB(154, 112, 68)
	gp.Parent = folder
	_gangplank = gp

	-- 1. Vanta FishMerchant NPC
	local merchPos = getAnchorPos("MerchantAnchor", Vector3.new(dockBasePos.X - 10, 20.5, dockBasePos.Z - 14))
	local fishingAssets = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Fishing")
	local merchTemplate = fishingAssets and fishingAssets:FindFirstChild("FishMerchant")
	if merchTemplate and merchTemplate:IsA("Model") then
		local npc = merchTemplate:Clone()
		npc.Name = "PortFishMerchant"
		for _, d in ipairs(npc:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
		local root = npc.PrimaryPart or npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChildWhichIsA("BasePart")
		if root and root:IsA("BasePart") then
			root.Anchored = true
			npc:PivotTo(CFrame.lookAt(Vector3.new(merchPos.X, 23.5, merchPos.Z), Vector3.new(merchPos.X - 20, 23.5, merchPos.Z)))
			local bottomY = root.Position.Y - root.Size.Y * 0.5
			local dy = 20.5 - bottomY
			npc:PivotTo(npc:GetPivot() + Vector3.new(0, dy, 0))
		end
		CollectionService:AddTag(npc, "VantaSell")
		if root then
			CollectionService:AddTag(root, "VantaSell")
		end
		npc.Parent = folder

		local promptHost = root or npc:FindFirstChildWhichIsA("BasePart")
		if promptHost and promptHost:IsA("BasePart") then
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "FishMerchantPrompt"
			pr.KeyboardKeyCode = Enum.KeyCode.E
			pr.ActionText = "Sell Fish"
			pr.ObjectText = "Fish Merchant"
			pr.HoldDuration = 0.15
			pr.MaxActivationDistance = 16
			pr.RequiresLineOfSight = false
			pr.Parent = promptHost
			pr.Triggered:Connect(function(player: Player)
				if _eventRemote then
					_eventRemote:FireClient(player, { Action = "OpenMerchant" })
				end
			end)
		end
	else
		makeStationPart(folder, "FishMerchantStand", Vector3.new(merchPos.X, 22.5, merchPos.Z), Vector3.new(6, 4, 6), Color3.fromRGB(184, 124, 58), "Sell Fish", "FISH MERCHANT", function(player)
			if _eventRemote then
				_eventRemote:FireClient(player, { Action = "OpenMerchant" })
			end
		end)
	end

	-- 2. RodShop Stand
	local rodPos = getAnchorPos("RodShopAnchor", Vector3.new(dockBasePos.X - 10, 22.5, dockBasePos.Z))
	makeStationPart(folder, "RodShopStand", Vector3.new(rodPos.X, 22.5, rodPos.Z), Vector3.new(6, 4, 6), Color3.fromRGB(58, 124, 168), "Open Rod Shop", "ROD SHOP", function(player)
		if _eventRemote then
			_eventRemote:FireClient(player, { Action = "OpenRodShop" })
		end
	end)

	-- 3. RunUpgradeBoard
	local upgPos = getAnchorPos("UpgradeBoardAnchor", Vector3.new(dockBasePos.X - 10, 22.5, dockBasePos.Z + 14))
	makeStationPart(folder, "RunUpgradeBoard", Vector3.new(upgPos.X, 22.5, upgPos.Z), Vector3.new(6, 4.5, 4), Color3.fromRGB(154, 118, 42), "Ship Upgrades", "RUN UPGRADES", function(player)
		if _eventRemote then
			_eventRemote:FireClient(player, { Action = "OpenUpgrades" })
		end
	end)

	-- 4. SailDeeperGate
	makeStationPart(folder, "SailDeeperGate", Vector3.new(dockBasePos.X + 4, 23.0, dockBasePos.Z), Vector3.new(6, 5, 8), Color3.fromRGB(46, 152, 92), "Port Decision", "SAIL DEEPER / CASH OUT", function(player)
		if _eventRemote then
			_eventRemote:FireClient(player, { Action = "OpenDecision", Sector = Workspace:GetAttribute("STS_CurrentSector") or 1 })
		end
	end)

	-- 5. Decorate PortDeck corners with Vanta Palms & Growth (foliage non-colliding)
	local portProps = fishingAssets and fishingAssets:FindFirstChild("PortProps")
	if portProps then
		local decor = Instance.new("Folder")
		decor.Name = "PortDecor"
		decor.Parent = folder
		local palms = portProps:FindFirstChild("Palms")
		local growth = portProps:FindFirstChild("Growth")
		local palmPairs = {
			{ "PalmATrunk", "PalmACrown" },
			{ "PalmBTrunk", "PalmBCrown" },
			{ "PalmCTrunk", "PalmCCrown" },
		}
		local growthList = if growth then growth:GetChildren() else {}
		local corners = {
			Vector3.new(dockBasePos.X + 16, 20.5, dockBasePos.Z - 30),
			Vector3.new(dockBasePos.X - 16, 20.5, dockBasePos.Z - 30),
			Vector3.new(dockBasePos.X + 16, 20.5, dockBasePos.Z + 30),
			Vector3.new(dockBasePos.X - 16, 20.5, dockBasePos.Z + 30),
		}
		for i, cPos in ipairs(corners) do
			if palms then
				local pair = palmPairs[((i - 1) % #palmPairs) + 1]
				local tSrc = palms:FindFirstChild(pair[1])
				local cSrc = palms:FindFirstChild(pair[2])
				if tSrc and tSrc:IsA("BasePart") then
					local trunkBase = Vector3.new(tSrc.Position.X, tSrc.Position.Y - tSrc.Size.Y * 0.5, tSrc.Position.Z)
					local delta = cPos - trunkBase
					for _, srcPart in ipairs({ tSrc, cSrc }) do
						if srcPart and srcPart:IsA("BasePart") then
							local cl = srcPart:Clone()
							cl.Anchored = true
							cl.CanCollide = false
							cl.Position = srcPart.Position + delta
							cl.Parent = decor
						end
					end
				end
			end
			local gSrc = if #growthList > 0 then growthList[((i - 1) % #growthList) + 1] else nil
			if gSrc and (gSrc:IsA("Model") or gSrc:IsA("BasePart")) then
				local gCl = gSrc:Clone()
				for _, d in ipairs(gCl:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
					end
				end
				if gCl:IsA("Model") then
					gCl:PivotTo(CFrame.new(cPos + Vector3.new(2.5, 0, 2.5)))
				elseif gCl:IsA("BasePart") then
					gCl.Anchored = true
					gCl.CanCollide = false
					gCl.Position = cPos + Vector3.new(2.5, gCl.Size.Y * 0.5 - 0.15, 2.5)
				end
				gCl.Parent = decor
			end
		end
	end
end

-- 3-Layer Zero-Rebuild Biome Swap for AdvanceSector (Sectors 1 -> 2 -> 3)
function PortPitstopService.ApplySectorBiome(sectorNumber: number)
	local sec = SectorConfig.Get(sectorNumber)
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	local presets = mw and mw:FindFirstChild("LightingPresets")
	local presetFolder = presets and presets:FindFirstChild(string.format("S%d_Act1", sec.Id))

	-- Layer 1: Lighting / Atmosphere
	if presetFolder then
		local ct = presetFolder:GetAttribute("ClockTime")
		if type(ct) == "number" then
			Lighting.ClockTime = ct
		end
		local br = presetFolder:GetAttribute("Brightness")
		if type(br) == "number" then
			Lighting.Brightness = br
		end
	else
		local atmos = Lighting:FindFirstChildOfClass("Atmosphere")
		if sec.Id == 2 then
			Lighting.ClockTime = 16.4
			Lighting.Brightness = 1.25
			if atmos then
				atmos.Color = Color3.fromRGB(132, 162, 186)
				atmos.Density = 0.34
			end
		elseif sec.Id >= 3 then
			Lighting.ClockTime = 18.2
			Lighting.Brightness = 1.05
			if atmos then
				atmos.Color = Color3.fromRGB(88, 92, 128)
				atmos.Density = 0.42
			end
		else
			Lighting.ClockTime = 10.5
			Lighting.Brightness = 1.45
			if atmos then
				atmos.Color = Color3.fromRGB(186, 218, 242)
				atmos.Density = 0.24
			end
		end
	end

	-- Layer 2: Swap <= 15-20 light accent props from ServerStorage.SectorThemes in batches of 5
	if _activePropsFolder then
		_activePropsFolder:Destroy()
		_activePropsFolder = nil
	end
	local themes = ServerStorage:FindFirstChild("SectorThemes")
	local secTheme = themes and themes:FindFirstChild("Sector" .. tostring(sec.Id))
	if secTheme then
		local folder = Instance.new("Folder")
		folder.Name = "STS_SectorAccentProps"
		folder.Parent = Workspace
		_activePropsFolder = folder
		local spawned = 0
		for _, child in ipairs(secTheme:GetChildren()) do
			if spawned >= 18 then
				break
			end
			local clone = child:Clone()
			clone.Parent = folder
			spawned += 1
			if spawned % 5 == 0 then
				task.wait()
			end
		end
	end
end

local function executeCashOut(player: Player)
	if _cashOutPendingCb then
		_cashOutPendingCb(player, true)
	end
	player:SetAttribute("STS_CashOutPending", true)
	local waitStart = os.clock()
	while _bankingInFlight[player] and (os.clock() - waitStart) < 8.0 do
		task.wait(0.05)
	end
	local released = DataStoreProfileService.ReleaseSession(player)
	if not released then
		warn(string.format("[PortPitstopService] ReleaseSession returned false for %s; aborting teleport.", player.Name))
		player:SetAttribute("STS_CashOutPending", false)
		if _cashOutPendingCb then
			_cashOutPendingCb(player, false)
		end
		return
	end
	MatchSessionService.ClearPlayerSession(player)
	if _eventRemote then
		_eventRemote:FireClient(player, { Action = "CashOutConfirmed" })
	end
	if RunService:IsStudio() then
		print(string.format("[PortPitstopService] Studio Cash-Out confirmed for %s (session released, skipping TeleportAsync to %d).", player.Name, PlaceConfig.LobbyPlaceId))
		return
	end
	local tpOk = false
	for attempt = 1, PlaceConfig.TeleportMaxRetries do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(PlaceConfig.LobbyPlaceId, { player })
		end)
		if ok then
			tpOk = true
			break
		end
		warn(string.format("[PortPitstopService] TeleportAsync attempt %d failed for %s: %s", attempt, player.Name, tostring(err)))
		if attempt < PlaceConfig.TeleportMaxRetries then
			task.wait(1.0 * attempt)
		end
	end
	if not tpOk and player.Parent then
		DataStoreProfileService.ReacquireSession(player)
		player:SetAttribute("STS_CashOutPending", false)
		if _cashOutPendingCb then
			_cashOutPendingCb(player, false)
		end
	end
end

function PortPitstopService.EnterPortPitstop(
	sectorNumber: number,
	salvageScore: number,
	onAdvanceSector: (number) -> (),
	onResetToSector1: () -> ()
)
	if _pitstopActive then
		return
	end
	_pitstopActive = true
	_pitstopToken += 1
	local myToken = _pitstopToken
	table.clear(_decisions)

	PortPitstopService.EnsureBuilt()
	PortPitstopService.SetGangplankVisible(true)
	if _phaseCb then
		_phaseCb("PORT_PITSTOP")
	else
		Workspace:SetAttribute("VS08_VoyagePhase", "PORT_PITSTOP")
		Workspace:SetAttribute("VS01_Phase", "PORT_PITSTOP")
	end

	local roundTxId = string.format("sector_%d_%s", sectorNumber, HttpService:GenerateGUID(false))
	local survived: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Parent and not DataStoreProfileService.IsSessionReleased(p) then
			table.insert(survived, p)
		end
	end
	local bossBounty = tonumber(Workspace:GetAttribute("VS06_BossBountyTotal")) or 0
	local summary = RoundAwardTracker.BuildSummary(roundTxId, sectorNumber, "HARBOR_ARRIVAL", survived, salvageScore, bossBounty, 0, 0)

	for _, p in ipairs(survived) do
		_bankingInFlight[p] = true
		task.spawn(function()
			local coinMult = MonetizationService.GetPlayerCoinMultiplier(p)
			local xpMult = MonetizationService.GetPlayerXPMultiplier(p)
			local finalCoins = math.floor(summary.CoinsEarned * coinMult + 0.5)
			local finalXP = math.floor(summary.XPEarned * xpMult + 0.5)
			local activeDiff = tostring(Workspace:GetAttribute("VS06_Difficulty") or "Normal")
			local voyageFish = FishingService.GetVoyageFishForSettlement(p, "HARBOR_ARRIVAL")
			local callOk, ok = pcall(function()
				return DataStoreProfileService.BankSectorAndAward(p, summary.RoundTxId, {
					Coins = finalCoins,
					XP = finalXP,
					IsWin = true,
					ModeName = activeDiff,
					VoyageFish = voyageFish,
					SectorReached = sectorNumber,
				})
			end)
			_bankingInFlight[p] = nil
			if callOk and ok then
				FishingService.ClearVoyageBag(p)
			else
				warn(string.format("[PortPitstopService] BankSectorAndAward failed for %s; preserving VoyageBag.", p.Name))
			end
			OnboardingFunnel.LogStep(p, 5, "Round1Completed")
		end)
	end

	local canSailDeeper = sectorNumber < 3
	if _eventRemote then
		_eventRemote:FireAllClients({
			Action = "PortOpened",
			Sector = sectorNumber,
			NextSector = sectorNumber + 1,
			CanSailDeeper = canSailDeeper,
			SecondsLeft = PORT_COUNTDOWN_SEC,
		})
	end

	task.spawn(function()
		local deadline = os.clock() + PORT_COUNTDOWN_SEC
		local lastSec = -1
		while _pitstopActive and _pitstopToken == myToken do
			local now = os.clock()
			local allChosen = true
			local activeCount = 0
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Parent and not DataStoreProfileService.IsSessionReleased(p) and p:GetAttribute("STS_CashOutPending") ~= true then
					activeCount += 1
					if not _decisions[p] then
						allChosen = false
					end
				end
			end
			if activeCount > 0 and allChosen and (deadline - now) > 3.0 then
				deadline = now + 3.0
			end
			local secLeft = math.max(0, math.ceil(deadline - now))
			if secLeft ~= lastSec then
				lastSec = secLeft
				Workspace:SetAttribute("STS_PortCountdown", secLeft)
				if _eventRemote then
					_eventRemote:FireAllClients({ Action = "PortTimer", SecondsLeft = secLeft })
				end
			end
			if now >= deadline then
				break
			end
			task.wait(0.25)
		end

		if not _pitstopActive or _pitstopToken ~= myToken then
			return
		end
		_pitstopActive = false

		local sailors = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Parent and not DataStoreProfileService.IsSessionReleased(p) then
				local choice = _decisions[p] or "CASH_OUT" -- AFK default = CASH OUT
				if choice == "CASH_OUT" then
					task.spawn(executeCashOut, p)
				else
					sailors += 1
				end
			end
		end

		PortPitstopService.SetGangplankVisible(false)
		local remaining = if _activeCrewCb then _activeCrewCb() else sailors
		if canSailDeeper and sailors >= 1 and remaining >= 1 then
			onAdvanceSector(sectorNumber + 1)
		else
			onResetToSector1()
		end
	end)
end

function PortPitstopService.IsPitstopActive(): boolean
	return _pitstopActive
end

function PortPitstopService.Init(remotesFolder: Folder)
	if _eventRemote then
		return
	end
	local ev = remotesFolder:FindFirstChild("STS_PortPitstopEvent")
	if not (ev and ev:IsA("RemoteEvent")) then
		local r = Instance.new("RemoteEvent")
		r.Name = "STS_PortPitstopEvent"
		r.Parent = remotesFolder
		ev = r
	end
	_eventRemote = ev :: RemoteEvent

	local rf = remotesFolder:FindFirstChild("STS_PortPitstopAction")
	if not (rf and rf:IsA("RemoteFunction")) then
		local f = Instance.new("RemoteFunction")
		f.Name = "STS_PortPitstopAction"
		f.Parent = remotesFolder
		rf = f
	end
	_actionFunc = rf :: RemoteFunction

	local rateMap: { [Player]: number } = {}
	(_actionFunc :: RemoteFunction).OnServerInvoke = function(player: Player, action: any, arg1: any)
		if type(action) ~= "string" then
			return { Ok = false, Reason = "INVALID_ACTION" }
		end
		local now = os.clock()
		if (now - (rateMap[player] or 0)) < 0.2 then
			return { Ok = false, Reason = "RATE_LIMITED" }
		end
		rateMap[player] = now

		if Workspace:GetAttribute("VS08_VoyagePhase") ~= "PORT_PITSTOP" then
			return { Ok = false, Reason = "PORT_ONLY" }
		end
		if DataStoreProfileService.IsSessionReleased(player) or player:GetAttribute("STS_CashOutPending") == true then
			return { Ok = false, Reason = "SESSION_RELEASED" }
		end

		if action == "BuyUpgrade" then
			local upg = UPGRADES[tostring(arg1)]
			if not upg then
				return { Ok = false, Reason = "UNKNOWN_UPGRADE" }
			end
			if upg.Id == "ReinforcedHull" and Workspace:GetAttribute("STS_RunUpgrade_ReinforcedHull") == true then
				return { Ok = false, Reason = "ALREADY_ACTIVE" }
			end
			if upg.Id == "TrawlLuckCharm" and Workspace:GetAttribute("STS_RunUpgrade_TrawlLuck") == true then
				return { Ok = false, Reason = "ALREADY_ACTIVE" }
			end
			local ok, newCoins = DataStoreProfileService.SpendCoins(player, upg.Cost)
			if not ok then
				return { Ok = false, Reason = "INSUFFICIENT_COINS", NewCoins = newCoins }
			end
			if upg.Id == "HullRepair" then
				HullFloodingService.DrainAmount(40)
			elseif upg.Id == "ReinforcedHull" then
				Workspace:SetAttribute("STS_RunUpgrade_ReinforcedHull", true)
			elseif upg.Id == "TrawlLuckCharm" then
				Workspace:SetAttribute("STS_RunUpgrade_TrawlLuck", true)
			end
			return { Ok = true, UpgradeId = upg.Id, NewCoins = newCoins }
		elseif action == "ChooseDecision" then
			if arg1 ~= "SAIL_DEEPER" and arg1 ~= "CASH_OUT" then
				return { Ok = false, Reason = "INVALID_DECISION" }
			end
			if arg1 == "SAIL_DEEPER" then
				local sec = tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1
				if sec >= 3 then
					return { Ok = false, Reason = "FINAL_SECTOR" }
				end
				local prof = DataStoreProfileService.GetProfile(player)
				local cap = DataStoreProfileService.GetFishInventoryCap(player)
				if #prof.FishInventory > cap then
					return { Ok = false, Reason = "OVERFLOW_SELL_FIRST" }
				end
			end
			_decisions[player] = arg1
			return { Ok = true, Decision = arg1 }
		end
		return { Ok = false, Reason = "UNKNOWN_ACTION" }
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		rateMap[player] = nil
		_decisions[player] = nil
		_bankingInFlight[player] = nil
	end)
end

return PortPitstopService
