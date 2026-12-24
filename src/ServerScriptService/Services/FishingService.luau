--!strict
-- FishingService (V2.2): Server-authoritative Moving-Ship Fishing, Cast/ReelDone Security,
-- Unified ForceCancel, VoyageCatchBag (15/25 VIP), 1-Fish Lifeboat Rescue, Monotonic -Z Stern Trawl, & Glowing Hotspots.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local LiveOpsConfig = require(Shared:WaitForChild("LiveOpsConfig"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local SectorConfig = require(Shared:WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local Arc = require(FishingShared:WaitForChild("Arc"))
local Bar = require(FishingShared:WaitForChild("Bar"))
local FishLook = require(FishingShared:WaitForChild("FishLook"))
local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))

local RoundAwardTracker = require(script.Parent:WaitForChild("RoundAwardTracker"))

local FishingService = {}

type ActiveCast = {
	Token: number,
	Phase: "Charge" | "Cast" | "Wait" | "Bite" | "Reel",
	Power: number,
	LandLocal: Vector3,
	InHotspot: boolean,
	HotspotLuck: number,
	RodId: string,
	ReelSpeed: number,
	SpeciesId: string?,
	WeightKg: number?,
	IsGiant: boolean?,
	Mutation: string?,
	ValueCoins: number?,
	ReelStartedAt: number,
	BiteWaitSec: number,
	Progress: number,
	PerTap: number,
	FishSpeed: number,
	FishRarity: string?,
	PendingRecord: DataStoreProfileService.CaughtFishRecord?,
	TapTimes: { number },
}

type PlayerFishingState = {
	SessionToken: number,
	Active: ActiveCast?,
	VoyageBag: { DataStoreProfileService.CaughtFishRecord },
	RescuedFish: DataStoreProfileService.CaughtFishRecord?,
	LastCatchAt: number,
	LastCastAt: number,
	LastBagReleaseAt: number,
	EventTimes: { number },
	EquippedTool: Tool?,
	HeldFishTool: Tool?,
	HeldFishUid: string?,
}

type HotspotData = {
	Id: string,
	LocalPos: Vector3,
	WorldPos: Vector3,
	Radius: number,
	LuckMult: number,
	Lane: "SAFE" | "RISKY",
}

local _states: { [Player]: PlayerFishingState } = {}
local _hotspots: { HotspotData } = {}
local _hotspotFolder: Folder? = nil
local _actionRemote: RemoteEvent? = nil
local _fxRemote: RemoteEvent? = nil
local _bagSyncRemote: RemoteEvent? = nil
local _currentSector = 1
local _bestTrawlProgressZ = 0
local _nextTrawlThresholdZ = FishingConfig.Bag.SternTrawlIntervalStuds
local _lastTrawlAttrAt = 0
local _rng = Random.new()

local function syncBagAttributesAndClient(player: Player, st: PlayerFishingState)
	if not player.Parent then
		return
	end
	player:SetAttribute("STS_VoyageFishCount", #st.VoyageBag)
	if _bagSyncRemote then
		_bagSyncRemote:FireClient(player, {
			Bag = st.VoyageBag,
			RescuedUid = if st.RescuedFish then st.RescuedFish.Uid else nil,
		})
	end
end

local function ensureState(player: Player): PlayerFishingState
	local st = _states[player]
	if not st then
		st = {
			SessionToken = 0,
			Active = nil,
			VoyageBag = {},
			RescuedFish = nil,
			LastCatchAt = 0,
			LastCastAt = 0,
			LastBagReleaseAt = 0,
			EventTimes = {},
			EquippedTool = nil,
			HeldFishTool = nil,
			HeldFishUid = nil,
		}
		_states[player] = st
		syncBagAttributesAndClient(player, st)
	end
	return st
end

local function getRodAssetsFolder(): Folder?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local fishing = assets and assets:FindFirstChild("Fishing")
	local rods = fishing and fishing:FindFirstChild("Rods")
	return if rods and rods:IsA("Folder") then rods else nil
end

local function clearToolFromPlayer(player: Player, st: PlayerFishingState)
	if st.EquippedTool then
		st.EquippedTool:Destroy()
		st.EquippedTool = nil
	end
	local char = player.Character
	if char then
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 11) == "FishingRod_" then
				ch:Destroy()
			end
		end
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		for _, ch in ipairs(bp:GetChildren()) do
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 11) == "FishingRod_" then
				ch:Destroy()
			end
		end
	end
end

