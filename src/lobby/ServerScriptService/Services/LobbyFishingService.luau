--!strict
-- LobbyFishingService (MP-5): Lobby 10-second tutorial fishing pond (all tiers rollable,
-- 1:10 weight for Uncommon+), HoldFish showcase, FishMerchant / RodShopStand stations,
-- and ForceCancel on Berth entry / launch / teleport.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local FishingEconomyService = require(ServerShared:WaitForChild("FishingEconomyService"))
local LiveOpsConfig = require(Shared:WaitForChild("LiveOpsConfig"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))

local Arc = require(FishingShared:WaitForChild("Arc"))
local Bar = require(FishingShared:WaitForChild("Bar"))
local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))

local LobbyFishingService = {}

type ActiveCast = {
	SessionToken: number,
	RodId: string,
	Phase: "Cast" | "Bite" | "Reel",
	LandWorld: Vector3,
	CastPower: number,
	SpeciesId: string,
	FishSpeed: number,
	FishRarity: string,
	PerTap: number,
	Progress: number,
	TapTimes: { number },
	PendingRecord: DataStoreProfileService.CaughtFishRecord?,
}

type PlayerLobbyState = {
	SessionToken: number,
	Active: ActiveCast?,
	EquippedTool: Tool?,
	HeldFishTool: Tool?,
	LastCastAt: number,
	LastCatchAt: number,
	EventTimes: { number },
}

local _states: { [Player]: PlayerLobbyState } = {}
local _fxRemote: RemoteEvent? = nil
local _shopEvent: RemoteEvent? = nil
local _boundPrompts: { [ProximityPrompt]: boolean } = {}
local _rng = Random.new()

local function ensureState(player: Player): PlayerLobbyState
	local st = _states[player]
	if not st then
		st = {
			SessionToken = 0,
			Active = nil,
			EquippedTool = nil,
			HeldFishTool = nil,
			LastCastAt = 0,
			LastCatchAt = 0,
			EventTimes = {},
		}
		_states[player] = st
	end
	return st
end

local function clearHeldFish(player: Player)
	local st = _states[player]
	if st and st.HeldFishTool then
		local old = st.HeldFishTool
		st.HeldFishTool = nil
		if old.Parent then
			old:Destroy()
		end
	end
	local char = player.Character
	if char then
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and string.sub(ch.Name, 1, 9) == "HeldFish_" then
				ch:Destroy()
			end
		end
	end
end

local function clearRodTool(player: Player, st: PlayerLobbyState)
	if st.EquippedTool then
		local old = st.EquippedTool
		st.EquippedTool = nil
		if old.Parent then
			old:Destroy()
		end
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

