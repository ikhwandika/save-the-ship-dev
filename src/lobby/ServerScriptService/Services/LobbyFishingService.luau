--!strict
-- LobbyFishingService (V2.4C): Lobby-only (No-Cast Total) economy, SellToss, HoldFish showcase,
-- FishMerchant NPC / RodShopStand stations, and "SAIL -> FISH -> DOCK TO KEEP" boarding signboard.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FishingEconomyService = require(ServerShared:WaitForChild("FishingEconomyService"))

local LobbyFishingService = {}

local _heldTools: { [Player]: Tool } = {}
local _fxRemote: RemoteEvent? = nil
local _shopEvent: RemoteEvent? = nil
local _boundPrompts: { [ProximityPrompt]: boolean } = {}

local function clearHeldFish(player: Player)
	local old = _heldTools[player]
	if old then
		_heldTools[player] = nil
		if old.Parent then
			old:Destroy()
		end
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
	clearHeldFish(player)

	local tool = FishingEconomyService.BuildHeldFishTool(targetRec.Uid, targetRec.SpeciesId, targetRec.WeightKg, targetRec.IsGiant == true)
	if not tool then
		return
	end
	tool.Parent = char
	_heldTools[player] = tool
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

	local fishActAt: { [Player]: number } = {}
	FishingEconomyService.BindEconomyRemote(remotesFolder, {
		IsPortOrLobby = function(): boolean
			return true
		end,
		OnAfterSell = function(player: Player, res: any, action: string, arg1: any)
			local held = _heldTools[player]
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
	})

	fishActRemote.OnServerEvent:Connect(function(player: Player, action: any, arg1: any)
		local now = os.clock()
		if (now - (fishActAt[player] or 0)) < 0.3 then
			return
		end
		fishActAt[player] = now
		if action == "HoldFish" and type(arg1) == "string" then
			equipHeldFish(player, arg1)
		elseif action == "StoreFish" then
			clearHeldFish(player)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterRemoving:Connect(function() clearHeldFish(player) end)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		p.CharacterRemoving:Connect(function() clearHeldFish(p) end)
	end
	Players.PlayerRemoving:Connect(function(player)
		fishActAt[player] = nil
		clearHeldFish(player)
	end)

	bindStations()
end

return LobbyFishingService
