--!strict
-- DataStoreProfileService (Server-Only, Step 9.5 Hardened):
--   * Store: STS_PlayerProfile_v1 via UpdateAsync + Session Locking.
--   * Concurrent LoadProfile coalescing (_loading) + 3x retry backoff on fresh lock.
--   * Cross-Place Safe: ReleaseSession(player) before TeleportAsync, ReacquireSession(player) on failure.
--   * Bounded Ring Buffers: ProcessedReceipts (max 100), ProcessedRoundTxIds (max 30).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local PlayerLifecycle = require(script.Parent:WaitForChild("PlayerLifecycle"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))
local RodCatalog = require(Shared:WaitForChild("Config"):WaitForChild("RodCatalog"))
local ShopCatalog = require(Shared:WaitForChild("Config"):WaitForChild("ShopCatalog"))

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
local LOCK_HEARTBEAT_SEC = 120
local MAX_RECEIPTS = 100
local MAX_ROUND_TX = 30
local RETRY_DELAYS = { 0.5, 1.0, 1.5 }
local SAVE_RETRY_DELAYS = { 0.4, 1.0 }

local _initialized = false
local _store: DataStore? = nil
local _profiles: { [number]: PlayerProfile } = {}
local _loading: { [number]: boolean } = {}
local _dirty: { [number]: boolean } = {}
local _released: { [number]: boolean } = {}
local _loadSucceeded: { [number]: boolean } = {}
local _writeBusy: { [number]: boolean } = {}
local _lastLockRefreshAt: { [number]: number } = {}
local _joinerValidator: ((Player) -> boolean)? = nil

function DataStoreProfileService.SetJoinerValidator(fn: ((Player) -> boolean)?)
	_joinerValidator = fn
end

local function getLoadedProfile(uid: number): PlayerProfile?
	if not _loadSucceeded[uid] then
		return nil
	end
	return _profiles[uid]
end

local function withWriteLock(uid: number, onTimeout: () -> ...any, fn: () -> ...any): ...any
	local deadline = os.clock() + 10.0
	while _writeBusy[uid] and os.clock() < deadline do
		task.wait(0.02)
	end
	if _writeBusy[uid] then
		warn(string.format("[DataStoreProfileService] Write lock timeout for %d; failing closed.", uid))
		return onTimeout()
	end
	_writeBusy[uid] = true
	local results = table.pack(pcall(fn))
	_writeBusy[uid] = nil
	if not results[1] then
		error(results[2])
	end
	return table.unpack(results, 2, results.n)
end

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
	local reqWep = if type(raw.EquippedWeapon) == "string" then raw.EquippedWeapon else "FlintlockPistol"
	d.EquippedWeapon = if reqWep == "FlintlockPistol" or d.OwnedItems[reqWep] then reqWep else "FlintlockPistol"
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
				local caughtCount = if isFinite(entry.CaughtCount) then math.max(0, math.floor(entry.CaughtCount)) else 0
				local bestWeight = if isFinite(entry.BestWeightKg) then math.max(0, math.floor(entry.BestWeightKg * 100 + 0.5) / 100) else 0
				local firstCaught = if isFinite(entry.FirstCaughtAt) then math.max(0, math.floor(entry.FirstCaughtAt)) else 0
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
		d.Stats.Wins = if isFinite(raw.Stats.Wins) then math.max(0, math.floor(raw.Stats.Wins)) else 0
		d.Stats.Sinks = if isFinite(raw.Stats.Sinks) then math.max(0, math.floor(raw.Stats.Sinks)) else 0
		d.Stats.HighestSector = if isFinite(raw.Stats.HighestSector) then math.max(1, math.floor(raw.Stats.HighestSector)) else 1
		d.Stats.TotalFishCaught = if isFinite(raw.Stats.TotalFishCaught) then math.max(0, math.floor(raw.Stats.TotalFishCaught)) else 0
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
	return Net.GetEvent(FISHING_SYNC_REMOTE_NAME)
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
	if not releaseLock and _released[userId] then
		return false
	end
	local prof = _profiles[userId]
	if not prof then
		return false
	end
	if not _loadSucceeded[userId] then
		return false
	end
	if not canUseDataStore() then
		_dirty[userId] = nil
		_lastLockRefreshAt[userId] = os.clock()
		return true
	end
	local store = _store :: DataStore
	local key = "u_" .. tostring(userId)
	local lockStolen = false
	local lastErr: any = nil
	local maxAttempts = #SAVE_RETRY_DELAYS + 1
	for attempt = 1, maxAttempts do
		if not releaseLock and _released[userId] then
			return false
		end
		lockStolen = false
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
		if ok and not lockStolen then
			_dirty[userId] = nil
			_lastLockRefreshAt[userId] = os.clock()
			return true
		end
		lastErr = err
		if lockStolen then
			break
		end
		if attempt < maxAttempts then
			task.wait(SAVE_RETRY_DELAYS[attempt])
		end
	end
	warn(string.format("[DataStoreProfileService] Save aborted/failed for %d (stolen=%s): %s", userId, tostring(lockStolen), tostring(lastErr)))
	return false
