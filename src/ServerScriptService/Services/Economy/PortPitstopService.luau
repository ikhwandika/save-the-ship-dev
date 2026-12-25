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
local Core = Shared:WaitForChild("Core")
local Net = require(Core:WaitForChild("Net"))

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local StateSchema = require(Core:WaitForChild("StateSchema"))
local VoyageStateMachine = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("VoyageStateMachine"))
local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))
local FishingService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("FishingService"))
local HullFloodingService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("HullFloodingService"))
local ShipPhysicsRagdollService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipPhysicsRagdollService"))
local MatchSessionService = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("MatchSessionService"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))
local RouteCourse = require(Shared:WaitForChild("Config"):WaitForChild("RouteCourse"))
local SectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))

local PORT_COUNTDOWN_SEC = 45

local PortPitstopService = {}

local _eventRemote: RemoteEvent? = nil
local _actionFunc: RemoteFunction? = nil
local _dockModel: Instance? = nil
local _gangplank: BasePart? = nil
local _activePropsFolder: Folder? = nil
local _boundPrompts: { [ProximityPrompt]: boolean } = {}

local _pitstopActive = false
local _pitstopToken = 0
local _decisions: { [Player]: "SAIL_DEEPER" | "CASH_OUT" } = {}
local _bankingInFlight: { [Player]: boolean } = {}
local _cashOutTeleporting: { [Player]: boolean } = {}
local _cashOutTeleportFailed: { [Player]: boolean } = {}
local _cashOutBankRetrying: { [Player]: boolean } = {}
local _bankFailed: { [Player]: { Sector: number, TxId: string, Coins: number, XP: number, Diff: string } } = {}
local _upgradeInFlight: { [string]: boolean } = {}

local UPGRADES = {
	HullRepair = { Id = "HullRepair", Name = "Hull Repair (+40% HP)", Cost = 120 },
	ReinforcedHull = { Id = "ReinforcedHull", Name = "Reinforced Hull (+25% MaxHP)", Cost = 220 },
}

function PortPitstopService.SetGangplankVisible(visible: boolean)
	if _gangplank and _gangplank.Parent then
		_gangplank.Transparency = if visible then 0 else 1
		_gangplank.CanCollide = visible
		_gangplank.CanQuery = visible
	end
end

function PortPitstopService.ResetRunUpgrades()
	Workspace:SetAttribute("STS_RunUpgrade_ReinforcedHull", false)
end

local function findDockModel(): Instance?
	local gp = Workspace:FindFirstChild("Gameplay")
	local direct = gp and gp:FindFirstChild("PortPitstopDock")
	if direct then
		return direct
	end
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	local mwDirect = mw and mw:FindFirstChild("PortPitstopDock")
	if mwDirect then
		return mwDirect
	end
	local tagged = CollectionService:GetTagged("STS_PortDock")
	return tagged[1]
end

local function bindStationPrompt(dock: Instance, stationName: string, tagName: string, onTrigger: (Player) -> ())
	local target: Instance? = dock:FindFirstChild(stationName, true)
	if not target then
		for _, inst in ipairs(CollectionService:GetTagged(tagName)) do
			if inst:IsDescendantOf(dock) then
				target = inst
				break
			end
		end
	end
	if not target then
		warn(string.format("[PortPitstopService] Missing station '%s' (tag '%s') inside PortPitstopDock", stationName, tagName))
		return
	end
	local pr = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not pr then
		warn(string.format("[PortPitstopService] Missing ProximityPrompt inside station '%s'", target:GetFullName()))
		return
	end
	if not _boundPrompts[pr] then
		_boundPrompts[pr] = true
		pr.Triggered:Connect(onTrigger)
	end
end

function PortPitstopService.GetDockSpawnCFrame(): CFrame?
	local dock = _dockModel or findDockModel()
	if not dock then
		return nil
	end
	local anchor = dock:FindFirstChild("Anchor_DockSpawn", true)
	if anchor then
		if anchor:IsA("Attachment") then
			return anchor.WorldCFrame
		elseif anchor:IsA("BasePart") then
			return anchor.CFrame
		end
	end
	if dock:IsA("Model") then
		return dock:GetPivot()
	end
	return nil
