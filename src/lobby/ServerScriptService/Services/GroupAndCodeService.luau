--!strict
-- GroupAndCodeService (VS-09): Group check + Promo Code Redeem preview (session-only until Track 2).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local GroupAndCodeService = {}

local PROMO_CODES: { [string]: string } = {
	MAYDAY2026 = "Code Redeemed! (Preview: +100 Coins & Sailor Hat — saved in Track 2!)",
	KRAKEN = "Code Redeemed! (Preview: Kraken Hunter Badge — saved in Track 2!)",
	SAILOR = "Code Redeemed! (Preview: +50 Coins — saved in Track 2!)",
}

local _redeemed: { [number]: { [string]: boolean } } = {}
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
			re:FireClient(player, { Action = "OpenModal" })
		end)
	end

	re.OnServerEvent:Connect(function(player: Player, code: any)
		if type(code) ~= "string" then return end
		local now = os.clock()
		if now - (_cooldown[player] or 0) < 1.0 then return end
		_cooldown[player] = now

		local clean = string.upper((string.gsub(code, "%s+", "")))
		local reward = PROMO_CODES[clean]
		if not reward then
			re:FireClient(player, { Action = "Result", Ok = false, Message = "Invalid code! Try MAYDAY2026 or SAILOR." })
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
	end)
end

return GroupAndCodeService
