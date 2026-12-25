--!strict
-- FishCatalog (V2.1 + Owner Override D2): 26 VantaFishing species with 100% original Vanta Weight & Length
-- (0.2 - 90,000 kg), normalized V2.1 BaseValue sell curve, Swim/Monster metadata, and Giant 2x-5x non-snap trophy rules.

export type FishRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"
export type SwimStyle = "fish" | "stiff" | "shark" | "flat" | "ray" | "eel" | "serpent" | "puff"

export type FishDef = {
	Id: string,
	DisplayName: string,
	ModelName: string,
	Rarity: FishRarity,
	Chance: number,
	WeightMinKg: number,
	WeightMaxKg: number,
	BaseValue: number,
	Speed: number,
	Length: number,
	Back: number,
	Swim: SwimStyle,
	Color: Color3,
	ActPools: { number },
	MinSector: number,
	Monster: boolean?,
	NoseOffset: number?,
	MouthOffset: Vector3?,
	GiantTrophyNonSnap: boolean,
}

export type MutationDef = {
	Id: string,
	DisplayName: string,
	WeightMultRange: { number },
	ValueMult: number,
	NonSnap: boolean,
}

local FishCatalog = {}

FishCatalog.RarityOrder = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Secret = 7,
} :: { [FishRarity]: number }

export type RarityMetaDef = {
	Order: number,
	Color: Color3,
	GlowColor: Color3?,
	HideInBestiaryUntilCaught: boolean,
}

FishCatalog.RarityMeta = {
	Common = { Order = 1, Color = Color3.fromRGB(185, 198, 210), GlowColor = nil, HideInBestiaryUntilCaught = false },
	Uncommon = { Order = 2, Color = Color3.fromRGB(92, 214, 128), GlowColor = nil, HideInBestiaryUntilCaught = false },
	Rare = { Order = 3, Color = Color3.fromRGB(78, 166, 255), GlowColor = nil, HideInBestiaryUntilCaught = false },
	Epic = { Order = 4, Color = Color3.fromRGB(178, 96, 255), GlowColor = nil, HideInBestiaryUntilCaught = false },
	Legendary = { Order = 5, Color = Color3.fromRGB(255, 188, 56), GlowColor = nil, HideInBestiaryUntilCaught = false },
	Mythic = { Order = 6, Color = Color3.fromRGB(255, 76, 118), GlowColor = Color3.fromRGB(255, 140, 175), HideInBestiaryUntilCaught = false },
	Secret = { Order = 7, Color = Color3.fromRGB(0, 245, 255), GlowColor = Color3.fromRGB(130, 60, 255), HideInBestiaryUntilCaught = true },
} :: { [FishRarity]: RarityMetaDef }

FishCatalog.Mutations = {
	Normal = { Id = "Normal", DisplayName = "Normal", WeightMultRange = { 1.0, 1.0 }, ValueMult = 1.0, NonSnap = true },
	Glowing = { Id = "Glowing", DisplayName = "Glowing", WeightMultRange = { 1.0, 1.2 }, ValueMult = 1.35, NonSnap = true },
	Stormborn = { Id = "Stormborn", DisplayName = "Stormborn", WeightMultRange = { 1.1, 1.4 }, ValueMult = 1.5, NonSnap = true },
	Abyssal = { Id = "Abyssal", DisplayName = "Abyssal", WeightMultRange = { 1.2, 1.6 }, ValueMult = 1.6, NonSnap = true },
	Giant = { Id = "Giant", DisplayName = "Giant", WeightMultRange = { 2.0, 5.0 }, ValueMult = 2.5, NonSnap = true },
} :: { [string]: MutationDef }

