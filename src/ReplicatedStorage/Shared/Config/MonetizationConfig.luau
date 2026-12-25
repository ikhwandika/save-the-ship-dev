--!strict
-- MonetizationConfig (Soft Launch v1.0): 5 Core Products (3 Gamepasses + 2 DevProducts).
-- Fill real Creator Hub IDs before flipping FeatureFlags.MonetizationEnabled = true.
-- Zero paid RNG; additive boost stacking capped at 2.35x permanent (+1.0x Ship-Wide in DOCKED).

export type GamepassDef = {
	Key: string,
	Id: number, -- Set real GamePassId from Creator Hub (0 = placeholder)
	PriceRobux: number,
	DisplayName: string,
	Description: string,
	AttributeName: string,
}

export type DevProductDef = {
	Key: string,
	Id: number, -- Set real DeveloperProductId from Creator Hub (0 = placeholder)
	PriceRobux: number,
	DisplayName: string,
	Description: string,
	CoinGrant: number?,
}

local MonetizationConfig = {}

MonetizationConfig.Gamepasses = {
	TwoXCoinsXP = {
		Key = "TwoXCoinsXP",
		Id = 0,
		PriceRobux = 129,
		DisplayName = "2x Coins & XP",
		Description = "+1.0x additive Coin & XP bonus every voyage.",
		AttributeName = "GP_TwoXCoinsXP",
	},
	MasterToolbelt = {
		Key = "MasterToolbelt",
		Id = 0,
		PriceRobux = 149,
		DisplayName = "Master Toolbelt",
		Description = "+15% repair/bilge speed, 2x Tool Rack reach & instant open, waist belt.",
		AttributeName = "GP_MasterToolbelt",
	},
	VIPCaptain = {
		Key = "VIPCaptain",
		Id = 0,
		PriceRobux = 249,
		DisplayName = "VIP Captain",
		Description = "Gold [CAPTAIN] tag, +0.25x additive Coins, Lobby aura.",
		AttributeName = "GP_VIPCaptain",
	},
} :: { [string]: GamepassDef }

MonetizationConfig.DevProducts = {
	StarterCoinPack = {
		Key = "StarterCoinPack",
		Id = 0,
		PriceRobux = 35,
		DisplayName = "Starter Coin Pack (500)",
		Description = "Instant +500 Coins for Harbor Shop gear.",
		CoinGrant = 500,
	},
	ShipWide2xBoost = {
		Key = "ShipWide2xBoost",
		Id = 0,
		PriceRobux = 29,
		DisplayName = "Ship-Wide 2x Coin Boost",
		Description = "+1.0x Coins for the entire crew this round (DOCKED only).",
	},
} :: { [string]: DevProductDef }

function MonetizationConfig.ComputeCoinMultiplier(has2x: boolean, hasVIP: boolean, isGroup: boolean, hasShipWide: boolean?): number
	local mult = 1.0
	if has2x then
		mult += 1.0
	end
	if hasVIP then
		mult += 0.25
	end
	if isGroup then
		mult += 0.10
	end
	if hasShipWide then
		mult += 1.0
	end
	return mult
end

function MonetizationConfig.ComputeXPMultiplier(has2x: boolean): number
	return if has2x then 2.0 else 1.0
end

function MonetizationConfig.FindProductById(productId: number): DevProductDef?
	if productId <= 0 then
		return nil
	end
	for _, prod in pairs(MonetizationConfig.DevProducts) do
		if prod.Id == productId then
			return prod
		end
	end
	return nil
end

function MonetizationConfig.FindGamepassById(passId: number): GamepassDef?
	if passId <= 0 then
		return nil
	end
	for _, gp in pairs(MonetizationConfig.Gamepasses) do
		if gp.Id == passId then
			return gp
		end
	end
	return nil
end

return table.freeze(MonetizationConfig)
