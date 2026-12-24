--!strict
-- DataStoreProfileService (Server-Only, Step 9.5 Hardened):
--   * Store: STS_PlayerProfile_v1 via UpdateAsync + Session Locking.
--   * Concurrent LoadProfile coalescing (_loading) + 3x retry backoff on fresh lock.
--   * Cross-Place Safe: ReleaseSession(player) before TeleportAsync, ReacquireSession(player) on failure.
--   * Bounded Ring Buffers: ProcessedReceipts (max 100), ProcessedRoundTxIds (max 30).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureFlags = require(Shared:WaitForChild("FeatureFlags"))
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local RodCatalog = require(Shared:WaitForChild("RodCatalog"))
local ShopCatalog = require(Shared:WaitForChild("ShopCatalog"))

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local FISHING_SYNC_REMOTE_NAME = "STS_ProfileFishingSync"
local MAX_FISH_STANDARD = 300
local MAX_FISH_VIP = 600
local MAX_FISH_HARD_SAFETY = 650

export type CaughtFishRecord = {
	Uid: string,
	SpeciesId: string,
	WeightKg: number,
	IsGiant: boolean,
	Mutation: string?,
	ValueCoins: number,
	EventTag: string?,
	Locked: boolean?,
}

export type BestiaryEntry = {
	CaughtCount: number,
	BestWeightKg: number,
	FirstCaughtAt: number,
}

export type BankSectorPayload = {
	Coins: number?,
	XP: number?,
	IsWin: boolean?,
	ModeName: string?,
	SectorReached: number?,
	VoyageFish: { CaughtFishRecord }?,
}

export type PlayerProfile = {
	SchemaVersion: number,
	Coins: number,
	XP: number,
	Level: number,
	OwnedItems: { [string]: boolean },
	EquippedHat: string?,
	EquippedWeapon: string,
	EquippedHorn: string?,
	OwnedRods: { [string]: boolean },
	EquippedRod: string,
	FishInventory: { CaughtFishRecord },
	FishBestiary: { [string]: BestiaryEntry },
	OwnedShips: { [string]: boolean },
	EquippedShip: string,
	OwnedShipCosmetics: { [string]: boolean },
	ClaimedBestiaryMilestones: { [string]: boolean },
	RedeemedCodes: { [string]: boolean },
	UnlockedModes: { [string]: boolean },
	FirstClearModes: { [string]: boolean },
	Stats: {
		Wins: number,
		Sinks: number,
		HighestSector: number,
		TotalFishCaught: number,
	},
	ProcessedReceipts: { string },
	ProcessedRoundTxIds: { string },
	SessionLock: { JobId: string, LockedAt: number }?,
}

local DataStoreProfileService = {}

local STORE_NAME = "STS_PlayerProfile_v1"
local LOCK_STALE_SEC = 300
local MAX_RECEIPTS = 100
local MAX_ROUND_TX = 30
local RETRY_DELAYS = { 0.5, 1.0, 1.5 }

local _initialized = false
local _store: DataStore? = nil
local _profiles: { [number]: PlayerProfile } = {}
local _loading: { [number]: boolean } = {}
local _dirty: { [number]: boolean } = {}
local _released: { [number]: boolean } = {}
local _loadSucceeded: { [number]: boolean } = {}

local function defaultProfile(): PlayerProfile
	return {
		SchemaVersion = 2,
		Coins = 0,
		XP = 0,
		Level = 1,
		OwnedItems = { FlintlockPistol = true },
		EquippedHat = nil,
		EquippedWeapon = "FlintlockPistol",
		EquippedHorn = nil,
		OwnedRods = { DriftwoodRod = true },
		EquippedRod = "DriftwoodRod",
		FishInventory = {},
		FishBestiary = {},
		OwnedShips = { SS_Mayday = true },
		EquippedShip = "SS_Mayday",
		OwnedShipCosmetics = {},
		ClaimedBestiaryMilestones = {},
		RedeemedCodes = {},
		UnlockedModes = { Normal = true },
		FirstClearModes = {},
		Stats = {
			Wins = 0,
			Sinks = 0,
			HighestSector = 1,
			TotalFishCaught = 0,
		},
		ProcessedReceipts = {},
		ProcessedRoundTxIds = {},
		SessionLock = nil,
	}
end

local function cloneFishRecord(raw: any): CaughtFishRecord?
	if type(raw) ~= "table" then
		return nil
	end
	if type(raw.Uid) ~= "string" or raw.Uid == "" then
		return nil
	end
	if type(raw.SpeciesId) ~= "string" or raw.SpeciesId == "" then
		return nil
	end
	local weight = if isFinite(raw.WeightKg) then math.max(0.01, math.floor(raw.WeightKg * 100 + 0.5) / 100) else 0.2
	local value = if isFinite(raw.ValueCoins) then math.max(0, math.floor(raw.ValueCoins)) else 0
	return {
		Uid = raw.Uid,
		SpeciesId = raw.SpeciesId,
		WeightKg = weight,
		IsGiant = raw.IsGiant == true,
		Mutation = if type(raw.Mutation) == "string" and raw.Mutation ~= "" then raw.Mutation else nil,
		ValueCoins = value,
		EventTag = if type(raw.EventTag) == "string" and raw.EventTag ~= "" then raw.EventTag else nil,
		Locked = if raw.Locked == true then true else nil,
	}