end

function DataStoreProfileService.LoadProfile(player: Player): PlayerProfile
	local uid = player.UserId
	if _profiles[uid] and not _released[uid] then
		syncAttributes(player, _profiles[uid])
		return _profiles[uid]
	end

	-- Coalesce concurrent LoadProfile calls for the same player
	if _loading[uid] then
		local waitStart = os.clock()
		while _loading[uid] and (os.clock() - waitStart) < 20.0 do
			task.wait(0.05)
		end
		if _profiles[uid] and not _released[uid] then
			syncAttributes(player, _profiles[uid])
			return _profiles[uid]
		end
		if _loading[uid] then
			return defaultProfile()
		end
	end

	local waitBusyStart = os.clock()
	while _writeBusy[uid] and (os.clock() - waitBusyStart) < 3.0 do
		task.wait(0.05)
	end
	_released[uid] = nil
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
				break
			elseif not ok then
				if attempt <= #RETRY_DELAYS then
					task.wait(RETRY_DELAYS[attempt])
					continue
				end
				warn(string.format("[DataStoreProfileService] Load failed for %d (using memory fallback): %s", uid, tostring(res)))
				if not RunService:IsStudio() and player.Parent then
					player:Kick("Failed to load your save data. Please rejoin in a moment.")
				end
			end
			break
		end
	else
		_loadSucceeded[uid] = true
	end

	if not player.Parent or _released[uid] then
		if not _released[uid] and _loadSucceeded[uid] then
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
	_lastLockRefreshAt[uid] = os.clock()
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
	local existing = _profiles[player.UserId]
	if existing then
		return existing
	end
	if _joinerValidator and not _joinerValidator(player) then
		return defaultProfile()
	end
	return DataStoreProfileService.LoadProfile(player)
end

-- CRITICAL: Call BEFORE TeleportAsync so destination server acquires lock cleanly.
function DataStoreProfileService.ReleaseSession(player: Player): boolean
	local uid = player.UserId
	return withWriteLock(uid, function()
		return false
	end, function()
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
	end)
end

function DataStoreProfileService.SyncFishingProfile(player: Player)
	local uid = player.UserId
	local prof = _profiles[uid]
	if not prof or not _loadSucceeded[uid] then
		return
	end
	player:SetAttribute("STS_FishCap", DataStoreProfileService.GetFishInventoryCap(player))
	sendPrivateFishingSync(player, prof)
end

-- Call when TeleportAsync FAILS so the player keeps an active session lock on this server.
function DataStoreProfileService.ReacquireSession(player: Player)
	local uid = player.UserId
	withWriteLock(uid, function()
		return nil
	end, function()
		_released[uid] = nil
		saveProfile(uid, false)
	end)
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
	if _released[uid] then
		return false, { BankedCount = 0, SkippedDupeCount = 0 }
	end
	return withWriteLock(uid, function()
		return false, { BankedCount = 0, SkippedDupeCount = 0 }
	end, function()
		if _released[uid] then
			return false, { BankedCount = 0, SkippedDupeCount = 0 }
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return false, { BankedCount = 0, SkippedDupeCount = 0 }
		end

		local prevRoundTx = table.clone(prof.ProcessedRoundTxIds)
		if not pushRing(prof.ProcessedRoundTxIds, roundTxId, MAX_ROUND_TX) then
			return false, { BankedCount = 0, SkippedDupeCount = 0 }
		end

		local prevDirty = _dirty[uid]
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
					else
						existingUids[rec.Uid] = true
						prof.Coins += math.max(0, math.floor(rec.ValueCoins or 0))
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
			_dirty[uid] = prevDirty
			return false, { BankedCount = 0, SkippedDupeCount = 0 }
		end

		syncAttributes(player, prof)
		return true, { BankedCount = bankedCount, SkippedDupeCount = skippedDupeCount }
	end)