FishCatalog.Species = {
	-- Common (20 - 35 Coins)
	{
		Id = "Minnow", DisplayName = "Minnow", ModelName = "Minnow", Rarity = "Common", Chance = 16,
		WeightMinKg = 0.2, WeightMaxKg = 0.8, BaseValue = 20, Speed = 0.7, Length = 1.1, Back = 0.33,
		Swim = "fish", Color = Color3.fromRGB(170, 190, 205), ActPools = { 1, 2 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Bluegill", DisplayName = "Bluegill", ModelName = "Bluegill", Rarity = "Common", Chance = 13,
		WeightMinKg = 0.3, WeightMaxKg = 1.4, BaseValue = 22, Speed = 0.8, Length = 1.5, Back = 0.28,
		Swim = "fish", Color = Color3.fromRGB(96, 140, 150), ActPools = { 1, 2 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Goldfish", DisplayName = "Goldfish", ModelName = "Goldfish", Rarity = "Common", Chance = 11,
		WeightMinKg = 0.3, WeightMaxKg = 1.2, BaseValue = 25, Speed = 0.75, Length = 1.3, Back = 0.27,
		Swim = "fish", Color = Color3.fromRGB(250, 150, 50), ActPools = { 1 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Perch", DisplayName = "Perch", ModelName = "Perch", Rarity = "Common", Chance = 12,
		WeightMinKg = 0.5, WeightMaxKg = 1.8, BaseValue = 28, Speed = 0.85, Length = 1.7, Back = 0.35,
		Swim = "fish", Color = Color3.fromRGB(196, 178, 92), ActPools = { 1, 2 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Mackerel", DisplayName = "Mackerel", ModelName = "Mackerel", Rarity = "Common", Chance = 10,
		WeightMinKg = 0.6, WeightMaxKg = 2.2, BaseValue = 31, Speed = 0.9, Length = 2.0, Back = 0.29,
		Swim = "fish", Color = Color3.fromRGB(70, 150, 180), ActPools = { 1, 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Carp", DisplayName = "Carp", ModelName = "Carp", Rarity = "Common", Chance = 9,
		WeightMinKg = 1.5, WeightMaxKg = 6.0, BaseValue = 35, Speed = 0.9, Length = 2.4, Back = 0.30,
		Swim = "fish", Color = Color3.fromRGB(166, 150, 96), ActPools = { 1, 2, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},

	-- Uncommon (45 - 85 Coins)
	{
		Id = "Clownfish", DisplayName = "Clownfish", ModelName = "Clownfish", Rarity = "Uncommon", Chance = 7,
		WeightMinKg = 0.2, WeightMaxKg = 0.6, BaseValue = 45, Speed = 1.0, Length = 1.2, Back = 0.28,
		Swim = "fish", Color = Color3.fromRGB(250, 130, 50), ActPools = { 1, 2 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Bass", DisplayName = "Bass", ModelName = "Bass", Rarity = "Uncommon", Chance = 6.5,
		WeightMinKg = 1.2, WeightMaxKg = 4.5, BaseValue = 54, Speed = 1.0, Length = 2.4, Back = 0.26,
		Swim = "fish", Color = Color3.fromRGB(96, 140, 86), ActPools = { 1, 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Trout", DisplayName = "Trout", ModelName = "Trout", Rarity = "Uncommon", Chance = 6,
		WeightMinKg = 1.0, WeightMaxKg = 4.5, BaseValue = 62, Speed = 1.0, Length = 2.3, Back = 0.33,
		Swim = "fish", Color = Color3.fromRGB(240, 140, 160), ActPools = { 1, 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Pufferfish", DisplayName = "Pufferfish", ModelName = "Pufferfish", Rarity = "Uncommon", Chance = 5,
		WeightMinKg = 0.8, WeightMaxKg = 3.0, BaseValue = 72, Speed = 1.05, Length = 1.7, Back = 0.19,
		Swim = "puff", Color = Color3.fromRGB(236, 220, 150), ActPools = { 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Catfish", DisplayName = "Catfish", ModelName = "Catfish", Rarity = "Uncommon", Chance = 4.5,
		WeightMinKg = 3.0, WeightMaxKg = 12.0, BaseValue = 85, Speed = 0.95, Length = 3.0, Back = 0.29,
		Swim = "fish", Color = Color3.fromRGB(120, 100, 76), ActPools = { 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},

	-- Rare (120 - 200 Coins)
	{
		Id = "Angelfish", DisplayName = "Angelfish", ModelName = "Angelfish", Rarity = "Rare", Chance = 3.0,
		WeightMinKg = 0.4, WeightMaxKg = 1.4, BaseValue = 120, Speed = 1.1, Length = 1.5, Back = 0.33,
		Swim = "fish", Color = Color3.fromRGB(236, 238, 240), ActPools = { 2, 3 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Flounder", DisplayName = "Flounder", ModelName = "Flounder", Rarity = "Rare", Chance = 2.8,
		WeightMinKg = 1.5, WeightMaxKg = 6.0, BaseValue = 138, Speed = 1.1, Length = 2.3, Back = 0.18,
		Swim = "flat", Color = Color3.fromRGB(124, 130, 84), ActPools = { 2, 3 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "LanternSnapper", DisplayName = "Lantern Snapper", ModelName = "Lantern Snapper", Rarity = "Rare", Chance = 2.5,
		WeightMinKg = 2.5, WeightMaxKg = 10.0, BaseValue = 145, Speed = 1.15, Length = 2.4, Back = 0.30,
		Swim = "fish", Color = Color3.fromRGB(48, 180, 220), ActPools = { 1, 2, 3 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Koi", DisplayName = "Koi", ModelName = "Koi", Rarity = "Rare", Chance = 2.6,
		WeightMinKg = 2.0, WeightMaxKg = 7.0, BaseValue = 158, Speed = 1.15, Length = 2.6, Back = 0.25,
		Swim = "fish", Color = Color3.fromRGB(235, 120, 70), ActPools = { 2, 3 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Salmon", DisplayName = "Salmon", ModelName = "Salmon", Rarity = "Rare", Chance = 2.4,
		WeightMinKg = 3.0, WeightMaxKg = 11.0, BaseValue = 178, Speed = 1.2, Length = 3.0, Back = 0.33,
		Swim = "fish", Color = Color3.fromRGB(196, 52, 44), ActPools = { 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Eel", DisplayName = "Eel", ModelName = "Eel", Rarity = "Rare", Chance = 2.0,
		WeightMinKg = 2.0, WeightMaxKg = 9.0, BaseValue = 200, Speed = 1.2, Length = 3.4, Back = 0.12,
		Swim = "eel", Color = Color3.fromRGB(150, 156, 56), ActPools = { 2, 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},

	-- Epic (280 - 450 Coins)
	{
		Id = "Anglerfish", DisplayName = "Anglerfish", ModelName = "Anglerfish", Rarity = "Epic", Chance = 1.3,
		WeightMinKg = 4.0, WeightMaxKg = 14.0, BaseValue = 280, Speed = 1.3, Length = 2.8, Back = 0.39,
		Swim = "fish", Color = Color3.fromRGB(130, 70, 76), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Stingray", DisplayName = "Stingray", ModelName = "Stingray", Rarity = "Epic", Chance = 1.2,
		WeightMinKg = 8.0, WeightMaxKg = 28.0, BaseValue = 330, Speed = 1.3, Length = 3.6, Back = 0.32,
		Swim = "ray", Color = Color3.fromRGB(132, 106, 84), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Tuna", DisplayName = "Tuna", ModelName = "Tuna", Rarity = "Epic", Chance = 1.1,
		WeightMinKg = 15.0, WeightMaxKg = 55.0, BaseValue = 390, Speed = 1.4, Length = 4.8, Back = 0.32,
		Swim = "stiff", Color = Color3.fromRGB(60, 90, 160), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Swordfish", DisplayName = "Swordfish", ModelName = "Swordfish", Rarity = "Epic", Chance = 1.0,
		WeightMinKg = 12.0, WeightMaxKg = 40.0, BaseValue = 450, Speed = 1.35, Length = 6.0, Back = 0.49,
		Swim = "stiff", Color = Color3.fromRGB(70, 110, 170), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},

	-- Legendary (650 - 1,100 Coins)
	{
		Id = "VoidCarp", DisplayName = "Void Carp", ModelName = "Void Carp", Rarity = "Legendary", Chance = 0.75,
		WeightMinKg = 6.0, WeightMaxKg = 18.0, BaseValue = 650, Speed = 1.55, Length = 3.2, Back = 0.31,
		Swim = "fish", Color = Color3.fromRGB(124, 92, 255), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "Hammerhead", DisplayName = "Hammerhead", ModelName = "Hammerhead", Rarity = "Legendary", Chance = 0.65,
		WeightMinKg = 60.0, WeightMaxKg = 180.0, BaseValue = 850, Speed = 1.5, Length = 7.5, Back = 0.53,
		Swim = "shark", Color = Color3.fromRGB(150, 144, 124), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},
	{
		Id = "MantaRay", DisplayName = "Manta Ray", ModelName = "Manta Ray", Rarity = "Legendary", Chance = 0.55,
		WeightMinKg = 80.0, WeightMaxKg = 220.0, BaseValue = 1100, Speed = 1.45, Length = 6.5, Back = 0.61,
		Swim = "ray", Color = Color3.fromRGB(70, 90, 150), ActPools = { 3, 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},

	-- Mythic (1,600 - 2,800 Coins; original Vanta Weight 300 - 900 kg)
	{
		Id = "GreatWhite", DisplayName = "Great White", ModelName = "Great White", Rarity = "Mythic", Chance = 0.3,
		WeightMinKg = 300.0, WeightMaxKg = 900.0, BaseValue = 1650, Speed = 1.7, Length = 10.0, Back = 0.42,
		Swim = "shark", Color = Color3.fromRGB(90, 106, 124), ActPools = { 4 }, MinSector = 1, GiantTrophyNonSnap = true,
	},

	-- Secret (3,500 - 6,500 Coins; original Vanta Weight 40,000 - 90,000 kg; Bestiary displays "???" until caught)
	{
		Id = "Leviathan", DisplayName = "Leviathan", ModelName = "Leviathan", Rarity = "Secret", Chance = 0.12,
		WeightMinKg = 40000.0, WeightMaxKg = 90000.0, BaseValue = 4200, Speed = 1.7, Length = 14.0, Back = 0.45,
		Swim = "serpent", Color = Color3.fromRGB(28, 62, 136), ActPools = { 4 }, MinSector = 1,
		Monster = true, NoseOffset = 0.19, MouthOffset = Vector3.new(0, -0.012, -0.15), GiantTrophyNonSnap = true,
	},
} :: { FishDef }

local _byId: { [string]: FishDef } = {}
local _byModel: { [string]: FishDef } = {}
for _, fish in ipairs(FishCatalog.Species) do
	_byId[fish.Id] = fish
	_byModel[fish.ModelName] = fish
end

function FishCatalog.Get(idOrName: string?): FishDef?
	if type(idOrName) ~= "string" then
		return nil
	end
	return _byId[idOrName] or _byModel[idOrName]
end

function FishCatalog.GetAll(): { FishDef }
	return FishCatalog.Species
end

function FishCatalog.GetByPool(actIdx: number, sectorId: number): { FishDef }
	local out: { FishDef } = {}
	for _, fish in ipairs(FishCatalog.Species) do
		if sectorId >= fish.MinSector then
			for _, poolAct in ipairs(fish.ActPools) do
				if poolAct == actIdx then
					table.insert(out, fish)
					break
				end
			end
		end
	end
	return out
end

-- D2: Giant 2x-5x is a trophy bonus; line never snaps if Rod MaxWeightKg >= species base WeightMaxKg.
function FishCatalog.CanRodHoldSpecies(rodMaxWeightKg: number, fish: FishDef): boolean
	return rodMaxWeightKg >= fish.WeightMaxKg
end

function FishCatalog.GetBestiaryDisplayName(fish: FishDef, caughtCount: number?): string
	local meta = FishCatalog.RarityMeta[fish.Rarity]
	if meta and meta.HideInBestiaryUntilCaught and (caughtCount or 0) <= 0 then
		return "???"
	end
	return fish.DisplayName
end

function FishCatalog.ComputeValue(fish: FishDef, weightKg: number, mutationId: string?, sectorCoinMult: number?): number
	local span = math.max(0.01, fish.WeightMaxKg - fish.WeightMinKg)
	local weightFactor = math.clamp(0.75 + 0.50 * ((weightKg - fish.WeightMinKg) / span), 0.65, 3.5)
	local mut = if type(mutationId) == "string" then FishCatalog.Mutations[mutationId] else nil
	local mutMult = if mut then mut.ValueMult else 1.0
	local secMult = if type(sectorCoinMult) == "number" and sectorCoinMult > 0 then sectorCoinMult else 1.0
	return math.max(1, math.round(fish.BaseValue * weightFactor * mutMult * secMult))
end

return table.freeze(FishCatalog)
