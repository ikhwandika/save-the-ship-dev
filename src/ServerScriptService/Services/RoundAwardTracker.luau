--!strict
-- RoundAwardTracker (VS-07): Tracks real-time per-player voyage stats for
-- Maritime Front-Page Newspaper Slapstick Awards, Grade (S/A/B/C/F), and Contextual Sub-Headlines.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))

local RoundAwardTracker = {}

type PlayerStats = {
	UserId: number,
	DisplayName: string,
	MonsterHits: number,
	Repairs: number,
	Ragdolls: number,
	HelmSeconds: number,
	SalvageCollected: number,
	FishValueTotal: number,
	FishCaughtCount: number,
	ChestSaved: boolean,
	ChestDrops: number,
}

local _stats: { [number]: PlayerStats } = {}
local _krakenSlain = false
local _totalChestDrops = 0
local _chestSaverName: string? = nil

local function ensure(player: Player): PlayerStats
	local st = _stats[player.UserId]
	if not st then
		st = {
			UserId = player.UserId,
			DisplayName = player.DisplayName,
			MonsterHits = 0,
			Repairs = 0,
			Ragdolls = 0,
			HelmSeconds = 0,
			SalvageCollected = 0,
			FishValueTotal = 0,
			FishCaughtCount = 0,
			ChestSaved = false,
			ChestDrops = 0,
		}
		_stats[player.UserId] = st
	end
	return st
end

function RoundAwardTracker.Reset()
	table.clear(_stats)
	_krakenSlain = false
	_totalChestDrops = 0
	_chestSaverName = nil
	for _, p in ipairs(Players:GetPlayers()) do
		ensure(p)
	end
end

function RoundAwardTracker.RecordMonsterHit(player: Player)
	ensure(player).MonsterHits += 1
end

function RoundAwardTracker.RecordKrakenSlain()
	_krakenSlain = true
end

function RoundAwardTracker.RecordRepair(player: Player)
	ensure(player).Repairs += 1
	OnboardingFunnel.LogStep(player, 4, "FirstCrisisOrHelmInteraction")
end

function RoundAwardTracker.RecordRagdoll(player: Player)
	ensure(player).Ragdolls += 1
end

function RoundAwardTracker.RecordHelmTime(player: Player, dt: number)
	if dt > 0 then
		ensure(player).HelmSeconds += dt
	end
end

function RoundAwardTracker.RecordSalvage(player: Player, count: number?)
	ensure(player).SalvageCollected += math.max(1, math.floor(count or 1))
end

function RoundAwardTracker.RecordFishCatch(player: Player, valueCoins: number)
	local st = ensure(player)
	st.FishCaughtCount += 1
	st.FishValueTotal += math.max(0, math.floor(valueCoins))
end

function RoundAwardTracker.RecordChestDropped(player: Player)
	ensure(player).ChestDrops += 1
	_totalChestDrops += 1
end

function RoundAwardTracker.RecordChestSaved(player: Player)
	ensure(player).ChestSaved = true
	_chestSaverName = player.DisplayName
end

local function pickTop(field: "MonsterHits" | "Repairs" | "Ragdolls" | "HelmSeconds" | "SalvageCollected" | "FishValueTotal"): (string, number, PlayerStats?)
	local bestName = "—"
	local bestVal = 0
	local bestStats: PlayerStats? = nil
	for _, st in pairs(_stats) do
		local v = (st :: any)[field] :: number
		if v > bestVal then
			bestVal = v
			bestName = st.DisplayName
			bestStats = st
		end
	end
	return bestName, bestVal, bestStats
end

export type NewspaperSummary = {
	RoundTxId: string,
	RoundId: number,
	Outcome: "HARBOR_ARRIVAL" | "PARTIAL_SAVE" | "SHIP_LOST",
	Headline: string,
	SubHeadline: string,
	PhotoUserId: number,
	PhotoCaption: string,
	Stars: number,
	StarLabel: string,
	SurvivedCount: number,
	TotalCrew: number,
	SalvageScore: number,
	BossBounty: number,
	ChestBonus: number,
	TotalScore: number,
	TotalFishCaught: number,
	CoinsEarned: number,
	XPEarned: number,
	Awards: {
		KrakenSlayer: { Winner: string, Detail: string },
		MasterPlumber: { Winner: string, Detail: string },
		HumanRagdoll: { Winner: string, Detail: string },
		GreedyPirate: { Winner: string, Detail: string },
		IronHelmsman: { Winner: string, Detail: string },
		ReefMagnet: { Winner: string, Detail: string },
		MasterAngler: { Winner: string, Detail: string },
	},
}

