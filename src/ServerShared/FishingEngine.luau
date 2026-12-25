--!strict
-- FishingEngine (AR-8): Shared cross-place server fishing state machine parameterized by PlaceProfile
-- (Gameplay Sea vs Lobby Tutorial Pond 2A). Preserves all Wave 1-3B security & design guardrails.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ServerShared = script.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")
local Config = Shared:WaitForChild("Config")
local FishingShared = Shared:WaitForChild("Fishing")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FishingEconomyService = require(ServerShared:WaitForChild("FishingEconomyService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))

local AssetRegistry = require(Core:WaitForChild("AssetRegistry"))
local Net = require(Core:WaitForChild("Net"))
local FishCatalog = require(Config:WaitForChild("FishCatalog"))
local LiveOpsConfig = require(Config:WaitForChild("LiveOpsConfig"))
local RodCatalog = require(Config:WaitForChild("RodCatalog"))

local Arc = require(FishingShared:WaitForChild("Arc"))
local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))

export type CastValidationResult = {
	LandLocal: Vector3,
	LandWorld: Vector3,
	CastOriginLocal: Vector3,
	InHotspot: boolean,
	HotspotLuck: number,
}

export type EngineProfile = {
	Name: string,
	ActionRemoteName: string,
	BiteWaitMult: number,
	BiteWaitMinFloor: number,
	BiteWaitMaxFloor: number,
	GetSellValueMult: () -> number,
	UncommonPlusWeightMult: number,
	AddVantaRodTag: boolean,
	SendBiteEvent: boolean,
	CastCooldownSec: number,
	MinCatchCooldownSec: number,
	ShouldKeepRodOnCancel: (player: Player) -> boolean,
	CanPlayerFish: (player: Player) -> boolean,
	CanHoldFish: ((player: Player) -> boolean)?,
	ValidateCast: (player: Player, hrp: BasePart, landWorld: Vector3) -> (boolean, string?, CastValidationResult?),
	RollSpecies: (player: Player, rodDef: RodCatalog.RodDef, castLuck: number, hotspotLuck: number, rng: Random) -> FishCatalog.FishDef,
	OnCaught: (player: Player, record: DataStoreProfileService.CaughtFishRecord, fishDef: FishCatalog.FishDef) -> (boolean, string?, boolean),
	FindHeldFishRecord: (player: Player, uid: string) -> DataStoreProfileService.CaughtFishRecord?,
	OnHeldFishEquipped: ((player: Player, uid: string) -> ())?,
	OnHeldFishCleared: ((player: Player) -> ())?,
	OnExtraAction: ((engine: EngineInstance, player: Player, action: string, arg1: any, arg2: any) -> boolean)?,
	OnPlayerBound: ((engine: EngineInstance, player: Player) -> ())?,
	OnPlayerRemoved: ((player: Player) -> ())?,
}

export type ActiveCast = {
	Token: number,
	Phase: "Cast" | "Wait" | "Bite" | "Reel",
	Power: number,
	LandLocal: Vector3,
	LandWorld: Vector3,
	InHotspot: boolean,
	HotspotLuck: number,
	RodId: string,
	ReelSpeed: number,
	SpeciesId: string?,
	FishSpeed: number,
	FishRarity: string?,
	PerTap: number,
	Progress: number,
	TapTimes: { number },
	PendingRecord: DataStoreProfileService.CaughtFishRecord?,
}

export type PlayerSession = {
	SessionToken: number,
	Active: ActiveCast?,
	EquippedTool: Tool?,
	HeldFishTool: Tool?,
	HeldFishUid: string?,
	LastCastAt: number,
	LastCatchAt: number,
	EventTimes: { number },
}

