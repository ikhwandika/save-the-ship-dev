--!strict
-- ShopCatalog (Soft Launch v1.0): 6-Item Mini Coin Shop (6,730 Coins total sink).
-- Tool Skins and Tesla Cannon T4 are deferred to Update 1.1.

export type ShopItemCategory = "Hat" | "Weapon" | "Horn"

export type ShopItemDef = {
	Id: string,
	DisplayName: string,
	Category: ShopItemCategory,
	Price: number,
	Description: string,
	SoundId: string?,
}

local ShopCatalog = {}

ShopCatalog.Items = {
	{
		Id = "SailorCap",
		DisplayName = "Sailor Cap",
		Category = "Hat",
		Price = 180,
		Description = "Crisp white deckhand cap.",
	},
	{
		Id = "MemeFoghornPack",
		DisplayName = "Meme / Foghorn Pack",
		Category = "Horn",
		Price = 250,
		Description = "Replaces ship horn with deep foghorn blast.",
		SoundId = "rbxassetid://9114221580",
	},
	{
		Id = "PirateBandana",
		DisplayName = "Pirate Bandana",
		Category = "Hat",
		Price = 450,
		Description = "Crimson sea-raider bandana.",
	},
	{
		Id = "FlarePistol",
		DisplayName = "Flare Gun (Tier 2)",
		Category = "Weapon",
		Price = 550,
		Description = "1.25 dmg + bright night illumination.",
	},
	{
		Id = "HarpoonLauncher",
		DisplayName = "Harpoon Launcher (Tier 3)",
		Category = "Weapon",
		Price = 1800,
		Description = "1.85 dmg, 3-mag heavy knockback harpoon.",
	},
	{
		Id = "GrandAdmiralHat",
		DisplayName = "Grand Admiral Hat",
		Category = "Hat",
		Price = 3500,
		Description = "Gold-trimmed bicorne for veteran captains.",
	},
} :: { ShopItemDef }

local _byId: { [string]: ShopItemDef } = {}
for _, item in ipairs(ShopCatalog.Items) do
	_byId[item.Id] = item
end

function ShopCatalog.Get(itemId: string?): ShopItemDef?
	if type(itemId) ~= "string" then
		return nil
	end
	return _byId[itemId]
end

function ShopCatalog.GetNextUnownedTarget(coins: number, ownedMap: { [string]: boolean }?): { Item: ShopItemDef, Remaining: number, Progress: number }?
	local owned = ownedMap or {}
	for _, item in ipairs(ShopCatalog.Items) do
		if not owned[item.Id] then
			local rem = math.max(0, item.Price - math.max(0, coins))
			local prog = math.clamp(if item.Price > 0 then coins / item.Price else 1, 0, 1)
			return {
				Item = item,
				Remaining = rem,
				Progress = prog,
			}
		end
	end
	return nil
end

return table.freeze(ShopCatalog)
