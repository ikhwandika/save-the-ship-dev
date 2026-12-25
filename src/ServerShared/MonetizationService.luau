--!strict
-- MonetizationService (Server-Only, Soft Launch v1.0):
--   * Single MarketplaceService.ProcessReceipt handler in entire repo.
--   * Idempotent against DataStoreProfileService.ProcessedReceipts (max 100 ring buffer).
--   * Live PromptGamePassPurchaseFinished activation + Master Toolbelt / VIP cosmetic hooks.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared:WaitForChild("Core"):WaitForChild("AssetRegistry"))
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local MonetizationConfig = require(Shared:WaitForChild("Config"):WaitForChild("MonetizationConfig"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))

local ServerShared = script.Parent
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))

local MonetizationService = {}

local _initialized = false
local _monetRemote: RemoteEvent? = nil
local _promptCooldown: { [Player]: number } = {}
local _shipBoostPurchaseInFlight = false

local function attachMasterBeltCosmetic(player: Player, char: Model)
	if player:GetAttribute("GP_MasterToolbelt") ~= true then return end
	if char:FindFirstChild("STS_MasterUtilityBelt") then return end
	local tpl = AssetRegistry.GetAsset("MasterUtilityBelt", "Cosmetics")
	local waistPart = (char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if tpl and tpl:IsA("Model") and tpl.PrimaryPart and waistPart then
		local clone = tpl:Clone()
		clone.Name = "STS_MasterUtilityBelt"
		for _, desc in ipairs(clone:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = false
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.Massless = true
			end
		end
		clone:PivotTo(waistPart.CFrame)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = waistPart
		weld.Part1 = clone.PrimaryPart
		weld.Parent = clone.PrimaryPart
		clone.Parent = char
	end
end

local function attachVIPAura(player: Player, char: Model)
	if player:GetAttribute("GP_VIPCaptain") ~= true then return end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or hrp:FindFirstChild("STS_VIPCaptainAura") then return end
	local p = Instance.new("ParticleEmitter")
	p.Name = "STS_VIPCaptainAura"
	p.Color = ColorSequence.new(Color3.fromRGB(255, 214, 72))
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	p.Lifetime = NumberRange.new(0.8, 1.3)
	p.Speed = NumberRange.new(1, 2.5)
	p.Rate = 6
	p.Parent = hrp
end

local function applyPlayerPerks(player: Player)
	local char = player.Character
	if char then
		attachMasterBeltCosmetic(player, char)
		attachVIPAura(player, char)
	end
end

local function ownsGamePassWithRetry(userId: number, passId: number): (boolean, boolean)
	for attempt = 1, 3 do
		local ok, res = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(userId, passId)
		end)
		if ok then
			return true, res == true
		end
		if attempt < 3 then
			task.wait(0.4 * attempt)
		end
	end
	return false, false
end

local function syncGamepassesAndGroup(player: Player)
	for _, gp in pairs(MonetizationConfig.Gamepasses) do
		local owns = player:GetAttribute(gp.AttributeName) == true
		if not owns and gp.Id > 0 then
			local ok, res = ownsGamePassWithRetry(player.UserId, gp.Id)
			if ok and res == true then
				owns = true
			end
		end
		if player:GetAttribute(gp.AttributeName) == true then
			owns = true
		end
		if not player.Parent then
			return
		end
		player:SetAttribute(gp.AttributeName, owns)
	end

	local inGroup = player:GetAttribute("STS_GroupMember") == true
	if not inGroup and PlaceConfig.GroupId > 0 then
		local ok, res = pcall(function()
			return player:IsInGroupAsync(PlaceConfig.GroupId)
		end)
		if ok and res == true then
			inGroup = true
		end
	end
	if player:GetAttribute("STS_GroupMember") == true then
		inGroup = true
	end
	if not player.Parent then
		return
	end
	player:SetAttribute("STS_GroupMember", inGroup)
	applyPlayerPerks(player)
	if player:GetAttribute("GP_VIPCaptain") == true then
		player:SetAttribute("STS_FishCap", DataStoreProfileService.GetFishInventoryCap(player))
		DataStoreProfileService.SyncFishingProfile(player)
	end
end

function MonetizationService.GetPlayerCoinMultiplier(player: Player): number
	local has2x = player:GetAttribute("GP_TwoXCoinsXP") == true
	local hasVIP = player:GetAttribute("GP_VIPCaptain") == true
	local isGroup = player:GetAttribute("STS_GroupMember") == true
	local hasShipWide = workspace:GetAttribute("STS_ShipWide2xBoost") == true
	return MonetizationConfig.ComputeCoinMultiplier(has2x, hasVIP, isGroup, hasShipWide)
end

function MonetizationService.GetPlayerXPMultiplier(player: Player): number
	return MonetizationConfig.ComputeXPMultiplier(player:GetAttribute("GP_TwoXCoinsXP") == true)
end

function MonetizationService.ActivateShipWideBoost(buyerName: string?)
	workspace:SetAttribute("STS_ShipWide2xBoost", true)
	workspace:SetAttribute("STS_ShipWide2xBuyer", buyerName or "Crew")
end

function MonetizationService.ResetRoundBoost()
	workspace:SetAttribute("STS_ShipWide2xBoost", false)
	workspace:SetAttribute("STS_ShipWide2xBuyer", "")
end

function MonetizationService.ProcessReceiptInternal(receiptInfo: { PlayerId: number, ProductId: number, PurchaseId: string }, overrideProductKey: string?): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player or not player.Parent then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptId = tostring(receiptInfo.PurchaseId or "")
	if receiptId == "" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local prod = if type(overrideProductKey) == "string"
		then MonetizationConfig.DevProducts[overrideProductKey]
		else MonetizationConfig.FindProductById(receiptInfo.ProductId)

	if not prod then
		warn(string.format("[MonetizationService] Unknown ProductId=%s", tostring(receiptInfo.ProductId)))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if prod.Key == "ShipWide2xBoost" then
		if _shipBoostPurchaseInFlight then
			warn(string.format("[MonetizationService] Deferring ShipWide2xBoost receipt for %s (inFlight=true)", player.Name))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if DataStoreProfileService.HasProcessedReceipt(player, receiptId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local phase = workspace:GetAttribute("VS08_VoyagePhase")
		if phase ~= "DOCKED" or workspace:GetAttribute("STS_ShipWide2xBoost") == true then
			warn(string.format("[MonetizationService] Deferring ShipWide2xBoost receipt for %s (phase=%s, active=%s)", player.Name, tostring(phase), tostring(workspace:GetAttribute("STS_ShipWide2xBoost"))))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		_shipBoostPurchaseInFlight = true
		local coinGrant = prod.CoinGrant or 0
		local callOk, savedOk, alreadyProcessed = pcall(DataStoreProfileService.ProcessReceiptAtomic, player, receiptId, coinGrant)
		if callOk and savedOk and not alreadyProcessed and workspace:GetAttribute("STS_ShipWide2xBoost") ~= true then
			MonetizationService.ActivateShipWideBoost(player.DisplayName)
		end
		_shipBoostPurchaseInFlight = false
		if not (callOk and savedOk) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local coinGrant = prod.CoinGrant or 0
	local savedOk, alreadyProcessed = DataStoreProfileService.ProcessReceiptAtomic(player, receiptId, coinGrant)
	if not savedOk then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Init(remotesFolder: Folder)
	if not RunService:IsServer() or _initialized then
		return
	end
	_initialized = true

	local re = Net.GetEvent(Net.Events.VS10_MonetizationAction)
	_monetRemote = re

	re.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local now = os.clock()
		if now - (_promptCooldown[player] or 0) < 0.8 then return end
		_promptCooldown[player] = now

		if not FeatureFlags.MonetizationEnabled then
			re:FireClient(player, { Action = "Notice", Message = "Store purchases open at Soft Launch!" })
			return
		end

		if payload.Action == "PromptGamePass" and type(payload.PassKey) == "string" then
			local gp = MonetizationConfig.Gamepasses[payload.PassKey]
			if gp and gp.Id > 0 then
				pcall(function()
					MarketplaceService:PromptGamePassPurchase(player, gp.Id)
				end)
			else
				re:FireClient(player, { Action = "Notice", Message = "Gamepass ID not configured yet." })
			end
		elseif payload.Action == "PromptProduct" and type(payload.ProductKey) == "string" then
			if payload.ProductKey == "ShipWide2xBoost" then
				local phase = tostring(workspace:GetAttribute("VS08_VoyagePhase") or "")
				if phase ~= "DOCKED" then
					re:FireClient(player, { Action = "Notice", Message = "Ship-Wide Boost is only available while DOCKED in Gameplay." })
					return
				end
				if workspace:GetAttribute("STS_ShipWide2xBoost") == true then
					re:FireClient(player, { Action = "Notice", Message = "Ship-Wide Boost is already active for this voyage!" })
					return
				end
			end
			local prod = MonetizationConfig.DevProducts[payload.ProductKey]
			if prod and prod.Id > 0 then
				pcall(function()
					MarketplaceService:PromptProductPurchase(player, prod.Id)
				end)
			else
				re:FireClient(player, { Action = "Notice", Message = "Product ID not configured yet." })
			end
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
		if not wasPurchased then return end
		local gp = MonetizationConfig.FindGamepassById(passId)
		if gp then
			local ownsOk, ownsPass = ownsGamePassWithRetry(player.UserId, passId)
			if not ownsOk or not ownsPass or not player.Parent then
				return
			end
			player:SetAttribute(gp.AttributeName, true)
			applyPlayerPerks(player)
			if gp.Key == "VIPCaptain" then
				player:SetAttribute("STS_FishCap", DataStoreProfileService.GetFishInventoryCap(player))
				DataStoreProfileService.SyncFishingProfile(player)
			end
			if _monetRemote then
				_monetRemote:FireClient(player, { Action = "PassActivated", PassKey = gp.Key, DisplayName = gp.DisplayName })
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		return MonetizationService.ProcessReceiptInternal(receiptInfo, nil)
	end

	local function hookPlayer(p: Player)
		p.CharacterAdded:Connect(function()
			task.defer(applyPlayerPerks, p)
		end)
		task.spawn(syncGamepassesAndGroup, p)
	end

	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		_promptCooldown[p] = nil
	end)
end

return MonetizationService
