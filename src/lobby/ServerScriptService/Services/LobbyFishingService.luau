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
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local FishLook = require(Shared:WaitForChild("Fishing"):WaitForChild("FishLook"))

local LobbyFishingService = {}

local _heldTools: { [Player]: Tool } = {}
local _fxRemote: RemoteEvent? = nil
local _shopEvent: RemoteEvent? = nil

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
	local fishDef = FishCatalog.Get(targetRec.SpeciesId)
	if not fishDef then
		return
	end

	clearHeldFish(player)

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
	_heldTools[player] = tool
end

local function resolveDockOrigin(): Vector3
	local berths = Workspace:FindFirstChild("LobbyBerths")
	if berths then
		local b1 = berths:FindFirstChild("Berth_1") or berths:FindFirstChildWhichIsA("Model") or berths:FindFirstChildWhichIsA("BasePart")
		if b1 then
			local pos = if b1:IsA("BasePart") then b1.Position elseif b1:IsA("Model") then b1:GetPivot().Position else Vector3.new(0, 12, 0)
			return Vector3.new(pos.X, pos.Y, pos.Z)
		end
	end
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		return spawnLoc.Position + Vector3.new(16, 0, -14)
	end
	return Vector3.new(16, 6, -14)
end

local function buildStations()
	if Workspace:FindFirstChild("LobbyFishingStations") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LobbyFishingStations"
	folder.Parent = Workspace

	local base = resolveDockOrigin()

	-- UX Point #1: Clear 30-second onboarding signboard
	local signPost = Instance.new("Part")
	signPost.Name = "LobbyBoardingSign"
	signPost.Size = Vector3.new(12, 4.5, 1)
	signPost.Position = base + Vector3.new(0, 4.5, 0)
	signPost.Anchored = true
	signPost.CanCollide = true
	signPost.Material = Enum.Material.WoodPlanks
	signPost.Color = Color3.fromRGB(92, 60, 34)
	signPost.Parent = folder

	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	signGui.Parent = signPost
	local signLbl = Instance.new("TextLabel")
	signLbl.BackgroundColor3 = Color3.fromRGB(18, 28, 48)
	signLbl.Size = UDim2.fromScale(1, 1)
	signLbl.Font = Enum.Font.FredokaOne
	signLbl.TextScaled = true
	signLbl.TextColor3 = Color3.fromRGB(255, 224, 96)
	signLbl.Text = "SAIL  ->  FISH  ->  DOCK TO KEEP"
	signLbl.Parent = signGui

	-- FishMerchant Station
	local merchPos = base + Vector3.new(-14, 0, -8)
	local fishingAssets = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Fishing")
	local merchTpl = fishingAssets and fishingAssets:FindFirstChild("FishMerchant")
	if merchTpl and merchTpl:IsA("Model") then
		local npc = merchTpl:Clone()
		npc.Name = "LobbyFishMerchant"
		for _, d in ipairs(npc:GetDescendants()) do
			if d:IsA("BasePart") then d.CanCollide = false end
		end
		local root = npc.PrimaryPart or npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChildWhichIsA("BasePart")
		if root and root:IsA("BasePart") then
			root.Anchored = true
			npc:PivotTo(CFrame.new(merchPos + Vector3.new(0, 3, 0)))
			local bottomY = root.Position.Y - root.Size.Y * 0.5
			local dy = merchPos.Y - bottomY
			npc:PivotTo(npc:GetPivot() + Vector3.new(0, dy, 0))
			CollectionService:AddTag(root, "VantaSell")
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "LobbySellPrompt"
			pr.KeyboardKeyCode = Enum.KeyCode.E
			pr.ActionText = "Sell Fish"
			pr.ObjectText = "Fish Merchant"
			pr.HoldDuration = 0.15
			pr.MaxActivationDistance = 16
			pr.RequiresLineOfSight = false
			pr.Parent = root
			pr.Triggered:Connect(function(p)
				if _shopEvent then _shopEvent:FireClient(p, { Action = "OpenMerchant" }) end
			end)
		end
		CollectionService:AddTag(npc, "VantaSell")
		npc.Parent = folder
	else
		local stand = Instance.new("Part")
		stand.Name = "LobbyFishMerchantStand"
		stand.Size = Vector3.new(6, 4, 6)
		stand.Position = merchPos + Vector3.new(0, 2, 0)
		stand.Anchored = true
		stand.Material = Enum.Material.WoodPlanks
		stand.Color = Color3.fromRGB(184, 124, 58)
		stand.Parent = folder
		CollectionService:AddTag(stand, "VantaSell")
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "LobbySellPrompt"
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr.ActionText = "Sell Fish"
		pr.ObjectText = "Fish Merchant"
		pr.HoldDuration = 0.15
		pr.MaxActivationDistance = 16
		pr.RequiresLineOfSight = false
		pr.Parent = stand
		pr.Triggered:Connect(function(p)
			if _shopEvent then _shopEvent:FireClient(p, { Action = "OpenMerchant" }) end
		end)
	end

	-- RodShop Stand
	local rodStand = Instance.new("Part")
	rodStand.Name = "LobbyRodShopStand"
	rodStand.Size = Vector3.new(6, 4, 6)
	rodStand.Position = base + Vector3.new(14, 2, -8)
	rodStand.Anchored = true
	rodStand.Material = Enum.Material.WoodPlanks
	rodStand.Color = Color3.fromRGB(58, 124, 168)
	rodStand.Parent = folder
	local rodPr = Instance.new("ProximityPrompt")
	rodPr.Name = "LobbyRodPrompt"
	rodPr.KeyboardKeyCode = Enum.KeyCode.E
	rodPr.ActionText = "Open Rod Shop"
	rodPr.ObjectText = "Fishing Rod Shop"
	rodPr.HoldDuration = 0.15
	rodPr.MaxActivationDistance = 16
	rodPr.RequiresLineOfSight = false
	rodPr.Parent = rodStand
	rodPr.Triggered:Connect(function(p)
		if _shopEvent then _shopEvent:FireClient(p, { Action = "OpenRodShop" }) end
	end)

	-- Decorate Lobby dock with Vanta Palms & Growth (foliage non-colliding)
	local portProps = fishingAssets and fishingAssets:FindFirstChild("PortProps")
	if portProps then
		local decor = Instance.new("Folder")
		decor.Name = "LobbyPortProps"
		decor.Parent = folder
		local palms = portProps:FindFirstChild("Palms")
		local growth = portProps:FindFirstChild("Growth")
		local palmPairs = {
			{ "PalmATrunk", "PalmACrown" },
			{ "PalmBTrunk", "PalmBCrown" },
			{ "PalmCTrunk", "PalmCCrown" },
		}
		local growthList = if growth then growth:GetChildren() else {}
		local offsets = { Vector3.new(-22, 0, -14), Vector3.new(22, 0, -14), Vector3.new(-20, 0, 4), Vector3.new(20, 0, 4) }
		for i, off in ipairs(offsets) do
			local targetPos = base + off
			if palms then
				local pair = palmPairs[((i - 1) % #palmPairs) + 1]
				local tSrc = palms:FindFirstChild(pair[1])
				local cSrc = palms:FindFirstChild(pair[2])
				if tSrc and tSrc:IsA("BasePart") then
					local trunkBase = Vector3.new(tSrc.Position.X, tSrc.Position.Y - tSrc.Size.Y * 0.5, tSrc.Position.Z)
					local delta = targetPos - trunkBase
					for _, srcPart in ipairs({ tSrc, cSrc }) do
						if srcPart and srcPart:IsA("BasePart") then
							local cl = srcPart:Clone()
							cl.Anchored = true
							cl.CanCollide = false
							cl.Position = srcPart.Position + delta
							cl.Parent = decor
						end
					end
				end
			end
			local gSrc = if #growthList > 0 then growthList[((i - 1) % #growthList) + 1] else nil
			if gSrc and (gSrc:IsA("Model") or gSrc:IsA("BasePart")) then
				local gCl = gSrc:Clone()
				for _, d in ipairs(gCl:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
					end
				end
				if gCl:IsA("Model") then
					gCl:PivotTo(CFrame.new(targetPos + Vector3.new(2, 0, 2)))
				elseif gCl:IsA("BasePart") then
					gCl.Anchored = true
					gCl.CanCollide = false
					gCl.Position = targetPos + Vector3.new(2, gCl.Size.Y * 0.5 - 0.15, 2)
				end
				gCl.Parent = decor
			end
		end
	end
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

	local econFunc = remotesFolder:FindFirstChild("STS_PortEconomyAction")
	if not (econFunc and econFunc:IsA("RemoteFunction")) then
		local rf = Instance.new("RemoteFunction")
		rf.Name = "STS_PortEconomyAction"
		rf.Parent = remotesFolder
		econFunc = rf
	end

	local econTimes: { [Player]: { number } } = {}
	local econHeavyAt: { [Player]: number } = {}
	local fishActAt: { [Player]: number } = {}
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
			if now - t < 1.0 then table.insert(pruned, t) end
		end
		if #pruned >= 10 then
			econTimes[player] = pruned
			return { Ok = false, Reason = "RATE_LIMITED" }
		end
		table.insert(pruned, now)
		econTimes[player] = pruned

		if action == "SellFish" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local res = DataStoreProfileService.SellFish(player, arg1)
			if res.Ok then
				local held = _heldTools[player]
				if held and held:GetAttribute("FishUid") == arg1 then
					clearHeldFish(player)
				end
				if res.SoldFish and #res.SoldFish > 0 and _fxRemote then
					_fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
				end
			end
			return res
		elseif action == "SellAllFish" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			local maxOrder = if type(arg1) == "number" then arg1 else nil
			local res = DataStoreProfileService.SellAllFish(player, maxOrder)
			if res.Ok then
				local held = _heldTools[player]
				if held then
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
				if res.SoldFish and #res.SoldFish > 0 and _fxRemote then
					_fxRemote:FireAllClients({ Action = "SellToss", Player = player, Fish = res.SoldFish })
				end
			end
			return res
		elseif action == "BuyRod" then
			if (now - (econHeavyAt[player] or 0)) < 0.25 then
				return { Ok = false, Reason = "RATE_LIMITED" }
			end
			econHeavyAt[player] = now
			return DataStoreProfileService.BuyRod(player, arg1)
		elseif action == "EquipRod" then
			return DataStoreProfileService.EquipRod(player, arg1)
		elseif action == "ToggleFavorite" then
			return DataStoreProfileService.ToggleFavorite(player, arg1)
		end
		return { Ok = false, Reason = "UNKNOWN_ACTION" }
	end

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
		econTimes[player] = nil
		econHeavyAt[player] = nil
		fishActAt[player] = nil
		clearHeldFish(player)
	end)

	buildStations()
end

return LobbyFishingService