end

function DataStoreProfileService.AddLobbyFish(player: Player, rawFish: CaughtFishRecord): (boolean, string?, boolean?)
	local uid = player.UserId
	if _released[uid] then
		return false, "TELEPORTING", false
	end
	return withWriteLock(uid, function()
		return false, "WRITE_LOCK_TIMEOUT", false
	end, function()
		if _released[uid] then
			return false, "TELEPORTING", false
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return false, "PROFILE_NOT_LOADED", false
		end
		local cap = if player:GetAttribute("GP_VIPCaptain") == true then MAX_FISH_VIP else MAX_FISH_STANDARD
		if #prof.FishInventory >= cap then
			return false, "STORAGE_FULL", false
		end
		local rec = cloneFishRecord(rawFish)
		if not rec then
			return false, "INVALID_FISH", false
		end
		for _, existing in ipairs(prof.FishInventory) do
			if existing.Uid == rec.Uid then
				return false, "DUPLICATE_UID", false
			end
		end
		table.insert(prof.FishInventory, rec)
		prof.Stats.TotalFishCaught += 1
		local isNew = prof.FishBestiary[rec.SpeciesId] == nil
		local entry = prof.FishBestiary[rec.SpeciesId]
		if not entry then
			prof.FishBestiary[rec.SpeciesId] = {
				CaughtCount = 1,
				BestWeightKg = rec.WeightKg,
				FirstCaughtAt = os.time(),
			}
		else
			entry.CaughtCount += 1
			if rec.WeightKg > entry.BestWeightKg then
				entry.BestWeightKg = rec.WeightKg
			end
		end
		_dirty[uid] = true
		syncAttributes(player, prof)
		return true, nil, isNew
	end)
end

function DataStoreProfileService.HasProcessedReceipt(player: Player, receiptId: string): boolean
	local prof = _profiles[player.UserId]
	if not prof then
		return false
	end
	for _, existing in ipairs(prof.ProcessedReceipts) do
		if existing == receiptId then
			return true
		end
	end
	return false
end

function DataStoreProfileService.AddCoinsBuffered(player: Player, amount: number): number
	local uid = player.UserId
	if _released[uid] or not isFinite(amount) then
		return tonumber(player:GetAttribute("STS_Coins")) or 0
	end
	return withWriteLock(uid, function()
		return tonumber(player:GetAttribute("STS_Coins")) or 0
	end, function()
		if _released[uid] then
			return tonumber(player:GetAttribute("STS_Coins")) or 0
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return tonumber(player:GetAttribute("STS_Coins")) or 0
		end
		local add = math.max(0, math.floor(amount))
		prof.Coins += add
		_dirty[uid] = true
		syncAttributes(player, prof)
		return prof.Coins
	end)
end

function DataStoreProfileService.GrantCoins(player: Player, amount: number): number
	local uid = player.UserId
	if _released[uid] then
		return tonumber(player:GetAttribute("STS_Coins")) or 0
	end
	return withWriteLock(uid, function()
		return tonumber(player:GetAttribute("STS_Coins")) or 0
	end, function()
		if _released[uid] then
			return tonumber(player:GetAttribute("STS_Coins")) or 0
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return tonumber(player:GetAttribute("STS_Coins")) or 0
		end
		if not isFinite(amount) then
			return prof.Coins
		end
		local prevDirty = _dirty[uid]
		local prevCoins = prof.Coins
		local add = math.max(0, math.floor(amount))
		prof.Coins += add
		_dirty[uid] = true
		if not saveProfile(uid, false) then
			prof.Coins = prevCoins
			_dirty[uid] = prevDirty
			syncAttributes(player, prof)
			return prof.Coins
		end
		syncAttributes(player, prof)
		return prof.Coins
	end)