function RoundAwardTracker.BuildSummary(
	roundTxId: string,
	roundId: number,
	outcome: "HARBOR_ARRIVAL" | "PARTIAL_SAVE" | "SHIP_LOST",
	survivedPlayers: { Player },
	rawSalvage: number,
	bossBounty: number,
	chestBonus: number,
	peakWaterPct: number
): NewspaperSummary
	local allPlayers = Players:GetPlayers()
	local totalCrew = math.max(1, #allPlayers)
	local totalFishCaught = 0
	for _, st in pairs(_stats) do
		totalFishCaught += st.FishCaughtCount
	end
	local survivedCount = #survivedPlayers

	-- Outcome salvage multiplier
	local mult = if outcome == "HARBOR_ARRIVAL" then 1.0 elseif outcome == "PARTIAL_SAVE" then 0.5 else 0.25
	local finalSalvage = math.floor(rawSalvage * mult)
	local finalBounty = if outcome == "SHIP_LOST" then math.floor(bossBounty * 0.5) else bossBounty
	local totalScore = finalSalvage + finalBounty + chestBonus

	-- 0-3 Star Shared Crew Rating (0=Lost Contact, 1=Survived, 2=Low Damage, 3=Perfect Voyage + Salvage)
	local stars = 0
	local starLabel = "LOST CONTACT"
	if outcome == "HARBOR_ARRIVAL" then
		if peakWaterPct < 20 and totalScore >= 300 then
			stars = 3
			starLabel = "PERFECT VOYAGE!"
		elseif peakWaterPct < 35 then
			stars = 2
			starLabel = "LOW DAMAGE!"
		else
			stars = 1
			starLabel = "SURVIVED!"
		end
	elseif outcome == "PARTIAL_SAVE" then
		stars = 1
		starLabel = "SURVIVED (LIFEBOAT)"
	else
		stars = 0
		starLabel = "LOST CONTACT"
	end

	-- V2.1: Uncapped voyage coin payout (no 450 cap; Salvage + Bounty + Stars scale cleanly)
	local coinsEarned = if outcome == "HARBOR_ARRIVAL"
		then math.max(300, 300 + stars * 40 + math.floor(totalScore * 0.08))
		else math.max(100, 100 + (if outcome == "PARTIAL_SAVE" then 25 else 0) + math.floor(totalScore * 0.05))
	local xpEarned = if outcome == "HARBOR_ARRIVAL" then (120 + stars * 30) else 45

	-- Dynamic Headline & Contextual Sub-Headline reading real round events!
	local headline = "S.S. MAYDAY TRIUMPHS! SAFE IN HARBOR!"
	local subHeadline = string.format("Crew reaches harbor with %d%% hull flooding and %d total score!", math.floor(peakWaterPct), totalScore)
	local caption = "Heroic crew photographed smiling at the harbor dock."

	if outcome == "HARBOR_ARRIVAL" then
		if _krakenSlain then
			subHeadline = string.format("Crew slays The Abyssal Kraken and docks safely with %d%% flooded hull!", math.floor(peakWaterPct))
			caption = "Kraken hunters celebrated by cheering harbor crowd!"
		elseif peakWaterPct >= 70 then
			subHeadline = string.format("Miracle docking! Vessel limps into port at %d%% water!", math.floor(peakWaterPct))
			caption = "Soaked to the bone, still standing proud."
		end
	elseif outcome == "PARTIAL_SAVE" then
		headline = "CREW ESCAPES ON LIFEBOAT AS SHIP SINKS!"
		if _chestSaverName then
			if _totalChestDrops > 0 then
				subHeadline = string.format("%s fumbled the Golden Chest %dx before diving into the lifeboat!", _chestSaverName, _totalChestDrops)
			else
				subHeadline = string.format("%s shamelessly looted the Captain's Golden Chest (+150) while abandoning ship!", _chestSaverName)
			end
			caption = "Ship lost, but the treasure made it dry to shore!"
		else
			subHeadline = string.format("%d of %d sailors survived the Titanic plunge aboard the rescue lifeboat!", survivedCount, totalCrew)
			caption = "Survivors spotted rowing furiously away from the wreck."
		end
	else
		headline = "TRAGEDY AT SEA! S.S. MAYDAY LOST TO THE ABYSS!"
		subHeadline = "Zero sailors made it to the lifeboat in time. Harbor search boats dispatched!"
		caption = "Last known photograph before the vessel vanished."
	end

	local ksName, ksVal = pickTop("MonsterHits")
	local mpName, mpVal = pickTop("Repairs")
	local hrName, hrVal = pickTop("Ragdolls")
	local ihName, ihVal = pickTop("HelmSeconds")
	local rmName, rmVal = pickTop("SalvageCollected")
	local maName, maVal, maStats = pickTop("FishValueTotal")

	local photoPlayer = survivedPlayers[1] or allPlayers[1]
	local photoUserId = if photoPlayer then photoPlayer.UserId else 1

	return {
		RoundTxId = roundTxId,
		RoundId = roundId,
		Outcome = outcome,
		Headline = headline,
		SubHeadline = subHeadline,
		PhotoUserId = photoUserId,
		PhotoCaption = caption,
		Stars = stars,
		StarLabel = starLabel,
		SurvivedCount = survivedCount,
		TotalCrew = totalCrew,
		SalvageScore = finalSalvage,
		BossBounty = finalBounty,
		ChestBonus = chestBonus,
		TotalScore = totalScore,
		TotalFishCaught = totalFishCaught,
		CoinsEarned = coinsEarned,
		XPEarned = xpEarned,
		Awards = {
			KrakenSlayer = {
				Winner = ksName,
				Detail = if ksVal > 0 then string.format("%d direct monster hits", ksVal) else "No monsters shot",
			},
			MasterPlumber = {
				Winner = mpName,
				Detail = if mpVal > 0 then string.format("%d crises repaired", mpVal) else "Kept hands dry",
			},
			HumanRagdoll = {
				Winner = hrName,
				Detail = if hrVal > 0 then string.format("Flung %d times on deck!", hrVal) else "Unshakeable sea legs",
			},
			GreedyPirate = {
				Winner = _chestSaverName or "—",
				Detail = if _chestSaverName then "Escaped with Captain's Chest (+150)!" else "Left the gold behind",
			},
			IronHelmsman = {
				Winner = ihName,
				Detail = if ihVal >= 1 then string.format("%.0fs at the wheel", ihVal) else "Untouched helm",
			},
			ReefMagnet = {
				Winner = rmName,
				Detail = if rmVal > 0 then string.format("%d salvage crates hauled", rmVal) else "No salvage hauled",
			},
			MasterAngler = {
				Winner = maName,
				Detail = if maVal > 0 and maStats
					then string.format("%d fish (%d C haul)", maStats.FishCaughtCount, maVal)
					else "Dry fishing line",
			},
		},
	}
end

return RoundAwardTracker