end

local function cloneFishInventory(inv: { CaughtFishRecord }): { CaughtFishRecord }
	local out: { CaughtFishRecord } = {}
	for _, rec in ipairs(inv) do
		local cloned = cloneFishRecord(rec)
		if cloned then
			table.insert(out, cloned)
		end
	end
	return out
end

local function cloneBestiary(bestiary: { [string]: BestiaryEntry }): { [string]: BestiaryEntry }
	local out: { [string]: BestiaryEntry } = {}
	for speciesId, entry in pairs(bestiary) do
		out[speciesId] = {
			CaughtCount = entry.CaughtCount,
			BestWeightKg = entry.BestWeightKg,
			FirstCaughtAt = entry.FirstCaughtAt,
		}
	end
	return out
end

local function sanitizeProfile(raw: any): PlayerProfile
	local d = defaultProfile()
	if type(raw) ~= "table" then
		return d
	end
	d.SchemaVersion = 2
	d.Coins = if isFinite(raw.Coins) then math.max(0, math.floor(raw.Coins)) else 0
	d.XP = if isFinite(raw.XP) then math.max(0, math.floor(raw.XP)) else 0
	d.Level = if isFinite(raw.Level) then math.max(1, math.floor(raw.Level)) else 1
	if type(raw.OwnedItems) == "table" then
		for k, v in pairs(raw.OwnedItems) do
			if type(k) == "string" and v == true then
				d.OwnedItems[k] = true
			end
		end
	end
	d.EquippedHat = if type(raw.EquippedHat) == "string" then raw.EquippedHat else nil
	d.EquippedWeapon = if type(raw.EquippedWeapon) == "string" then raw.EquippedWeapon else "FlintlockPistol"
	d.EquippedHorn = if type(raw.EquippedHorn) == "string" then raw.EquippedHorn else nil
	if type(raw.OwnedRods) == "table" then
		for k, v in pairs(raw.OwnedRods) do
			if type(k) == "string" and v == true then
				local mapped = if k == "WoodRod" then "DriftwoodRod" else k
				d.OwnedRods[mapped] = true
			end
		end
	end
	d.OwnedRods.DriftwoodRod = true
	local reqRod = if raw.EquippedRod == "WoodRod" then "DriftwoodRod" else raw.EquippedRod
	if type(reqRod) == "string" and d.OwnedRods[reqRod] then
		d.EquippedRod = reqRod
	else
		d.EquippedRod = "DriftwoodRod"
	end
	if type(raw.FishInventory) == "table" then
		local seenUid: { [string]: boolean } = {}
		for _, item in ipairs(raw.FishInventory) do
			if #d.FishInventory >= MAX_FISH_HARD_SAFETY then
				break
			end
			local rec = cloneFishRecord(item)
			if rec and not seenUid[rec.Uid] then
				seenUid[rec.Uid] = true
				table.insert(d.FishInventory, rec)
			end
		end
	end
	if type(raw.FishBestiary) == "table" then
		for speciesId, entry in pairs(raw.FishBestiary) do
			if type(speciesId) == "string" and speciesId ~= "" and type(entry) == "table" then
				local caughtCount = if typeof(entry.CaughtCount) == "number" then math.max(0, math.floor(entry.CaughtCount)) else 0
				local bestWeight = if typeof(entry.BestWeightKg) == "number" then math.max(0, math.floor(entry.BestWeightKg * 100 + 0.5) / 100) else 0
				local firstCaught = if typeof(entry.FirstCaughtAt) == "number" then math.max(0, math.floor(entry.FirstCaughtAt)) else 0
				if caughtCount > 0 then
					d.FishBestiary[speciesId] = {
						CaughtCount = caughtCount,
						BestWeightKg = bestWeight,
						FirstCaughtAt = firstCaught,
					}
				end
			end
		end
	end
	if type(raw.OwnedShips) == "table" then
		for k, v in pairs(raw.OwnedShips) do
			if type(k) == "string" and v == true then
				d.OwnedShips[k] = true
			end
		end
	end
	d.OwnedShips.SS_Mayday = true
	if type(raw.EquippedShip) == "string" and d.OwnedShips[raw.EquippedShip] then
		d.EquippedShip = raw.EquippedShip
	else
		d.EquippedShip = "SS_Mayday"
	end
	if type(raw.OwnedShipCosmetics) == "table" then
		for k, v in pairs(raw.OwnedShipCosmetics) do
			if type(k) == "string" and v == true then
				d.OwnedShipCosmetics[k] = true
			end
		end
	end
	if type(raw.ClaimedBestiaryMilestones) == "table" then
		for k, v in pairs(raw.ClaimedBestiaryMilestones) do
			if type(k) == "string" and v == true then
				d.ClaimedBestiaryMilestones[k] = true
			end
		end
	end
	if type(raw.RedeemedCodes) == "table" then
		for k, v in pairs(raw.RedeemedCodes) do
			if type(k) == "string" and v == true then
				d.RedeemedCodes[k] = true
			end
		end
	end
	if type(raw.UnlockedModes) == "table" then
		for k, v in pairs(raw.UnlockedModes) do
			if type(k) == "string" and v == true then
				d.UnlockedModes[k] = true
			end
		end
	end
	if type(raw.FirstClearModes) == "table" then
		for k, v in pairs(raw.FirstClearModes) do
			if type(k) == "string" and v == true then
				d.FirstClearModes[k] = true
			end
		end
	end
	if type(raw.Stats) == "table" then
		d.Stats.Wins = if typeof(raw.Stats.Wins) == "number" then math.max(0, math.floor(raw.Stats.Wins)) else 0
		d.Stats.Sinks = if typeof(raw.Stats.Sinks) == "number" then math.max(0, math.floor(raw.Stats.Sinks)) else 0
		d.Stats.HighestSector = if typeof(raw.Stats.HighestSector) == "number" then math.max(1, math.floor(raw.Stats.HighestSector)) else 1
		d.Stats.TotalFishCaught = if typeof(raw.Stats.TotalFishCaught) == "number" then math.max(0, math.floor(raw.Stats.TotalFishCaught)) else 0
	end
	if type(raw.ProcessedReceipts) == "table" then
		for _, id in ipairs(raw.ProcessedReceipts) do
			if type(id) == "string" and #d.ProcessedReceipts < MAX_RECEIPTS then
				table.insert(d.ProcessedReceipts, id)
			end
		end
	end
	if type(raw.ProcessedRoundTxIds) == "table" then
		for _, id in ipairs(raw.ProcessedRoundTxIds) do
			if type(id) == "string" and #d.ProcessedRoundTxIds < MAX_ROUND_TX then
				table.insert(d.ProcessedRoundTxIds, id)
			end
		end
	end
	return d
