--!strict
-- FishingEconomyService (R1): Shared Server-Authoritative Port/Lobby Economy & HeldFish Builder.
-- Eliminates duplicate STS_PortEconomyAction & HeldFish_* builder logic between Gameplay & Lobby.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local FishingShared = Shared:WaitForChild("Fishing")

local DataStoreProfileService = require(script.Parent:WaitForChild("DataStoreProfileService"))
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local FishLook = require(FishingShared:WaitForChild("FishLook"))

export type EconomyOpts = {
	IsPortOrLobby: () -> boolean,
	OnToggleVoyageFavorite: ((Player, string) -> { Ok: boolean, Locked: boolean?, Uid: string?, Reason: string? }?)?,
	OnAfterSell: ((Player, any, string, any) -> ())?,
	OnAfterBuyOrEquipRod: ((Player, string) -> ())?,
}

local FishingEconomyService = {}

function FishingEconomyService.BuildHeldFishTool(uid: string, speciesId: string, weightKg: number, isGiant: boolean): Tool?
	local fishDef = FishCatalog.Get(speciesId)
	if not fishDef then
		return nil
	end

	local tool = Instance.new("Tool")
	tool.Name = "HeldFish_" .. fishDef.Id
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = string.format("%.2f kg", weightKg)
	tool:SetAttribute("FishUid", uid)
	tool:SetAttribute("SpeciesId", fishDef.Id)
	tool:SetAttribute("FishWeight", weightKg)
	tool:SetAttribute("IsGiant", isGiant == true)
	tool:SetAttribute("Rarity", fishDef.Rarity)
	tool:AddTag("VantaFishHeld")

	local handle = FishLook.make(fishDef.Id, fishDef.Color, weightKg, FishLook.getAssetsFolder())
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
	return tool
end

local STATION_MAX_DIST = 64

local function getAnchorPos(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

local function isNearEconomyStation(player: Player, isRodShop: boolean): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end

	local lobbyStations = Workspace:FindFirstChild("LobbyFishingStations")
	if lobbyStations then
		local foundAny = false
		for _, child in ipairs(lobbyStations:GetDescendants()) do
			local lower = string.lower(child.Name)
			local matches = if isRodShop
				then (string.find(lower, "rod", 1, true) ~= nil or string.find(lower, "shop", 1, true) ~= nil)
				else (string.find(lower, "merchant", 1, true) ~= nil or string.find(lower, "sell", 1, true) ~= nil)
			if matches then
				local pos = getAnchorPos(child)
				if pos then
					foundAny = true
					if (hrp.Position - pos).Magnitude <= STATION_MAX_DIST then
						return true
					end
				end
			end
		end
		if foundAny then
			return false
		end
		return false
	end

	local gameplay = Workspace:FindFirstChild("Gameplay")
	local portDock: Instance? = if gameplay then gameplay:FindFirstChild("PortPitstopDock") else nil
	if not portDock then
		local mw = Workspace:FindFirstChild("MaritimeWorld")
		portDock = if mw then mw:FindFirstChild("PortPitstopDock") else nil
	end
	if not portDock then
		local tagged = CollectionService:GetTagged("STS_PortDock")
		portDock = tagged[1]
	end
	if portDock then
		local foundAny = false
		for _, desc in ipairs(portDock:GetDescendants()) do
			local lower = string.lower(desc.Name)
			local matches = if isRodShop
				then (string.find(lower, "rod", 1, true) ~= nil or string.find(lower, "shop", 1, true) ~= nil)
				else (string.find(lower, "merchant", 1, true) ~= nil or string.find(lower, "sell", 1, true) ~= nil)
			if matches then
				local pos = getAnchorPos(desc)
				if pos then
					foundAny = true
					if (hrp.Position - pos).Magnitude <= STATION_MAX_DIST then
						return true
					end
				end
			end
		end
		if foundAny then
			return false
		end
		local dockPos = getAnchorPos(portDock)
		return dockPos ~= nil and (hrp.Position - dockPos).Magnitude <= STATION_MAX_DIST * 1.5
	end
	return false
end

function FishingEconomyService.BindEconomyRemote(_remotesFolder: Folder?, opts: EconomyOpts): RemoteFunction
	local econFunc = Net.GetFunction(Net.Functions.STS_PortEconomyAction)

	local econTimes: { [Player]: { number } } = {}
	local econHeavyAt: { [Player]: number } = {}

	Players.PlayerRemoving:Connect(function(player: Player)
		econTimes[player] = nil
		econHeavyAt[player] = nil
	end)

	;(econFunc :: RemoteFunction).OnServerInvoke = function(player: Player, action: any, arg1: any)
		if type(action) ~= "string" then
			return { Ok = false, Reason = "INVALID_ACTION" }
		end
		if DataStoreProfileService.IsSessionReleased(player) then
			return { Ok = false, Reason = "SESSION_RELEASED" }
		end
		if player:GetAttribute("STS_CashOutPending") == true then
			return { Ok = false, Reason = "CASH_OUT_PENDING" }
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

		if (action == "SellFish" or action == "SellAllFish" or action == "BuyRod") then
			if not opts.IsPortOrLobby() then
				return { Ok = false, Reason = "PORT_ONLY" }
			end
			if not isNearEconomyStation(player, action == "BuyRod") then
				return { Ok = false, Reason = "TOO_FAR" }
			end
		end

		if action == "SellFish" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local res = DataStoreProfileService.SellFish(player, arg1)
			if res.Ok and opts.OnAfterSell then
				opts.OnAfterSell(player, res, action, arg1)
			end
			return res
		elseif action == "SellAllFish" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local maxOrder = if type(arg1) == "number" then arg1 else nil
			local res = DataStoreProfileService.SellAllFish(player, maxOrder)
			if res.Ok and opts.OnAfterSell then
				opts.OnAfterSell(player, res, action, arg1)
			end
			return res
		elseif action == "ToggleFavorite" then
			if opts.OnToggleVoyageFavorite then
				local voyageRes = opts.OnToggleVoyageFavorite(player, tostring(arg1 or ""))
				if voyageRes then
					return voyageRes
				end
			end
			return DataStoreProfileService.ToggleFavorite(player, arg1)
		elseif action == "BuyRod" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local res = DataStoreProfileService.BuyRod(player, arg1)
			if res.Ok and opts.OnAfterBuyOrEquipRod then
				opts.OnAfterBuyOrEquipRod(player, tostring(res.EquippedRod or arg1))
			end
			return res
		elseif action == "EquipRod" then
			local res = DataStoreProfileService.EquipRod(player, arg1)
			if res.Ok and opts.OnAfterBuyOrEquipRod then
				opts.OnAfterBuyOrEquipRod(player, tostring(res.EquippedRod or arg1))
			end
			return res
		elseif action == "SyncProfile" then
			DataStoreProfileService.SyncFishingProfile(player)
			return { Ok = true }
		end

		return { Ok = false, Reason = "UNKNOWN_ACTION" }
	end

	return econFunc :: RemoteFunction
end

return FishingEconomyService
