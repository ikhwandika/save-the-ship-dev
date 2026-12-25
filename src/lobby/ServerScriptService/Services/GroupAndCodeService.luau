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
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))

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

function GroupAndCodeService.Init(_remotesFolder: Folder?)
	local re = Net.GetEvent(Net.Events.VS09_RedeemCode)

	local stands = Workspace:FindFirstChild("LobbyStands")
	local codeStand = if stands then stands:FindFirstChild("Stand_CodeRedeem") else nil
	local codePrompt = if codeStand then codeStand:FindFirstChildOfClass("ProximityPrompt") or codeStand:FindFirstChild("StandPrompt", true) :: ProximityPrompt? else nil
	if codePrompt and codePrompt:IsA("ProximityPrompt") then
		codePrompt.Triggered:Connect(function(player: Player)
			re:FireClient(player, { Action = "OpenModal", GroupVerified = _groupVerified[player.UserId] == true })
		end)
	end

	local _failedCodeCount: { [Player]: number } = {}
	local _codeBackoffUntil: { [Player]: number } = {}

	re.OnServerEvent:Connect(function(player: Player, payload: any)
		local now = os.clock()
		if now - (_cooldown[player] or 0) < 0.8 then return end
		_cooldown[player] = now

		if type(payload) == "table" and payload.Action == "VerifyGroup" then
			if DataStoreProfileService.IsSessionReleased(player) then return end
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
				if not player.Parent then return end
				_groupVerified[player.UserId] = true
				player:SetAttribute("STS_GroupMember", true)
				re:FireClient(player, { Action = "Result", Ok = true, Message = "Group Member Verified! (+10% Coin perk unlocked)" })
			else
				if not player.Parent then return end
				re:FireClient(player, { Action = "Result", Ok = false, Message = "Join our Roblox Group first, then click Verify again!" })
			end
			return
		end

		local code = if type(payload) == "string" then payload elseif type(payload) == "table" and type(payload.Code) == "string" then payload.Code else nil
		if not code then return end
		local charLen = utf8.len(code)
		if not charLen or charLen > 32 then return end

		if now < (_codeBackoffUntil[player] or 0) then
			re:FireClient(player, { Action = "Result", Ok = false, MessageKey = "LOBBY_CODE_WAIT", Message = "Too many attempts. Please wait a moment." })
			return
		end

		local clean = string.upper((string.gsub(code, "%s+", "")))
		local reward = PROMO_CODES[clean]
		if not reward then
			local fails = (_failedCodeCount[player] or 0) + 1
			_failedCodeCount[player] = fails
			if fails >= 2 then
				_codeBackoffUntil[player] = now + math.min(30, 1.5 * (2 ^ (fails - 2)))
			end
			re:FireClient(player, { Action = "Result", Ok = false, MessageKey = "LOBBY_CODE_INVALID", Message = "Invalid or expired code." })
			return
		end
		local ok, status = DataStoreProfileService.RedeemCode(player, clean, reward.Coins, reward.ItemId)
		if not player.Parent then return end
		if not ok then
			if status == "ALREADY_REDEEMED" then
				re:FireClient(player, { Action = "Result", Ok = false, MessageKey = "LOBBY_CODE_ALREADY", Message = "Code already redeemed!" })
			else
				re:FireClient(player, { Action = "Result", Ok = false, Message = "Unable to redeem code right now (" .. tostring(status) .. ")." })
			end
			return
		end
		_failedCodeCount[player] = nil
		_codeBackoffUntil[player] = nil
		re:FireClient(player, { Action = "Result", Ok = true, Message = reward.Message })
	end)

	Players.PlayerRemoving:Connect(function(p: Player)
		_cooldown[p] = nil
		_failedCodeCount[p] = nil
		_codeBackoffUntil[p] = nil
		_groupVerified[p.UserId] = nil
	end)
end

return GroupAndCodeService