end

local function pushRing(list: { string }, value: string, maxLen: number): boolean
	for _, existing in ipairs(list) do
		if existing == value then
			return false
		end
	end
	table.insert(list, value)
	while #list > maxLen do
		table.remove(list, 1)
	end
	return true
end

local function ensureFishingSyncRemote(): RemoteEvent
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local existing = remotes:FindFirstChild(FISHING_SYNC_REMOTE_NAME)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = FISHING_SYNC_REMOTE_NAME
	remote.Parent = remotes
	return remote
end

local function sendPrivateFishingSync(player: Player, prof: PlayerProfile)
	if not player.Parent then
		return
	end
	local remote = ensureFishingSyncRemote()
	remote:FireClient(player, {
		SchemaVersion = prof.SchemaVersion,
		Coins = prof.Coins,
		StorageCap = if player:GetAttribute("GP_VIPCaptain") == true then MAX_FISH_VIP else MAX_FISH_STANDARD,
		OwnedRods = table.clone(prof.OwnedRods),
		EquippedRod = prof.EquippedRod,
		FishInventory = cloneFishInventory(prof.FishInventory),
		FishBestiary = cloneBestiary(prof.FishBestiary),
		OwnedShips = table.clone(prof.OwnedShips),
		EquippedShip = prof.EquippedShip,
		OwnedShipCosmetics = table.clone(prof.OwnedShipCosmetics),
		ClaimedBestiaryMilestones = table.clone(prof.ClaimedBestiaryMilestones),
		HighestSector = prof.Stats.HighestSector,
		TotalFishCaught = prof.Stats.TotalFishCaught,
	})
end

