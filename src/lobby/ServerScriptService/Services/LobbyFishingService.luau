--!strict
-- LobbyFishingService (AR-8): Thin Lobby Tutorial Pond (2A) adapter over ServerShared/FishingEngine.
-- Preserves Game Design Lock 2A: 1.25x bite wait, 0.6x sell value, 0.10x Uncommon+ weight.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Core = Shared:WaitForChild("Core")
local FishingShared = Shared:WaitForChild("Fishing")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FishingEconomyService = require(ServerShared:WaitForChild("FishingEconomyService"))
local FishingEngine = require(ServerShared:WaitForChild("FishingEngine"))

local Net = require(Core:WaitForChild("Net"))
local FishCatalog = require(Config:WaitForChild("FishCatalog"))
local LiveOpsConfig = require(Config:WaitForChild("LiveOpsConfig"))
local RodCatalog = require(Config:WaitForChild("RodCatalog"))
local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))

local LobbyFishingService = {}

local _shopEvent: RemoteEvent? = nil
local _boundPrompts: { [ProximityPrompt]: boolean } = {}
local _engine: FishingEngine.EngineInstance? = nil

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

local function rollLobbySpecies(_player: Player, rodDef: RodCatalog.RodDef, castLuck: number, _hotspotLuck: number, rng: Random): FishCatalog.FishDef
	local pool = FishCatalog.GetAll()
	local mods = LiveOpsConfig.GetActiveModifiers()
	local totalLuck = rodDef.LuckMult * castLuck * mods.LuckMult

	local weights: { number } = {}
	local totalWeight = 0
	for i, fish in ipairs(pool) do
		local order = FishCatalog.RarityOrder[fish.Rarity] or 1
		local luckBoost = if order >= 3 then (1 + (totalLuck - 1) * (0.35 * (order - 2))) else 1.0
		-- Game Design Lock 2A: Uncommon+ (Order >= 2) get 0.10x weight vs Sea
		local lobbyScale = if order >= 2 then 0.10 else 1.0
		local w = math.max(0.001, fish.Chance * luckBoost * lobbyScale)
		weights[i] = w
		totalWeight += w
	end

	if totalWeight <= 0 then
		return pool[1]
	end
	local pick = rng:NextNumber(0, totalWeight)
	local acc = 0
	for i, fish in ipairs(pool) do
		acc += weights[i]
		if weights[i] > 0 and pick <= acc then
			return fish
		end
	end
	return pool[1]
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

function LobbyFishingService.ForceCancel(player: Player)
	if _engine then
		_engine:ForceCancel(player)
		_engine:UnequipRodTool(player)
	end
end

function LobbyFishingService.GetProfileConfig(): FishingEngine.EngineProfile?
	return if _engine then _engine.Profile else nil
end

function LobbyFishingService.Init(remotesFolder: Folder?)
	if _engine then
		return
	end
	_shopEvent = Net.GetEvent(Net.Events.STS_LobbyShopEvent)

	local eng = FishingEngine.Create({
		Name = "LobbyPond2A",
		ActionRemoteName = Net.Events.STS_LobbyFishAction,
		-- Game Design Lock 2A: 1.25x bite wait, 0.6x sell value, 0.10x Uncommon+ weight
		BiteWaitMult = 1.25,
		BiteWaitMinFloor = 1.8,
		BiteWaitMaxFloor = 3.2,
		GetSellValueMult = function(): number
			return 0.6
		end,
		UncommonPlusWeightMult = 0.10,
		AddVantaRodTag = true,
		SendBiteEvent = false,
		CastCooldownSec = 0.4,
		MinCatchCooldownSec = 1.0,
		ShouldKeepRodOnCancel = function(_player: Player): boolean
			return true
		end,
		CanPlayerFish = function(player: Player): boolean
			return player:GetAttribute("STS_InBerth") ~= true and player:GetAttribute("STS_Launching") ~= true
		end,
		CanHoldFish = function(player: Player): boolean
			return player:GetAttribute("STS_InBerth") ~= true and player:GetAttribute("STS_Launching") ~= true
		end,
		ValidateCast = function(_player: Player, hrp: BasePart, landWorld: Vector3)
			if not isInLobbyPondWater(landWorld) then
				return false, nil, nil
			end
			if (landWorld - hrp.Position).Magnitude > (FishingConfig.Cast.MaxDistance + 18) then
				return false, nil, nil
			end
			return true, nil, {
				LandLocal = landWorld,
				LandWorld = landWorld,
				CastOriginLocal = hrp.Position + Vector3.new(0, 1.5, 0),
				InHotspot = false,
				HotspotLuck = 1.0,
			}
		end,
		RollSpecies = rollLobbySpecies,
		OnCaught = function(player: Player, record: DataStoreProfileService.CaughtFishRecord, _fishDef: FishCatalog.FishDef)
			return DataStoreProfileService.AddLobbyFish(player, record)
		end,
		FindHeldFishRecord = function(player: Player, uid: string): DataStoreProfileService.CaughtFishRecord?
			local prof = DataStoreProfileService.GetProfile(player)
			for _, rec in ipairs(prof.FishInventory) do
				if rec.Uid == uid then
					return rec
				end
			end
			return nil
		end,
		OnExtraAction = function(selfEng: FishingEngine.EngineInstance, player: Player, action: string): boolean
			if action == "ToggleRod" then
				if player:GetAttribute("STS_InBerth") == true or player:GetAttribute("STS_Launching") == true then
					return true
				end
				local st = selfEng:EnsureState(player)
				if st.EquippedTool and st.EquippedTool.Parent == player.Character then
					selfEng:ForceCancel(player)
					selfEng:UnequipRodTool(player)
				else
					selfEng:EquipRodTool(player)
				end
				return true
			end
			return false
		end,
	})
	_engine = eng
	eng:Start()

	local fxRemote = eng:GetFXRemote()
	FishingEconomyService.BindEconomyRemote(remotesFolder, {
		IsPortOrLobby = function(): boolean
			return true
		end,
		OnAfterSell = function(player: Player, res: any, action: string, arg1: any)
			local st = eng:GetState(player)
			local held = if st then st.HeldFishTool else nil
			if held then
				if action == "SellFish" and held:GetAttribute("FishUid") == arg1 then
					eng:UnequipHeldFish(player)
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
						eng:UnequipHeldFish(player)
					end
				end
			end
			if res.SoldFish and #res.SoldFish > 0 then
				fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
			end
		end,
		OnAfterBuyOrEquipRod = function(player: Player)
			local st = eng:GetState(player)
			if st and st.EquippedTool then
				eng:ForceCancel(player)
				eng:EquipRodTool(player)
			end
		end,
	})

	bindStations()
end

return LobbyFishingService
