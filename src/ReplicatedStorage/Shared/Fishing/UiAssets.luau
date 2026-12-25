--!strict
-- pictures the UI shows. Fish photos are keyed by the fish's Name in Config.Fish: add a fish = add its photo here
-- (a square picture with a clear background). A fish with no photo shows the Minnow's.

local Assets = {}

Assets.Fish = {
	["Minnow"] = "rbxassetid://107979461549538",
	["Perch"] = "rbxassetid://94672163046713",
	["Goldfish"] = "rbxassetid://76454259876969",
	["Carp"] = "rbxassetid://135070630896483",
	["Mackerel"] = "rbxassetid://85800285509726",
	["Bluegill"] = "rbxassetid://124851820688984",
	["Bass"] = "rbxassetid://106291098968420",
	["Trout"] = "rbxassetid://94044581122381",
	["Catfish"] = "rbxassetid://118209362378064",
	["Clownfish"] = "rbxassetid://91920128342899",
	["Pufferfish"] = "rbxassetid://109191315050331",
	["Koi"] = "rbxassetid://110871549697265",
	["Salmon"] = "rbxassetid://93674063965408",
	["Eel"] = "rbxassetid://138748654594813",
	["Flounder"] = "rbxassetid://130203826890480",
	["Lantern Snapper"] = "rbxassetid://119948782664050", -- Placeholder glowing fish icon until V2.5 Lantern Snapper art
	["Angelfish"] = "rbxassetid://101235903439074",
	["Swordfish"] = "rbxassetid://102965362553333",
	["Tuna"] = "rbxassetid://77518390636109",
	["Anglerfish"] = "rbxassetid://119948782664050",
	["Stingray"] = "rbxassetid://130606555821327",
	["Hammerhead"] = "rbxassetid://111767251600397",
	["Manta Ray"] = "rbxassetid://111450701829914",
	["Void Carp"] = "rbxassetid://112813866271024",
	["Great White"] = "rbxassetid://108711658444938",
	["Leviathan"] = "rbxassetid://93135636438617",
} :: { [string]: string }

Assets.Rod = {
	["Saturn Rod"] = "rbxassetid://82668121440692",
	["Vanta Rod"] = "rbxassetid://83872066792336",
} :: { [string]: string }

Assets.Theme = {
	DeepSea = "rbxassetid://105950224604499",
	Rarity = "rbxassetid://112743073115866",
	Glass = "rbxassetid://130031742034702",
}

Assets.Glow = "rbxassetid://77814675422604" -- soft round light, white: tint it with ImageColor3
Assets.BlockGlow = "rbxassetid://75840866149804" -- soft-edged block, the light behind the cast bar
Assets.Vignette = "rbxassetid://99165864704062" -- ours (Dragon fx/vignette.mjs): dark edges, clear middle
Assets.Gear = "rbxassetid://133390262813240"
Assets.Close = "rbxassetid://135419903415122"
Assets.Check = "rbxassetid://93693952292835"
Assets.Chevron = "rbxassetid://83496765985800"
Assets.Star = "rbxassetid://128068177069080"
Assets.Disc = "rbxassetid://127632152243471"
Assets.Coin = "rbxassetid://102060038378176" -- the gold coin in front of every coin number
Assets.Star4 = "rbxassetid://107194701758339" -- four-point star with a hot core (our VFX Lab picture): the Perfect burst
Assets.Rays = "rbxassetid://14900573154" -- soft rays from one point, white (VFX Studio): the shine behind a catch
Assets.Flare = "rbxassetid://507021722" -- a fine star flash, white (VFX Studio): the moment the catch pops out
Assets.Strip = "rbxassetid://110297419616528" -- a strip of open sea: the photo behind every window's title (put your own map's here)

function Assets.fish(name: string): string
	return Assets.Fish[name] or Assets.Fish["Minnow"]
end

return Assets