local function syncAttributes(player: Player, prof: PlayerProfile)
	if not player.Parent then return end
	player:SetAttribute("STS_Coins", prof.Coins)
	player:SetAttribute("STS_XP", prof.XP)
	player:SetAttribute("STS_Level", prof.Level)
	player:SetAttribute("STS_EquippedWeapon", prof.EquippedWeapon)
	player:SetAttribute("STS_EquippedHat", prof.EquippedHat or "")
	player:SetAttribute("STS_EquippedHorn", prof.EquippedHorn or "")
	player:SetAttribute("STS_EquippedRod", prof.EquippedRod)
	player:SetAttribute("STS_EquippedShip", prof.EquippedShip)
	player:SetAttribute("STS_HighestSector", prof.Stats.HighestSector)
	player:SetAttribute("STS_TotalFishCaught", prof.Stats.TotalFishCaught)
	player:SetAttribute("STS_FishCount", #prof.FishInventory)
	player:SetAttribute("STS_FishCap", if player:GetAttribute("GP_VIPCaptain") == true then MAX_FISH_VIP else MAX_FISH_STANDARD)
	local okJson, json = pcall(function()
		return HttpService:JSONEncode(prof.OwnedItems)
	end)
	if okJson and type(json) == "string" then
		player:SetAttribute("STS_OwnedItems", json)
	end
	sendPrivateFishingSync(player, prof)
end

local function canUseDataStore(): boolean
	return _store ~= nil and FeatureFlags.DataStoreEnabled == true
end

local function saveProfile(userId: number, releaseLock: boolean): boolean
	local prof = _profiles[userId]
	if not prof then
		return false
	end
	if not _loadSucceeded[userId] then
		return false
	end
	if not canUseDataStore() then
		_dirty[userId] = nil
		return true
	end
	local store = _store :: DataStore
	local key = "u_" .. tostring(userId)
	local lockStolen = false
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old)
			if type(old) == "table" and type(old.SessionLock) == "table" then
				local lock = old.SessionLock
				if lock.JobId ~= nil and lock.JobId ~= game.JobId and (os.time() - (tonumber(lock.LockedAt) or 0)) < LOCK_STALE_SEC then
					lockStolen = true
					return nil
				end
			end
			local merged = sanitizeProfile(old)
			merged.SchemaVersion = 2
			merged.Coins = prof.Coins
			merged.XP = prof.XP
			merged.Level = prof.Level
			merged.OwnedItems = table.clone(prof.OwnedItems)
			merged.EquippedHat = prof.EquippedHat
			merged.EquippedWeapon = prof.EquippedWeapon
			merged.EquippedHorn = prof.EquippedHorn
			merged.OwnedRods = table.clone(prof.OwnedRods)
			merged.EquippedRod = prof.EquippedRod
			merged.FishInventory = cloneFishInventory(prof.FishInventory)
			merged.FishBestiary = cloneBestiary(prof.FishBestiary)
			merged.OwnedShips = table.clone(prof.OwnedShips)
			merged.EquippedShip = prof.EquippedShip
			merged.OwnedShipCosmetics = table.clone(prof.OwnedShipCosmetics)
			merged.ClaimedBestiaryMilestones = table.clone(prof.ClaimedBestiaryMilestones)
			merged.RedeemedCodes = table.clone(prof.RedeemedCodes)
			merged.UnlockedModes = table.clone(prof.UnlockedModes)
			merged.FirstClearModes = table.clone(prof.FirstClearModes)
			merged.Stats = {
				Wins = prof.Stats.Wins,
				Sinks = prof.Stats.Sinks,
				HighestSector = prof.Stats.HighestSector,
				TotalFishCaught = prof.Stats.TotalFishCaught,
			}
			merged.ProcessedReceipts = table.clone(prof.ProcessedReceipts)
			merged.ProcessedRoundTxIds = table.clone(prof.ProcessedRoundTxIds)
			if releaseLock then
				merged.SessionLock = nil
			else
				merged.SessionLock = { JobId = game.JobId, LockedAt = os.time() }
			end
			return merged
		end)
	end)
	if not ok or lockStolen then
		warn(string.format("[DataStoreProfileService] Save aborted/failed for %d (stolen=%s): %s", userId, tostring(lockStolen), tostring(err)))
		return false
	else
		_dirty[userId] = nil
		return true
	end
end

function DataStoreProfileService.LoadProfile(player: Player): PlayerProfile
	local uid = player.UserId
	_released[uid] = nil
	if _profiles[uid] then
		syncAttributes(player, _profiles[uid])
		return _profiles[uid]
	end

	-- Coalesce concurrent LoadProfile calls for the same player
	if _loading[uid] then
		local waitStart = os.clock()
		while _loading[uid] and (os.clock() - waitStart) < 8.0 do
			task.wait(0.05)
		end
		if _profiles[uid] then
			syncAttributes(player, _profiles[uid])
			return _profiles[uid]
		end
	end

	_loading[uid] = true
	_loadSucceeded[uid] = false
	local loaded = defaultProfile()
	if canUseDataStore() then
		local store = _store :: DataStore
		local key = "u_" .. tostring(uid)
		local myJob = game.JobId

		for attempt = 1, #RETRY_DELAYS + 1 do
			if not player.Parent then
				break
			end
			local lockConflict = false
			local ok, res = pcall(function()
				return store:UpdateAsync(key, function(old)
					local p = sanitizeProfile(old)
					local now = os.time()
					if type(old) == "table" and type(old.SessionLock) == "table" then
						local lock = old.SessionLock
						if lock.JobId ~= nil and lock.JobId ~= myJob and (now - (tonumber(lock.LockedAt) or 0)) < LOCK_STALE_SEC then
							lockConflict = true
							return nil -- never steal an active lock on another server
						end
					end
					p.SessionLock = { JobId = myJob, LockedAt = now }
					return p
				end)
			end)
			if lockConflict then
				if attempt <= #RETRY_DELAYS then
					task.wait(RETRY_DELAYS[attempt])
					continue
				end
				warn(string.format("[DataStoreProfileService] SessionLock active on another server for %d after retries.", uid))
				if not RunService:IsStudio() and player.Parent then
					player:Kick("Your save session is still closing on another server. Please rejoin in a few seconds.")
				end
				break
			end
			if ok and type(res) == "table" then
				loaded = sanitizeProfile(res)
				_loadSucceeded[uid] = true
			elseif not ok then
				warn(string.format("[DataStoreProfileService] Load failed for %d (using memory fallback): %s", uid, tostring(res)))
			end
			break
		end
	else
		_loadSucceeded[uid] = true
	end

	if not player.Parent then
		if _loadSucceeded[uid] then
			_profiles[uid] = loaded
			saveProfile(uid, true)
			_profiles[uid] = nil
		end
		_loadSucceeded[uid] = nil
		_loading[uid] = nil
		return loaded
	end

	_profiles[uid] = loaded
	_loading[uid] = nil
	syncAttributes(player, loaded)
	return loaded
