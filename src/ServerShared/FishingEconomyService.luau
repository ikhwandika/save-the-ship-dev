--!strict
-- FishingEconomyService (R1): Shared Server-Authoritative Port/Lobby Economy & HeldFish Builder.
-- Eliminates duplicate STS_PortEconomyAction & HeldFish_* builder logic between Gameplay & Lobby.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local DataStoreProfileService = require(script.Parent:WaitForChild("DataStoreProfileService"))
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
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

function FishingEconomyService.BindEconomyRemote(remotesFolder: Folder, opts: EconomyOpts): RemoteFunction
	local econFunc = remotesFolder:FindFirstChild("STS_PortEconomyAction")
	if not (econFunc and econFunc:IsA("RemoteFunction")) then
		local rf = Instance.new("RemoteFunction")
		rf.Name = "STS_PortEconomyAction"
		rf.Parent = remotesFolder
		econFunc = rf
	end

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

		if (action == "SellFish" or action == "SellAllFish" or action == "BuyRod") and not opts.IsPortOrLobby() then
			return { Ok = false, Reason = "PORT_ONLY" }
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
		end

		return { Ok = false, Reason = "UNKNOWN_ACTION" }
	end

	return econFunc :: RemoteFunction
end

return FishingEconomyService
