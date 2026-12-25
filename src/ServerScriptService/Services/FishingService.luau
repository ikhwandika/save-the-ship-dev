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
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local FishingEconomyService = require(ServerShared:WaitForChild("FishingEconomyService"))
local LiveOpsConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiveOpsConfig"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))
local RodCatalog = require(Shared:WaitForChild("Config"):WaitForChild("RodCatalog"))
local RouteCourse = require(Shared:WaitForChild("Config"):WaitForChild("RouteCourse"))
local SectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))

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
	Name: string,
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
local _rng = Random.new()
local _shipInZone = false
local _shipZoneName = ""
local _zoneTensionCb: ((number) -> ())? = nil

function FishingService.SetZoneTensionCallback(cb: ((number) -> ())?)
	_zoneTensionCb = cb
end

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
		st.EquippedTool:SetAttribute("ChargeT0", nil)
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
	local shipRoot = ShipFrame.GetShipRoot()
	if shipRoot then
		local sx, sz = shipRoot.Position.X, shipRoot.Position.Z
		for _, hs in ipairs(_hotspots) do
			local dx = sx - hs.WorldPos.X
			local dz = sz - hs.WorldPos.Z
			local r = hs.Radius + 24
			if (dx * dx + dz * dz) <= r * r then
				return true, hs.LuckMult
			end
		end
	end
	return false, 1.0
end

local function rollFishSpecies(player: Player, rodDef: RodCatalog.RodDef, castLuck: number, hotspotLuck: number): FishCatalog.FishDef
	local progressPct = tonumber(Workspace:GetAttribute("VS02_ProgressPct")) or 0
	local stormStage = tonumber(Workspace:GetAttribute("STS_StormStage")) or 1
	local actIdx = if stormStage >= 3 then 4 else getActFromProgress(progressPct)
	local pool = FishCatalog.GetByPool(actIdx, _currentSector)
	if #pool == 0 then
		pool = FishCatalog.GetAll()
	end

	local mods = LiveOpsConfig.GetActiveModifiers()
	local totalLuck = rodDef.LuckMult * castLuck * hotspotLuck * mods.LuckMult
	if stormStage == 2 then
		totalLuck *= 1.25
	elseif stormStage >= 3 then
		totalLuck *= 1.50
	end
	if Workspace:GetAttribute("STS_ShipLuckStorm") == true then
		totalLuck *= 1.5
	end

	local weights: { number } = {}
	local totalWeight = 0
	for i, fish in ipairs(pool) do
		local order = FishCatalog.RarityOrder[fish.Rarity] or 1
		local luckBoost = if order >= 3 then (1 + (totalLuck - 1) * (0.35 * (order - 2))) else 1.0
		local w = math.max(0.01, fish.Chance * luckBoost)
		if stormStage >= 3 and (fish.Rarity == "Mythic" or fish.Rarity == "Secret") then
			w *= 2.0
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
	local st = _states[player]
	if st and st.Active == nil and st.EquippedTool then
		st.EquippedTool:SetAttribute("Phase", "Idle")
		st.EquippedTool:SetAttribute("ChargeT0", nil)
	end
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
	local chargeT0 = if st.EquippedTool then st.EquippedTool:GetAttribute("ChargeT0") else nil
	if typeof(chargeT0) ~= "number" then
		rejectCast(player, nil)
		return
	end
	if st.EquippedTool then
		st.EquippedTool:SetAttribute("ChargeT0", nil)
	end
	local elapsed = math.max(0, workspace:GetServerTimeNow() - chargeT0)
	local fillTime = FishingConfig.Cast.FillTime or 1.15
	local lo, hi = Arc.meterRange(math.max(0, elapsed - 0.30), elapsed + 0.30, fillTime)
	clampedPower = math.clamp(clampedPower, lo, hi)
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

	local tool = FishingEconomyService.BuildHeldFishTool(targetRec.Uid, targetRec.SpeciesId, targetRec.WeightKg, targetRec.IsGiant == true)
	if not tool then
		return
	end
	player:SetAttribute("VS06_ActiveSlot", "Fish")
	tool.Parent = char
	st.HeldFishTool = tool
	st.HeldFishUid = targetRec.Uid
end