function FishingService.EquipRodTool(player: Player)
	if not player.Parent then
		return
	end
	if player:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local st = ensureState(player)
	clearToolFromPlayer(player, st)

	local prof = DataStoreProfileService.GetProfile(player)
	local rodDef = RodCatalog.Get(prof.EquippedRod)
	local rodsFolder = getRodAssetsFolder()
	local modelName = rodDef.VisualModel or "VantaRod"
	local tpl = if rodsFolder then (rodsFolder:FindFirstChild(modelName) or rodsFolder:FindFirstChild("VantaRod")) else nil

	local tool = Instance.new("Tool")
	tool.Name = "FishingRod_" .. rodDef.Id
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("RodId", rodDef.Id)
	tool:SetAttribute("RodModel", modelName)
	tool:SetAttribute("BobberName", rodDef.Bobber or "VantaFloat")
	tool:SetAttribute("BobberSpin", rodDef.BobberSpin or 0)
	tool:SetAttribute("Phase", "Idle")
	tool:SetAttribute("Mode", "Tap")
	tool:SetAttribute("Progress", 0)
	tool:SetAttribute("PerTap", 0.2)
	tool:SetAttribute("LandOk", false)

	local function boneLocal(handlePart: BasePart, boneName: string): CFrame?
		local bone = handlePart:FindFirstChild(boneName, true)
		if not bone or not bone:IsA("Bone") then
			return nil
		end
		local cf = bone.CFrame
		local p = bone.Parent
		while p and p:IsA("Bone") do
			cf = p.CFrame * cf
			p = p.Parent
		end
		return cf
	end

	local handle: BasePart? = nil
	if tpl and tpl:IsA("Model") then
		local srcPrimary = tpl.PrimaryPart or tpl:FindFirstChildWhichIsA("BasePart")
		if srcPrimary then
			local clonedHandle = srcPrimary:Clone()
			clonedHandle.Name = "Handle"
			clonedHandle.Anchored = false
			clonedHandle.CanCollide = false
			clonedHandle.CanQuery = false
			clonedHandle.CanTouch = false
			clonedHandle.Massless = true
			clonedHandle.Parent = tool
			local grip = boneLocal(clonedHandle, "Grip")
			local at = (if grip then grip.Position else Vector3.zero) + Vector3.new(0, 0, -(rodDef.Hold or 0))
			tool.Grip = CFrame.new(at) * CFrame.Angles(-math.rad(FishingConfig.Rod.Raise), 0, 0)
			handle = clonedHandle
		end
	end

	if not handle then
		local p = Instance.new("Part")
		p.Name = "Handle"
		p.Size = Vector3.new(0.25, 0.25, 4.5)
		p.Color = (rodDef :: any).Color or Color3.fromRGB(160, 120, 75)
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.Parent = tool
	end

	tool.Parent = char
	st.EquippedTool = tool
end

function FishingService.UnequipRodTool(player: Player)
	local st = _states[player]
	if st then
		clearToolFromPlayer(player, st)
	end
end

local function clearHeldFishFromPlayer(player: Player, st: PlayerFishingState)
	if st.HeldFishTool then
		st.HeldFishTool:Destroy()
		st.HeldFishTool = nil
	end
	st.HeldFishUid = nil
	local char = player.Character
	if char then
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 9) == "HeldFish_" then
				ch:Destroy()
			end
		end
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		for _, ch in ipairs(bp:GetChildren()) do
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 9) == "HeldFish_" then
				ch:Destroy()
			end
		end
	end
end

function FishingService.UnequipHeldFish(player: Player)
	local st = _states[player]
	if st then
		clearHeldFishFromPlayer(player, st)
	end
	if player:GetAttribute("VS06_ActiveSlot") == "Fish" then
		player:SetAttribute("VS06_ActiveSlot", "Tool")
	end
end

function FishingService.ForceCancel(player: Player)
	local st = _states[player]
	if not st then
		return
	end
	st.SessionToken += 1
	local hadActive = st.Active ~= nil
	st.Active = nil
	if st.EquippedTool then
		st.EquippedTool:SetAttribute("Phase", "Idle")
		st.EquippedTool:SetAttribute("Progress", 0)
		st.EquippedTool:SetAttribute("LandOk", false)
		st.EquippedTool:SetAttribute("BiteRarity", nil)
	end
	if player:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
		clearToolFromPlayer(player, st)
	end
	if player:GetAttribute("VS06_ActiveSlot") == "Fish" or st.HeldFishTool ~= nil then
		FishingService.UnequipHeldFish(player)
	end
	if hadActive and _fxRemote then
		_fxRemote:FireAllClients({
			Action = "Cancel",
			Player = player,
		})
	end
end

local function isPlayerBusyOrBlocked(player: Player): boolean
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not (char and hum and hum.Health > 0) then
		return true
	end
	if char:GetAttribute("VS01_Ragdolled") == true then
		return true
	end
	if player:GetAttribute("VS02_IsHelmsman") == true then
		return true
	end
	if player:GetAttribute("VS07_InLifeboat") == true then
		return true
	end
	if tostring(player:GetAttribute("VS05_RepairLoop") or "") ~= "" then
		return true
	end
	if Workspace:GetAttribute("VS07_PONRActive") == true then
		return true
	end
	return false
end

local function getActFromProgress(progressPct: number): number
	if progressPct < 17 then
		return 1
	elseif progressPct < 42 then
		return 2
	elseif progressPct < 70 then
		return 3
	end
	return 4
end

local function checkHotspot(worldPos: Vector3): (boolean, number)
	for _, hs in ipairs(_hotspots) do
		local dx = worldPos.X - hs.WorldPos.X
		local dz = worldPos.Z - hs.WorldPos.Z
		if (dx * dx + dz * dz) <= hs.Radius * hs.Radius then
			return true, hs.LuckMult
		end
	end
	return false, 1.0
end

local function rollFishSpecies(player: Player, rodDef: RodCatalog.RodDef, castLuck: number, hotspotLuck: number, isTrawl: boolean?): FishCatalog.FishDef
	local progressPct = tonumber(Workspace:GetAttribute("VS02_ProgressPct")) or 0
	local actIdx = getActFromProgress(progressPct)
	local pool = FishCatalog.GetByPool(actIdx, _currentSector)
	if #pool == 0 then
		pool = FishCatalog.GetAll()
	end

	local mods = LiveOpsConfig.GetActiveModifiers()
	local totalLuck = rodDef.LuckMult * castLuck * hotspotLuck * mods.LuckMult
	if Workspace:GetAttribute("STS_ShipLuckStorm") == true then
		totalLuck *= 1.5
	end

	local weights: { number } = {}
	local totalWeight = 0
	for i, fish in ipairs(pool) do
		if isTrawl and fish.Rarity == "Secret" then
			weights[i] = 0
			continue
		end
		local order = FishCatalog.RarityOrder[fish.Rarity] or 1
		local luckBoost = if order >= 3 then (1 + (totalLuck - 1) * (0.35 * (order - 2))) else 1.0
		local w = math.max(0.01, fish.Chance * luckBoost)
		if isTrawl then
			if fish.Rarity == "Mythic" then
				w *= 0.35
			elseif fish.Rarity == "Legendary" then
				w *= 0.65
			end
		end
		weights[i] = w
		totalWeight += w
	end

	if totalWeight <= 0 then
		return pool[1]
	end
	local pick = _rng:NextNumber(0, totalWeight)
	local acc = 0
	for i, fish in ipairs(pool) do
		acc += weights[i]
		if weights[i] > 0 and pick <= acc then
			return fish
		end
	end
	return pool[1]
