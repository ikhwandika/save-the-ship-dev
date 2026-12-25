--!strict
-- FishingService (AR-8): Thin Gameplay Sea adapter over ServerShared/FishingEngine.
-- Preserves VoyageCatchBag, 1-Fish Lifeboat Rescue, Hotspots/Zones, and all public APIs.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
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
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))

local Net = require(Core:WaitForChild("Net"))
local FishCatalog = require(Config:WaitForChild("FishCatalog"))
local LiveOpsConfig = require(Config:WaitForChild("LiveOpsConfig"))
local PlaceConfig = require(Config:WaitForChild("PlaceConfig"))
local RodCatalog = require(Config:WaitForChild("RodCatalog"))
local SectorConfig = require(Config:WaitForChild("SectorConfig"))
local ShipConfig = require(Config:WaitForChild("ShipConfig"))

local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))
local ShipFrame = require(FishingShared:WaitForChild("ShipFrame"))

local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))

local FishingService = {}

type VoyageBagState = {
	VoyageBag: { DataStoreProfileService.CaughtFishRecord },
	RescuedFish: DataStoreProfileService.CaughtFishRecord?,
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

local _bags: { [Player]: VoyageBagState } = {}
local _hotspots: { HotspotData } = {}
local _hotspotFolder: Folder? = nil
local _bagSyncRemote: RemoteEvent? = nil
local _currentSector = 1
local _shipInZone = false
local _shipZoneName = ""
local _engine: FishingEngine.EngineInstance? = nil

local function syncBagAttributesAndClient(player: Player, bagState: VoyageBagState)
	if not player.Parent then
		return
	end
	player:SetAttribute("STS_VoyageFishCount", #bagState.VoyageBag)
	if _bagSyncRemote then
		_bagSyncRemote:FireClient(player, {
			Bag = bagState.VoyageBag,
			RescuedUid = if bagState.RescuedFish then bagState.RescuedFish.Uid else nil,
		})
	end
end

local function ensureBag(player: Player): VoyageBagState
	local b = _bags[player]
	if not b then
		b = { VoyageBag = {}, RescuedFish = nil }
		_bags[player] = b
		syncBagAttributesAndClient(player, b)
	end
	return b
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
	if Workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
		return true
	end
	if player:GetAttribute("STS_CashOutPending") == true then
		return true
	end
	return false
end

function FishingService.CanEquipRod(player: Player): boolean
	return not isPlayerBusyOrBlocked(player)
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

local function rollSeaSpecies(_player: Player, rodDef: RodCatalog.RodDef, castLuck: number, hotspotLuck: number, rng: Random): FishCatalog.FishDef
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

function FishingService.EquipRodTool(player: Player)
	if _engine then
		_engine:EquipRodTool(player)
	end
end

function FishingService.UnequipRodTool(player: Player)
	if _engine then
		_engine:UnequipRodTool(player)
	end
end

function FishingService.UnequipHeldFish(player: Player)
	if _engine then
		_engine:UnequipHeldFish(player)
	end
end

function FishingService.ForceCancel(player: Player)
	if _engine then
		_engine:ForceCancel(player)
	end
end

function FishingService.EquipHeldFish(player: Player, uid: string)
	if _engine and not isPlayerBusyOrBlocked(player) then
		_engine:EquipHeldFish(player, uid)
	end
end

function FishingService.RescueTopFishForLifeboat(player: Player): DataStoreProfileService.CaughtFishRecord?
	local b = _bags[player]
	if not b or #b.VoyageBag == 0 then
		return nil
	end
	local bestIdx = 1
	local bestVal = -1
	for i, rec in ipairs(b.VoyageBag) do
		if rec.ValueCoins > bestVal then
			bestVal = rec.ValueCoins
			bestIdx = i
		end
	end
	local top = b.VoyageBag[bestIdx]
	b.RescuedFish = top
	syncBagAttributesAndClient(player, b)
	return top
end

function FishingService.GetVoyageFishForSettlement(player: Player, outcome: "HARBOR_ARRIVAL" | "PARTIAL_SAVE" | "SHIP_LOST"): { DataStoreProfileService.CaughtFishRecord }
	local b = _bags[player]
	if not b then
		return {}
	end
	if outcome == "HARBOR_ARRIVAL" then
		return table.clone(b.VoyageBag)
	elseif outcome == "PARTIAL_SAVE" then
		return if b.RescuedFish then { b.RescuedFish } else {}
	end
	return {}
end

function FishingService.ClearVoyageBag(player: Player)
	local b = _bags[player]
	if not b then
		return
	end
	table.clear(b.VoyageBag)
	b.RescuedFish = nil
	FishingService.UnequipHeldFish(player)
	syncBagAttributesAndClient(player, b)
end

function FishingService.ClearVoyageBagByUids(player: Player, uidSet: { [string]: boolean })
	local b = _bags[player]
	if not b then
		return
	end
	local kept: { DataStoreProfileService.CaughtFishRecord } = {}
	for _, rec in ipairs(b.VoyageBag) do
		if not uidSet[rec.Uid] then
			table.insert(kept, rec)
		end
	end
	b.VoyageBag = kept
	if b.RescuedFish and uidSet[b.RescuedFish.Uid] then
		b.RescuedFish = nil
		FishingService.UnequipHeldFish(player)
	end
	syncBagAttributesAndClient(player, b)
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
			table.insert(zoneSpecs, {
				Id = marker.Name,
				Name = tostring(marker:GetAttribute("ZoneName") or marker.Name),
				X = marker.Position.X,
				Z = marker.Position.Z,
				Radius = tonumber(marker:GetAttribute("Radius")) or 55,
				LuckMult = tonumber(marker:GetAttribute("LuckMult")) or 1.25,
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
			local alertEv = Net.TryGetEvent(Net.Events.VS06_DisasterAlert)
			if alertEv then
				alertEv:FireAllClients({
					Action = "Banner",
					Kind = "Clear",
					Text = "FISHING ZONE: " .. zoneName .. " — STOP & PRESS [3] TO FISH!",
					Duration = 3.5,
				})
			end
		end
	end
end

function FishingService.ResetForVoyage(sectorNumber: number?, shouldSkipBagClear: ((Player) -> boolean)?)
	for _, p in ipairs(Players:GetPlayers()) do
		FishingService.ForceCancel(p)
		if (sectorNumber or 1) <= 1 then
			local skip = p:GetAttribute("STS_CashOutPending") == true or (shouldSkipBagClear ~= nil and shouldSkipBagClear(p))
			if not skip then
				FishingService.ClearVoyageBag(p)
			end
		end
	end
	FishingService.SpawnHotspotsForVoyage(sectorNumber)
end

function FishingService.GetProfileConfig(): FishingEngine.EngineProfile?
	return if _engine then _engine.Profile else nil
end

function FishingService.Init(remotesFolder: Folder?)
	if _engine then
		return
	end
	_bagSyncRemote = Net.GetEvent(Net.Events.STS_VoyageBagSync)

	local eng = FishingEngine.Create({
		Name = "GameplaySea",
		ActionRemoteName = Net.Events.STS_FishingAction,
		BiteWaitMult = 1.0,
		BiteWaitMinFloor = 1.0,
		BiteWaitMaxFloor = 1.5,
		GetSellValueMult = function(): number
			return SectorConfig.Get(_currentSector).CoinMult
		end,
		UncommonPlusWeightMult = 1.0,
		AddVantaRodTag = false,
		SendBiteEvent = true,
		CastCooldownSec = FishingConfig.Cast.Cooldown,
		MinCatchCooldownSec = 0,
		ShouldKeepRodOnCancel = function(player: Player): boolean
			return player:GetAttribute("VS06_ActiveSlot") == "Rod"
		end,
		CanPlayerFish = function(player: Player): boolean
			return player:GetAttribute("VS06_ActiveSlot") == "Rod" and not isPlayerBusyOrBlocked(player)
		end,
		CanHoldFish = function(player: Player): boolean
			return not isPlayerBusyOrBlocked(player)
		end,
		ValidateCast = function(_player: Player, hrp: BasePart, landWorld: Vector3)
			local shipRoot = ShipFrame.GetShipRoot()
			if not shipRoot then
				return false, nil, nil
			end
			local shipLocalPos = shipRoot.CFrame:PointToObjectSpace(hrp.Position)
			if not ShipFrame.IsOnUpperDeck(shipLocalPos) then
				return false, "CAST FROM THE UPPER DECK!", nil
			end
			local shipHorizCF = ShipFrame.GetShipHorizCF(shipRoot)
			local charLocal = shipHorizCF:PointToObjectSpace(hrp.Position)
			local landLocalRaw = shipHorizCF:PointToObjectSpace(landWorld)
			local landLocal = Vector3.new(landLocalRaw.X, 0, landLocalRaw.Z)
			if ShipFrame.IsInsideHull2D(landLocal, 4.0) then
				return false, "AIM AT OPEN WATER!", nil
			end
			local charFlat = Vector3.new(charLocal.X, 0, charLocal.Z)
			local castDist = (landLocal - charFlat).Magnitude
			if castDist > FishingConfig.Cast.MaxDistance + 14 or castDist < 4 then
				return false, "CAST OUT OF RANGE!", nil
			end
			local worldLand = shipHorizCF:PointToWorldSpace(landLocal)
			local inHotspot, hotspotLuck = checkHotspot(worldLand)
			return true, nil, {
				LandLocal = landLocal,
				LandWorld = worldLand,
				CastOriginLocal = Vector3.new(charLocal.X, charLocal.Y + 1.5, charLocal.Z),
				InHotspot = inHotspot,
				HotspotLuck = hotspotLuck,
			}
		end,
		RollSpecies = rollSeaSpecies,
		OnCaught = function(player: Player, record: DataStoreProfileService.CaughtFishRecord, fishDef: FishCatalog.FishDef)
			local b = ensureBag(player)
			table.insert(b.VoyageBag, record)
			RoundAwardTracker.RecordFishCatch(player, record.ValueCoins)
			syncBagAttributesAndClient(player, b)
			local prof = DataStoreProfileService.GetProfile(player)
			local isNew = prof.FishBestiary[fishDef.Id] == nil
			return true, nil, isNew
		end,
		FindHeldFishRecord = function(player: Player, uid: string): DataStoreProfileService.CaughtFishRecord?
			local b = ensureBag(player)
			for _, rec in ipairs(b.VoyageBag) do
				if rec.Uid == uid then
					return rec
				end
			end
			local prof = DataStoreProfileService.GetProfile(player)
			for _, rec in ipairs(prof.FishInventory) do
				if rec.Uid == uid then
					return rec
				end
			end
			return nil
		end,
		OnHeldFishEquipped = function(player: Player, _uid: string)
			player:SetAttribute("VS06_ActiveSlot", "Fish")
		end,
		OnHeldFishCleared = function(player: Player)
			if player:GetAttribute("VS06_ActiveSlot") == "Fish" then
				player:SetAttribute("VS06_ActiveSlot", "Tool")
			end
		end,
		OnPlayerBound = function(_self, player: Player)
			ensureBag(player)
			PlayerLifecycle.GetPlayerTrove(player):Connect(player.CharacterAdded, function(char)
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
		end,
		OnPlayerRemoved = function(player: Player)
			_bags[player] = nil
		end,
	})
	_engine = eng
	eng:Start()

	local fxRemote = eng:GetFXRemote()
	FishingEconomyService.BindEconomyRemote(remotesFolder, {
		IsPortOrLobby = function(): boolean
			local phase = Workspace:GetAttribute("VS08_VoyagePhase")
			return (game.PlaceId == PlaceConfig.LobbyPlaceId) or (phase == "PORT_PITSTOP") or (phase == "ARRIVED")
		end,
		OnToggleVoyageFavorite = function(player: Player, uid: string)
			local b = ensureBag(player)
			for _, rec in ipairs(b.VoyageBag) do
				if rec.Uid == uid then
					local nextLocked = not (rec.Locked == true)
					rec.Locked = if nextLocked then true else nil
					syncBagAttributesAndClient(player, b)
					return { Ok = true, Locked = nextLocked, Uid = uid }
				end
			end
			return nil
		end,
		OnAfterSell = function(player: Player, res: any, action: string, arg1: any)
			local stHeld = eng:GetState(player)
			if stHeld and stHeld.HeldFishUid then
				if action == "SellFish" and stHeld.HeldFishUid == arg1 then
					FishingService.UnequipHeldFish(player)
				elseif action == "SellAllFish" then
					local stillExists = false
					local b = ensureBag(player)
					for _, rec in ipairs(b.VoyageBag) do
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
			if res.SoldFish and #res.SoldFish > 0 then
				fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
			end
		end,
		OnAfterBuyOrEquipRod = function(player: Player)
			if player:GetAttribute("VS06_ActiveSlot") == "Rod" then
				FishingService.ForceCancel(player)
				FishingService.EquipRodTool(player)
			end
		end,
	})
end

return FishingService