end

function DataStoreProfileService.SpendCoins(player: Player, amount: number): (boolean, number)
	local uid = player.UserId
	if _released[uid] then
		return false, tonumber(player:GetAttribute("STS_Coins")) or 0
	end
	return withWriteLock(uid, function()
		return false, tonumber(player:GetAttribute("STS_Coins")) or 0
	end, function()
		if _released[uid] then
			return false, tonumber(player:GetAttribute("STS_Coins")) or 0
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return false, tonumber(player:GetAttribute("STS_Coins")) or 0
		end
		if not isFinite(amount) then
			return false, prof.Coins
		end
		local cost = math.max(0, math.floor(amount))
		if prof.Coins < cost then
			return false, prof.Coins
		end
		local prevDirty = _dirty[uid]
		local prevCoins = prof.Coins
		prof.Coins -= cost
		_dirty[uid] = true
		if not saveProfile(uid, false) then
			prof.Coins = prevCoins
			_dirty[uid] = prevDirty
			syncAttributes(player, prof)
			return false, prof.Coins
		end
		syncAttributes(player, prof)
		return true, prof.Coins
	end)
end

function DataStoreProfileService.SellFish(player: Player, uid: string): { Ok: boolean, SoldCount: number, CoinsEarned: number, NewCoins: number, SoldFish: { { SpeciesId: string, WeightKg: number } }?, Reason: string? }
	local userId = player.UserId
	if _released[userId] then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
	end
	return withWriteLock(userId, function()
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "WRITE_LOCK_TIMEOUT" }
	end, function()
		if _released[userId] then
			return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
		end
		local prof = getLoadedProfile(userId)
		if not prof then
			return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "PROFILE_NOT_LOADED" }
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
		local prevDirty = _dirty[userId]
		local prevCoins = prof.Coins
		local earned = math.max(0, math.floor(tonumber(foundRec.ValueCoins) or 0))
		local soldFish = { { SpeciesId = foundRec.SpeciesId, WeightKg = foundRec.WeightKg } }
		table.remove(prof.FishInventory, foundIdx)
		prof.Coins += earned
		_dirty[userId] = true
		if not saveProfile(userId, false) then
			table.insert(prof.FishInventory, foundIdx, foundRec)
			prof.Coins = prevCoins
			_dirty[userId] = prevDirty
			syncAttributes(player, prof)
			return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "SAVE_FAILED" }
		end
		syncAttributes(player, prof)
		return { Ok = true, SoldCount = 1, CoinsEarned = earned, NewCoins = prof.Coins, SoldFish = soldFish }
	end)
end

function DataStoreProfileService.SellAllFish(player: Player, maxRarityOrder: number?): { Ok: boolean, SoldCount: number, CoinsEarned: number, NewCoins: number, SoldFish: { { SpeciesId: string, WeightKg: number } }?, Reason: string? }
	local userId = player.UserId
	if _released[userId] then
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
	end
	return withWriteLock(userId, function()
		return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "WRITE_LOCK_TIMEOUT" }
	end, function()
		if _released[userId] then
			return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
		end
		local prof = getLoadedProfile(userId)
		if not prof then
			return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "PROFILE_NOT_LOADED" }
		end
		local capOrder: number? = if isFinite(maxRarityOrder) then math.clamp(math.floor(maxRarityOrder :: number), 1, 7) else nil
		local prevDirty = _dirty[userId]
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
		_dirty[userId] = true
		if not saveProfile(userId, false) then
			prof.FishInventory = prevInv
			prof.Coins = prevCoins
			_dirty[userId] = prevDirty
			syncAttributes(player, prof)
			return { Ok = false, SoldCount = 0, CoinsEarned = 0, NewCoins = prof.Coins, Reason = "SAVE_FAILED" }
		end
		syncAttributes(player, prof)
		return { Ok = true, SoldCount = soldCount, CoinsEarned = coinsEarned, NewCoins = prof.Coins, SoldFish = soldFish }
	end)