end

local function buildFishRecord(fish: FishCatalog.FishDef, sectorId: number, rodMaxWeightKg: number): DataStoreProfileService.CaughtFishRecord
	local mods = LiveOpsConfig.GetActiveModifiers()
	local mutationId: string? = nil
	local isGiant = false

	-- Giant 2x-5x trophy roll (never snaps if rodMaxWeightKg >= fish.WeightMaxKg)
	if FishCatalog.CanRodHoldSpecies(rodMaxWeightKg, fish) and _rng:NextNumber() < 0.04 then
		mutationId = "Giant"
		isGiant = true
	elseif _rng:NextNumber() < (0.08 + mods.MutationBonus) then
		local mutChoices = { "Glowing", "Stormborn", "Abyssal" }
		mutationId = mutChoices[_rng:NextInteger(1, #mutChoices)]
	end

	local baseWeight = _rng:NextNumber(fish.WeightMinKg, fish.WeightMaxKg)
	local mutDef = if mutationId then FishCatalog.Mutations[mutationId] else nil
	local mult = if mutDef then _rng:NextNumber(mutDef.WeightMultRange[1], mutDef.WeightMultRange[2]) else 1.0
	local weightKg = math.floor(baseWeight * mult * 100 + 0.5) / 100

	local sectorDef = SectorConfig.Get(sectorId)
	local valueCoins = FishCatalog.ComputeValue(fish, weightKg, mutationId, sectorDef.CoinMult)

	return {
		Uid = HttpService:GenerateGUID(false),
		SpeciesId = fish.Id,
		WeightKg = weightKg,
		IsGiant = isGiant,
		Mutation = mutationId,
		ValueCoins = valueCoins,
		EventTag = mods.ActiveEventId,
	}
end

local function addToVoyageBag(player: Player, st: PlayerFishingState, record: DataStoreProfileService.CaughtFishRecord): boolean
	table.insert(st.VoyageBag, record)
	RoundAwardTracker.RecordFishCatch(player, record.ValueCoins)
	syncBagAttributesAndClient(player, st)
	return true
end

local function rejectCast(player: Player, reason: string?)
	if _fxRemote then
		_fxRemote:FireClient(player, {
			Action = "Cancel",
			Player = player,
			Reason = reason,
		})
	end
end

local function handleCast(player: Player, power: any, landWorld: any)
	if not (ShipFrame.IsFiniteNum(power) and ShipFrame.IsFiniteVec3(landWorld)) then
		rejectCast(player, nil)
		return
	end
	if player:GetAttribute("VS06_ActiveSlot") ~= "Rod" or isPlayerBusyOrBlocked(player) then
		rejectCast(player, nil)
		return
	end
	local st = ensureState(player)
	if st.Active ~= nil then
		return
	end
	local now = os.clock()
	if now - st.LastCastAt < FishingConfig.Cast.Cooldown then
		rejectCast(player, nil)
		return
	end

	local shipRoot = ShipFrame.GetShipRoot()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (shipRoot and hrp) then
		rejectCast(player, nil)
		return
	end

	local shipLocalPos = shipRoot.CFrame:PointToObjectSpace(hrp.Position)
	if not ShipFrame.IsOnUpperDeck(shipLocalPos) then
		rejectCast(player, "CAST FROM THE UPPER DECK!")
		return
	end

	local shipHorizCF = ShipFrame.GetShipHorizCF(shipRoot)
	local charLocal = shipHorizCF:PointToObjectSpace(hrp.Position)
	local landLocalRaw = shipHorizCF:PointToObjectSpace(landWorld)
	local landLocal = Vector3.new(landLocalRaw.X, 0, landLocalRaw.Z)
	if ShipFrame.IsInsideHull2D(landLocal, 4.0) then
		rejectCast(player, "AIM AT OPEN WATER!")
		return
	end

	local charFlat = Vector3.new(charLocal.X, 0, charLocal.Z)
	local castDist = (landLocal - charFlat).Magnitude
	if castDist > FishingConfig.Cast.MaxDistance + 14 or castDist < 4 then
		rejectCast(player, "CAST OUT OF RANGE!")
		return
	end

	local clampedPower = math.clamp(power, 0, 1)
	local castLuck = 1.0
	for _, rt in ipairs(FishingConfig.Cast.Ratings) do
		if clampedPower >= rt.Min then
			castLuck = rt.Luck
			break
		end
	end

	local prof = DataStoreProfileService.GetProfile(player)
	local rodDef = RodCatalog.Get(prof.EquippedRod)
	local worldLand = shipHorizCF:PointToWorldSpace(landLocal)
	local inHotspot, hotspotLuck = checkHotspot(worldLand)

	st.LastCastAt = now
	st.SessionToken += 1
	local myToken = st.SessionToken

	local waitMin = FishingConfig.Bite.WaitMin * (1 - rodDef.LureSpeed)
	local waitMax = FishingConfig.Bite.WaitMax * (1 - rodDef.LureSpeed)
	local biteWait = _rng:NextNumber(math.max(1.0, waitMin), math.max(1.5, waitMax))

	local castOriginLocal = Vector3.new(charLocal.X, charLocal.Y + 1.5, charLocal.Z)
	local castVelLocal = Arc.launchAt(castOriginLocal, landLocal, FishingConfig.Cast)
	local g = FishingConfig.Cast.Gravity
	local disc = castVelLocal.Y * castVelLocal.Y - 2 * g * (landLocal.Y - castOriginLocal.Y)
	local landT = math.clamp(if disc > 0 then (castVelLocal.Y + math.sqrt(disc)) / g else 0.45, 0.25, 1.4)

	st.Active = {
		Token = myToken,
		Phase = "Cast",
		Power = clampedPower,
		LandLocal = landLocal,
		InHotspot = inHotspot,
		HotspotLuck = hotspotLuck,
		RodId = rodDef.Id,
		ReelSpeed = rodDef.ReelSpeed,
		ReelStartedAt = 0,
		BiteWaitSec = biteWait,
		Progress = 0,
		PerTap = 0.2,
		FishSpeed = 1.0,
		TapTimes = {},
	}

	if st.EquippedTool then
		st.EquippedTool:SetAttribute("Phase", "Cast")
		st.EquippedTool:SetAttribute("LandLocal", landLocal)
		st.EquippedTool:SetAttribute("LandOk", true)
		st.EquippedTool:SetAttribute("CastT0", workspace:GetServerTimeNow())
		st.EquippedTool:SetAttribute("LandT", landT)
		st.EquippedTool:SetAttribute("CastOriginLocal", castOriginLocal)
		st.EquippedTool:SetAttribute("CastVelLocal", castVelLocal)
		st.EquippedTool:SetAttribute("Progress", 0)
		st.EquippedTool:SetAttribute("BiteRarity", nil)
	end

	if _fxRemote then
		_fxRemote:FireAllClients({
			Action = "Cast",
			Player = player,
			Power = clampedPower,
			LandLocal = landLocal,
			InHotspot = inHotspot,
		})
	end

	task.delay(landT, function()
		if not player.Parent or st.SessionToken ~= myToken or not st.Active then
			return
		end
		if st.Active.Phase == "Cast" then
			st.Active.Phase = "Wait"
			if st.EquippedTool then
				st.EquippedTool:SetAttribute("Phase", "Wait")
			end
		end
	end)

	task.delay(landT + biteWait, function()
		if not player.Parent or st.SessionToken ~= myToken or not st.Active then
			return
		end
		if isPlayerBusyOrBlocked(player) or player:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
			FishingService.ForceCancel(player)
			return
		end
		local fishDef = rollFishSpecies(player, rodDef, castLuck, hotspotLuck)
		local record = buildFishRecord(fishDef, _currentSector, rodDef.MaxWeightKg)
		local clicksNeeded = math.max(3, math.ceil(FishingConfig.GetClicks(fishDef.Rarity) / math.max(rodDef.ReelSpeed, 0.5)))
		local perTap = (1 - FishingConfig.Tap.Start) / clicksNeeded

		local active = st.Active :: ActiveCast
		active.Phase = "Bite"
		active.SpeciesId = fishDef.Id
		active.FishSpeed = fishDef.Speed
		active.FishRarity = fishDef.Rarity
		active.PerTap = perTap
		active.PendingRecord = record
		active.Progress = FishingConfig.Tap.Start
		active.TapTimes = {}

		local rarityOrder = FishCatalog.RarityOrder[fishDef.Rarity] or 1
		if st.EquippedTool then
			st.EquippedTool:SetAttribute("Phase", "Bite")
			st.EquippedTool:SetAttribute("Fish", fishDef.Id)
			st.EquippedTool:SetAttribute("FishWeight", record.WeightKg)
			st.EquippedTool:SetAttribute("FishSpeed", fishDef.Speed)
			st.EquippedTool:SetAttribute("FishRarity", fishDef.Rarity)
			st.EquippedTool:SetAttribute("ReelSpeed", rodDef.ReelSpeed)
			st.EquippedTool:SetAttribute("PerTap", perTap)
			st.EquippedTool:SetAttribute("BiteRarity", if rarityOrder >= 5 then fishDef.Rarity else nil)
		end

		if _fxRemote then
			_fxRemote:FireAllClients({
				Action = "BiteAlert",
				Player = player,
				Rarity = fishDef.Rarity,
				LandLocal = active.LandLocal,
			})
		end

		local alertDur = math.max(0.1, FishingConfig.Bite.Alert or 0.6)
		task.delay(alertDur, function()
			if not player.Parent or st.SessionToken ~= myToken or not st.Active then
				return
			end
			if isPlayerBusyOrBlocked(player) or player:GetAttribute("VS06_ActiveSlot") ~= "Rod" then
				FishingService.ForceCancel(player)
				return
			end
			active.Phase = "Reel"
			active.ReelStartedAt = os.clock()

			if st.EquippedTool then
				st.EquippedTool:SetAttribute("Phase", "Reel")
				st.EquippedTool:SetAttribute("Progress", active.Progress)
			end

			if _fxRemote then
				_fxRemote:FireAllClients({
					Action = "Bite",
					Player = player,
					SpeciesId = fishDef.Id,
					Rarity = fishDef.Rarity,
					FishSpeed = fishDef.Speed,
					ReelSpeed = rodDef.ReelSpeed,
					LandLocal = active.LandLocal,
				})
			end
		end)
	end)
end

function FishingService.RescueTopFishForLifeboat(player: Player): DataStoreProfileService.CaughtFishRecord?
	local st = _states[player]
	if not st or #st.VoyageBag == 0 then
		return nil
	end
	local bestIdx = 1
	local bestVal = -1
	for i, rec in ipairs(st.VoyageBag) do
		if rec.ValueCoins > bestVal then
			bestVal = rec.ValueCoins
			bestIdx = i
		end
	end
	local top = st.VoyageBag[bestIdx]
	st.RescuedFish = top
	syncBagAttributesAndClient(player, st)
	return top
end

function FishingService.GetVoyageFishForSettlement(player: Player, outcome: "HARBOR_ARRIVAL" | "PARTIAL_SAVE" | "SHIP_LOST"): { DataStoreProfileService.CaughtFishRecord }
	local st = _states[player]
	if not st then
		return {}
	end
	if outcome == "HARBOR_ARRIVAL" then
		return table.clone(st.VoyageBag)
	elseif outcome == "PARTIAL_SAVE" then
		if st.RescuedFish then
			return { st.RescuedFish }
		end
		return {}
	else
		return {}
	end
end

function FishingService.ClearVoyageBag(player: Player)
	local st = _states[player]
	if not st then
		return
	end
	table.clear(st.VoyageBag)
	st.RescuedFish = nil
	FishingService.UnequipHeldFish(player)
	syncBagAttributesAndClient(player, st)
end

function FishingService.EquipHeldFish(player: Player, uid: string)
	if type(uid) ~= "string" or uid == "" then
		return
	end
	if isPlayerBusyOrBlocked(player) then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local st = ensureState(player)
	local targetRec: DataStoreProfileService.CaughtFishRecord? = nil
	for _, rec in ipairs(st.VoyageBag) do
		if rec.Uid == uid then
			targetRec = rec
			break
		end
	end
	if not targetRec then
		local prof = DataStoreProfileService.GetProfile(player)
		for _, rec in ipairs(prof.FishInventory) do
			if rec.Uid == uid then
				targetRec = rec
				break
			end
		end
	end
	if not targetRec then
		return
	end
	local fishDef = FishCatalog.Get(targetRec.SpeciesId)
	if not fishDef then
		return
	end

	FishingService.ForceCancel(player)
	clearToolFromPlayer(player, st)
	clearHeldFishFromPlayer(player, st)

	player:SetAttribute("VS06_ActiveSlot", "Fish")

	local tool = Instance.new("Tool")
	tool.Name = "HeldFish_" .. fishDef.Id
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = string.format("%.2f kg", targetRec.WeightKg)
	tool:SetAttribute("FishUid", targetRec.Uid)
	tool:SetAttribute("SpeciesId", fishDef.Id)
	tool:SetAttribute("FishWeight", targetRec.WeightKg)
	tool:SetAttribute("IsGiant", targetRec.IsGiant == true)
	tool:SetAttribute("Rarity", fishDef.Rarity)
	tool:AddTag("VantaFishHeld")

	local handle = FishLook.make(fishDef.Id, fishDef.Color, targetRec.WeightKg, FishLook.getAssetsFolder())
	handle.Name = "Handle"
	handle.Anchored = false
	handle.Massless = true
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	for _, d in ipairs(handle:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	handle.Parent = tool
	tool.Grip = CFrame.Angles(0, math.rad(90), 0)

	tool.Parent = char
	st.HeldFishTool = tool
	st.HeldFishUid = targetRec.Uid
end

local function isSternInHotspotOrRisky(shipHorizCF: CFrame): boolean
	local _, _, _, _, laneName = RouteCourse.GetBounds(shipHorizCF.Position.Z, shipHorizCF.Position.X)
	if laneName == "RISKY" then
		return true
	end
	local sternPos = shipHorizCF:PointToWorldSpace(Vector3.new(0, 0, 42))
	for _, hs in ipairs(_hotspots) do
		local r = hs.Radius + 12
		local dx = sternPos.X - hs.WorldPos.X
		local dz = sternPos.Z - hs.WorldPos.Z
		if (dx * dx + dz * dz) <= r * r then
			return true
		end
	end
	return false
end

-- Captain's Stern Trawl Net: monotonic -Z progress every 700 studs while Helmsman holds Helm
function FishingService.StepSternTrawl(shipHorizCF: CFrame)
	local progressZ = -shipHorizCF.Position.Z
	if progressZ <= _bestTrawlProgressZ then
		return
	end
	_bestTrawlProgressZ = progressZ

	local interval = FishingConfig.Bag.SternTrawlIntervalStuds
	local inBonus = isSternInHotspotOrRisky(shipHorizCF)
	local now = os.clock()
	if now - _lastTrawlAttrAt >= 0.25 or _bestTrawlProgressZ >= _nextTrawlThresholdZ then
		_lastTrawlAttrAt = now
		local pct = math.clamp(math.floor(((_bestTrawlProgressZ % interval) / interval) * 100 + 0.5), 0, 100)
		Workspace:SetAttribute("STS_TrawlProgressPct", pct)
		Workspace:SetAttribute("STS_TrawlLuckBoost", inBonus)
	end

	if _bestTrawlProgressZ < _nextTrawlThresholdZ then
		return
	end

	local helmsman: Player? = nil
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("VS02_IsHelmsman") == true
			and player:GetAttribute("VS07_InLifeboat") ~= true
			and not DataStoreProfileService.IsSessionReleased(player)
		then
			helmsman = player
			break
		end
	end

	while _bestTrawlProgressZ >= _nextTrawlThresholdZ do
		_nextTrawlThresholdZ += interval
		if not helmsman then
			continue
		end
		local st = ensureState(helmsman)
		local prof = DataStoreProfileService.GetProfile(helmsman)
		local rodDef = RodCatalog.Get(prof.EquippedRod)
		local sectorDef = SectorConfig.Get(_currentSector)
		local hotspotLuck = if inBonus then 1.5 else 1.0
		if Workspace:GetAttribute("STS_RunUpgrade_TrawlLuck") == true then
			hotspotLuck *= 1.25
		end
		local fishDef = rollFishSpecies(helmsman, rodDef, 1.0, hotspotLuck, true)
		local record = buildFishRecord(fishDef, _currentSector, rodDef.MaxWeightKg)
		addToVoyageBag(helmsman, st, record)

		if _fxRemote then
			_fxRemote:FireClient(helmsman, {
				Action = "TrawlCatch",
				Record = record,
				DisplayName = fishDef.DisplayName,
				Rarity = fishDef.Rarity,
				WeightKg = record.WeightKg,
				SectorName = sectorDef.Name,
				Boosted = inBonus,
			})
		end

		local nonHelmsmen: { Player } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= helmsman
				and p:GetAttribute("VS07_InLifeboat") ~= true
				and not DataStoreProfileService.IsSessionReleased(p)
			then
				table.insert(nonHelmsmen, p)
			end
		end
		if #nonHelmsmen >= 1 then
			for _, p in ipairs(nonHelmsmen) do
				DataStoreProfileService.AddCoinsBuffered(p, 15)
				if _fxRemote then
					_fxRemote:FireClient(p, {
						Action = "TrawlCrewAssist",
						Coins = 15,
					})
				end
			end
		end
	end
end

local function clearHotspots()
	table.clear(_hotspots)
	if _hotspotFolder then
		_hotspotFolder:ClearAllChildren()
	end
end

local function isClearOfHazards(pos: Vector3, minDist: number): boolean
	local ocRef = Workspace:FindFirstChild("OceanReference")
	if not ocRef then
		return true
	end
	local minDistSq = minDist * minDist
	for _, folderName in ipairs({ "Reefs", "SeaMines" }) do
		local sub = ocRef:FindFirstChild(folderName)
		if sub then
			for _, child in ipairs(sub:GetChildren()) do
				local p: Vector3? = nil
				if child:IsA("BasePart") then
					p = child.Position
				elseif child:IsA("Model") then
					p = child:GetPivot().Position
				end
				if p then
					local dx = pos.X - p.X
					local dz = pos.Z - p.Z
					if (dx * dx + dz * dz) < minDistSq then
						return false
					end
				end
			end
		end
	end
	return true
end

function FishingService.SpawnHotspotsForVoyage(sectorNumber: number?)
	_currentSector = SectorConfig.Get(sectorNumber).Id
	clearHotspots()

	local folder = _hotspotFolder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "FishingHotspots"
		folder.Parent = Workspace
		_hotspotFolder = folder
	end

	local cfg = FishingConfig.Hotspots
	local safeTarget = _rng:NextInteger(cfg.SafeCount[1], cfg.SafeCount[2])
	local riskyTarget = _rng:NextInteger(cfg.RiskyCount[1], cfg.RiskyCount[2])

	local function trySpawn(lane: "SAFE" | "RISKY", idx: number)
		for _ = 1, 20 do
			local z = -_rng:NextNumber(2150, 3650)
			local x = if lane == "RISKY"
				then _rng:NextNumber(-145, -68)
				else _rng:NextNumber(72, 220)
			local _, minX, maxX, _, boundLane = RouteCourse.GetBounds(z, x)
			if boundLane ~= lane or x < (minX + 12) or x > (maxX - 12) then
				continue
			end
			local worldPos = Vector3.new(x, ShipConfig.OceanY, z)
			if isClearOfHazards(worldPos, cfg.MinHazardClearanceStuds) then
				local id = string.format("Hotspot_%s_%d", lane, idx)
				local ring = Instance.new("Part")
				ring.Name = id
				ring.Shape = Enum.PartType.Cylinder
				ring.Size = Vector3.new(0.4, cfg.Radius * 2, cfg.Radius * 2)
				ring.CFrame = CFrame.new(worldPos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
				ring.Anchored = true
				ring.CanCollide = false
				ring.CanQuery = false
				ring.CanTouch = false
				ring.Material = Enum.Material.Neon
				local laneColor = if lane == "RISKY" then Color3.fromRGB(0, 240, 255) else Color3.fromRGB(110, 255, 175)
				ring.Color = laneColor
				ring.Transparency = 0.68
				ring:SetAttribute("Radius", cfg.Radius)
				ring:SetAttribute("Lane", lane)

				local upAtt = Instance.new("Attachment")
				upAtt.Name = "BubbleOrigin"
				upAtt.CFrame = CFrame.Angles(0, 0, math.rad(-90))
				upAtt.Parent = ring

				local bubbles = Instance.new("ParticleEmitter")
				bubbles.Name = "HotspotBubbles"
				bubbles.Color = ColorSequence.new(laneColor)
				bubbles.Rate = 14
				bubbles.Speed = NumberRange.new(4, 9)
				bubbles.Lifetime = NumberRange.new(1.0, 1.6)
				bubbles.SpreadAngle = Vector2.new(35, 35)
				bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.1) })
				bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
				bubbles.Parent = upAtt

				local ptLight = Instance.new("PointLight")
				ptLight.Name = "HotspotGlow"
				ptLight.Color = laneColor
				ptLight.Range = 28
				ptLight.Brightness = 1.6
				ptLight.Parent = ring

				ring.Parent = folder

				table.insert(_hotspots, {
					Id = id,
					LocalPos = Vector3.zero,
					WorldPos = worldPos,
					Radius = cfg.Radius,
					LuckMult = cfg.LuckMult,
					Lane = lane,
				})
				return
			end
		end
	end

	for i = 1, safeTarget do
		trySpawn("SAFE", i)
	end
	for i = 1, riskyTarget do
		trySpawn("RISKY", i)
	end

	local hsExport = {}
	for _, hs in ipairs(_hotspots) do
		table.insert(hsExport, {
			Id = hs.Id,
			X = math.floor(hs.WorldPos.X * 10 + 0.5) / 10,
			Z = math.floor(hs.WorldPos.Z * 10 + 0.5) / 10,
			Radius = hs.Radius,
			Lane = hs.Lane,
		})
	end
	ReplicatedStorage:SetAttribute("STS_ActiveHotspotsJson", HttpService:JSONEncode(hsExport))
end

function FishingService.ResetForVoyage(sectorNumber: number?)
	_bestTrawlProgressZ = 0
	_nextTrawlThresholdZ = FishingConfig.Bag.SternTrawlIntervalStuds
	_lastTrawlAttrAt = 0
	Workspace:SetAttribute("STS_TrawlProgressPct", 0)
	Workspace:SetAttribute("STS_TrawlLuckBoost", false)
	for _, p in ipairs(Players:GetPlayers()) do
		FishingService.ForceCancel(p)
		if (sectorNumber or 1) <= 1 then
			FishingService.ClearVoyageBag(p)
		end
	end
	FishingService.SpawnHotspotsForVoyage(sectorNumber)
end

function FishingService.Init(remotesFolder: Folder)
	if _actionRemote then
		return
	end
	local function getRemote(name: string): RemoteEvent
		local ex = remotesFolder:FindFirstChild(name)
		if ex and ex:IsA("RemoteEvent") then
			return ex
		end
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotesFolder
		return r
	end

	local actionEv = getRemote("STS_FishingAction")
	_actionRemote = actionEv
	_fxRemote = getRemote("STS_FishingFX")
	_bagSyncRemote = getRemote("STS_VoyageBagSync")

	local econFunc = remotesFolder:FindFirstChild("STS_PortEconomyAction")
	if not (econFunc and econFunc:IsA("RemoteFunction")) then
		local rf = Instance.new("RemoteFunction")
		rf.Name = "STS_PortEconomyAction"
		rf.Parent = remotesFolder
		econFunc = rf
	end
	local econTimes: { [Player]: { number } } = {}
	local econHeavyAt: { [Player]: number } = {}
	(econFunc :: RemoteFunction).OnServerInvoke = function(player: Player, action: any, arg1: any)
		if type(action) ~= "string" then
			return { Ok = false, Reason = "INVALID_ACTION" }
		end
		local now = os.clock()
		local list = econTimes[player] or {}
		local pruned: { number } = {}
		for _, t in ipairs(list) do
			if now - t < 1.0 then
				table.insert(pruned, t)
			end
		end
		if #pruned >= 10 then
			econTimes[player] = pruned
			return { Ok = false, Reason = "RATE_LIMITED" }
		end
		table.insert(pruned, now)
		econTimes[player] = pruned

		if DataStoreProfileService.IsSessionReleased(player) then
			return { Ok = false, Reason = "SESSION_RELEASED" }
		end

		local isLobbyPlace = (game.PlaceId == PlaceConfig.LobbyPlaceId)
		local isPortPhase = Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP"
		if (action == "SellFish" or action == "SellAllFish" or action == "BuyRod") and not isLobbyPlace and not isPortPhase then
			return { Ok = false, Reason = "PORT_ONLY" }
		end

		if action == "SellFish" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local res = DataStoreProfileService.SellFish(player, arg1)
			if res.Ok then
				local stHeld = _states[player]
				if stHeld and stHeld.HeldFishUid == arg1 then
					FishingService.UnequipHeldFish(player)
				end
				if res.SoldFish and #res.SoldFish > 0 and _fxRemote then
					_fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
				end
			end
			return res
		elseif action == "SellAllFish" then
			if (now - (econHeavyAt[player] or 0)) < 0.15 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local maxOrder = if type(arg1) == "number" then arg1 else nil
			local res = DataStoreProfileService.SellAllFish(player, maxOrder)
			if res.Ok then
				local stHeld = _states[player]
				if stHeld and stHeld.HeldFishUid then
					local stillExists = false
					for _, rec in ipairs(stHeld.VoyageBag) do
						if rec.Uid == stHeld.HeldFishUid then
							stillExists = true
							break
						end
					end
					if not stillExists then
						local prof = DataStoreProfileService.GetProfile(player)
						for _, rec in ipairs(prof.FishInventory) do
							if rec.Uid == stHeld.HeldFishUid then
								stillExists = true
								break
							end
						end
					end
					if not stillExists then
						FishingService.UnequipHeldFish(player)
					end
				end
				if res.SoldFish and #res.SoldFish > 0 and _fxRemote then
					_fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
				end
			end
			return res
		elseif action == "ToggleFavorite" then
			local stFav = ensureState(player)
			for _, rec in ipairs(stFav.VoyageBag) do
				if rec.Uid == arg1 then
					local nextLocked = not (rec.Locked == true)
					rec.Locked = if nextLocked then true else nil
					syncBagAttributesAndClient(player, stFav)
					return { Ok = true, Locked = nextLocked, Uid = arg1 }
				end
			end
			return DataStoreProfileService.ToggleFavorite(player, arg1)
		elseif action == "BuyRod" then
			if (now - (econHeavyAt[player] or 0)) < 0.15 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local res = DataStoreProfileService.BuyRod(player, arg1)
			if res.Ok and player:GetAttribute("VS06_ActiveSlot") == "Rod" then
				FishingService.ForceCancel(player)
				FishingService.EquipRodTool(player)
			end
			return res
		elseif action == "EquipRod" then
			local res = DataStoreProfileService.EquipRod(player, arg1)
			if res.Ok and player:GetAttribute("VS06_ActiveSlot") == "Rod" then
				FishingService.ForceCancel(player)
				FishingService.EquipRodTool(player)
			end
			return res
		end
		return { Ok = false, Reason = "UNKNOWN_ACTION" }
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		econTimes[player] = nil
		econHeavyAt[player] = nil
	end)

	actionEv.OnServerEvent:Connect(function(player: Player, action: any, arg1: any, arg2: any)
		if type(action) ~= "string" then
			return
		end
		local stRate = ensureState(player)
		local nowRate = os.clock()
		local prunedEvents: { number } = {}
		for _, t in ipairs(stRate.EventTimes) do
			if nowRate - t < 1.0 then
				table.insert(prunedEvents, t)
			end
		end
		stRate.EventTimes = prunedEvents
		if #stRate.EventTimes >= 25 then
			return
		end
		table.insert(stRate.EventTimes, nowRate)

		if action == "Charge" then
			local st = _states[player]
			if st and not st.Active and player:GetAttribute("VS06_ActiveSlot") == "Rod" and not isPlayerBusyOrBlocked(player) then
				if st.EquippedTool then
					st.EquippedTool:SetAttribute("Phase", "Charge")
					st.EquippedTool:SetAttribute("ChargeT0", workspace:GetServerTimeNow())
				end
			end
		elseif action == "Cast" then
			handleCast(player, arg1, arg2)
		elseif action == "Tap" then
			local st = _states[player]
			if not st or not st.Active or st.Active.Phase ~= "Reel" then
				return
			end
			local active = st.Active
			local now = os.clock()
			local pruned: { number } = {}
			for _, t in ipairs(active.TapTimes) do
				if now - t < 1.0 then
					table.insert(pruned, t)
				end
			end
			active.TapTimes = pruned
			if #active.TapTimes >= FishingConfig.Tap.MaxPerSecond then
				return
			end
			table.insert(active.TapTimes, now)
			active.Progress = math.clamp(active.Progress + active.PerTap, 0, 1)
			if st.EquippedTool then
				st.EquippedTool:SetAttribute("Progress", active.Progress)
			end
			if active.Progress >= 1.0 then
				local fishDef = FishCatalog.Get(active.SpeciesId)
				local record = active.PendingRecord
				if fishDef and record then
					local prof = DataStoreProfileService.GetProfile(player)
					local isNew = prof.FishBestiary[fishDef.Id] == nil
					local oddsNum = math.max(2, math.floor(100 / math.max(fishDef.Chance, 0.05)))
					st.LastCatchAt = now
					st.Active = nil
					if st.EquippedTool then
						st.EquippedTool:SetAttribute("Phase", "Idle")
						st.EquippedTool:SetAttribute("Progress", 0)
						st.EquippedTool:SetAttribute("BiteRarity", nil)
					end
					local added = addToVoyageBag(player, st, record)
					if _fxRemote then
						_fxRemote:FireAllClients({
							Action = "Caught",
							Player = player,
							Record = record,
							SpeciesId = fishDef.Id,
							Rarity = fishDef.Rarity,
							Fish = {
								Name = fishDef.DisplayName,
								Id = fishDef.Id,
								Rarity = fishDef.Rarity,
								Weight = record.WeightKg,
								Value = record.ValueCoins,
								New = isNew,
								Odds = oddsNum,
							},
							LandLocal = active.LandLocal,
							AddedToBag = added,
						})
						if FishingConfig.ShouldAnnounceServerWide(fishDef.Rarity) then
							_fxRemote:FireAllClients({
								Action = "SecretAnnounce",
								PlayerName = player.DisplayName,
								SpeciesId = fishDef.Id,
								SpeciesName = fishDef.DisplayName,
								WeightKg = record.WeightKg,
								ValueCoins = record.ValueCoins,
								Rarity = fishDef.Rarity,
							})
						end
					end
				else
					FishingService.ForceCancel(player)
				end
			end
		elseif action == "Cancel" or action == "Stop" then
			FishingService.ForceCancel(player)
		elseif action == "HoldFish" and type(arg1) == "string" then
			FishingService.EquipHeldFish(player, arg1)
		elseif action == "StoreFish" then
			FishingService.UnequipHeldFish(player)
		end
	end)

	local function bindPlayer(player: Player)
		ensureState(player)
		player.CharacterRemoving:Connect(function()
			FishingService.ForceCancel(player)
			FishingService.UnequipRodTool(player)
			FishingService.UnequipHeldFish(player)
		end)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
			if hum then
				hum.Died:Connect(function()
					FishingService.ForceCancel(player)
				end)
			end
			if player:GetAttribute("VS06_ActiveSlot") == "Rod" then
				task.defer(FishingService.EquipRodTool, player)
			end
		end)
	end

	Players.PlayerAdded:Connect(bindPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		bindPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		FishingService.ForceCancel(player)
		_states[player] = nil
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		for player, st in pairs(_states) do
			local active = st.Active
			if active and active.Phase == "Reel" then
				active.Progress -= FishingConfig.Tap.Drain * active.FishSpeed * dt
				local order = FishCatalog.RarityOrder[active.FishRarity :: any] or 1
				if order <= 2 then
					active.Progress = math.max(active.Progress, 0.05)
				elseif active.Progress <= 0 then
					st.Active = nil
					if st.EquippedTool then
						st.EquippedTool:SetAttribute("Phase", "Idle")
						st.EquippedTool:SetAttribute("Progress", 0)
						st.EquippedTool:SetAttribute("BiteRarity", nil)
					end
					if _fxRemote then
						_fxRemote:FireAllClients({
							Action = "Lost",
							Player = player,
						})
					end
					continue
				end
				if st.EquippedTool then
					st.EquippedTool:SetAttribute("Progress", active.Progress)
				end
			end
		end
	end)
end

return FishingService
