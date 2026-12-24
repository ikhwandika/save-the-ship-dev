--!strict
-- GroupAndCodeService (Soft Launch v1.0): Persistent Roblox Group verification + Promo Code Redeem.
-- Stores RedeemedCodes in DataStoreProfileService (no volatile RAM, no leaked promo codes in UI).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ServerScriptService = game:GetService("ServerScriptService")
local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))

local GroupAndCodeService = {}

type CodeReward = {
	Coins: number,
	ItemId: string?,
	Message: string,
}

local PROMO_CODES: { [string]: CodeReward } = {
	MAYDAY2026 = { Coins = 100, ItemId = "SailorCap", Message = "Redeemed! +100 Coins & Sailor Cap unlocked!" },
	KRAKEN = { Coins = 75, ItemId = nil, Message = "Redeemed! +75 Coins!" },
	SAILOR = { Coins = 50, ItemId = nil, Message = "Redeemed! +50 Coins!" },
}

local _groupVerified: { [number]: boolean } = {}
local _cooldown: { [Player]: number } = {}

function GroupAndCodeService.Init(remotesFolder: Folder)
	local existing = remotesFolder:FindFirstChild("VS09_RedeemCode")
	local re: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		re = existing
	else
		re = Instance.new("RemoteEvent")
		re.Name = "VS09_RedeemCode"
		re.Parent = remotesFolder
	end

	local stands = Workspace:FindFirstChild("LobbyStands")
	local codeStand = if stands then stands:FindFirstChild("Stand_CodeRedeem") else nil
	local codePrompt = if codeStand then codeStand:FindFirstChildOfClass("ProximityPrompt") or codeStand:FindFirstChild("StandPrompt", true) :: ProximityPrompt? else nil
	if codePrompt and codePrompt:IsA("ProximityPrompt") then
		codePrompt.Triggered:Connect(function(player: Player)
			re:FireClient(player, { Action = "OpenModal", GroupVerified = _groupVerified[player.UserId] == true })
		end)
	end

	re.OnServerEvent:Connect(function(player: Player, payload: any)
		local now = os.clock()
		if now - (_cooldown[player] or 0) < 0.8 then return end
		_cooldown[player] = now

		if type(payload) == "table" and payload.Action == "VerifyGroup" then
			if _groupVerified[player.UserId] then
				re:FireClient(player, { Action = "Result", Ok = true, Message = "Group already verified! (+10% Coin perk active)" })
				return
			end
			if PlaceConfig.GroupId <= 0 then
				if RunService:IsStudio() then
					_groupVerified[player.UserId] = true
					player:SetAttribute("STS_GroupMember", true)
					re:FireClient(player, { Action = "Result", Ok = true, Message = "Group Perk Verified! (+10% Coin perk active)" })
				else
					re:FireClient(player, { Action = "Result", Ok = false, Message = "Group verification is not configured yet." })
				end
				return
			end
			local ok, inGroup = pcall(function()
				return player:IsInGroupAsync(PlaceConfig.GroupId)
			end)
			if ok and inGroup then
				_groupVerified[player.UserId] = true
				player:SetAttribute("STS_GroupMember", true)
				re:FireClient(player, { Action = "Result", Ok = true, Message = "Group Member Verified! (+10% Coin perk unlocked)" })
			else
				re:FireClient(player, { Action = "Result", Ok = false, Message = "Join our Roblox Group first, then click Verify again!" })
			end
			return
		end

		local code = if type(payload) == "string" then payload elseif type(payload) == "table" and type(payload.Code) == "string" then payload.Code else nil
		if not code or #code > 64 then return end

		local clean = string.upper((string.gsub(code, "%s+", "")))
		local reward = PROMO_CODES[clean]
		if not reward then
			re:FireClient(player, { Action = "Result", Ok = false, MessageKey = "LOBBY_CODE_INVALID", Message = "Invalid or expired code." })
			return
		end
		local ok, status = DataStoreProfileService.RedeemCode(player, clean, reward.Coins, reward.ItemId)
		if not ok then
			if status == "ALREADY_REDEEMED" then
				re:FireClient(player, { Action = "Result", Ok = false, MessageKey = "LOBBY_CODE_ALREADY", Message = "Code already redeemed!" })
			else
				re:FireClient(player, { Action = "Result", Ok = false, Message = "Unable to redeem code right now (" .. tostring(status) .. ")." })
			end
			return
		end
		re:FireClient(player, { Action = "Result", Ok = true, Message = reward.Message })
	end)

	Players.PlayerRemoving:Connect(function(p: Player)
		_cooldown[p] = nil
		_groupVerified[p.UserId] = nil
	end)
end

return GroupAndCodeService