end

function PortPitstopService.EnsureBuilt()
	local dock = findDockModel()
	if not dock then
		warn("[PortPitstopService] Missing Workspace.MaritimeWorld.PortPitstopDock (tag 'STS_PortDock') — Studio template required.")
		return
	end
	_dockModel = dock

	local gp = dock:FindFirstChild("PortGangplank", true)
	if gp and gp:IsA("BasePart") then
		_gangplank = gp
	else
		warn("[PortPitstopService] Missing PortGangplank inside PortPitstopDock.")
	end

	local function isPromptAllowed(player: Player): boolean
		if not _pitstopActive or Workspace:GetAttribute("VS08_VoyagePhase") ~= "PORT_PITSTOP" then
			return false
		end
		if DataStoreProfileService.IsSessionReleased(player) or player:GetAttribute("STS_CashOutPending") == true then
			return false
		end
		return true
	end

	bindStationPrompt(dock, "FishMerchantStand", "VantaSell", function(player: Player)
		if _eventRemote and isPromptAllowed(player) then
			_eventRemote:FireClient(player, { Action = "OpenMerchant" })
		end
	end)
	bindStationPrompt(dock, "RodShopStand", "STS_RodShop", function(player: Player)
		if _eventRemote and isPromptAllowed(player) then
			_eventRemote:FireClient(player, { Action = "OpenRodShop" })
		end
	end)
	bindStationPrompt(dock, "RunUpgradeBoard", "STS_UpgradeBoard", function(player: Player)
		if _eventRemote and isPromptAllowed(player) then
			_eventRemote:FireClient(player, { Action = "OpenUpgrades" })
		end
	end)
	bindStationPrompt(dock, "SailDeeperGate", "STS_SailDeeperGate", function(player: Player)
		if _eventRemote and isPromptAllowed(player) then
			_eventRemote:FireClient(player, { Action = "OpenDecision", Sector = Workspace:GetAttribute("STS_CurrentSector") or 1 })
		end
	end)
end

-- 3-Layer Zero-Rebuild Biome Swap for AdvanceSector (Sectors 1 -> 2 -> 3)
function PortPitstopService.ApplySectorBiome(sectorNumber: number)
	local sec = SectorConfig.Get(sectorNumber)
	local gp = Workspace:FindFirstChild("Gameplay")
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	local presets = (gp and gp:FindFirstChild("LightingPresets")) or (mw and mw:FindFirstChild("LightingPresets"))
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

local _cashOutInFlight: { [Player]: boolean } = {}

local function returnPlayerToDeck(player: Player)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if player.Parent and char and hrp then
		hrp.Anchored = false
		hrp.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(ShipPhysicsRagdollService.GetDeckSpawnCFrame(1))
	end
end

local function recoverFailedCashOut(player: Player, sessionWasReleased: boolean)
	_cashOutInFlight[player] = nil
	_cashOutTeleporting[player] = nil
	_cashOutTeleportFailed[player] = nil
	_cashOutBankRetrying[player] = nil
	if player.Parent then
		if sessionWasReleased then
			DataStoreProfileService.ReacquireSession(player)
		end
		player:SetAttribute("STS_CashOutPending", false)
		VoyageStateMachine.SetCashOutPending(player, false)
		returnPlayerToDeck(player)
		if _eventRemote then
			_eventRemote:FireClient(player, { Action = "CashOutFailed" })
		end
	end
end