end

function DataStoreProfileService.ToggleFavorite(player: Player, uid: string): { Ok: boolean, Locked: boolean?, Uid: string?, Reason: string? }
	local userId = player.UserId
	if _released[userId] then
		return { Ok = false, Reason = "SESSION_RELEASED" }
	end
	return withWriteLock(userId, function()
		return { Ok = false, Reason = "WRITE_LOCK_TIMEOUT" }
	end, function()
		if _released[userId] then
			return { Ok = false, Reason = "SESSION_RELEASED" }
		end
		local prof = getLoadedProfile(userId)
		if not prof then
			return { Ok = false, Reason = "PROFILE_NOT_LOADED" }
		end
		if type(uid) ~= "string" or uid == "" then
			return { Ok = false, Reason = "INVALID_UID" }
		end
		for _, rec in ipairs(prof.FishInventory) do
			if rec.Uid == uid then
				local nextLocked = not (rec.Locked == true)
				rec.Locked = if nextLocked then true else nil
				_dirty[userId] = true
				sendPrivateFishingSync(player, prof)
				return { Ok = true, Locked = nextLocked, Uid = uid }
			end
		end
		return { Ok = false, Reason = "NOT_FOUND" }
	end)
end

function DataStoreProfileService.BuyRod(player: Player, rodId: string): { Ok: boolean, EquippedRod: string?, NewCoins: number, Reason: string? }
	local userId = player.UserId
	if _released[userId] then
		return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
	end
	return withWriteLock(userId, function()
		return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "WRITE_LOCK_TIMEOUT" }
	end, function()
		if _released[userId] then
			return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
		end
		local prof = getLoadedProfile(userId)
		if not prof then
			return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "PROFILE_NOT_LOADED" }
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
		local prevDirty = _dirty[userId]
		local prevCoins = prof.Coins
		local prevEquipped = prof.EquippedRod
		prof.Coins -= rodDef.Price
		prof.OwnedRods[rodId] = true
		prof.EquippedRod = rodId
		_dirty[userId] = true
		if not saveProfile(userId, false) then
			prof.Coins = prevCoins
			prof.OwnedRods[rodId] = nil
			prof.EquippedRod = prevEquipped
			_dirty[userId] = prevDirty
			syncAttributes(player, prof)
			return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "SAVE_FAILED" }
		end
		syncAttributes(player, prof)
		return { Ok = true, EquippedRod = rodId, NewCoins = prof.Coins }
	end)
end

function DataStoreProfileService.EquipRod(player: Player, rodId: string): { Ok: boolean, EquippedRod: string?, NewCoins: number, Reason: string? }
	local userId = player.UserId
	if _released[userId] then
		return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
	end
	return withWriteLock(userId, function()
		return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "WRITE_LOCK_TIMEOUT" }
	end, function()
		if _released[userId] then
			return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "SESSION_RELEASED" }
		end
		local prof = getLoadedProfile(userId)
		if not prof then
			return { Ok = false, EquippedRod = tostring(player:GetAttribute("STS_EquippedRod") or "DriftwoodRod"), NewCoins = tonumber(player:GetAttribute("STS_Coins")) or 0, Reason = "PROFILE_NOT_LOADED" }
		end
		if type(rodId) ~= "string" or prof.OwnedRods[rodId] ~= true then
			return { Ok = false, EquippedRod = prof.EquippedRod, NewCoins = prof.Coins, Reason = "NOT_OWNED" }
		end
		prof.EquippedRod = rodId
		_dirty[userId] = true
		syncAttributes(player, prof)
		return { Ok = true, EquippedRod = rodId, NewCoins = prof.Coins }
	end)
end

function DataStoreProfileService.IsSessionReleased(player: Player): boolean
	return _released[player.UserId] == true
end