end

function DataStoreProfileService.GetFishInventoryCap(player: Player): number
	if player:GetAttribute("GP_VIPCaptain") == true then
		return MAX_FISH_VIP
	end
	return MAX_FISH_STANDARD
end

function DataStoreProfileService.IsFishInventoryOverflow(player: Player): boolean
	local prof = DataStoreProfileService.GetProfile(player)
	return #prof.FishInventory > DataStoreProfileService.GetFishInventoryCap(player)
end

function DataStoreProfileService.GetProfile(player: Player): PlayerProfile
	return _profiles[player.UserId] or DataStoreProfileService.LoadProfile(player)
end

-- CRITICAL: Call BEFORE TeleportAsync so destination server acquires lock cleanly.
function DataStoreProfileService.ReleaseSession(player: Player): boolean
	local uid = player.UserId
	if _released[uid] then
		return true
	end
	_released[uid] = true
	local ok = saveProfile(uid, true)
	if not ok then
		_released[uid] = nil
		return false
	end
	return true
end

function DataStoreProfileService.SyncFishingProfile(player: Player)
	local prof = DataStoreProfileService.GetProfile(player)
	sendPrivateFishingSync(player, prof)
end

-- Call when TeleportAsync FAILS so the player keeps an active session lock on this server.
function DataStoreProfileService.ReacquireSession(player: Player)
	local uid = player.UserId
	_released[uid] = nil
	saveProfile(uid, false)
end

function DataStoreProfileService.AwardRound(player: Player, roundTxId: string, coins: number, xp: number, isWin: boolean, modeName: string?): boolean
	local ok = DataStoreProfileService.BankSectorAndAward(player, roundTxId, {
		Coins = coins,
		XP = xp,
		IsWin = isWin,
		ModeName = modeName,
	})
	return ok
end

function DataStoreProfileService.BankSectorAndAward(player: Player, roundTxId: string, payload: BankSectorPayload): (boolean, { BankedCount: number, SkippedDupeCount: number })
	local uid = player.UserId
	local prof = DataStoreProfileService.GetProfile(player)
	if not _loadSucceeded[uid] then
		return false, { BankedCount = 0, SkippedDupeCount = 0 }
	end

	local prevRoundTx = table.clone(prof.ProcessedRoundTxIds)
	if not pushRing(prof.ProcessedRoundTxIds, roundTxId, MAX_ROUND_TX) then
		return false, { BankedCount = 0, SkippedDupeCount = 0 }
	end

	local prevCoins = prof.Coins
	local prevXP = prof.XP
	local prevLevel = prof.Level
	local prevStats = {
		Wins = prof.Stats.Wins,
		Sinks = prof.Stats.Sinks,
		HighestSector = prof.Stats.HighestSector,
		TotalFishCaught = prof.Stats.TotalFishCaught,
	}
	local prevFirstClear = table.clone(prof.FirstClearModes)
	local prevUnlocked = table.clone(prof.UnlockedModes)
	local prevInv = cloneFishInventory(prof.FishInventory)
	local prevBestiary = cloneBestiary(prof.FishBestiary)

	local addCoins = if isFinite(payload.Coins) then math.max(0, math.floor(payload.Coins :: number)) else 0
	local addXP = if isFinite(payload.XP) then math.max(0, math.floor(payload.XP :: number)) else 0
	prof.Coins += addCoins
	prof.XP += addXP
	prof.Level = math.max(1, 1 + math.floor(prof.XP / 250))

	if payload.IsWin ~= nil then
		if payload.IsWin then
			prof.Stats.Wins += 1
			local m = payload.ModeName or "Normal"
			if not prof.FirstClearModes[m] then
				prof.FirstClearModes[m] = true
			end
			if m == "Normal" then
				prof.UnlockedModes.Hard = true
			elseif m == "Hard" then
				prof.UnlockedModes["Sailor's Nightmare"] = true
			end
		else
			prof.Stats.Sinks += 1
		end
	end

	if isFinite(payload.SectorReached) then
		prof.Stats.HighestSector = math.max(prof.Stats.HighestSector, math.max(1, math.floor(payload.SectorReached :: number)))
	end

	local bankedCount = 0
	local skippedDupeCount = 0
	if type(payload.VoyageFish) == "table" then
		local existingUids: { [string]: boolean } = {}
		for _, rec in ipairs(prof.FishInventory) do
			existingUids[rec.Uid] = true
		end
		local nowUnix = os.time()
		for _, rawFish in ipairs(payload.VoyageFish) do
			local rec = cloneFishRecord(rawFish)
			if rec then
				if existingUids[rec.Uid] then
					skippedDupeCount += 1
				elseif #prof.FishInventory < MAX_FISH_HARD_SAFETY then
					existingUids[rec.Uid] = true
					table.insert(prof.FishInventory, rec)
					bankedCount += 1
					prof.Stats.TotalFishCaught += 1
					local entry = prof.FishBestiary[rec.SpeciesId]
					if not entry then
						prof.FishBestiary[rec.SpeciesId] = {
							CaughtCount = 1,
							BestWeightKg = rec.WeightKg,
							FirstCaughtAt = nowUnix,
						}
					else
						entry.CaughtCount += 1
						if rec.WeightKg > entry.BestWeightKg then
							entry.BestWeightKg = rec.WeightKg
						end
					end
				end
			end
		end
	end

	_dirty[uid] = true
	local ok = saveProfile(uid, false)
	if not ok then
		prof.ProcessedRoundTxIds = prevRoundTx
		prof.Coins = prevCoins
		prof.XP = prevXP
		prof.Level = prevLevel
		prof.Stats = prevStats
		prof.FirstClearModes = prevFirstClear
		prof.UnlockedModes = prevUnlocked
		prof.FishInventory = prevInv
		prof.FishBestiary = prevBestiary
		_dirty[uid] = nil
		return false, { BankedCount = 0, SkippedDupeCount = 0 }
	end

	syncAttributes(player, prof)
	return true, { BankedCount = bankedCount, SkippedDupeCount = skippedDupeCount }