local function executeCashOut(player: Player)
	_cashOutInFlight[player] = true
	_cashOutBankRetrying[player] = true
	VoyageStateMachine.SetCashOutPending(player, true)
	player:SetAttribute("STS_CashOutPending", true)
	local waitStart = os.clock()
	while _bankingInFlight[player] and (os.clock() - waitStart) < 8.0 do
		task.wait(0.05)
	end
	local failedBank = _bankFailed[player]
	if failedBank then
		local retryFish = FishingService.GetVoyageFishForSettlement(player, "HARBOR_ARRIVAL")
		local uidSet: { [string]: boolean } = {}
		for _, rec in ipairs(retryFish) do
			uidSet[rec.Uid] = true
		end
		local rCallOk, rOk = pcall(function()
			return DataStoreProfileService.BankSectorAndAward(player, failedBank.TxId, {
				Coins = failedBank.Coins,
				XP = failedBank.XP,
				IsWin = true,
				ModeName = failedBank.Diff,
				VoyageFish = retryFish,
				SectorReached = failedBank.Sector,
			})
		end)
		_cashOutBankRetrying[player] = nil
		if rCallOk and rOk then
			_bankFailed[player] = nil
			FishingService.ClearVoyageBagByUids(player, uidSet)
		else
			warn(string.format("[PortPitstopService] Bank retry failed before Cash-Out for %s; aborting teleport to protect Lock 1B haul.", player.Name))
			recoverFailedCashOut(player, false)
			return
		end
	else
		_cashOutBankRetrying[player] = nil
	end
	local released = DataStoreProfileService.ReleaseSession(player)
	if not released then
		warn(string.format("[PortPitstopService] ReleaseSession returned false for %s; aborting teleport.", player.Name))
		recoverFailedCashOut(player, false)
		return
	end
	if _eventRemote then
		_eventRemote:FireClient(player, { Action = "CashOutConfirmed" })
	end
	if RunService:IsStudio() then
		MatchSessionService.ClearPlayerSession(player)
		print(string.format("[PortPitstopService] Studio Cash-Out confirmed for %s (session released, skipping TeleportAsync to %d).", player.Name, PlaceConfig.LobbyPlaceId))
		task.delay(0.25, function()
			_cashOutInFlight[player] = nil
			_cashOutTeleporting[player] = nil
			_cashOutTeleportFailed[player] = nil
			if player.Parent then
				DataStoreProfileService.ReacquireSession(player)
				player:SetAttribute("STS_CashOutPending", false)
				VoyageStateMachine.SetCashOutPending(player, false)
				returnPlayerToDeck(player)
			end
		end)
		return
	end
	_cashOutTeleporting[player] = true
	local tpOk = false
	for attempt = 1, PlaceConfig.TeleportMaxRetries do
		_cashOutTeleportFailed[player] = nil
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
	_cashOutTeleporting[player] = nil
	if tpOk and not _cashOutTeleportFailed[player] then
		MatchSessionService.ClearPlayerSession(player)
	elseif player.Parent then
		recoverFailedCashOut(player, true)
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
	VoyageStateMachine.SetPhase("PORT_PITSTOP")

	local roundTxId = string.format("sector_%d_%s", sectorNumber, HttpService:GenerateGUID(false))
	local survived: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Parent and not DataStoreProfileService.IsSessionReleased(p) then
			table.insert(survived, p)
		end
	end
	local bossBounty = tonumber(Workspace:GetAttribute("VS06_BossBountyTotal")) or 0
	local summary = RoundAwardTracker.BuildSummary(roundTxId, sectorNumber, "HARBOR_ARRIVAL", survived, salvageScore, bossBounty, 0, 0)

	local mySector = sectorNumber
	for _, p in ipairs(survived) do
		_bankFailed[p] = nil
		_bankingInFlight[p] = true
		task.spawn(function()
			local coinMult = MonetizationService.GetPlayerCoinMultiplier(p)
			local xpMult = MonetizationService.GetPlayerXPMultiplier(p)
			local finalCoins = math.floor(summary.CoinsEarned * coinMult + 0.5)
			local finalXP = math.floor(summary.XPEarned * xpMult + 0.5)
			local activeDiff = tostring(Workspace:GetAttribute("VS06_Difficulty") or "Normal")
			local voyageFish = FishingService.GetVoyageFishForSettlement(p, "HARBOR_ARRIVAL")
			local bankedUidSet: { [string]: boolean } = {}
			for _, rec in ipairs(voyageFish) do
				bankedUidSet[rec.Uid] = true
			end
			local callOk, ok = pcall(function()
				return DataStoreProfileService.BankSectorAndAward(p, summary.RoundTxId, {
					Coins = finalCoins,
					XP = finalXP,
					IsWin = true,
					ModeName = activeDiff,
					VoyageFish = voyageFish,
					SectorReached = mySector,
				})
			end)
			_bankingInFlight[p] = nil
			if callOk and ok then
				FishingService.ClearVoyageBagByUids(p, bankedUidSet)
			else
				_bankFailed[p] = {
					Sector = mySector,
					TxId = summary.RoundTxId,
					Coins = finalCoins,
					XP = finalXP,
					Diff = activeDiff,
				}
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
					_cashOutInFlight[p] = true
					_cashOutBankRetrying[p] = true
					task.spawn(executeCashOut, p)
				else
					sailors += 1
				end
			end
		end

		PortPitstopService.SetGangplankVisible(false)
		-- Drain all in-flight sector banking & Cash-Out bank retries before starting next sector/reset.
		local bankDrainStart = os.clock()
		while (next(_bankingInFlight) ~= nil or next(_cashOutBankRetrying) ~= nil) and (os.clock() - bankDrainStart) < 9.0 do
			task.wait(0.05)
		end
		local remaining = VoyageStateMachine.GetActiveCrewCount()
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

function PortPitstopService.IsCashOutInFlight(player: Player): boolean
	return _cashOutInFlight[player] == true
end

function PortPitstopService.IsBankingInFlight(player: Player): boolean
	return _bankingInFlight[player] == true
end

function PortPitstopService.ShouldPreserveVoyageBag(player: Player): boolean
	return _cashOutInFlight[player] == true or _bankingInFlight[player] == true or _bankFailed[player] ~= nil
end

function PortPitstopService.Init(_remotesFolder: Folder?)
	if _eventRemote then
		return
	end
	_eventRemote = Net.GetEvent(Net.Events.STS_PortPitstopEvent)
	_actionFunc = Net.GetFunction(Net.Functions.STS_PortPitstopAction)
	MatchSessionService.AddBankingCheckCallback(PortPitstopService.IsBankingInFlight)
	TeleportService.TeleportInitFailed:Connect(function(player: Player)
		if _cashOutTeleporting[player] then
			_cashOutTeleportFailed[player] = true
		elseif _cashOutInFlight[player] then
			recoverFailedCashOut(player, true)
		end
	end)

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

		if not _pitstopActive or Workspace:GetAttribute("VS08_VoyagePhase") ~= "PORT_PITSTOP" then
			return { Ok = false, Status = StateSchema.PortPurchaseStatus.INVALID_PHASE, Reason = "PORT_ONLY" }
		end
		if DataStoreProfileService.IsSessionReleased(player) or player:GetAttribute("STS_CashOutPending") == true then
			return { Ok = false, Status = StateSchema.PortPurchaseStatus.IN_FLIGHT, Reason = "SESSION_RELEASED" }
		end

		if action == "BuyUpgrade" then
			local upg = UPGRADES[tostring(arg1)]
			if not upg then
				return { Ok = false, Status = StateSchema.PortPurchaseStatus.INVALID_ITEM, Reason = "UNKNOWN_UPGRADE" }
			end
			if upg.Id == "ReinforcedHull" and Workspace:GetAttribute("STS_RunUpgrade_ReinforcedHull") == true then
				return { Ok = false, Status = StateSchema.PortPurchaseStatus.ALREADY_OWNED, Reason = "ALREADY_ACTIVE" }
			end
			if upg.Id == "HullRepair" and HullFloodingService.GetWaterLevel() <= 0.5 then
				return { Ok = false, Status = StateSchema.PortPurchaseStatus.MAX_LEVEL, Reason = "HULL_ALREADY_DRY" }
			end
			local sec = math.max(1, math.floor(tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1))
			if sec >= 3 then
				return { Ok = false, Status = StateSchema.PortPurchaseStatus.INVALID_PHASE, Reason = "FINAL_SECTOR" }
			end
			local scaledCost = upg.Cost * sec
			if _upgradeInFlight[upg.Id] then
				return { Ok = false, Status = StateSchema.PortPurchaseStatus.IN_FLIGHT, Reason = "UPGRADE_IN_FLIGHT" }
			end
			_upgradeInFlight[upg.Id] = true
			local spendCallOk, ok, newCoins = pcall(DataStoreProfileService.SpendCoins, player, scaledCost)
			_upgradeInFlight[upg.Id] = nil
			if not spendCallOk or not ok then
				local currentCoins = if spendCallOk then (tonumber(newCoins) or 0) else 0
				local missing = math.max(1, scaledCost - currentCoins)
				return {
					Ok = false,
					Status = if spendCallOk then StateSchema.PortPurchaseStatus.INSUFFICIENT_FUNDS else StateSchema.PortPurchaseStatus.IN_FLIGHT,
					Reason = if spendCallOk then "INSUFFICIENT_COINS" else "SPEND_ERROR",
					NewCoins = currentCoins,
					MissingCoins = if spendCallOk then missing else nil,
				}
			end
			if upg.Id == "HullRepair" then
				HullFloodingService.DrainAmount(40)
			elseif upg.Id == "ReinforcedHull" then
				Workspace:SetAttribute("STS_RunUpgrade_ReinforcedHull", true)
			end
			return {
				Ok = true,
				Status = StateSchema.PortPurchaseStatus.OK,
				UpgradeId = upg.Id,
				NewCoins = newCoins,
			}
		elseif action == "ChooseDecision" then
			if arg1 ~= "SAIL_DEEPER" and arg1 ~= "CASH_OUT" then
				return { Ok = false, Reason = "INVALID_DECISION" }
			end
			if arg1 == "SAIL_DEEPER" then
				local sec = tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1
				if sec >= 3 then
					return { Ok = false, Reason = "FINAL_SECTOR" }
				end
				if _bankingInFlight[player] then
					local waitStart = os.clock()
					while _bankingInFlight[player] and (os.clock() - waitStart) < 4.0 do
						task.wait(0.05)
					end
					if _bankingInFlight[player] then
						return { Ok = false, Reason = "BANKING_IN_PROGRESS" }
					end
				end
				local failedBank = _bankFailed[player]
				if failedBank then
					_bankingInFlight[player] = true
					local retryFish = FishingService.GetVoyageFishForSettlement(player, "HARBOR_ARRIVAL")
					local uidSet: { [string]: boolean } = {}
					for _, rec in ipairs(retryFish) do
						uidSet[rec.Uid] = true
					end
					local rCallOk, rOk = pcall(function()
						return DataStoreProfileService.BankSectorAndAward(player, failedBank.TxId, {
							Coins = failedBank.Coins,
							XP = failedBank.XP,
							IsWin = true,
							ModeName = failedBank.Diff,
							VoyageFish = retryFish,
							SectorReached = failedBank.Sector,
						})
					end)
					_bankingInFlight[player] = nil
					if rCallOk and rOk then
						_bankFailed[player] = nil
						FishingService.ClearVoyageBagByUids(player, uidSet)
					else
						return { Ok = false, Reason = "BANK_FAILED_RETRY" }
					end
					if not _pitstopActive or Workspace:GetAttribute("VS08_VoyagePhase") ~= "PORT_PITSTOP" then
						return { Ok = false, Status = StateSchema.PortPurchaseStatus.INVALID_PHASE, Reason = "PORT_ONLY" }
					end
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

	PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		rateMap[player] = nil
		_decisions[player] = nil
		_bankingInFlight[player] = nil
		_cashOutInFlight[player] = nil
		_cashOutTeleporting[player] = nil
		_cashOutTeleportFailed[player] = nil
		_cashOutBankRetrying[player] = nil
		_bankFailed[player] = nil
	end)

	PortPitstopService.EnsureBuilt()
end

return PortPitstopService