local function clearHotspots()
	table.clear(_hotspots)
	if _hotspotFolder then
		_hotspotFolder:ClearAllChildren()
	end
	_shipInZone = false
	_shipZoneName = ""
	Workspace:SetAttribute("STS_ShipInFishingZone", false)
	Workspace:SetAttribute("STS_ActiveFishingZoneName", "")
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

	type ZoneSpec = {
		Id: string,
		Name: string,
		X: number,
		Z: number,
		Radius: number,
		LuckMult: number,
		Lane: "SAFE" | "RISKY",
		Color: Color3,
	}
	local zoneSpecs: { ZoneSpec } = {}

	local gp = Workspace:FindFirstChild("Gameplay")
	local markers = if gp then gp:FindFirstChild("Markers") else nil
	local zoneMarkers = if markers then markers:FindFirstChild("FishingZones") else nil
	if zoneMarkers then
		local parts: { BasePart } = {}
		for _, child in ipairs(zoneMarkers:GetChildren()) do
			if child:IsA("BasePart") then
				child.Transparency = 1
				table.insert(parts, child)
			end
		end
		table.sort(parts, function(a, b)
			return a.Name < b.Name
		end)
		for _, marker in ipairs(parts) do
			local rawLane = tostring(marker:GetAttribute("Lane") or "SAFE")
			local lane: "SAFE" | "RISKY" = if rawLane == "RISKY" then "RISKY" else "SAFE"
			local radius = tonumber(marker:GetAttribute("Radius")) or 55
			local luck = tonumber(marker:GetAttribute("LuckMult")) or 1.25
			local zoneName = tostring(marker:GetAttribute("ZoneName") or marker.Name)
			table.insert(zoneSpecs, {
				Id = marker.Name,
				Name = zoneName,
				X = marker.Position.X,
				Z = marker.Position.Z,
				Radius = radius,
				LuckMult = luck,
				Lane = lane,
				Color = marker.Color,
			})
		end
	end

	if #zoneSpecs == 0 then
		warn("[FishingService] Missing Workspace.Gameplay.Markers.FishingZones; using default channel coordinates.")
		zoneSpecs = {
			{ Id = "Zone_1_CoastalReef", Name = "COASTAL REEF (+25% LUCK)", X = -48, Z = -1500, Radius = 55, LuckMult = 1.25, Lane = "SAFE", Color = Color3.fromRGB(95, 245, 195) },
			{ Id = "Zone_2A_SafeCove", Name = "SAFE COVE (+35% LUCK)", X = 125, Z = -3400, Radius = 55, LuckMult = 1.35, Lane = "SAFE", Color = Color3.fromRGB(110, 255, 175) },
			{ Id = "Zone_2B_AbyssalFork", Name = "ABYSSAL FORK (+75% LUCK)", X = -96, Z = -3400, Radius = 55, LuckMult = 1.75, Lane = "RISKY", Color = Color3.fromRGB(0, 235, 255) },
			{ Id = "Zone_3_StormAbyss", Name = "STORM ABYSS (+100% LUCK)", X = -25, Z = -5280, Radius = 55, LuckMult = 2.00, Lane = "RISKY", Color = Color3.fromRGB(190, 110, 255) },
		}
	end

	for _, spec in ipairs(zoneSpecs) do
		local worldPos = Vector3.new(spec.X, ShipConfig.OceanY, spec.Z)

		local ring = Instance.new("Part")
		ring.Name = spec.Id
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.4, spec.Radius * 2, spec.Radius * 2)
		ring.CFrame = CFrame.new(worldPos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Material = Enum.Material.Neon
		ring.Color = spec.Color
		ring.Transparency = 0.68
		ring:SetAttribute("Radius", spec.Radius)
		ring:SetAttribute("Lane", spec.Lane)
		ring:SetAttribute("ZoneName", spec.Name)
		ring:SetAttribute("LuckMult", spec.LuckMult)

		local upAtt = Instance.new("Attachment")
		upAtt.Name = "BubbleOrigin"
		upAtt.CFrame = CFrame.Angles(0, 0, math.rad(-90))
		upAtt.Parent = ring

		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Name = "HotspotBubbles"
		bubbles.Color = ColorSequence.new(spec.Color)
		bubbles.Rate = 18
		bubbles.Speed = NumberRange.new(5, 10)
		bubbles.Lifetime = NumberRange.new(1.1, 1.8)
		bubbles.SpreadAngle = Vector2.new(40, 40)
		bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.15) })
		bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		bubbles.Parent = upAtt

		local ptLight = Instance.new("PointLight")
		ptLight.Name = "HotspotGlow"
		ptLight.Color = spec.Color
		ptLight.Range = 42
		ptLight.Brightness = 1.8
		ptLight.Parent = ring

		local beacon = Instance.new("Part")
		beacon.Name = spec.Id .. "_Beacon"
		beacon.Shape = Enum.PartType.Cylinder
		beacon.Size = Vector3.new(90, 8, 8)
		beacon.CFrame = CFrame.new(worldPos + Vector3.new(0, 45, 0)) * CFrame.Angles(0, 0, math.rad(90))
		beacon.Anchored = true
		beacon.CanCollide = false
		beacon.CanQuery = false
		beacon.CanTouch = false
		beacon.CastShadow = false
		beacon.Material = Enum.Material.Neon
		beacon.Color = spec.Color
		beacon.Transparency = 0.86
		beacon.Parent = ring

		ring.Parent = folder

		table.insert(_hotspots, {
			Id = spec.Id,
			Name = spec.Name,
			LocalPos = Vector3.zero,
			WorldPos = worldPos,
			Radius = spec.Radius,
			LuckMult = spec.LuckMult,
			Lane = spec.Lane,
		})
	end

	local hsExport = {}
	for _, hs in ipairs(_hotspots) do
		table.insert(hsExport, {
			Id = hs.Id,
			Name = hs.Name,
			X = math.floor(hs.WorldPos.X * 10 + 0.5) / 10,
			Z = math.floor(hs.WorldPos.Z * 10 + 0.5) / 10,
			Radius = hs.Radius,
			Lane = hs.Lane,
			LuckMult = hs.LuckMult,
		})
	end
	ReplicatedStorage:SetAttribute("STS_ActiveHotspotsJson", HttpService:JSONEncode(hsExport))