export type EngineInstance = {
	Profile: EngineProfile,
	GetState: (self: EngineInstance, player: Player) -> PlayerSession?,
	EnsureState: (self: EngineInstance, player: Player) -> PlayerSession,
	EquipRodTool: (self: EngineInstance, player: Player) -> (),
	UnequipRodTool: (self: EngineInstance, player: Player) -> (),
	EquipHeldFish: (self: EngineInstance, player: Player, uid: string) -> (),
	UnequipHeldFish: (self: EngineInstance, player: Player) -> (),
	ForceCancel: (self: EngineInstance, player: Player) -> (),
	GetFXRemote: (self: EngineInstance) -> RemoteEvent,
	Start: (self: EngineInstance) -> (),
}

local FishingEngine = {}

local function getRodAssetsFolder(): Instance?
	return AssetRegistry.GetFolder("Assets", "Rods")
end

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

function FishingEngine.Create(profile: EngineProfile): EngineInstance
	local _states: { [Player]: PlayerSession } = {}
	local _rng = Random.new()
	local _started = false
	local _fxRemote: RemoteEvent = Net.GetEvent(Net.Events.STS_FishingFX)

	local engine = {} :: any
	engine.Profile = profile

	local function ensureState(player: Player): PlayerSession
		local st = _states[player]
		if not st then
			st = {
				SessionToken = 0,
				Active = nil,
				EquippedTool = nil,
				HeldFishTool = nil,
				HeldFishUid = nil,
				LastCastAt = 0,
				LastCatchAt = 0,
				EventTimes = {},
			}
			_states[player] = st
		end
		return st
	end

	local function clearRodTool(player: Player, st: PlayerSession)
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

	local function clearHeldFish(player: Player, st: PlayerSession)
		if st.HeldFishTool then
			local old = st.HeldFishTool
			st.HeldFishTool = nil
			if old.Parent then
				old:Destroy()
			end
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
		if profile.OnHeldFishCleared then
			profile.OnHeldFishCleared(player)
		end
	end

	local function buildFishRecord(fish: FishCatalog.FishDef, rodMaxWeightKg: number): DataStoreProfileService.CaughtFishRecord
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
		local sellMult = profile.GetSellValueMult()
		local valueCoins = math.max(5, FishCatalog.ComputeValue(fish, weightKg, mutationId, sellMult))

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

	local function rejectCast(player: Player, reason: string?)
		local st = _states[player]
		if st and st.Active == nil and st.EquippedTool then
			st.EquippedTool:SetAttribute("Phase", "Idle")
			st.EquippedTool:SetAttribute("ChargeT0", nil)
		end
		_fxRemote:FireClient(player, {
			Action = "Cancel",
			Player = player,
			Reason = reason,
		})
	end

	function engine:GetState(player: Player): PlayerSession?
		return _states[player]
	end

	function engine:EnsureState(player: Player): PlayerSession
		return ensureState(player)
	end

	function engine:GetFXRemote(): RemoteEvent
		return _fxRemote
	end

	function engine:EquipRodTool(player: Player)
		if not player.Parent then
			return
		end
		if not profile.CanPlayerFish(player) then
			return
		end
		local char = player.Character
		if not char then
			return
		end
		local st = ensureState(player)
		clearHeldFish(player, st)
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
		if profile.AddVantaRodTag then
			tool:AddTag("VantaRod")
		end
		tool:SetAttribute("RodId", rodDef.Id)
		tool:SetAttribute("RodModel", modelName)
		tool:SetAttribute("BobberName", rodDef.Bobber or "VantaFloat")
		tool:SetAttribute("BobberSpin", rodDef.BobberSpin or 0)
		tool:SetAttribute("Phase", "Idle")
		tool:SetAttribute("Mode", "Tap")
		tool:SetAttribute("Progress", 0)
		tool:SetAttribute("PerTap", 0.2)
		tool:SetAttribute("LandOk", false)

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

	function engine:UnequipRodTool(player: Player)
		local st = _states[player]
		if st then
			clearRodTool(player, st)
		end
	end

	function engine:UnequipHeldFish(player: Player)
		local st = _states[player]
		if st then
			clearHeldFish(player, st)
		elseif profile.OnHeldFishCleared then
			profile.OnHeldFishCleared(player)
		end
	end

	function engine:ForceCancel(player: Player)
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
		if not profile.ShouldKeepRodOnCancel(player) then
			clearRodTool(player, st)
		end
		if st.HeldFishTool ~= nil or player:GetAttribute("VS06_ActiveSlot") == "Fish" then
			clearHeldFish(player, st)
		end
		if hadActive then
			_fxRemote:FireAllClients({
				Action = "Cancel",
				Player = player,
			})
		end
	end

	function engine:EquipHeldFish(player: Player, uid: string)
		if type(uid) ~= "string" or uid == "" then
			return
		end
		if DataStoreProfileService.IsSessionReleased(player) then
			return
		end
		local char = player.Character
		if not char then
			return
		end
		local st = ensureState(player)
		local targetRec = profile.FindHeldFishRecord(player, uid)
		if not targetRec then
			return
		end
		if not FishCatalog.Get(targetRec.SpeciesId) then
			return
		end

		engine:ForceCancel(player)
		clearRodTool(player, st)
		clearHeldFish(player, st)

		local tool = FishingEconomyService.BuildHeldFishTool(targetRec.Uid, targetRec.SpeciesId, targetRec.WeightKg, targetRec.IsGiant == true)
		if not tool then
			return
		end
		if profile.OnHeldFishEquipped then
			profile.OnHeldFishEquipped(player, targetRec.Uid)
		end
		tool.Parent = char
		st.HeldFishTool = tool
		st.HeldFishUid = targetRec.Uid
	end

	local function handleCast(player: Player, power: any, landWorld: any)
		if not (ShipFrame.IsFiniteNum(power) and ShipFrame.IsFiniteVec3(landWorld)) then
			rejectCast(player, nil)
			return
		end
		if not profile.CanPlayerFish(player) then
			rejectCast(player, nil)
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not (char and hum and hum.Health > 0 and hrp) then
			rejectCast(player, nil)
			return
		end
		local st = ensureState(player)
		if st.Active ~= nil or not (st.EquippedTool and st.EquippedTool.Parent == char) then
			return
		end
		local now = os.clock()
		if (now - st.LastCastAt) < profile.CastCooldownSec or (now - st.LastCatchAt) < profile.MinCatchCooldownSec then
			rejectCast(player, nil)
			return
		end

		local okCast, rejectReason, validated = profile.ValidateCast(player, hrp, landWorld)
		if not okCast or not validated then
			rejectCast(player, rejectReason)
			return
		end

		-- Wave 3A anti-cheat: verify ChargeT0 is a valid server-stamped number and consume it immediately
		local chargeT0 = st.EquippedTool:GetAttribute("ChargeT0")
		if typeof(chargeT0) ~= "number" then
			rejectCast(player, nil)
			return
		end
		st.EquippedTool:SetAttribute("ChargeT0", nil)

		local clampedPower = math.clamp(power, 0, 1)
		local elapsed = math.max(0, Workspace:GetServerTimeNow() - chargeT0)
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

		st.LastCastAt = now
		st.SessionToken += 1
		local myToken = st.SessionToken

		local waitMin = FishingConfig.Bite.WaitMin * (1 - rodDef.LureSpeed) * profile.BiteWaitMult
		local waitMax = FishingConfig.Bite.WaitMax * (1 - rodDef.LureSpeed) * profile.BiteWaitMult
		local biteWait = _rng:NextNumber(math.max(profile.BiteWaitMinFloor, waitMin), math.max(profile.BiteWaitMaxFloor, waitMax))

		local castOriginLocal = validated.CastOriginLocal
		local landLocal = validated.LandLocal
		local castVelLocal = Arc.launchAt(castOriginLocal, landLocal, FishingConfig.Cast)
		local g = FishingConfig.Cast.Gravity
		local disc = castVelLocal.Y * castVelLocal.Y - 2 * g * (landLocal.Y - castOriginLocal.Y)
		local landT = math.clamp(if disc > 0 then (castVelLocal.Y + math.sqrt(disc)) / g else 0.45, 0.25, 1.4)

		st.Active = {
			Token = myToken,
			Phase = "Cast",
			Power = clampedPower,
			LandLocal = landLocal,
			LandWorld = validated.LandWorld,
			InHotspot = validated.InHotspot,
			HotspotLuck = validated.HotspotLuck,
			RodId = rodDef.Id,
			ReelSpeed = rodDef.ReelSpeed,
			SpeciesId = nil,
			FishSpeed = 1.0,
			FishRarity = nil,
			PerTap = 0.2,
			Progress = 0,
			TapTimes = {},
			PendingRecord = nil,
		}

		st.EquippedTool:SetAttribute("Phase", "Cast")
		st.EquippedTool:SetAttribute("Power", clampedPower)
		st.EquippedTool:SetAttribute("LandOk", true)
		st.EquippedTool:SetAttribute("Aim", validated.LandWorld)
		st.EquippedTool:SetAttribute("LandLocal", landLocal)
		st.EquippedTool:SetAttribute("CastT0", Workspace:GetServerTimeNow())
		st.EquippedTool:SetAttribute("LandT", landT)
		st.EquippedTool:SetAttribute("CastOriginLocal", castOriginLocal)
		st.EquippedTool:SetAttribute("CastVelLocal", castVelLocal)
		st.EquippedTool:SetAttribute("Progress", 0)
		st.EquippedTool:SetAttribute("BiteRarity", nil)

		_fxRemote:FireAllClients({
			Action = "Cast",
			Player = player,
			Power = clampedPower,
			LandWorld = validated.LandWorld,
			LandLocal = landLocal,
			FromPos = hrp.Position,
			InHotspot = validated.InHotspot,
		})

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
			if not profile.CanPlayerFish(player) then
				engine:ForceCancel(player)
				return
			end

			local fishDef = profile.RollSpecies(player, rodDef, castLuck, validated.HotspotLuck, _rng)
			local record = buildFishRecord(fishDef, rodDef.MaxWeightKg)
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

			_fxRemote:FireAllClients({
				Action = "BiteAlert",
				Player = player,
				Rarity = fishDef.Rarity,
				LandWorld = active.LandWorld,
				LandLocal = active.LandLocal,
			})

			local alertDur = math.max(0.1, FishingConfig.Bite.Alert or 0.6)
			task.delay(alertDur, function()
				if not player.Parent or st.SessionToken ~= myToken or not st.Active or not st.EquippedTool then
					return
				end
				if not profile.CanPlayerFish(player) then
					engine:ForceCancel(player)
					return
				end
				active.Phase = "Reel"
				st.EquippedTool:SetAttribute("Phase", "Reel")
				st.EquippedTool:SetAttribute("Progress", active.Progress)

				if profile.SendBiteEvent then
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

	function engine:Start()
		if _started then
			return
		end
		_started = true

		local actionEv = Net.GetEvent(profile.ActionRemoteName)

		actionEv.OnServerEvent:Connect(function(player: Player, action: any, arg1: any, arg2: any)
			if type(action) ~= "string" then
				return
			end
			if DataStoreProfileService.IsSessionReleased(player) then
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

			if profile.OnExtraAction and profile.OnExtraAction(engine, player, action, arg1, arg2) then
				return
			end

			if action == "Charge" then
				if not st.Active and profile.CanPlayerFish(player) and st.EquippedTool and st.EquippedTool.Parent == player.Character then
					st.EquippedTool:SetAttribute("Phase", "Charge")
					st.EquippedTool:SetAttribute("ChargeT0", Workspace:GetServerTimeNow())
				end
			elseif action == "Cast" then
				handleCast(player, arg1, arg2)
			elseif action == "Tap" then
				local active = st.Active
				if not active or active.Phase ~= "Reel" then
					return
				end
				if not profile.CanPlayerFish(player) then
					engine:ForceCancel(player)
					return
				end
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
					local fishDef = if active.SpeciesId then FishCatalog.Get(active.SpeciesId) else nil
					local record = active.PendingRecord
					if fishDef and record then
						local oddsNum = math.max(2, math.floor(100 / math.max(fishDef.Chance, 0.05)))
						st.LastCatchAt = now
						st.SessionToken += 1
						st.Active = nil
						if st.EquippedTool then
							st.EquippedTool:SetAttribute("Phase", "Idle")
							st.EquippedTool:SetAttribute("Progress", 0)
							st.EquippedTool:SetAttribute("BiteRarity", nil)
							st.EquippedTool:SetAttribute("ChargeT0", nil)
						end
						local ok, reason, isNew = profile.OnCaught(player, record, fishDef)
						if not ok and reason == "STORAGE_FULL" then
							_fxRemote:FireClient(player, { Action = "Full", Player = player })
						elseif not ok then
							-- Unsaved catch (PROFILE_NOT_LOADED / TELEPORTING / DUPLICATE_UID): suppress celebration
							_fxRemote:FireClient(player, { Action = "Cancel", Player = player })
						else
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
								LandLocal = active.LandLocal,
								AddedToBag = true,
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
						engine:ForceCancel(player)
					end
				end
			elseif action == "Cancel" or action == "Stop" then
				engine:ForceCancel(player)
			elseif action == "HoldFish" and type(arg1) == "string" then
				if profile.CanHoldFish and not profile.CanHoldFish(player) then
					return
				end
				engine:EquipHeldFish(player, arg1)
			elseif action == "StoreFish" then
				engine:UnequipHeldFish(player)
			end
		end)

		PlayerLifecycle.OnPlayerAdded(function(player: Player)
			ensureState(player)
			if profile.OnPlayerBound then
				profile.OnPlayerBound(engine, player)
			end
		end)
		PlayerLifecycle.OnCharacterRemoving(function(player: Player)
			engine:ForceCancel(player)
			engine:UnequipRodTool(player)
			engine:UnequipHeldFish(player)
		end)
		PlayerLifecycle.OnPlayerRemoving(function(player: Player)
			engine:ForceCancel(player)
			_states[player] = nil
			if profile.OnPlayerRemoved then
				profile.OnPlayerRemoved(player)
			end
		end)

		-- Uniform Heartbeat reel drain across Sea & Lobby
		RunService.Heartbeat:Connect(function(dt: number)
			local safeOrder = FishCatalog.RarityOrder[FishingConfig.Tap.SafeUpTo :: any] or 2
			for player, st in pairs(_states) do
				local active = st.Active
				if active and active.Phase == "Reel" then
					if not profile.CanPlayerFish(player) then
						engine:ForceCancel(player)
						continue
					end
					local drain = FishingConfig.Tap.Drain * FishingConfig.GetFury(active.FishRarity) * dt
					active.Progress = math.clamp(active.Progress - drain, 0, 1)
					local fishOrder = FishCatalog.RarityOrder[active.FishRarity :: any] or 1
					if fishOrder <= safeOrder then
						active.Progress = math.max(active.Progress, 0.05)
					elseif active.Progress <= 0 then
						st.SessionToken += 1
						st.Active = nil
						if st.EquippedTool then
							st.EquippedTool:SetAttribute("Phase", "Idle")
							st.EquippedTool:SetAttribute("Progress", 0)
							st.EquippedTool:SetAttribute("BiteRarity", nil)
							st.EquippedTool:SetAttribute("ChargeT0", nil)
						end
						_fxRemote:FireClient(player, {
							Action = "Lost",
							Player = player,
						})
						continue
					end
					if st.EquippedTool then
						st.EquippedTool:SetAttribute("Progress", active.Progress)
					end
				end
			end
		end)
	end

	return engine :: EngineInstance
end

return FishingEngine