local function getRodAssetsFolder(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local fishing = if assets then assets:FindFirstChild("Fishing") else nil
	return if fishing then fishing:FindFirstChild("Rods") else nil
end

local function equipRodTool(player: Player)
	if not player.Parent then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local st = ensureState(player)
	clearHeldFish(player)
	clearRodTool(player, st)

	local prof = DataStoreProfileService.GetProfile(player)
	local rodDef = RodCatalog.Get(prof.EquippedRod)
	local rodsFolder = getRodAssetsFolder()
	local modelName = rodDef.VisualModel or "VantaRod"
	local tpl = if rodsFolder then (rodsFolder:FindFirstChild(modelName) or rodsFolder:FindFirstChild("VantaRod")) else nil

	local tool = Instance.new("Tool")
	tool.Name = "FishingRod_" .. rodDef.Id
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:AddTag("VantaRod")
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

function LobbyFishingService.ForceCancel(player: Player)
	local st = _states[player]
	if not st then
		return
	end
	st.SessionToken += 1
	local hadActive = st.Active ~= nil
	st.Active = nil
	clearRodTool(player, st)
	clearHeldFish(player)
	if hadActive and _fxRemote then
		_fxRemote:FireAllClients({
			Action = "Cancel",
			Player = player,
		})
	end
end

local function equipHeldFish(player: Player, uid: string)
	if type(uid) ~= "string" or uid == "" then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local st = ensureState(player)
	LobbyFishingService.ForceCancel(player)

	local prof = DataStoreProfileService.GetProfile(player)
	local targetRec: DataStoreProfileService.CaughtFishRecord? = nil
	for _, rec in ipairs(prof.FishInventory) do
		if rec.Uid == uid then
			targetRec = rec
			break
		end
	end
	if not targetRec then
		return
	end

	local tool = FishingEconomyService.BuildHeldFishTool(targetRec.Uid, targetRec.SpeciesId, targetRec.WeightKg, targetRec.IsGiant == true)
	if not tool then
		return
	end
	tool.Parent = char
	st.HeldFishTool = tool
end

local function isInLobbyPondWater(worldPos: Vector3): boolean
	for _, inst in ipairs(CollectionService:GetTagged("FishingWater")) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
			local localPos = inst.CFrame:PointToObjectSpace(worldPos)
			local halfX = inst.Size.X * 0.5 + 4.0
			local halfZ = inst.Size.Z * 0.5 + 4.0
			if math.abs(localPos.X) <= halfX and math.abs(localPos.Z) <= halfZ and math.abs(localPos.Y) <= 12.0 then
				return true
			end
		end
	end
	return false
end

local function rollLobbyFishSpecies(rodDef: RodCatalog.RodDef, castLuck: number): FishCatalog.FishDef
	local pool = FishCatalog.GetAll()
	local mods = LiveOpsConfig.GetActiveModifiers()
	local totalLuck = rodDef.LuckMult * castLuck * mods.LuckMult

	local weights: { number } = {}
	local totalWeight = 0
	for i, fish in ipairs(pool) do
		local order = FishCatalog.RarityOrder[fish.Rarity] or 1
		local luckBoost = if order >= 3 then (1 + (totalLuck - 1) * (0.35 * (order - 2))) else 1.0
		-- Lobby 1:10 high-tier rule: Uncommon+ (Order >= 2) get 0.10x weight vs Sea
		local lobbyScale = if order >= 2 then 0.10 else 1.0
		local w = math.max(0.001, fish.Chance * luckBoost * lobbyScale)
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

local function buildLobbyFishRecord(fish: FishCatalog.FishDef, rodMaxWeightKg: number): DataStoreProfileService.CaughtFishRecord
	local mods = LiveOpsConfig.GetActiveModifiers()
	local mutationId: string? = nil
	local isGiant = false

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
	local valueCoins = math.max(5, FishCatalog.ComputeValue(fish, weightKg, mutationId, 0.6))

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

local function rejectCast(player: Player)
	local st = _states[player]
	if st and st.Active == nil and st.EquippedTool then
		st.EquippedTool:SetAttribute("Phase", "Idle")
	end
	if _fxRemote then
		_fxRemote:FireClient(player, { Action = "Cancel", Player = player })
	end
end

local function cancelActiveCast(player: Player)
	local st = _states[player]
	if not st then
		return
	end
	st.SessionToken += 1
	st.Active = nil
	if st.EquippedTool then
		st.EquippedTool:SetAttribute("Phase", "Idle")
		st.EquippedTool:SetAttribute("Progress", 0)
		st.EquippedTool:SetAttribute("BiteRarity", nil)
	end
end

local function handleCast(player: Player, power: any, landWorld: any)
	if not (ShipFrame.IsFiniteNum(power) and ShipFrame.IsFiniteVec3(landWorld)) then
		rejectCast(player)
		return
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not (char and hum and hum.Health > 0 and hrp) then
		rejectCast(player)
		return
	end
	local st = ensureState(player)
	if st.Active ~= nil or not (st.EquippedTool and st.EquippedTool.Parent == char) then
		return
	end
	local now = os.clock()
	if (now - st.LastCastAt) < 0.4 or (now - st.LastCatchAt) < 1.0 then
		rejectCast(player)
		return
	end
	if not isInLobbyPondWater(landWorld) then
		rejectCast(player)
		return
	end
	if (landWorld - hrp.Position).Magnitude > (FishingConfig.Cast.MaxDistance + 18) then
		rejectCast(player)
		return
	end

	st.LastCastAt = now
	st.SessionToken += 1
	local myToken = st.SessionToken

	if player:GetAttribute("STS_InBerth") == true or player:GetAttribute("STS_Launching") == true then
		rejectCast(player)
		return
	end
	local prof = DataStoreProfileService.GetProfile(player)
	local rodDef = RodCatalog.Get(prof.EquippedRod)
	local castPower = math.clamp(power, 0, 1)
	local castLuck = 1.0
	for _, rt in ipairs(FishingConfig.Cast.Ratings) do
		if castPower >= rt.Min then
			castLuck = rt.Luck
			break
		end
	end

	local castOrigin = hrp.Position + Vector3.new(0, 1.5, 0)
	local castVel = Arc.launchAt(castOrigin, landWorld, FishingConfig.Cast)
	local g = FishingConfig.Cast.Gravity
	local disc = castVel.Y * castVel.Y - 2 * g * (landWorld.Y - castOrigin.Y)
	local landT = math.clamp(if disc > 0 then (castVel.Y + math.sqrt(disc)) / g else 0.45, 0.25, 1.4)
	local waitMin = FishingConfig.Bite.WaitMin * (1 - rodDef.LureSpeed)
	local waitMax = FishingConfig.Bite.WaitMax * (1 - rodDef.LureSpeed)
	local biteWait = _rng:NextNumber(math.max(1.8, waitMin * 1.25), math.max(3.2, waitMax * 1.25))

	st.Active = {
		SessionToken = myToken,
		RodId = rodDef.Id,
		Phase = "Cast",
		LandWorld = landWorld,
		CastPower = castPower,
		SpeciesId = "",
		FishSpeed = 1,
		FishRarity = "Common",
		PerTap = 0.2,
		Progress = 0,
		TapTimes = {},
		PendingRecord = nil,
	}

	st.EquippedTool:SetAttribute("Phase", "Cast")
	st.EquippedTool:SetAttribute("Power", castPower)
	st.EquippedTool:SetAttribute("LandOk", true)
	st.EquippedTool:SetAttribute("Aim", landWorld)
	st.EquippedTool:SetAttribute("LandLocal", landWorld)
	st.EquippedTool:SetAttribute("CastT0", Workspace:GetServerTimeNow())
	st.EquippedTool:SetAttribute("LandT", landT)
	st.EquippedTool:SetAttribute("CastOriginLocal", castOrigin)
	st.EquippedTool:SetAttribute("CastVelLocal", castVel)
	st.EquippedTool:SetAttribute("Progress", 0)
	st.EquippedTool:SetAttribute("BiteRarity", nil)

	if _fxRemote then
		_fxRemote:FireAllClients({
			Action = "Cast",
			Player = player,
			Power = castPower,
			LandWorld = landWorld,
			LandLocal = landWorld,
			FromPos = hrp.Position,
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
		if not player.Parent or st.SessionToken ~= myToken or not st.Active or not st.EquippedTool then
			return
		end
		local fishDef = rollLobbyFishSpecies(rodDef, castLuck)
		local record = buildLobbyFishRecord(fishDef, rodDef.MaxWeightKg)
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
		st.EquippedTool:SetAttribute("Phase", "Bite")
		st.EquippedTool:SetAttribute("Fish", fishDef.Id)
		st.EquippedTool:SetAttribute("FishWeight", record.WeightKg)
		st.EquippedTool:SetAttribute("FishSpeed", fishDef.Speed)
		st.EquippedTool:SetAttribute("FishRarity", fishDef.Rarity)
		st.EquippedTool:SetAttribute("ReelSpeed", rodDef.ReelSpeed)
		st.EquippedTool:SetAttribute("PerTap", perTap)
		st.EquippedTool:SetAttribute("BiteRarity", if rarityOrder >= 5 then fishDef.Rarity else nil)

		if _fxRemote then
			_fxRemote:FireAllClients({
				Action = "BiteAlert",
				Player = player,
				Rarity = fishDef.Rarity,
				LandWorld = active.LandWorld,
				LandLocal = active.LandWorld,
			})
		end

		local alertDur = math.max(0.1, FishingConfig.Bite.Alert or 0.6)
		task.delay(alertDur, function()
			if not player.Parent or st.SessionToken ~= myToken or not st.Active or not st.EquippedTool then
				return
			end
			active.Phase = "Reel"
			st.EquippedTool:SetAttribute("Phase", "Reel")
			st.EquippedTool:SetAttribute("Progress", active.Progress)

			task.spawn(function()
				while player.Parent and st.SessionToken == myToken and st.Active and st.Active.Phase == "Reel" do
					local dtTick = task.wait(0.1)
					if not player.Parent or st.SessionToken ~= myToken or not st.Active or st.Active.Phase ~= "Reel" then
						break
					end
					local fury = FishingConfig.GetFury(active.FishRarity)
					local slip = (FishingConfig.Tap.Drain or 0.03) * fury * dtTick
					active.Progress = math.clamp(active.Progress - slip, 0, 1)
					local safeOrder = FishCatalog.RarityOrder[FishingConfig.Tap.SafeUpTo :: any] or 2
					local fishOrder = FishCatalog.RarityOrder[active.FishRarity :: any] or 1
					if fishOrder <= safeOrder then
						active.Progress = math.max(active.Progress, 0.05)
					end
					if st.EquippedTool then
						st.EquippedTool:SetAttribute("Progress", active.Progress)
					end
					if active.Progress <= 0 then
						cancelActiveCast(player)
						if _fxRemote then
							_fxRemote:FireClient(player, { Action = "Lost", Player = player })
						end
						break
					end
				end
			end)
		end)
	end)
end

local function bindStationPrompt(stations: Instance, stationName: string, tagName: string, onTrigger: (Player) -> ())
	local target: Instance? = stations:FindFirstChild(stationName, true)
	if not target then
		for _, inst in ipairs(CollectionService:GetTagged(tagName)) do
			if inst:IsDescendantOf(stations) then
				target = inst
				break
			end
		end
	end
	if not target then
		warn(string.format("[LobbyFishingService] Missing station '%s' (tag '%s') inside LobbyFishingStations", stationName, tagName))
		return
	end
	local pr = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not pr then
		warn(string.format("[LobbyFishingService] Missing ProximityPrompt inside '%s'", target:GetFullName()))
		return
	end
	if not _boundPrompts[pr] then
		_boundPrompts[pr] = true
		pr.Triggered:Connect(onTrigger)
	end
end

local function bindStations()
	local stations = Workspace:FindFirstChild("LobbyFishingStations")
	if not stations then
		warn("[LobbyFishingService] Missing Workspace.LobbyFishingStations — Studio template required.")
		return
	end
	bindStationPrompt(stations, "LobbyFishMerchantStand", "VantaSell", function(p)
		if _shopEvent then
			_shopEvent:FireClient(p, { Action = "OpenMerchant" })
		end
	end)
	bindStationPrompt(stations, "LobbyRodShopStand", "STS_RodShop", function(p)
		if _shopEvent then
			_shopEvent:FireClient(p, { Action = "OpenRodShop" })
		end
	end)
end

function LobbyFishingService.Init(remotesFolder: Folder)
	local function ensureRemote(name: string): RemoteEvent
		local ex = remotesFolder:FindFirstChild(name)
		if ex and ex:IsA("RemoteEvent") then return ex end
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotesFolder
		return r
	end

	_fxRemote = ensureRemote("STS_FishingFX")
	_shopEvent = ensureRemote("STS_LobbyShopEvent")
	local fishActRemote = ensureRemote("STS_LobbyFishAction")

	FishingEconomyService.BindEconomyRemote(remotesFolder, {
		IsPortOrLobby = function(): boolean
			return true
		end,
		OnAfterSell = function(player: Player, res: any, action: string, arg1: any)
			local st = _states[player]
			local held = if st then st.HeldFishTool else nil
			if held then
				if action == "SellFish" and held:GetAttribute("FishUid") == arg1 then
					clearHeldFish(player)
				elseif action == "SellAllFish" then
					local heldUid = held:GetAttribute("FishUid")
					local stillExists = false
					local prof = DataStoreProfileService.GetProfile(player)
					for _, rec in ipairs(prof.FishInventory) do
						if rec.Uid == heldUid then
							stillExists = true
							break
						end
					end
					if not stillExists then
						clearHeldFish(player)
					end
				end
			end
			if res.SoldFish and #res.SoldFish > 0 and _fxRemote then
				_fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
			end
		end,
		OnAfterBuyOrEquipRod = function(player: Player)
			local st = _states[player]
			if st and st.EquippedTool then
				LobbyFishingService.ForceCancel(player)
				equipRodTool(player)
			end
		end,
	})

	fishActRemote.OnServerEvent:Connect(function(player: Player, action: any, arg1: any, arg2: any)
		if type(action) ~= "string" then
			return
		end
		local st = ensureState(player)
		local nowRate = os.clock()
		local prunedEvents: { number } = {}
		for _, t in ipairs(st.EventTimes) do
			if nowRate - t < 1.0 then
				table.insert(prunedEvents, t)
			end
		end
		st.EventTimes = prunedEvents
		if #st.EventTimes >= 25 then
			return
		end
		table.insert(st.EventTimes, nowRate)

		if action == "ToggleRod" then
			if player:GetAttribute("STS_InBerth") == true or player:GetAttribute("STS_Launching") == true then
				return
			end
			if st.EquippedTool and st.EquippedTool.Parent == player.Character then
				LobbyFishingService.ForceCancel(player)
			else
				equipRodTool(player)
			end
		elseif action == "Charge" then
			if not st.Active and st.EquippedTool and st.EquippedTool.Parent == player.Character then
				st.EquippedTool:SetAttribute("Phase", "Charge")
				st.EquippedTool:SetAttribute("ChargeT0", Workspace:GetServerTimeNow())
			end
		elseif action == "Cast" then
			handleCast(player, arg1, arg2)
		elseif action == "Tap" then
			if not st.Active or st.Active.Phase ~= "Reel" then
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
					local oddsNum = math.max(2, math.floor(100 / math.max(fishDef.Chance, 0.05)))
					st.LastCatchAt = now
					st.SessionToken += 1
					st.Active = nil
					local ok, reason, isNew = DataStoreProfileService.AddLobbyFish(player, record)
					if not ok and reason == "STORAGE_FULL" then
						if _fxRemote then
							_fxRemote:FireClient(player, { Action = "Full", Player = player })
						end
					elseif not ok then
						-- Unsaved catch (PROFILE_NOT_LOADED / TELEPORTING / DUPLICATE_UID): suppress celebration
						if _fxRemote then
							_fxRemote:FireClient(player, { Action = "Cancel", Player = player })
						end
					elseif _fxRemote then
						_fxRemote:FireAllClients({
							Action = "Caught",
							Player = player,
							Record = record,
							SpeciesId = fishDef.Id,
							Rarity = fishDef.Rarity,
							Fish = {
								SpeciesId = fishDef.Id,
								DisplayName = fishDef.DisplayName,
								Name = fishDef.DisplayName,
								Id = fishDef.Id,
								Rarity = fishDef.Rarity,
								WeightKg = record.WeightKg,
								Weight = record.WeightKg,
								ValueCoins = record.ValueCoins,
								Value = record.ValueCoins,
								IsGiant = record.IsGiant == true,
								IsNew = isNew == true,
								New = isNew == true,
								Odds = oddsNum,
							},
							LandWorld = active.LandWorld,
							LandLocal = active.LandWorld,
							AddedToBag = ok,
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
					if st.EquippedTool then
						st.EquippedTool:SetAttribute("Phase", "Idle")
						st.EquippedTool:SetAttribute("Progress", 0)
						st.EquippedTool:SetAttribute("BiteRarity", nil)
					end
				else
					cancelActiveCast(player)
				end
			end
		elseif action == "Cancel" then
			cancelActiveCast(player)
		elseif action == "HoldFish" and type(arg1) == "string" then
			equipHeldFish(player, arg1)
		elseif action == "StoreFish" then
			clearHeldFish(player)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterRemoving:Connect(function()
			LobbyFishingService.ForceCancel(player)
		end)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		p.CharacterRemoving:Connect(function()
			LobbyFishingService.ForceCancel(p)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		LobbyFishingService.ForceCancel(player)
		_states[player] = nil
	end)

	bindStations()
end

return LobbyFishingService