end

function DataStoreProfileService.HasProcessedReceipt(player: Player, receiptId: string): boolean
	local prof = DataStoreProfileService.GetProfile(player)
	for _, existing in ipairs(prof.ProcessedReceipts) do
		if existing == receiptId then
			return true
		end
	end
	return false
end

function DataStoreProfileService.AddCoinsBuffered(player: Player, amount: number): number
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] or not isFinite(amount) then
		return prof.Coins
	end
	local add = math.max(0, math.floor(amount))
	prof.Coins += add
	_dirty[player.UserId] = true
	syncAttributes(player, prof)
	return prof.Coins
end

function DataStoreProfileService.GrantCoins(player: Player, amount: number): number
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] or not isFinite(amount) then
		return prof.Coins
	end
	local prevCoins = prof.Coins
	local add = math.max(0, math.floor(amount))
	prof.Coins += add
	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		prof.Coins = prevCoins
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return prof.Coins
	end
	syncAttributes(player, prof)
	return prof.Coins
end

function DataStoreProfileService.SpendCoins(player: Player, amount: number): (boolean, number)
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] or not isFinite(amount) then
		return false, prof.Coins
	end
	local cost = math.max(0, math.floor(amount))
	if prof.Coins < cost then
		return false, prof.Coins
	end
	local prevCoins = prof.Coins
	prof.Coins -= cost
	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		prof.Coins = prevCoins
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return false, prof.Coins
	end
	syncAttributes(player, prof)
	return true, prof.Coins
end

function DataStoreProfileService.SellFish(player: Player, uid: string): { Ok: boolean, SoldCount: number, CoinsEarned: number, NewCoins: number, SoldFish: { { SpeciesId: string, WeightKg: number } }?, Reason: string? }
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "SESSION_RELEASED" }
	end
	if type(uid) ~= "string" or uid == "" then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "INVALID_UID" }
	end
	local foundIdx: number? = nil
	local foundRec: CaughtFishRecord? = nil
	for i, rec in ipairs(prof.FishInventory) do
		if rec.Uid == uid then
			foundIdx = i
			foundRec = rec
			break
		end
	end
	if not (foundIdx and foundRec) then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "NOT_FOUND" }
	end
	if foundRec.Locked == true then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "LOCKED" }
	end
	local prevCoins = prof.Coins
	local earned = math.max(0, math.floor(tonumber(foundRec.ValueCoins) or 0))
	local soldFish = { { SpeciesId = foundRec.SpeciesId, WeightKg = foundRec.WeightKg } }
	table.remove(prof.FishInventory, foundIdx)
	prof.Coins += earned
	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		table.insert(prof.FishInventory, foundIdx, foundRec)
		prof.Coins = prevCoins
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "SAVE_FAILED" }
	end
	syncAttributes(player, prof)
	return { Ok = true, SoldCount = 1, CoinsEarned = earned, NewCoins = prof.Coins, SoldFish = soldFish }
end