end

function FishingService.StepShipZone(shipRoot: BasePart?)
	local inZone = false
	local zoneName = ""
	if shipRoot and shipRoot.Parent then
		local sx, sz = shipRoot.Position.X, shipRoot.Position.Z
		for _, hs in ipairs(_hotspots) do
			local dx = sx - hs.WorldPos.X
			local dz = sz - hs.WorldPos.Z
			local r = hs.Radius + 24
			if (dx * dx + dz * dz) <= r * r then
				inZone = true
				zoneName = hs.Name
				break
			end
		end
	end

	if inZone ~= _shipInZone or zoneName ~= _shipZoneName then
		local entered = inZone and not _shipInZone
		_shipInZone = inZone
		_shipZoneName = zoneName
		Workspace:SetAttribute("STS_ShipInFishingZone", inZone)
		Workspace:SetAttribute("STS_ActiveFishingZoneName", zoneName)
		if entered then
			local rem = ReplicatedStorage:FindFirstChild("Remotes")
			local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
			if alertEv and alertEv:IsA("RemoteEvent") then
				alertEv:FireAllClients({
					Action = "Banner",
					Kind = "Clear",
					Text = "FISHING ZONE: " .. zoneName .. " â€” STOP & PRESS [3] TO FISH!",
					Duration = 3.5,
				})
			end
		end
	end
end

function FishingService.ResetForVoyage(sectorNumber: number?)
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
	local actionEv = Net.GetEvent(Net.Events.STS_FishingAction)
	_actionRemote = actionEv
	_fxRemote = Net.GetEvent(Net.Events.STS_FishingFX)
	_bagSyncRemote = Net.GetEvent(Net.Events.STS_VoyageBagSync)

	FishingEconomyService.BindEconomyRemote(remotesFolder, {
		IsPortOrLobby = function(): boolean
			local phase = Workspace:GetAttribute("VS08_VoyagePhase")
			return (game.PlaceId == PlaceConfig.LobbyPlaceId) or (phase == "PORT_PITSTOP") or (phase == "ARRIVED")
		end,
		OnToggleVoyageFavorite = function(player: Player, uid: string)
			local stFav = ensureState(player)
			for _, rec in ipairs(stFav.VoyageBag) do
				if rec.Uid == uid then
					local nextLocked = not (rec.Locked == true)
					rec.Locked = if nextLocked then true else nil
					syncBagAttributesAndClient(player, stFav)
					return { Ok = true, Locked = nextLocked, Uid = uid }
				end
			end
			return nil
		end,
		OnAfterSell = function(player: Player, res: any, action: string, arg1: any)
			local stHeld = _states[player]
			if stHeld and stHeld.HeldFishUid then
				if action == "SellFish" and stHeld.HeldFishUid == arg1 then
					FishingService.UnequipHeldFish(player)
				elseif action == "SellAllFish" then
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
			end
			if res.SoldFish and #res.SoldFish > 0 and _fxRemote then
				_fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
			end
		end,
		OnAfterBuyOrEquipRod = function(player: Player)
			if player:GetAttribute("VS06_ActiveSlot") == "Rod" then
				FishingService.ForceCancel(player)
				FishingService.EquipRodTool(player)
			end
		end,
	})

	actionEv.OnServerEvent:Connect(function(player: Player, action: any, arg1: any, arg2: any)
		if type(action) ~= "string" then
			return
		end
		if DataStoreProfileService.IsSessionReleased(player) then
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
			if player:GetAttribute("VS06_ActiveSlot") ~= "Rod" or isPlayerBusyOrBlocked(player) then
				FishingService.ForceCancel(player)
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
				if player:GetAttribute("VS06_ActiveSlot") ~= "Rod" or isPlayerBusyOrBlocked(player) then
					FishingService.ForceCancel(player)
					continue
				end
				active.Progress -= FishingConfig.Tap.Drain * FishingConfig.GetFury(active.FishRarity) * dt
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
