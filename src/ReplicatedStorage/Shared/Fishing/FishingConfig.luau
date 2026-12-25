--!strict
-- FishingConfig (V2.2): Cleaned VantaFishing settings (NO Auto, NO Admin, NO Bag DataStore).
-- Pulls species from FishCatalog, rods from RodCatalog, sectors from SectorConfig, and live modifiers from LiveOpsConfig.
-- Registers "Secret" (Order = 7) across Rarities, Fury, Clicks, SFX, and Server-Wide Announcements.

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("Config"):WaitForChild("RodCatalog"))
local SectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("SectorConfig"))
local LiveOpsConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiveOpsConfig"))

local FishingConfig = {}

FishingConfig.Tag = "FishingWater"

FishingConfig.WaterFx = {
	Color = Color3.new(1, 1, 1),
	Clear = 0.3,
}

FishingConfig.Sounds = {
	Enabled = true,
	Volume = 1,
	Slots = {
		Cast = { World = true, Volume = 0.5, Fade = 0.3, Speed = { 0.94, 1.06 }, Vary = 0.1, Tone = 2, Takes = {
			{ Id = 119135010875996, Start = 0.4, Length = 1.15 },
		} },
		Bite = { Volume = 0.5, Speed = { 0.95, 1.07 }, Vary = 0.1, Tone = 2, Takes = {
			{ Id = 110642487340183 },
		} },
		Reel = { Volume = 1, Gap = 0.06, Voices = 3, Speed = { 0.9, 1.12 }, Vary = 0.2, Tone = 3, Roam = 0.6, Takes = {
			{ Id = 79404754846319, Start = 0.05, Length = 0.28 },
		} },
		Sell = { Volume = 0.5, Speed = { 0.96, 1.05 }, Vary = 0.1, Takes = {
			{ Id = 71556378621665, Start = 0.1 },
		} },
		UiClick = { Volume = 0.6, Gap = 0.04, Speed = { 0.92, 1.1 }, Vary = 0.15, Tone = 2, Takes = {
			{ Id = 139719503904449 },
		} },
		CatchCommon = { Volume = 0.32, Speed = { 0.86, 0.89 }, Vary = 0.08, Tone = 1.5, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		CatchUncommon = { Volume = 0.36, Speed = { 0.91, 0.94 }, Vary = 0.08, Tone = 1.5, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		CatchRare = { Volume = 0.42, Speed = { 0.97, 1 }, Vary = 0.08, Tone = 1.5, Reverb = 0.8, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		CatchEpic = { Volume = 0.48, Speed = { 1.03, 1.06 }, Vary = 0.06, Tone = 1, Reverb = 1.3, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		CatchLegendary = { Volume = 0.55, Speed = { 1.09, 1.12 }, Vary = 0.05, Tone = 1, Reverb = 1.9, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		CatchMythic = { Volume = 0.62, Speed = { 1.15, 1.18 }, Vary = 0.04, Tone = 1, Reverb = 2.8, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		CatchSecret = { Volume = 0.72, Speed = { 1.20, 1.24 }, Vary = 0.04, Tone = 1, Reverb = 3.5, Takes = { { Id = 96102213526905, Start = 0.42 } } },
		TalkPop = { Volume = 0.5, Voices = 3, Speed = { 0.95, 1.1 }, Vary = 0.12, Tone = 2, Takes = { { Id = 139719503904449 } } },
		IntoBag = { Volume = 0.6, Speed = { 0.95, 1.08 }, Vary = 0.12, Tone = 2, Takes = { { Id = 139719503904449 } } },
		Plop = { World = true, Volume = 0.45, Speed = { 0.92, 1.1 }, Vary = 0.15, Takes = { { Id = 119135010875996, Start = 0.6, Length = 0.35 } } },
		Splash = { World = true, Volume = 0.32, Gap = 0.6, Speed = { 0.92, 1.1 }, Vary = 0.2, Takes = { { Id = 119135010875996, Start = 0.5, Length = 0.45 } } },
		FishOut = { World = true, Volume = 0.45, Fade = 0.2, Speed = { 0.95, 1.05 }, Takes = { { Id = 119135010875996, Start = 0.45, Length = 0.5 } } },
		BigSplash = { World = true, Far = 400, Volume = 0.58, Gap = 0.3, Fade = 0.3, Speed = { 0.93, 1.05 }, Takes = { { Id = 119135010875996, Start = 0.4, Length = 0.85 } } },
		Breach = { World = true, Far = 500, Volume = 0.72, Fade = 0.9, Takes = { { Id = 119135010875996, Start = 0.4, Length = 1.1 } } },
		Roar = { World = true, Far = 500, Volume = 0.65, Speed = { 0.78, 0.92 }, Vary = 0.1, Takes = { { Id = 110642487340183 } } },
		Lost = { Volume = 0.4, Takes = {} },
	},
}

FishingConfig.Flow = {
	ReelMode = "Tap",
	Shake = false,
}

FishingConfig.Tap = {
	Start = 0.15,
	Clicks = {
		Common = 5,
		Uncommon = 7,
		Rare = 9,
		Epic = 12,
		Legendary = 16,
		Mythic = 20,
		Secret = 24,
	} :: { [string]: number },
	Drain = 0.03,
	MaxPerSecond = 14,
	SafeUpTo = "Uncommon",
}

FishingConfig.Sea = {
	Enabled = false,
	Float = {
		Follow = 14,
		Bob = 0.35,
		Dunk = 5,
		Lean = 0.8,
	},
	Fish = {
		Ride = false,
		Lean = 1,
	},
}

FishingConfig.Puff = {
	Enabled = true,
	SlimTime = 2.6,
	FullTime = 2.2,
	FirstPuff = 0.4,
	Range = 120,
}

FishingConfig.UI = {
	Dim = 0.55,
	Blur = 10,
	CastBehind = false,
	Motion = {
		Fold = true,
		Open = 0.3,
		Close = 0.18,
		Speed = 1,
		Grow = 1.05,
		TabGrow = 1.09,
		Brackets = true,
		Lift = true,
		Ripple = true,
		Roll = true,
	},
}

FishingConfig.Rod = {
	PlainIdle = false,
	Raise = 55,
	Hands = true,
	HeadTurn = 25,
	Elbows = { Out = 1.8, Down = 1.1, Back = 0.7, Reach = 0.9 },
	Flex = {
		Freq = 2.6,
		Damping = 0.32,
		Max = 55,
		Gain = 1.5,
		Side = 0.45,
		Sag = 0.03,
		Wave = 0.012,
		Twist = 3,
	},
}

FishingConfig.Line = {
	Nodes = 10,
	Width = 0.04,
	MinPixels = 1.2,
	Gravity = 46,
	Drag = 2.4,
	Hang = 1.4,
	Slack = 0.1,
	Wind = 0.6,
	Hum = 0.22,
	FarDistance = 220,
}

FishingConfig.Cast = {
	FillTime = 0.91,
	MinDistance = 12,
	MaxDistance = 52,
	Angle = 40,
	Gravity = 80,
	Cooldown = 0.4,
	DryReturn = 0.9,
	FingerSlip = 0.08,
	Ratings = {
		{ Name = "Perfect!", Min = 0.92, Luck = 1.5, Color = Color3.fromRGB(120, 238, 150) },
		{ Name = "Great!", Min = 0.72, Luck = 1.2, Color = Color3.fromRGB(235, 250, 240) },
		{ Name = "Good", Min = 0.4, Luck = 1.0, Color = Color3.fromRGB(242, 242, 247) },
		{ Name = "Ok", Min = 0, Luck = 1.0, Color = Color3.fromRGB(200, 200, 210) },
	},
	Vignette = 0.6,
}

FishingConfig.Bite = {
	WaitMin = 2.0,
	WaitMax = 5.0,
	Alert = 0.6,
	Nibbles = true,
	ColorFrom = "Legendary",
}

FishingConfig.Bar = {
	BoxSize = 0.3,
	Lift = 2.2,
	Gravity = 1.9,
	Bounce = 0.35,
	Start = 0.35,
	Fill = 0.3,
	Drain = 0.15,
	-- Registered Secret tier (Order = 7) alongside Common..Mythic
	Clicks = {
		Common = 5,
		Uncommon = 7,
		Rare = 9,
		Epic = 12,
		Legendary = 16,
		Mythic = 20,
		Secret = 24,
	} :: { [string]: number },
}

FishingConfig.Fight = {
	Enabled = true,
	Reach = 3.4,
	Speed = 9,
	Pull = 4.5,
	Turn = 3,
	Rest = { 0.5, 1.1 },
	RagePerClick = 0.17,
	Calm = 0.4,
	-- Registered Secret tier (Order = 7) so Leviathan never falls back to 1.0
	Fury = {
		Common = 0.8,
		Uncommon = 1.0,
		Rare = 1.25,
		Epic = 1.55,
		Legendary = 1.9,
		Mythic = 2.3,
		Secret = 2.8,
	} :: { [string]: number },
}

FishingConfig.Catch = {
	FlyTime = 0.8,
	Height = 9,
	Heave = true,
	Back = 0.55,
	HoldUp = true,
	HoldTime = 0.3,
	Sign = true,
	SignTime = 2.8,
	SignMotion = true,
	Card = false, -- BagUI.showCatch() is single owner of FishingKit.Catch
	Pop = true,
	PopToBag = true,
	ChatFrom = "Epic",
	ServerWideFrom = "Secret",
}

FishingConfig.Hooked = {
	Enabled = true,
	Show = 1,
	Jump = {
		Enabled = true,
		From = "Epic",
		Every = 5,
		Height = 1,
		Gravity = 70,
		Splash = true,
	},
	Silhouette = false,
	Leader = 0.9,
	Yank = 1,
	Shake = 1,
	Body = {
		Enabled = true,
		Swim = 1,
		Follow = 1,
		Burst = "Uncommon",
		Twist = "Rare",
		Heave = "Epic",
		Shiver = "Legendary",
		Jaw = true,
	},
}

FishingConfig.Monster = {
	Enabled = true,
	Length = 90,
	HeadDown = 24,
	Glow = false,
	Deep = 10,
	Tail = {
		Enabled = true,
		First = 1.6,
		Every = 4,
		High = 11,
	},
	Leap = {
		Wait = 0.45,
		Air = 1,
		High = 28,
		Pull = 1.6,
	},
	Look = {
		Enabled = true,
		Most = 24,
		Frame = 0.7,
	},
	Splash = true,
}

FishingConfig.Bag = {
	Size = 300,
	StandardCap = 15,
	VIPCap = 25,
	HeldTag = true,
}

FishingConfig.Pad = {
	Bag = Enum.KeyCode.DPadLeft,
	Rods = Enum.KeyCode.DPadRight,
	Settings = Enum.KeyCode.DPadDown,
}

FishingConfig.Auto = {
	Enabled = false,
}

FishingConfig.Admin = {
	Enabled = false,
}

FishingConfig.Coins = {
	Name = "Coins",
}

FishingConfig.Hotspots = {
	SafeCount = { 1, 2 },
	RiskyCount = { 4, 6 },
	Radius = 18,
	LuckMult = 1.75,
	MinHazardClearanceStuds = 40,
}

FishingConfig.Sell = {
	Tag = "VantaSell",
	Anywhere = false,
	Range = 22,
	Toss = true,
	TossMax = 12,
	TossGap = 0.09,
	TossSize = 1.5,
	Glints = true,
}

FishingConfig.Merchant = {
	Enabled = true,
	Name = "Fish Merchant",
	Look = true,
	LookRange = 26,
	Range = 90,
	Body = true,
	Bounce = 0.55,
	Rest = { 8, 16 },
	Hops = 2,
	Fidget = { 1.5, 3.5 },
	ShowOff = 0.15,
	Waddle = true,
	Stance = 3,
	Give = 1,
	Toss = true,
	Moves = { 3.5, 8 },
	Greet = true,
	GreetRange = 14,
	Cheer = true,
	HopAt = 4,
	RareAt = 3,
	Talk = true,
	TalkSpeed = 34,
	TalkHold = 1.9,
	TalkGap = { 5, 10 },
	Lines = {
		Greet = {
			"Hey! Fresh fish over here!",
			"Hello, friend! Good day for fishing.",
			"Welcome! What did you catch?",
			"Step right up!",
			"Ahoy! Come and look!",
			"You look like a real fisher.",
			"Morning! Got a catch for me?",
			"Hey there! I pay the best price.",
		},
		Open = {
			"Do you want to sell anything today?",
			"Got anything to sell?",
			"Show me what you caught!",
			"What have you got for me?",
			"Let me see that catch!",
			"Selling today? I pay well.",
			"Fish for coins. Deal?",
			"Ooh, that bag looks heavy!",
		},
		OpenEmpty = {
			"Your bag is empty, friend.",
			"No fish yet? Go cast a line!",
			"Come back with a catch!",
			"Nothing to sell? The sea is right there.",
			"Empty bag. The fish are waiting!",
			"Catch one first, then we talk.",
		},
		NoSale = {
			"You have no fish to sell!",
			"Sell what? Your bag is empty!",
			"I can't buy air, friend.",
			"Nothing in there! Go fish.",
			"No fish, no coins.",
			"Catch something first!",
			"Ha! That bag is empty.",
			"Bring me a fish and we talk.",
		},
		Kept = {
			"Those are your favourites. Keep them!",
			"I don't take favourites.",
			"Only favourites left. Good taste!",
			"I only buy the ones you don't love.",
			"Nothing to sell but your favourites.",
		},
		Sale = {
			"Thank you! Here are your coins.",
			"Nice doing business!",
			"Good fish. Fair price.",
			"Sold! Come again.",
			"That will sell fast.",
			"Coins for you, fish for me.",
			"A fine catch!",
			"Deal done!",
		},
		BigSale = {
			"Whoa! What a haul!",
			"You cleaned out the sea!",
			"That is a LOT of fish!",
			"My bucket is full! Ha!",
			"Best catch of the day!",
			"You are making me rich!",
			"Now that is a real fisher!",
		},
		RareSale = {
			"Is that a real one?!",
			"I never see these!",
			"That one is worth a lot!",
			"What a rare fish!",
			"Where did you find THAT?",
			"I will keep this one for myself.",
		},
		Close = {
			"Whoa, give me some room!",
			"Easy! Too close!",
			"Back up a little, friend!",
			"You want to smell the fish?",
			"Hey! My toes!",
		},
		Catch = {
			"Nice one!",
			"Good pull!",
			"I saw that!",
			"Bring it here!",
			"That is a keeper!",
			"There you go!",
		},
		RareCatch = {
			"WOW! Bring that to me!",
			"What a catch!",
			"I want that one!",
			"Did you all see that?!",
			"That is a monster!",
			"Sell me that fish!",
		},
		Lost = {
			"Ooh, it got away!",
			"Unlucky! Try again.",
			"That one was fast.",
			"The next one is yours!",
			"Keep the line tight!",
		},
		Full = {
			"Your bag is full! Sell me some.",
			"No more room? I can help!",
			"Full bag! Come and sell.",
			"I will take those off your hands.",
			"Too many fish? Good problem!",
		},
		Flip = {
			"Did you see that?",
			"Ha! Still got it.",
			"Too easy!",
			"Twenty years of practice!",
			"Never dropped one. Almost never.",
			"Want to see it again?",
		},
		Miss = {
			"Whoa! Almost!",
			"Slippery one!",
			"Nobody saw that...",
			"I meant to do that.",
			"Got it! Got it!",
			"Close one!",
		},
		Bye = {
			"Come back soon!",
			"Good luck out there!",
			"Bring me a big one!",
			"Tight lines, friend!",
			"See you later!",
			"Catch me a shark!",
		},
		Idle = {
			"Fresh fish! Best price!",
			"Fish! Get your fish!",
			"What a day...",
			"This one is a beauty.",
			"Smells like money.",
			"Hmm hm hmm...",
			"I love this job.",
			"Big ones are biting today.",
		},
	},
}

FishingConfig.Colors = {
	Bobber = Color3.fromRGB(124, 92, 255),
	BobberTop = Color3.fromRGB(242, 242, 247),
	Line = Color3.fromRGB(240, 240, 248),
	Alert = Color3.fromRGB(255, 255, 255),
}

FishingConfig.Rarities = FishCatalog.RarityMeta
FishingConfig.FishCatalog = FishCatalog
FishingConfig.RodCatalog = RodCatalog
FishingConfig.SectorConfig = SectorConfig
FishingConfig.LiveOpsConfig = LiveOpsConfig

function FishingConfig.GetFury(rarity: string): number
	return FishingConfig.Fight.Fury[rarity] or 1.0
end

function FishingConfig.GetClicks(rarity: string): number
	if FishingConfig.Flow.ReelMode == "Tap" then
		return FishingConfig.Tap.Clicks[rarity] or 8
	end
	return FishingConfig.Bar.Clicks[rarity] or 8
end

function FishingConfig.GetCatchSfxSlot(rarity: string): string
	local slot = "Catch" .. rarity
	if FishingConfig.Sounds.Slots[slot] then
		return slot
	end
	return "CatchCommon"
end

function FishingConfig.ShouldAnnounceServerWide(rarity: string): boolean
	local order = FishCatalog.RarityOrder[rarity :: any] or 1
	local minOrder = FishCatalog.RarityOrder[FishingConfig.Catch.ServerWideFrom :: any] or 7
	return order >= minOrder
end

function FishingConfig.ShouldAnnounceChat(rarity: string): boolean
	local order = FishCatalog.RarityOrder[rarity :: any] or 1
	local minOrder = FishCatalog.RarityOrder[FishingConfig.Catch.ChatFrom :: any] or 4
	return order >= minOrder
end

return FishingConfig