function DataStoreProfileService.SellAllFish(player: Player, maxRarityOrder: number?): { Ok: boolean, SoldCount: number, CoinsEarned: number, NewCoins: number, SoldFish: { { SpeciesId: string, WeightKg: number } }?, Reason: string? }
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "SESSION_RELEASED" }
	end
	local capOrder: number? = if isFinite(maxRarityOrder) then math.clamp(math.floor(maxRarityOrder :: number), 1, 7) else nil
	local prevInv = cloneFishInventory(prof.FishInventory)
	local prevCoins = prof.Coins
	local kept: { CaughtFishRecord } = {}
	local soldFish: { { SpeciesId: string, WeightKg: number } } = {}
	local soldCount = 0
	local coinsEarned = 0
	for _, rec in ipairs(prof.FishInventory) do
		local def = FishCatalog.Get(rec.SpeciesId)
		local rOrder = if def then ((FishCatalog.RarityOrder :: any)[def.Rarity] or 1) else 1
		if rec.Locked == true or (capOrder ~= nil and rOrder > capOrder) then
			table.insert(kept, rec)
		else
			soldCount += 1
			coinsEarned += math.max(0, math.floor(tonumber(rec.ValueCoins) or 0))
			if #soldFish < 12 then
				table.insert(soldFish, { SpeciesId = rec.SpeciesId, WeightKg = rec.WeightKg })
			end
		end
	end
	if soldCount == 0 then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "EMPTY" }
	end
	prof.FishInventory = kept
	prof.Coins += coinsEarned
	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		prof.FishInventory = prevInv
		prof.Coins = prevCoins
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "SAVE_FAILED" }
	end
	syncAttributes(player, prof)
	return { Ok = true, SoldCount = soldCount, CoinsEarned = coinsEarned, NewCoins = prof.Coins, SoldFish = soldFish }
end

function DataStoreProfileService.ToggleFavorite(player: Player, uid: string): { Ok: boolean, Locked: boolean?, Uid: string?, Reason: string? }
	if _released[player.UserId] then
		return { Ok = false, Reason = "SESSION_RELEASED" }
	end
	local prof = DataStoreProfileService.GetProfile(player)
	if type(uid) ~= "string" or uid == "" then
		return { Ok = false, Reason = "INVALID_UID" }
	end
	for _, rec in ipairs(prof.FishInventory) do
		if rec.Uid == uid then
			local nextLocked = not (rec.Locked == true)
			rec.Locked = if nextLocked then true else nil
			_dirty[player.UserId] = true
			sendPrivateFishingSync(player, prof)
			return { Ok = true, Locked = nextLocked, Uid = uid }
		end
	end
	return { Ok = false, Reason = "NOT_FOUND" }
end

function DataStoreProfileService.BuyRod(player: Player, rodId: string): { Ok: boolean, EquippedRod: string?, NewCoins: number, Reason: string? }
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "SESSION_RELEASED" }
	end
	if type(rodId) ~= "string" or rodId == "" then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "INVALID_ROD" }
	end
	local rodDef: RodCatalog.RodDef? = nil
	for _, r in ipairs(RodCatalog.GetAll()) do
		if r.Id == rodId then
			rodDef = r
			break
		end
	end
	if not rodDef then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "UNKNOWN_ROD" }
	end
	if not RodCatalog.CanUnlock(rodId, prof.Stats.HighestSector) then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "SECTOR_LOCKED" }
	end
	if prof.OwnedRods[rodId] == true then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "ALREADY_OWNED" }
	end
	if prof.Coins < rodDef.Price then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "INSUFFICIENT_COINS" }
	end
	local prevCoins = prof.Coins
	local prevEquipped = prof.EquippedRod
	prof.Coins -= rodDef.Price
	prof.OwnedRods[rodId] = true
	prof.EquippedRod = rodId
	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		prof.Coins = prevCoins
		prof.OwnedRods[rodId] = nil
		prof.EquippedRod = prevEquipped
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "SAVE_FAILED" }
	end
	syncAttributes(player, prof)
	return { Ok = true, EquippedRod = rodId, NewCoins = prof.Coins }
end

function DataStoreProfileService.EquipRod(player: Player, rodId: string): { Ok: boolean, EquippedRod: string?, NewCoins: number, Reason: string? }
	local prof = DataStoreProfileService.GetProfile(player)
	if _released[player.UserId] then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "SESSION_RELEASED" }
	end
	if type(rodId) ~= "string" or prof.OwnedRods[rodId] ~= true then
		return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "NOT_OWNED" }
	end
	prof.EquippedRod = rodId
	_dirty[player.UserId] = true
	syncAttributes(player, prof)
	return { Ok = true, EquippedRod = rodId, NewCoins = prof.Coins }
end

function DataStoreProfileService.IsSessionReleased(player: Player): boolean
	return _released[player.UserId] == true
end

function DataStoreProfileService.ProcessReceiptAtomic(player: Player, receiptId: string, coinGrant: number?): (boolean, boolean)
	local prof = DataStoreProfileService.GetProfile(player)
	local uid = player.UserId
	if not _loadSucceeded[uid] then
		return false, false
	end
	if table.find(prof.ProcessedReceipts, receiptId) ~= nil then
		return true, true
	end
	local addCoins = math.max(0, math.floor(tonumber(coinGrant) or 0))
	local prevCoins = prof.Coins
	local prevReceipts = table.clone(prof.ProcessedReceipts)
	pushRing(prof.ProcessedReceipts, receiptId, MAX_RECEIPTS)
	prof.Coins += addCoins
	_dirty[uid] = true
	local ok = saveProfile(uid, false)
	if not ok then
		prof.Coins = prevCoins
		prof.ProcessedReceipts = prevReceipts
		return false, false
	end
	syncAttributes(player, prof)
	return true, false