function DataStoreProfileService.ProcessReceiptAtomic(player: Player, receiptId: string, coinGrant: number?): (boolean, boolean)
	local uid = player.UserId
	if _released[uid] then
		return false, false
	end
	return withWriteLock(uid, function()
		return false, false
	end, function()
		if _released[uid] then
			return false, false
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return false, false
		end
		if table.find(prof.ProcessedReceipts, receiptId) ~= nil then
			return true, true
		end
		local prevDirty = _dirty[uid]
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
			_dirty[uid] = prevDirty
			return false, false
		end
		syncAttributes(player, prof)
		return true, false
	end)
end

function DataStoreProfileService.RecordReceipt(player: Player, receiptId: string): boolean
	local ok = DataStoreProfileService.ProcessReceiptAtomic(player, receiptId, 0)
	return ok
end

function DataStoreProfileService.RedeemCode(player: Player, code: string, rewardCoins: number, rewardItemId: string?): (boolean, string)
	local uid = player.UserId
	if _released[uid] then
		return false, "TELEPORTING"
	end
	return withWriteLock(uid, function()
		return false, "WRITE_LOCK_TIMEOUT"
	end, function()
		if _released[uid] then
			return false, "TELEPORTING"
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return false, "PROFILE_NOT_LOADED"
		end
		if prof.RedeemedCodes[code] then
			return false, "ALREADY_REDEEMED"
		end
		local prevDirty = _dirty[uid]
		local prevCoins = prof.Coins
		prof.RedeemedCodes[code] = true
		if rewardCoins > 0 then
			prof.Coins += rewardCoins
		end
		local addedItem = type(rewardItemId) == "string" and rewardItemId ~= "" and not prof.OwnedItems[rewardItemId]
		if type(rewardItemId) == "string" and rewardItemId ~= "" then
			prof.OwnedItems[rewardItemId] = true
		end
		_dirty[uid] = true
		if not saveProfile(uid, false) then
			prof.RedeemedCodes[code] = nil
			prof.Coins = prevCoins
			if addedItem and rewardItemId then
				prof.OwnedItems[rewardItemId] = nil
			end
			_dirty[uid] = prevDirty
			syncAttributes(player, prof)
			return false, "SAVE_FAILED"
		end
		syncAttributes(player, prof)
		return true, "REDEEMED"
	end)
end

function DataStoreProfileService.BuyOrEquipItem(player: Player, itemId: string): (boolean, string)
	local uid = player.UserId
	if _released[uid] then
		return false, "TELEPORTING"
	end
	local item = ShopCatalog.Get(itemId)
	if not item then
		return false, "INVALID_ITEM"
	end
	return withWriteLock(uid, function()
		return false, "WRITE_LOCK_TIMEOUT"
	end, function()
		if _released[uid] then
			return false, "TELEPORTING"
		end
		local prof = getLoadedProfile(uid)
		if not prof then
			return false, "PROFILE_NOT_LOADED"
		end
		local prevDirty = _dirty[uid]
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

		_dirty[uid] = true
		if not saveProfile(uid, false) then
			prof.Coins = prevCoins
			if not wasOwned then
				prof.OwnedItems[itemId] = nil
			end
			prof.EquippedHat = prevHat
			prof.EquippedWeapon = prevWeapon
			prof.EquippedHorn = prevHorn
			_dirty[uid] = prevDirty
			syncAttributes(player, prof)
			return false, "SAVE_FAILED"
		end
		syncAttributes(player, prof)
		return true, action
	end)
end

