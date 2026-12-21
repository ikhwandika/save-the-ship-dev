--!strict
-- GroupAndCodeService (VS-09): Roblox Group verification + Promo Code Redeem preview (session-safe until Track 2).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))

local GroupAndCodeService = {}

local PROMO_CODES: { [string]: string } = {
	MAYDAY2026 = "Code Redeemed! (Preview: +100 Coins & Sailor Hat — saved in Track 2!)",
	KRAKEN = "Code Redeemed! (Preview: Kraken Hunter Badge — saved in Track 2!)",
	SAILOR = "Code Redeemed! (Preview: +50 Coins — saved in Track 2!)",
}

local _redeemed: { [number]: { [string]: boolean } } = {}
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
				re:FireClient(player, { Action = "Result", Ok = true, Message = "Group already verified! (+10% Coin perk active in Track 2)" })
				return
			end
			if PlaceConfig.GroupId <= 0 then
				_groupVerified[player.UserId] = true
				re:FireClient(player, { Action = "Result", Ok = true, Message = "Group Perk Verified! (Preview mode — bind GroupId in PlaceConfig)" })
				return
			end
			local ok, inGroup = pcall(function()
				return player:IsInGroup(PlaceConfig.GroupId)
			end)
			if ok and inGroup then
				_groupVerified[player.UserId] = true
				re:FireClient(player, { Action = "Result", Ok = true, Message = "Group Member Verified! (+10% Coin perk unlocked for Track 2)" })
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
			re:FireClient(player, { Action = "Result", Ok = false, Message = "Invalid code! Try MAYDAY2026, SAILOR, or KRAKEN." })
			return
		end
		local userRedeemed = _redeemed[player.UserId]
		if not userRedeemed then
			userRedeemed = {}
			_redeemed[player.UserId] = userRedeemed
		end
		if userRedeemed[clean] then
			re:FireClient(player, { Action = "Result", Ok = false, Message = "Code already redeemed this session!" })
			return
		end
		userRedeemed[clean] = true
		re:FireClient(player, { Action = "Result", Ok = true, Message = reward })
	end)

	Players.PlayerRemoving:Connect(function(p: Player)
		_cooldown[p] = nil
		_redeemed[p.UserId] = nil
		_groupVerified[p.UserId] = nil
	end)
end

return GroupAndCodeService