end

function DataStoreProfileService.RecordReceipt(player: Player, receiptId: string): boolean
	local ok = DataStoreProfileService.ProcessReceiptAtomic(player, receiptId, 0)
	return ok
end

function DataStoreProfileService.RedeemCode(player: Player, code: string, rewardCoins: number, rewardItemId: string?): (boolean, string)
	if _released[player.UserId] then
		return false, "TELEPORTING"
	end
	local prof = DataStoreProfileService.GetProfile(player)
	if prof.RedeemedCodes[code] then
		return false, "ALREADY_REDEEMED"
	end
	local prevCoins = prof.Coins
	prof.RedeemedCodes[code] = true
	if rewardCoins > 0 then
		prof.Coins += rewardCoins
	end
	local addedItem = type(rewardItemId) == "string" and rewardItemId ~= "" and not prof.OwnedItems[rewardItemId]
	if type(rewardItemId) == "string" and rewardItemId ~= "" then
		prof.OwnedItems[rewardItemId] = true
	end
	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		prof.RedeemedCodes[code] = nil
		prof.Coins = prevCoins
		if addedItem and rewardItemId then
			prof.OwnedItems[rewardItemId] = nil
		end
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return false, "SAVE_FAILED"
	end
	syncAttributes(player, prof)
	return true, "REDEEMED"
end

function DataStoreProfileService.BuyOrEquipItem(player: Player, itemId: string): (boolean, string)
	if _released[player.UserId] then
		return false, "TELEPORTING"
	end
	local item = ShopCatalog.Get(itemId)
	if not item then
		return false, "INVALID_ITEM"
	end
	local prof = DataStoreProfileService.GetProfile(player)
	local prevCoins = prof.Coins
	local wasOwned = prof.OwnedItems[itemId] == true
	local prevHat = prof.EquippedHat
	local prevWeapon = prof.EquippedWeapon
	local prevHorn = prof.EquippedHorn
	local action = "EQUIPPED"
	if not wasOwned then
		if prof.Coins < item.Price then
			return false, "NOT_ENOUGH_COINS"
		end
		prof.Coins -= item.Price
		prof.OwnedItems[itemId] = true
		action = "BOUGHT"
	end

	if item.Category == "Hat" then
		prof.EquippedHat = itemId
	elseif item.Category == "Weapon" then
		prof.EquippedWeapon = itemId
	elseif item.Category == "Horn" then
		prof.EquippedHorn = itemId
	end

	_dirty[player.UserId] = true
	if not saveProfile(player.UserId, false) then
		prof.Coins = prevCoins
		if not wasOwned then
			prof.OwnedItems[itemId] = nil
		end
		prof.EquippedHat = prevHat
		prof.EquippedWeapon = prevWeapon
		prof.EquippedHorn = prevHorn
		_dirty[player.UserId] = nil
		syncAttributes(player, prof)
		return false, "SAVE_FAILED"
	end
	syncAttributes(player, prof)
	return true, action
end

function DataStoreProfileService.ErasePlayerData(userId: number): boolean
	if type(userId) ~= "number" or userId <= 0 then
		return false
	end
	_profiles[userId] = nil
	_dirty[userId] = nil
	_released[userId] = nil
	_loadSucceeded[userId] = nil
	if not _store then
		return true
	end
	local ok, err = pcall(function()
		(_store :: DataStore):RemoveAsync("u_" .. tostring(userId))
	end)
	if not ok then
		warn(string.format("[DataStoreProfileService] ErasePlayerData failed for %d: %s", userId, tostring(err)))
	end
	return ok
end

function DataStoreProfileService.Init()
	if not RunService:IsServer() or _initialized then
		return
	end
	_initialized = true
	ensureFishingSyncRemote()

	if FeatureFlags.DataStoreEnabled then
		local ok, ds = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
		if ok and ds then
			_store = ds
		else
			warn("[DataStoreProfileService] DataStoreService unavailable; using in-memory profile fallback.")
		end
	end

	Players.PlayerAdded:Connect(function(p: Player)
		task.spawn(DataStoreProfileService.LoadProfile, p)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(DataStoreProfileService.LoadProfile, p)
	end

	Players.PlayerRemoving:Connect(function(p: Player)
		local uid = p.UserId
		DataStoreProfileService.ReleaseSession(p)
		_profiles[uid] = nil
		_dirty[uid] = nil
		_released[uid] = nil
		_loadSucceeded[uid] = nil
	end)

	game:BindToClose(function()
		local pending = 0
		for uid in pairs(_profiles) do
			if not _released[uid] then
				_released[uid] = true
				pending += 1
				task.spawn(function()
					pcall(saveProfile, uid, true)
					pending -= 1
				end)
			end
		end
		local t0 = os.clock()
		while pending > 0 and (os.clock() - t0) < 25 do
			task.wait(0.05)
		end
	end)
end

return DataStoreProfileService