function DataStoreProfileService.ErasePlayerData(userId: number): boolean
	if type(userId) ~= "number" or userId <= 0 or math.floor(userId) ~= userId or userId ~= userId or math.abs(userId) >= math.huge then
		return false
	end
	return withWriteLock(userId, function()
		return false
	end, function()
		_profiles[userId] = nil
		_loading[userId] = nil
		_dirty[userId] = nil
		_released[userId] = true
		_loadSucceeded[userId] = nil
		_lastLockRefreshAt[userId] = nil
		-- Also purge ActiveSessionStoreName MemoryStore entry (RTBF completeness)
		pcall(function()
			local sessionMap = MemoryStoreService:GetHashMap(PlaceConfig.ActiveSessionStoreName)
			if sessionMap then
				sessionMap:RemoveAsync(tostring(userId))
			end
		end)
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
	end)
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

	PlayerLifecycle.OnPlayerAdded(function(p: Player)
		task.spawn(function()
			if _joinerValidator and not _joinerValidator(p) then
				return
			end
			if p.Parent then
				DataStoreProfileService.LoadProfile(p)
			end
		end)
	end)

	PlayerLifecycle.OnPlayerRemoving(function(p: Player)
		local uid = p.UserId
		local released = false
		for attempt = 1, 2 do
			if DataStoreProfileService.ReleaseSession(p) then
				released = true
				break
			end
			if attempt < 2 then
				task.wait(0.5)
			end
		end
		if not released and _loadSucceeded[uid] then
			warn(string.format("[DataStoreProfileService] ReleaseSession failed on PlayerRemoving for %s (%d)", p.Name, uid))
		end
		withWriteLock(uid, function()
			return nil
		end, function()
			_profiles[uid] = nil
			_dirty[uid] = nil
			_released[uid] = nil
			_loadSucceeded[uid] = nil
			_lastLockRefreshAt[uid] = nil
		end)
		-- Safe fallback cleanup only if write lock is not still hung; otherwise mark _released so hung non-release writes abort
		if not _writeBusy[uid] then
			_profiles[uid] = nil
			_dirty[uid] = nil
			_released[uid] = nil
			_loadSucceeded[uid] = nil
			_lastLockRefreshAt[uid] = nil
		else
			_released[uid] = true
			task.spawn(function()
				local drainStart = os.clock()
				while _writeBusy[uid] and (os.clock() - drainStart) < 35.0 do
					task.wait(0.1)
				end
				if _released[uid] then
					_profiles[uid] = nil
					_dirty[uid] = nil
					_released[uid] = nil
					_loadSucceeded[uid] = nil
					_lastLockRefreshAt[uid] = nil
				end
			end)
		end
	end)

	-- Staggered autosave & session-lock heartbeat loop every 60s
	task.spawn(function()
		while true do
			task.wait(60)
			local now = os.clock()
			local uidsToSave: { number } = {}
			for uid, _ in pairs(_profiles) do
				if not _released[uid] and _loadSucceeded[uid] then
					local isDirty = _dirty[uid] == true
					local needsHeartbeat = (now - (_lastLockRefreshAt[uid] or 0)) >= LOCK_HEARTBEAT_SEC
					if isDirty or needsHeartbeat then
						table.insert(uidsToSave, uid)
					end
				end
			end
			for _, uid in ipairs(uidsToSave) do
				if not _released[uid] and _loadSucceeded[uid] then
					withWriteLock(uid, function()
						return nil
					end, function()
						if not _released[uid] and _loadSucceeded[uid] then
							local stillDirty = _dirty[uid] == true
							local stillNeedsHb = (os.clock() - (_lastLockRefreshAt[uid] or 0)) >= LOCK_HEARTBEAT_SEC
							if stillDirty or stillNeedsHb then
								saveProfile(uid, false)
							end
						end
					end)
					task.wait(0.2)
				end
			end
		end
	end)

	game:BindToClose(function()
		local drainDeadline = os.clock() + 6.0
		while os.clock() < drainDeadline do
			local anyBusy = false
			for _, busy in pairs(_writeBusy) do
				if busy then
					anyBusy = true
					break
				end
			end
			if not anyBusy then
				for _, busy in pairs(_loading) do
					if busy then
						anyBusy = true
						break
					end
				end
			end
			if not anyBusy then
				break
			end
			task.wait(0.05)
		end

		local pending = 0
		for uid in pairs(_profiles) do
			if not _released[uid] then
				_released[uid] = true
				pending += 1
				task.spawn(function()
					local lockWait = os.clock() + 4.0
					while _writeBusy[uid] and os.clock() < lockWait do
						task.wait(0.05)
					end
					if not _writeBusy[uid] then
						_writeBusy[uid] = true
						local callOk, savedOk = pcall(saveProfile, uid, true)
						if not (callOk and savedOk) then
							task.wait(0.5)
							pcall(saveProfile, uid, true)
						end
						_writeBusy[uid] = nil
					end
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
